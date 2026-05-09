# API and data flow

## Management API usage
`Core/API/ManagementAPIClient.swift` is the app's single HTTP integration point.

It uses the configured base URL plus a management bearer token to call:

### `GET /v0/management/auth-files`
Used by `AccountsStore.refresh()` to fetch the primary account list.

### `GET /v0/management/auth-files/models?name=...`
Used for lazy per-account model loading.

### `PATCH /v0/management/auth-files/status`
Used to enable or disable an account.

### `PATCH /v0/management/auth-files/fields`
Used to update account priority.

### `POST /v0/management/api-call`
Used to proxy a Codex usage request to:
- `https://chatgpt.com/backend-api/wham/usage`

The proxied request is only used when an account is Codex-like and has an `authIndex`.

## Authentication and request defaults
Every management request is built with:
- `Authorization: Bearer <management key>`
- `Accept: application/json`
- timeout: 8 seconds

For proxied usage fetches, the app sends a POST body describing the upstream request and uses `$TOKEN$` substitution on the backend side.

## Data flow
### 1. Settings and credentials
- `AppSettingsStore` provides the base URL and refresh intervals.
- `ManagementKeychain` provides the management key.
- `AccountsStore.makeClient()` creates the client only when both are present.

### 2. Polling and account refresh
- `AppDelegate` starts `AccountsStore`.
- `AccountsStore.restartPolling()` refreshes once and then repeats on a timer.
- Polling interval depends on popover presentation state:
  - foreground default: 15 seconds
  - background default: 90 seconds
  - minimum enforced interval: 5 seconds

### 3. Auth file parsing
- `ManagementAPIClient.fetchAuthFiles()` decodes `AuthFilesResponse`.
- `ManagedAccount.init(dto:)` normalizes auth file payloads into UI-ready account objects.
- `AccountsStore` replaces the account list and trims stale caches.

### 4. Lazy model loading
- Triggered when an account expands or the user taps the load action.
- Results are cached by account name in `modelsByAccountName`.
- Errors are cached separately in `modelErrors`.

### 5. Usage telemetry
- `AccountsStore.loadUsageIfNeeded(for:)` only runs for Codex-like accounts.
- `ManagementAPIClient.fetchUsage(authIndex:)` calls the management proxy endpoint.
- `UsageParser` converts the proxied JSON into `UsageSnapshot`.
- The UI reads already-derived progress and footer values from `AccountRowViewModel`.

## Mutation flow
### Disable/enable
- `AccountsStore.setDisabled(_:disabled:)`
- optimistic local state update first
- PATCH request to the management API
- full refresh on success
- revert to previous value on failure

### Priority changes
- `AccountsStore.changePriority(_:delta:)`
- clamps priority to `[-100, 100]`
- optimistic local update first
- PATCH request to the management API
- full refresh on success
- revert on failure

## Telemetry rules
- Request bucket activity is not the same thing as credits.
- Only show explicit usage telemetry returned by the backend/proxied usage API.
- Keep unsupported states honest with unavailable messaging.
- Additional limits are separate from the primary top-level usage windows and should stay distinct in the UI.
