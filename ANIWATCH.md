# Aniwatch for Apple Silicon

Aniwatch is a personal build of [Seanime Denshi](https://github.com/5rahim/seanime).
The installed app is `/Applications/Aniwatch.app`. Its local settings, sign-in state and library database live under `~/Library/Application Support/Aniwatch/`. The bundled server uses the `server/` subfolder and listens on `127.0.0.1:43212`. The original Seanime Denshi keeps its own data and default port 43211.

The two installations start with separate profiles. If you sign into the same cloud account or point both apps at the same media files, they can still affect that shared account or those files.

## Updating

Quit Aniwatch from its menu. Commit your work on `personal`, then run the following from the project folder.

```sh
./aniwatch check
./aniwatch update
```

The first command compares versions. The second fetches the latest stable release tag, creates a backup branch, merges it into `personal`, builds the app and installs it. If you already have that tag it stops without rebuilding. The app displays release notices. Official binary installers would replace customizations, so desktop updates use this source workflow.

A merge conflict stops the update before installation. Resolve it, commit the merge, and run `./aniwatch install`. Use `git merge --abort` to cancel a merge in progress. If a dependency download or build fails after a successful merge, retry with `./aniwatch install`.

## Development

- Use `seanime-web/src/` for the interface, `seanime-denshi/src/` for the Electron shell and `internal/` for the Go server.
- Run `./aniwatch build` to compile and locally sign the app without installing. The bundle goes to `seanime-denshi/dist/mac-arm64/Aniwatch.app`.
- Run `./aniwatch deploy` to install that verified build after quitting Aniwatch. Use `./aniwatch install` to build and deploy together.
- The script saves the previous bundle under `.local/backups/` before replacement. For rollback, quit Aniwatch and restore that bundle to Applications. This backs up the app only. Back up the separate profile before an upgrade that changes the database format.
- This Mac has a project-local Go toolchain and a cached Seanime Electron runtime under `.local/`. Node and npm must be on PATH. A fresh checkout also needs Go from `go.mod`, Xcode command line tools and network access. The native player is verified against `mpv-prism.lock.json`.
- The personal branch is local. `origin` points to the [public fork](https://github.com/Chainreactionist/seanime) and `upstream` points to the original project. These commands never publish your edits. Keep credentials and personal configuration outside Git.

## Aniwatch for iPhone (iOS)

`aniwatch-ios/` packages Aniwatch as a standalone all-in-one iOS app (`com.chainreactionist.aniwatch.ios`) that runs the embedded Go server (`AniwatchCore.xcframework` via `gomobile`) locally on `127.0.0.1:43212` and displays Aniwatch's custom web interface inside a native `WKWebView` shell (inline video, Picture-in-Picture, AirPlay, in-app Safari sheet for AniList login and streaming links, external player URL schemes, and shake-to-open Diagnostics).

### Installing on iPhone

GitHub Actions (`.github/workflows/ios-build.yml`) builds, tests on iOS Simulator, and publishes the signed-ready unsigned `.ipa` plus an AltStore/SideStore source feed to the rolling `ios-latest` GitHub Release on pushes to `personal`:

- **SideStore / AltStore (recommended for auto-updates):** Add this source URL in SideStore or AltStore:
  `https://github.com/Chainreactionist/seanime/releases/download/ios-latest/altstore-source.json`
- **Direct IPA (SideStore, AltStore, Sideloadly, TrollStore, LiveContainer):** Download `Aniwatch.ipa` from the `ios-latest` release.
- **Direct from Mac with Xcode:** Run `./aniwatch ios` on macOS (requires Xcode, Go, Node, and `brew install xcodegen`), or open `aniwatch-ios/Aniwatch.xcodeproj` in Xcode, pick your iPhone and Personal Team under Signing & Capabilities, and press Run.

