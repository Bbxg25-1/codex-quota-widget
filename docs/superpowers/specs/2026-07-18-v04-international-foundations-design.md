# Codex Quota Widget v0.4.0 International Foundations Design

## Goal

Make the existing Windows widget usable and easier to trust for both Chinese and international Codex users without changing its privacy model, data source, or lightweight PowerShell distribution.

## Scope

Version 0.4.0 will deliver five related improvements:

1. Correct local-time behavior for users outside UTC+8.
2. Automatic Chinese and English widget localization.
3. Automated Windows testing and GitHub Release packaging.
4. English-first and Chinese documentation with contribution templates.
5. Cleaner repository metadata and source-only Git history going forward.

The release will not add Claude Code or another provider, rewrite the UI in Tauri or WinUI, add startup registration, read authentication tokens, call private web APIs, or add third-party character artwork.

## Preserved Invariants

- Account usage and rate limits continue to come from the official local Codex App Server stdio methods.
- Local Codex session files remain fallback-only and are never uploaded.
- The widget never reads, prints, persists, or transmits an access token.
- Single-instance behavior and Codex-aware show/hide behavior remain unchanged.
- Startup registration remains absent.
- Public assets remain original project assets; private user artwork stays under `%LOCALAPPDATA%\CodexQuotaWidget\assets`.
- Windows PowerShell 5.1 remains the minimum runtime and WinForms remains the UI framework.

## Time Zone Behavior

The display time zone will default to `[System.TimeZoneInfo]::Local`. This affects quota reset times, the current-day token bucket, generated timestamps, and streak-related date comparisons.

An optional `CODEX_QUOTA_TIMEZONE` environment variable may contain a Windows `TimeZoneInfo` ID such as `Pacific Standard Time` or `China Standard Time`. A valid override takes precedence over the system time zone. An empty or invalid override safely falls back to the system time zone and does not prevent the widget from starting.

Time-zone selection will be isolated in a small helper so tests can validate local default, valid override, and invalid override behavior without launching WinForms.

## Language Behavior

The widget will support `en` and `zh-CN`.

- `CODEX_QUOTA_LANGUAGE=en` forces English.
- `CODEX_QUOTA_LANGUAGE=zh-CN` forces Simplified Chinese.
- Without an override, Windows UI culture beginning with `zh` selects `zh-CN`; all other cultures select English.
- Unsupported override values fall back to automatic detection.

A new localization module will own user-visible strings through stable keys. It will cover window labels, quota labels, refresh and close controls, tray menu text, status/error messages, reset-credit text, and shortcut metadata. Numeric values and App Server payload fields remain language-neutral.

The UI layout will retain its existing dimensions. English strings must be concise enough to fit the current controls; tests will verify that every required key exists in both languages.

## Refresh Semantics

No refresh behavior changes are required:

- The 5-second timer checks Codex process state and updates the visible snapshot from cache.
- Opening the widget, waking the existing instance, and clicking Refresh force an account refresh.
- The 10-minute timer forces an account refresh automatically.

Both READMEs will document this distinction so `RefreshSeconds` is not mistaken for App Server polling every five seconds.

## Repository And Release Flow

### Continuous Integration

`.github/workflows/test.yml` will run on pushes to `main` and pull requests. It will use `windows-latest` and Windows PowerShell 5.1 to execute `tests/Run-Tests.ps1`. The workflow must fail on any assertion or PowerShell parse error.

### Releases

`.github/workflows/release.yml` will run for tags matching `v*`. It will run the same test suite, derive the package version from the tag, call `scripts/Build-Release.ps1`, and publish the generated ZIP to the matching GitHub Release.

`Build-Release.ps1` will continue creating a portable ZIP but will support a caller-provided output directory. The two existing ZIP files will be removed from Git tracking, and `dist/` will be ignored. Existing Git history will not be rewritten because the repository is small and history rewriting would disrupt clones for little practical gain.

### Installation

The installer already derives paths from `$PSScriptRoot`, so the application does not require `%USERPROFILE%\plugins\codex-quota-widget`. Documentation will describe installation into any writable folder and recommend the existing path only as an example.

Unsigned PowerShell warnings will be documented honestly. Code signing and package-manager distribution are deferred because they require a separate publisher and certificate decision.

## Documentation And Community

- `README.md` becomes the complete English entry point.
- `README.zh-CN.md` contains the complete Simplified Chinese translation.
- Both files link to each other at the top and contain CI, latest release, platform, and license badges.
- Security and privacy guarantees remain prominent in both versions.
- `.github/ISSUE_TEMPLATE/bug_report.yml` gathers Windows, Codex, PowerShell, and widget versions without requesting credentials.
- `.github/ISSUE_TEMPLATE/feature_request.yml` captures the user problem and proposed behavior.
- `.github/PULL_REQUEST_TEMPLATE.md` requires tests, privacy-invariant confirmation, and screenshot notes for UI changes.
- `CONTRIBUTING.md` documents setup, tests, release boundaries, localization keys, and the ban on committed third-party character assets.
- GitHub repository description and topics will be updated after the code changes are pushed.

## Testing Strategy

The existing lightweight test runner remains in v0.4.0. Migrating to Pester is deferred because CI coverage provides the immediate value without adding a dependency or rewriting working tests.

Tests will be added before production changes for:

- System-local time-zone default.
- Valid and invalid `CODEX_QUOTA_TIMEZONE` overrides.
- Automatic and explicit language selection.
- Complete key parity between English and Chinese dictionaries.
- Localized quota-window labels and status messages.
- Release builder version/output behavior and exclusion of `dist` archives.
- Required CI, Release, community, and bilingual documentation files.

The final verification must run the full PowerShell test suite, parse every shipped PowerShell script under Windows PowerShell 5.1, build a clean release ZIP, inspect its file list, and confirm a single widget instance can still launch when Codex is running.

## Error Handling

- Invalid time-zone or language overrides degrade to automatic local settings.
- Localization lookup falls back to English for a missing current-language value; tests prevent missing shipped keys.
- Release automation stops before publishing if tests or packaging fail.
- GitHub workflows receive no Codex credentials and do not invoke account APIs.

## Acceptance Criteria

1. A user in any Windows time zone sees reset times and daily usage for their selected local day.
2. Chinese Windows shows Chinese by default; other Windows languages show English by default; both can be overridden.
3. Every pull request receives an automated Windows test result.
4. A `v0.4.0` tag can produce a GitHub Release containing the portable ZIP without committing that ZIP to `main`.
5. English and Chinese users can install from any extracted folder using documented steps.
6. The original security, privacy, single-instance, custom-asset, and Codex-lifecycle behavior remains intact.
