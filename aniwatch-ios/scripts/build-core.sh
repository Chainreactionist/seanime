#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
IOS_DIR="$ROOT_DIR/aniwatch-ios"
FRAMEWORKS_DIR="$IOS_DIR/Frameworks"
OUT_XCFRAMEWORK="$FRAMEWORKS_DIR/AniwatchCore.xcframework"
SKIP_WEB=0
IOS_VERSION="${IOS_VERSION:-16.0}"

for arg in "$@"; do
  case "$arg" in
    --skip-web) SKIP_WEB=1 ;;
    *) echo "Unknown argument: $arg" >&2; exit 1 ;;
  esac
done

cleanup() {
  rm -rf "$ROOT_DIR/mobile/web"
  mkdir -p "$ROOT_DIR/mobile/web"
  touch "$ROOT_DIR/mobile/web/.gitkeep"
}
trap cleanup EXIT

cd "$ROOT_DIR"

if [[ "$SKIP_WEB" -eq 0 ]]; then
  echo "==> Building Aniwatch web frontend..."
  (
    cd "$ROOT_DIR/seanime-web"
    if [[ ! -d node_modules ]]; then
      npm ci --no-audit --no-fund
    fi
    npm run build
  )
fi

if [[ ! -s "$ROOT_DIR/seanime-web/out/index.html" ]]; then
  echo "ERROR: Missing seanime-web/out/index.html. Run without --skip-web." >&2
  exit 1
fi

echo "==> Staging web assets into mobile/web..."
rm -rf "$ROOT_DIR/mobile/web"
mkdir -p "$ROOT_DIR/mobile/web"
rsync -a --delete "$ROOT_DIR/seanime-web/out/" "$ROOT_DIR/mobile/web/"

echo "==> Ensuring gomobile/gobind toolchain matches go.mod..."
XMOBILE_VER="$(awk '/golang\.org\/x\/mobile / {print $2; exit}' "$ROOT_DIR/go.mod")"
XMOBILE_VER="${XMOBILE_VER:-latest}"
GOBIN_DIR="$(go env GOPATH)/bin"
export PATH="$GOBIN_DIR:$PATH"

if ! command -v gomobile >/dev/null 2>&1 || ! command -v gobind >/dev/null 2>&1; then
  echo "Installing gomobile & gobind (${XMOBILE_VER})..."
  go install "golang.org/x/mobile/cmd/gomobile@${XMOBILE_VER}"
  go install "golang.org/x/mobile/cmd/gobind@${XMOBILE_VER}"
fi

gomobile init

echo "==> Compiling AniwatchCore.xcframework for iOS (device + simulator)..."
mkdir -p "$FRAMEWORKS_DIR"
rm -rf "$OUT_XCFRAMEWORK"

gomobile bind \
  -v \
  -ldflags "-s -w -checklinkname=0" \
  -target=ios \
  -iosversion "$IOS_VERSION" \
  -o "$OUT_XCFRAMEWORK" \
  ./mobile

if [[ ! -d "$OUT_XCFRAMEWORK" ]]; then
  echo "ERROR: AniwatchCore.xcframework was not generated." >&2
  exit 1
fi

echo "==> Built $OUT_XCFRAMEWORK successfully."
