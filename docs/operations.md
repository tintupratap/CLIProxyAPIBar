# Operations

## Build
Use the Xcode project directly.

### Debug build
```bash
xcodebuild -project "/Users/ranapratap/Development/CLIProxyAPIBar/CLIProxyAPIBar/CLIProxyAPIBar.xcodeproj" -scheme "CLIProxyAPIBar" -configuration Debug build
```

### Release build
```bash
xcodebuild -project "/Users/ranapratap/Development/CLIProxyAPIBar/CLIProxyAPIBar/CLIProxyAPIBar.xcodeproj" -scheme "CLIProxyAPIBar" -configuration Release build
```

## Run
### Xcode
Open `CLIProxyAPIBar.xcodeproj` and run the `CLIProxyAPIBar` target.

### Installed app
The installed app bundle lives at:
- `/Applications/CLIProxyAPIBar.app`

## Settings and secret storage
### `AppSettingsStore`
Stored in `UserDefaults`:
- `baseURLString`
- `foregroundRefreshInterval`
- `backgroundRefreshInterval`

Defaults currently used by the app:
- foreground refresh: 15 seconds
- background refresh: 90 seconds

### `ManagementKeychain`
Stored in Keychain under:
- service: `in.vinraapps.CLIProxyAPIBar`
- account: `management-key`

### Launch at login
Managed by macOS Login Items through `SMAppService.mainApp`.
Do not add a duplicate `UserDefaults` flag for this state.

Do not move the management key into plaintext defaults, logs, or source files.

## Polling behavior
`AccountsStore` changes polling cadence depending on whether the popover is visible.

Important behavior to preserve unless intentionally changing it:
- foreground polling while the popover is open
- background polling while the popover is closed
- minimum interval of 5 seconds

## Caches and loading behavior
`AccountsStore` keeps in-memory caches for:
- models by account name
- usage snapshots by account id
- loading/error state for both

Usage telemetry is cached briefly and refreshed lazily.

## Common change surfaces
### UI changes
Start with:
- `Features/MenuBar/MenuBarRootView.swift`
- `Features/Accounts/AccountRowViewModel.swift`
- `Shared/UI/`

### API changes
Start with:
- `Core/API/ManagementAPIClient.swift`
- `Core/API/ManagementDTOs.swift`
- `Core/API/FlexibleDateDecoding.swift`

### Settings/storage changes
Start with:
- `Core/Settings/AppSettingsStore.swift`
- `Core/Security/ManagementKeychain.swift`

## Verification checklist for common changes
- build the app with `xcodebuild`
- launch the app and ensure the menu bar item appears
- verify settings can still be saved
- verify launch-at-login can be toggled from settings
- verify account refresh still works
- verify disable/priority mutations still round-trip correctly
- verify lazy model loading still works
- verify unsupported usage states are still explicit

## Operational cautions
- This directory is the macOS client, not the Go backend.
- Do not change secret storage casually.
- Do not fabricate unsupported quota telemetry.
- Preserve optimistic mutation + revert-on-error behavior unless intentionally redesigning it.
