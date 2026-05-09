# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Scope
This directory contains the native macOS menu bar client for CLIProxyAPI.

- App project root: `CLIProxyAPIBar/`
- Xcode project: `CLIProxyAPIBar.xcodeproj`
- Backend server lives in the sibling directory `../CLIProxyAPI/` and should be treated as a separate project unless a task explicitly spans both.
- This is a menu bar-only app (`LSUIElement = true`), not a standard windowed macOS app.

## Read first
For most work, read these first:

- `README.md`
- `docs/architecture.md`
- `docs/api-and-data-flow.md`
- `docs/operations.md`
- `docs/release-packaging.md`

## Commands
### Open in Xcode
```bash
open "/Users/ranapratap/Development/CLIProxyAPIBar/CLIProxyAPIBar/CLIProxyAPIBar.xcodeproj"
```

### Debug build
```bash
xcodebuild -project "/Users/ranapratap/Development/CLIProxyAPIBar/CLIProxyAPIBar/CLIProxyAPIBar.xcodeproj" -scheme "CLIProxyAPIBar" -configuration Debug build
```

### Release build
```bash
xcodebuild -project "/Users/ranapratap/Development/CLIProxyAPIBar/CLIProxyAPIBar/CLIProxyAPIBar.xcodeproj" -scheme "CLIProxyAPIBar" -configuration Release build
```

### Tests
The checked-in Xcode project currently has one app target (`CLIProxyAPIBar`) and no test target, so there is no repository-supported `xcodebuild test` or single-test command yet.

### Lint / formatting
There is no checked-in SwiftLint, SwiftFormat, or other lint configuration in this repository.

### Install and package after a successful build
Every successful build for this project should be followed by installing the app to `/Applications/CLIProxyAPIBar.app` and creating a fresh DMG under `../artifacts/<timestamp>/`.

Typical local packaging flow:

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

After packaging, launch the installed app once to smoke-test the bundle.

## Big-picture architecture
### App lifecycle
Runtime flows through:

`CLIProxyAPIBarApp` → `AppDelegate` → `MenuBarController` → `MenuBarRootView`

- `App/CLIProxyAPIBarApp.swift` registers `AppDelegate` and exposes only a `Settings` scene.
- `App/AppDelegate.swift` constructs the shared runtime objects (`AppSettingsStore`, `ManagementKeychain`, `AccountsStore`), builds the SwiftUI root view, wires the popover controller, and starts polling.
- `Features/MenuBar/MenuBarController.swift` owns the `NSStatusItem` and `NSPopover`, hosts the SwiftUI tree, and reports popover open/close state back into the store.

### State and UI responsibilities
`Features/Accounts/AccountsStore.swift` is the main state container for the app. It owns:

- fetched accounts and refresh state
- provider/status/runtime filters
- polling lifecycle and cadence changes when the popover opens or closes
- lazy model caches and usage caches
- optimistic disable and priority mutations with refresh-on-success / revert-on-error behavior

`Features/MenuBar/MenuBarRootView.swift` is intentionally thin: it renders onboarding vs. account content, opens the settings sheet, and delegates all stateful behavior to `AccountsStore`.

Account expansion is an important seam: expanding a row triggers lazy model loading and lazy usage loading rather than front-loading all API calls.

### Transport and data shaping
`Core/API/ManagementAPIClient.swift` is the single HTTP integration point for the app. It:

- builds management requests from the configured base URL and management bearer token
- calls `/v0/management/auth-files`, `/models`, `/status`, `/fields`, and `/v0/management/api-call`
- proxies Codex usage fetches through the backend rather than calling the upstream usage endpoint directly from the UI app

`Core/API/ManagementDTOs.swift` and related parsing code normalize API payloads into app-facing models like `ManagedAccount` and `UsageSnapshot`.

`Features/Accounts/AccountRowViewModel.swift` is the presentation adapter that turns raw account/usage state into labels, colors, summary text, progress values, and footer strings. Keep formatting and display derivation here instead of pushing it down into SwiftUI views.

### Persistence boundaries
- `Core/Settings/AppSettingsStore.swift` stores non-secret settings in `UserDefaults`.
- `Core/Security/ManagementKeychain.swift` stores the management key in the macOS Keychain.

The UI should read credentials and settings through these wrappers, not by talking to `UserDefaults` or Keychain APIs directly.

## Working rules for agents
- Use `CLIProxyAPIBar.xcodeproj` as the source of truth for builds.
- Keep the management key in Keychain. Do not move secrets into `UserDefaults`, source files, or docs.
- Preserve these settings identifiers unless a migration is intentional:
  - UserDefaults: `baseURLString`, `foregroundRefreshInterval`, `backgroundRefreshInterval`
  - Keychain: service `in.vinraapps.CLIProxyAPIBar`, account `management-key`
- Preserve polling behavior unless intentionally changing it:
  - foreground refresh defaults to 15s
  - background refresh defaults to 90s
  - minimum polling interval is 5s
- Preserve optimistic account mutations with refresh/revert-on-error semantics for disable/priority actions.
- Only request usage telemetry for Codex-like accounts with a valid `authIndex`.
- Do not fabricate unsupported quota telemetry from request counts.

## When docs should be updated
Update the docs in this directory when you change any of the following:
- build or packaging commands
- settings persistence or Keychain identifiers
- management API endpoints or request/response behavior
- polling cadence, usage telemetry semantics, or optimistic mutation behavior
- major UI structure or directory ownership
