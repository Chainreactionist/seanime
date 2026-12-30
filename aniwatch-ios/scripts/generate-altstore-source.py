#!/usr/bin/env python3
"""Generate an AltStore / SideStore compatible source JSON for Aniwatch iOS."""
import argparse
import datetime
import json
import os


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", required=True, help="GitHub owner/repo")
    parser.add_argument("--branch", default="personal", help="Branch for raw icon URL")
    parser.add_argument("--tag", default="ios-latest", help="Release tag for download URL")
    parser.add_argument("--version", required=True, help="Marketing version (e.g. 3.10.5)")
    parser.add_argument("--build", required=True, help="Build number")
    parser.add_argument("--ipa", required=True, help="Path to Aniwatch.ipa")
    parser.add_argument("--output", required=True, help="Output altstore-source.json path")
    args = parser.parse_args()

    ipa_size = os.path.getsize(args.ipa)
    now_iso = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    icon_url = (
        f"https://raw.githubusercontent.com/{args.repo}/{args.branch}/"
        "aniwatch-ios/Aniwatch/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
    )
    download_url = f"https://github.com/{args.repo}/releases/download/{args.tag}/Aniwatch.ipa"

    source = {
        "name": "Aniwatch iOS",
        "subtitle": "Standalone Aniwatch (Seanime fork) for iPhone & iPad",
        "description": (
            "Self-contained Aniwatch iOS app with the embedded Go server and custom web UI "
            "(dub/dialogue caption defaults, playback controls, streaming links, and performance fixes)."
        ),
        "iconURL": icon_url,
        "website": f"https://github.com/{args.repo}",
        "tintColor": "#6152df",
        "apps": [
            {
                "name": "Aniwatch",
                "bundleIdentifier": "com.chainreactionist.aniwatch.ios",
                "developerName": "Chainreactionist",
                "subtitle": "Standalone anime & manga media server + player",
                "localizedDescription": (
                    "Runs the full Aniwatch Go backend and custom web interface locally on your iPhone "
                    "on 127.0.0.1:43212 — no Mac required. Includes dub-first audio & dialogue caption "
                    "defaults, streaming links, inline/PiP video playback, and shake-for-diagnostics."
                ),
                "iconURL": icon_url,
                "tintColor": "#6152df",
                "category": "entertainment",
                "version": args.version,
                "versionDate": now_iso,
                "versionDescription": f"Aniwatch iOS v{args.version} (build {args.build})",
                "downloadURL": download_url,
                "size": ipa_size,
                "minOSVersion": "16.0",
                "versions": [
                    {
                        "version": args.version,
                        "buildVersion": str(args.build),
                        "date": now_iso,
                        "localizedDescription": f"Aniwatch iOS v{args.version} (build {args.build}) verified on iOS Simulator.",
                        "downloadURL": download_url,
                        "size": ipa_size,
                        "minOSVersion": "16.0",
                    }
                ],
                "appPermissions": {
                    "entitlements": [],
                    "privacy": {
                        "NSLocalNetworkUsageDescription": "Aniwatch runs its local media server on this device so you can browse and watch anime without a Mac."
                    },
                },
            }
        ],
        "news": [],
    }

    os.makedirs(os.path.dirname(os.path.abspath(args.output)), exist_ok=True)
    with open(args.output, "w", encoding="utf-8") as f:
        json.dump(source, f, indent=2)
        f.write("\n")

    print(f"Wrote {args.output} (v{args.version} build {args.build}, {ipa_size} bytes)")


if __name__ == "__main__":
    main()
