# Manual dylib injection for PlayCover

This repository is a modified copy of [PlayCover/PlayCover](https://github.com/PlayCover/PlayCover) (`master` snapshot dated 2026-10-07, version 4.0.0 / build 1633). It keeps the upstream `Custom Plugins` backend and adds a direct, multi-select UI for injecting arbitrary `.dylib` files into a selected target app.

## Download

Prebuilt macOS arm64 app: [Releases — v4.0.0-dylib-injection](https://github.com/CosmkZ/PlayCover-dylib-injection/releases/tag/v4.0.0-dylib-injection) (`PlayCover-custom-macOS-arm64.zip`).

- `PlayCover-custom-macOS-arm64.zip` SHA-256: `a2514da11037a3c41565a232711ca131d20e8eb504cc1937a896929315140381`
- `PlayCover.app/Contents/MacOS/PlayCover` SHA-256: `f5b5d825efa6d059cdbe3a88c95d7d0e93700882b8f8e3c6b5e2f5bb3528e2de`
- Signed ad-hoc (`flags=0x2(adhoc)`), no Hardened Runtime, not notarized. Quit any running PlayCover (same bundle ID `io.playcover.PlayCover`), replace `/Applications/PlayCover.app` with the unzipped app, and if Gatekeeper blocks the first launch run `xattr -dr com.apple.quarantine /Applications/PlayCover.app`.

## What was added

- New context-menu item on each app: **Inject/Remove Libraries** (Chinese: **注入/移除动态库**).
- New `InjectLibraryView` management sheet:
  - shows target app name and bundle ID
  - lists currently injected `.dylib` files
  - **Inject Dylib…** opens `NSOpenPanel` with multi-selection enabled and filters for `.dylib`
  - one-time confirmation warning before the first injection
  - per-library **Remove** with confirmation
  - inject/add is disabled with an explanation when the target app does not have PlayTools installed
- English and Simplified Chinese localization strings.
- Local ad-hoc build support for the `Codesign sparkle` build phase. Xcode 26 reports the ad-hoc identity name as `Sign to Run Locally`, which is not accepted by `codesign`; the script now falls back to `-` and avoids `-o runtime` for ad-hoc builds.

The actual copying, validation, signing and loading logic reuses upstream code:

- `PlayCover/Utils/PlayTools.swift`
  - `PlayTools.userDylibs(bundleIdentifier:)`
  - `PlayTools.addUserDylib(at:bundleIdentifier:appExecutable:)`
  - `PlayTools.removeUserDylib(named:bundleIdentifier:appExecutable:)`
  - `PlayTools.syncUserDylibs(bundleIdentifier:into:)`
- `PlayTools/Utils/UserPluginLoader.swift` (in `PlayTools` framework, built separately by Carthage)
  - on target app launch, enumerates `Frameworks/UserPlugins/` and calls `dlopen`

The upstream app-settings entry (`Settings → Misc → Custom Plugins → Add…`) and this new context-menu entry share the same storage and sync path.

## Flow

1. User right-clicks a PlayCover library app and opens **Inject/Remove Libraries**.
2. User selects one or more local `.dylib` files.
3. `PlayTools.addUserDylib` copies each file to:
   `~/Library/Containers/io.playcover.PlayCover/PlayTools/UserPlugins/<bundleID>/`
4. The dylib is validated/converted with `Macho.isMachoValidArch` / `Macho.convertMacho`, quarantine is cleared, and it is copied to:
   `<Target>.app/Frameworks/UserPlugins/<name>.dylib`
5. The copied dylib is signed ad-hoc with `codesign -fs-`.
6. On the target app's next launch, PlayTools' `UserPluginLoader` `dlopen`s every `.dylib` in `Frameworks/UserPlugins/`.
7. Removing a library deletes the persistent copy and re-syncs `Frameworks/UserPlugins/`.

## Requirements and limits

- The target app must have PlayTools installed (PlayCover installs PlayTools by default). Without PlayTools there is no loader for the custom dylibs, so the UI disables injection and shows a warning.
- The target application must be a PlayCover-managed `.app` (arm64).
- Injected dylibs execute arbitrary code with the target app's full process privileges. Only inject dylibs from sources you trust.
- Official `Custom Plugins` already provides a single-file picker in each app's settings. This fork adds a more accessible context-menu entry and multi-select flow on top of the same official backend.

## Build

Requirements: Xcode (tested with 26.3), Carthage (`brew install carthage`).

```bash
# 1. Fetch/build PlayTools.xcframework
env FASTLANE=1 \
    DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
    PATH="/Applications/Xcode.app/Contents/Developer/usr/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
    carthage update --use-xcframeworks --cache-builds

# 2. Build an ad-hoc local app (no hardened runtime)
env FASTLANE=1 \
    DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
    PATH="/Applications/Xcode.app/Contents/Developer/usr/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin" \
    xcodebuild -project PlayCover.xcodeproj -scheme PlayCover -configuration Release \
      -destination 'platform=macOS,arch=arm64' \
      -derivedDataPath /tmp/PlayCover-build/DerivedData \
      CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= \
      ENABLE_HARDENED_RUNTIME=NO build
```

For a distributable build, configure your own Developer ID certificate, team and notarization as in the upstream workflow. Do not combine ad-hoc signing with Hardened Runtime for an app that loads bundled frameworks such as Sparkle: dyld's library validation rejects the ad-hoc framework ("different Team IDs") at launch.

`Cartfile.resolved` pins PlayTools to commit `fbc88801b63c791e4ef597a2746676c69864ccc6` (resolved on 2026-12-27).

## Modified files vs. upstream snapshot

- `PlayCover/ViewModel/PlayAppVM.swift`
- `PlayCover/Views/App Views/PlayAppView.swift`
- `PlayCover/en.lproj/Localizable.strings`
- `PlayCover/zh-Hans.lproj/Localizable.strings`
- `PlayCover.xcodeproj/project.pbxproj` (ad-hoc signing fallback)
- `Cartfile.resolved` (PlayTools commit pin)
- `DYLIB_INJECTION.md` (this file)

Upstream licensing: GPL-3.0 (`LICENSE` is retained).
