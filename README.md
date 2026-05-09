# CLIProxyAPIBar

CLIProxyAPIBar is a native macOS menu bar app for monitoring and managing a running CLIProxyAPI instance.

It lets you:
- connect to a CLIProxyAPI base URL with a management key
- inspect managed auth accounts and status
- enable or disable accounts
- adjust account priority
- view request activity and supported Codex usage telemetry
- browse lazily loaded per-account models

## Requirements
- macOS 14+
- Xcode with command line tools available
- a reachable CLIProxyAPI server with management access enabled

## Project layout
- `App/` — app entry and delegate
- `Core/` — API, settings, security helpers
- `Features/` — account store, menu bar UI, settings UI
- `Shared/` — reusable SwiftUI components
- `docs/` — local architecture, API, operations, and release notes for humans and agents

## Open and run
### Xcode
Open `CLIProxyAPIBar.xcodeproj` and run the `CLIProxyAPIBar` target.

### Command line
```bash
xcodebuild -project "/Users/ranapratap/Development/CLIProxyAPIBar/CLIProxyAPIBar/CLIProxyAPIBar.xcodeproj" -scheme "CLIProxyAPIBar" -configuration Debug build
```

## Configure the app
On first launch, open the settings sheet from the gear icon and provide:
- the CLIProxyAPI base URL
- the management key
- optional foreground and background refresh intervals
- optional launch-at-login behavior

The app stores:
- the base URL and refresh intervals in `UserDefaults`
- the management key in the macOS Keychain
- launch-at-login state in macOS Login Items via `ServiceManagement`

## Documentation
- `CLAUDE.md` — project-specific agent instructions
- `docs/architecture.md` — menu bar lifecycle and code ownership
- `docs/api-and-data-flow.md` — management API usage and app data flow
- `docs/operations.md` — build/run/test guidance and operational notes
- `docs/release-packaging.md` — install and DMG packaging workflow

## GitHub publishing
This repository includes:
- `LICENSE` — MIT license for open source publication
- `.gitignore` — ignores Xcode build artifacts and user-specific files
- `.gitattributes` — normalizes text file handling
- `.github/workflows/ci.yml` — GitHub Actions macOS build workflow

To publish the project:
1. Initialize the repository if needed: `git init`
2. Add and commit project files: `git add . && git commit -m "Initial commit"
3. Create a GitHub repo and push the branch:
   `git branch -M main && git remote add origin <repo-url> && git push -u origin main`

## Backend note
This directory is the macOS client only. The Go backend server lives in the sibling directory `../CLIProxyAPI/`.
