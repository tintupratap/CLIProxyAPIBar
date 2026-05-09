# Architecture

## Overview
CLIProxyAPIBar is a menu bar-only macOS app that hosts a SwiftUI popover inside an AppKit status item shell.

The main lifecycle is:

`CLIProxyAPIBarApp` → `AppDelegate` → `MenuBarController` → `MenuBarRootView`

## App lifecycle
### `App/CLIProxyAPIBarApp.swift`
- Declares the app entry point.
- Registers `AppDelegate` with `@NSApplicationDelegateAdaptor`.
- Provides only a `Settings` scene because the app is menu bar-only.

### `App/AppDelegate.swift`
- Creates shared runtime objects:
  - `AppSettingsStore`
  - `ManagementKeychain`
  - `LaunchAtLoginController`
  - `AccountsStore`
- Builds `MenuBarRootView`.
- Creates `MenuBarController` and forwards popover presentation changes into `AccountsStore.setPanelPresented(_:)`.
- Starts polling with `accountsStore.start()`.

### `Features/MenuBar/MenuBarController.swift`
- Owns the `NSStatusItem` and `NSPopover`.
- Hosts the SwiftUI root view through `NSHostingController`.
- Toggles the popover from the menu bar button.
- Reports open/close state back to the store so polling cadence can change.

### `Features/MenuBar/MenuBarRootView.swift`
- Primary popover UI.
- Handles onboarding, filters, account list, settings sheet, launch-at-login toggle wiring, and exit action.
- Delegates account state to `AccountsStore` and launch-at-login state changes to `LaunchAtLoginController`.

## State ownership
### `Features/Accounts/AccountsStore.swift`
This is the main app state container.

It owns:
- fetched accounts
- loading and refresh state
- provider and status filters
- model caches and model loading state
- usage caches and usage loading state
- polling lifecycle
- optimistic disable/priority mutations

It is the source of truth for UI-facing account data.

### `Features/Accounts/AccountRowViewModel.swift`
This is a presentation adapter.

It turns raw account and usage data into:
- display titles and subtitles
- status labels and colors
- compact stats text
- usage footer text
- plan badges and usage progress values

Keep presentation logic here instead of pushing it into SwiftUI views.

## Transport and parsing
### `Core/API/ManagementAPIClient.swift`
- Thin actor-based HTTP client for CLIProxyAPI management endpoints.
- Normalizes base URL paths.
- Adds management bearer auth.
- Encodes request bodies and decodes JSON responses.
- Also proxies Codex usage fetches through `/v0/management/api-call`.

### `Core/API/ManagementDTOs.swift`
- Defines request/response DTOs.
- Normalizes auth file payloads into `ManagedAccount`.
- Parses supported usage telemetry into `UsageSnapshot`.

### `Core/API/FlexibleDateDecoding.swift`
- Central date decoding support for API payloads that may return multiple date formats.

## Persistence and system-managed settings
### `Core/Settings/AppSettingsStore.swift`
Stores non-secret settings in `UserDefaults`.

### `Core/Security/ManagementKeychain.swift`
Stores the management key in the macOS Keychain.

### `Core/Settings/LaunchAtLoginController.swift`
Bridges the settings UI to macOS Login Items through `SMAppService.mainApp`.
Launch-at-login is system-managed and should not be mirrored as a separate `UserDefaults` setting.

## Shared UI
### `Shared/UI/`
Reusable SwiftUI components, including:
- `UsageBarView`
- `RequestSparklineView`
- `SubscriptionBadgeView`

These should stay presentation-focused and not gain API or store responsibilities.

## Important invariants
- This is a menu bar app, not a standard document/window app.
- The management key must remain in Keychain.
- Polling cadence changes based on whether the popover is open.
- Usage telemetry is only supported for some accounts; unsupported telemetry must remain explicit rather than fabricated.
