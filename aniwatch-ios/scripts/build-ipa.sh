#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
IOS_DIR="$ROOT_DIR/aniwatch-ios"
DIST_DIR="$IOS_DIR/dist"
BUILD_DIR="$IOS_DIR/build"
VERSION="$(node -p "require('$ROOT_DIR/seanime-denshi/package.json').version")"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
SKIP_CORE=0
RUN_SIMULATOR_TESTS=0

for arg in "$@"; do
  case "$arg" in
    --skip-core) SKIP_CORE=1 ;;
    --test-simulator) RUN_SIMULATOR_TESTS=1 ;;
    *) echo "Unknown argument: $arg" >&2; exit 1 ;;
  esac
done

if [[ "$SKIP_CORE" -eq 0 ]]; then
  "$IOS_DIR/scripts/build-core.sh"
fi

if [[ ! -d "$IOS_DIR/Frameworks/AniwatchCore.xcframework" ]]; then
  echo "ERROR: Missing $IOS_DIR/Frameworks/AniwatchCore.xcframework. Run build-core.sh first." >&2
  exit 1
fi

command -v xcodegen >/dev/null 2>&1 || {
  echo "ERROR: xcodegen is required (brew install xcodegen)." >&2
  exit 1
}

echo "==> Generating Xcode project (Aniwatch v${VERSION} build ${BUILD_NUMBER})..."
cd "$IOS_DIR"
xcodegen generate --spec project.yml

if [[ "$RUN_SIMULATOR_TESTS" -eq 1 ]]; then
  echo "==> Finding an available iPhone Simulator..."
  SIM_UDID="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
data = json.load(sys.stdin)
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime:
        continue
    for d in devices:
        if d.get("isAvailable") and "iPhone" in d.get("name", ""):
            candidates.append((runtime, d["name"], d["udid"]))
candidates.sort(reverse=True)
if not candidates:
    sys.exit(1)
print(candidates[0][2])
')"
  echo "==> Building AniwatchUITests for Simulator UDID: $SIM_UDID..."
  mkdir -p "$DIST_DIR"
  xcrun simctl boot "$SIM_UDID" || true
  xcrun simctl bootstatus "$SIM_UDID" -b
  xcodebuild build-for-testing \
    -project Aniwatch.xcodeproj \
    -scheme Aniwatch \
    -configuration Debug \
    -destination "platform=iOS Simulator,id=$SIM_UDID" \
    -derivedDataPath "$BUILD_DIR/sim-derived" \
    MARKETING_VERSION="$VERSION" \
    CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO

  echo "==> Running AniwatchUITests on Simulator (recording clean demo video)..."
  SIM_VIDEO="$DIST_DIR/Aniwatch-iOS-Simulator-Demo.mp4"
  rm -f "$SIM_VIDEO"
  xcrun simctl io "$SIM_UDID" recordVideo --codec=h264 --force "$SIM_VIDEO" &
  REC_PID=$!
  sleep 1
  set +e
  xcodebuild test-without-building \
    -project Aniwatch.xcodeproj \
    -scheme Aniwatch \
    -configuration Debug \
    -destination "platform=iOS Simulator,id=$SIM_UDID" \
    -derivedDataPath "$BUILD_DIR/sim-derived"
  TEST_EXIT=$?
  set -e
  kill -INT "$REC_PID" 2>/dev/null || true
  wait "$REC_PID" 2>/dev/null || true
  if [[ -f "$SIM_VIDEO" ]]; then
    ls -lh "$SIM_VIDEO"
  fi
  if [[ "$TEST_EXIT" -ne 0 ]]; then
    exit "$TEST_EXIT"
  fi
fi

echo "==> Building unsigned Release iphoneos app..."
rm -rf "$BUILD_DIR/ios-derived"
mkdir -p "$DIST_DIR"

xcodebuild build \
  -project Aniwatch.xcodeproj \
  -scheme Aniwatch \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$BUILD_DIR/ios-derived" \
  MARKETING_VERSION="$VERSION" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM=""

APP_PATH="$BUILD_DIR/ios-derived/Build/Products/Release-iphoneos/Aniwatch.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "ERROR: Expected app bundle not found at $APP_PATH" >&2
  exit 1
fi

echo "==> Verifying compiled Mach-O binary and bundle..."
file "$APP_PATH/Aniwatch" | grep -q "arm64" || {
  echo "ERROR: Aniwatch binary is not arm64." >&2
  file "$APP_PATH/Aniwatch" >&2
  exit 1
}

echo "==> Packaging Aniwatch.ipa..."
STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT
mkdir -p "$STAGE_DIR/Payload"
cp -R "$APP_PATH" "$STAGE_DIR/Payload/Aniwatch.app"

IPA_PATH="$DIST_DIR/Aniwatch-${VERSION}.ipa"
(cd "$STAGE_DIR" && zip -qr "$IPA_PATH" Payload)
cp "$IPA_PATH" "$DIST_DIR/Aniwatch.ipa"

echo "==> Packaged IPA successfully:"
ls -lh "$IPA_PATH" "$DIST_DIR/Aniwatch.ipa"
