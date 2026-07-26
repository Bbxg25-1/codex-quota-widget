# Contributing

Thanks for helping improve Codex Quota Widget. Keep changes focused and preserve the project boundaries below.

## Development environment

- Windows PowerShell 5.1 is the minimum supported runtime. Do not require PowerShell 7, Node.js, package managers, installers, or a signing service.
- Run all commands from an extracted repository folder. The product must continue to work from any writable extracted folder.
- PowerShell scripts containing non-ASCII text must be encoded as UTF-8 BOM so Windows PowerShell 5.1 reads localized strings correctly.

## Test before submitting

Run the complete suite after each behavioral, documentation, localization, metadata, or release change:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

The test runner also parses every shipped PowerShell script. Add focused assertions to `tests/Run-Tests.ps1` before changing a documented or executable contract, and keep the complete suite green.

## Localization

User-visible strings belong in `scripts/WidgetLocalization.ps1`. `en` and `zh-CN` must have localization-key parity: every key in one dictionary must exist in the other. Keep English strings concise enough for the existing WinForms layout. Update both READMEs when a user-facing behavior, configuration variable, or refresh rule changes.

## Privacy and App Server invariants

These constraints are release blockers:

- Account usage and rate limits must use the official local Codex App Server `stdio` methods.
- Never read, print, persist, or transmit an access token.
- Local session files are fallback-only, local-only data and must never be uploaded.
- Do not add private web API calls, remote analytics, other AI providers, startup registration, package-manager work, installers, or code-signing requirements.
- Keep the established single-instance and Codex-aware visibility behavior intact unless a separately reviewed change explicitly updates it.

## Assets

Only original or clearly redistributable public assets belong in `assets/`. Do not add third-party character artwork, avatars, logos, fan art, or files with uncertain rights. Personal artwork belongs under `%LOCALAPPDATA%\CodexQuotaWidget\assets` and must not be committed.

## Release construction

Build a clean portable ZIP with an explicit version and output directory:

```powershell
$output = Join-Path $env:TEMP "codex-quota-widget-release"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Build-Release.ps1 -Version 0.4.0 -OutputDirectory $output
```

Inspect the archive before release. It must include `.codex-plugin`, `assets`, `scripts`, `skills`, both READMEs, `CONTRIBUTING.md`, `LICENSE`, and `RELEASE_NOTES.md`; it must not contain `dist`, `.git`, tests, private assets, or blocked third-party artwork. GitHub Actions runs the same Windows PowerShell test suite for pull requests and tagged releases.

## Pull requests

Explain the user-visible change, include test evidence, and use the pull-request checklist. UI changes need before/after screenshots or a brief reason that a screenshot is not applicable.
