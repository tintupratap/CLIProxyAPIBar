# Release and packaging

## Current workflow
For this project, a successful build should be followed by:
1. installing the app to `/Applications/CLIProxyAPIBar.app`
2. creating a fresh DMG in a timestamped artifact directory

This is a standing project preference and should be preserved unless explicitly changed.

## Build entry point
Use the Xcode project directly:

```bash
xcodebuild -project "/Users/ranapratap/Development/CLIProxyAPIBar/CLIProxyAPIBar/CLIProxyAPIBar.xcodeproj" -scheme "CLIProxyAPIBar" -configuration Debug build
```

Use `Release` instead of `Debug` when preparing a release-grade package.

## Install and package pattern
A typical local packaging flow is:

```bash
BUILD_APP="/path/to/DerivedData/Build/Products/Debug/CLIProxyAPIBar.app"
STAMP=$(date +%Y%m%d-%H%M%S)
ARTIFACT_DIR="/Users/ranapratap/Development/CLIProxyAPIBar/artifacts/$STAMP"
mkdir -p "$ARTIFACT_DIR"
rm -rf "/Applications/CLIProxyAPIBar.app"
ditto "$BUILD_APP" "/Applications/CLIProxyAPIBar.app"
ditto "$BUILD_APP" "$ARTIFACT_DIR/CLIProxyAPIBar.app"
hdiutil create -volname "CLIProxyAPIBar" -srcfolder "$ARTIFACT_DIR/CLIProxyAPIBar.app" -ov -format UDZO "$ARTIFACT_DIR/CLIProxyAPIBar.dmg"
```

## Artifact locations
Artifacts are stored under:
- `/Users/ranapratap/Development/CLIProxyAPIBar/artifacts/<timestamp>/`

Typical contents:
- `CLIProxyAPIBar.app`
- `CLIProxyAPIBar.dmg`

## Notes
- The app has historically been packaged after both Release and Debug builds, depending on the task.
- If you trigger a new successful build while working on this project, refresh the installed app and regenerate the DMG.
- After packaging, launch the installed app once to smoke-test the bundle.
