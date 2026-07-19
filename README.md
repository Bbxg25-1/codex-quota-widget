# Codex Quota Widget

[简体中文](README.zh-CN.md)

[![Windows tests](https://github.com/Bbxg25-1/codex-quota-widget/actions/workflows/test.yml/badge.svg)](https://github.com/Bbxg25-1/codex-quota-widget/actions/workflows/test.yml)
[![Latest release](https://img.shields.io/github/v/release/Bbxg25-1/codex-quota-widget?display_name=tag)](https://github.com/Bbxg25-1/codex-quota-widget/releases/latest)
![Windows](https://img.shields.io/badge/Windows-10%2B-0078D4)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
[![MIT License](https://img.shields.io/badge/License-MIT-2F5D50)](LICENSE)

A small Windows desktop companion for viewing Codex lifetime and daily token usage, dynamic quota windows, reset times and credits, and the current usage streak.

![Running widget preview](assets/preview-running.png)

## Security and privacy

The widget starts the Codex CLI installed on this Windows machine and talks to the official local Codex App Server through its default `stdio` transport. Authentication remains inside Codex.

- It never reads, prints, persists, or transmits an access token.
- Account usage and rate limits use the local App Server methods `account/usage/read` and `account/rateLimits/read`.
- Local Codex session files are fallback-only data. They stay on this machine and are never uploaded.
- It does not call private web APIs or send data to another service.
- It has no startup registration, installer, package-manager integration, or code-signing step.
- Custom artwork is local-only. Do not commit artwork without clear redistribution rights.

This is an independent project, not an OpenAI product. The Codex App Server contract may change with Codex or ChatGPT updates.

## Features

- Lifetime tokens, local-day tokens, and current/longest streaks.
- Dynamic quota-window labels, remaining percentages, reset times, and full-reset credits.
- English and Simplified Chinese UI. Chinese Windows defaults to `zh-CN`; other Windows UI cultures default to English.
- Local time-zone display for reset times, daily usage, timestamps, and date comparisons.
- Manual refresh, single-instance behavior, and Codex-aware show/hide behavior.
- Optional local-only custom assets with original project artwork as the fallback.

## Quick start

1. Download the portable ZIP from [Releases](https://github.com/Bbxg25-1/codex-quota-widget/releases) and extract it to **any writable folder**. `%USERPROFILE%\plugins\codex-quota-widget` is only an example; the scripts derive their paths from their own folder.
2. Open and sign in to Codex for Windows.
3. Run `scripts\Start-CodexQuotaWidget.ps1`, or run `scripts\Install-DesktopShortcut.cmd` to create a desktop shortcut for the extracted copy.

PowerShell can show an unsigned-script warning. Review the scripts before running them. To run the widget for the current launch without changing machine-wide policy:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Start-CodexQuotaWidget.ps1
```

### Why `ExecutionPolicy Bypass`

`Bypass` above applies only to that `powershell.exe` process. It does not modify the system execution policy, sign scripts, or bypass Windows security prompts. If you prefer a persistent local policy, use an appropriate Windows PowerShell policy such as `RemoteSigned` after reviewing the scripts:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

## Refresh behavior

The default 5-second timer is **not** App Server polling every five seconds. It checks whether Codex is running and updates the visible widget from the existing cached snapshot.

- Opening the widget, waking an existing instance, and clicking **Refresh** force an account refresh.
- A separate 10-minute timer forces an account refresh automatically.
- The App Server snapshot is cached for 10 minutes between forced refreshes; cached data is used if an App Server request fails after a successful read.

## Configuration

All settings are optional environment variables. Invalid language or time-zone values safely fall back to automatic local settings.

| Variable | Purpose |
| --- | --- |
| `CODEX_CLI_PATH` | Full path to `codex.exe` when Codex is installed outside the normal discovery locations. |
| `CODEX_QUOTA_LANGUAGE` | Force `en` or `zh-CN`. Without it, Windows UI culture chooses the language. |
| `CODEX_QUOTA_TIMEZONE` | Windows `TimeZoneInfo` ID such as `Pacific Standard Time` or `China Standard Time`. Defaults to the Windows local time zone. |
| `CODEX_QUOTA_USE_BUNDLED_ASSETS` | Set to `1` to use only the bundled public artwork for the current launch. |

Example:

```powershell
$env:CODEX_QUOTA_LANGUAGE = "en"
$env:CODEX_QUOTA_TIMEZONE = "Pacific Standard Time"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Start-CodexQuotaWidget.ps1
```

## Data sources

| Displayed data | Source |
| --- | --- |
| Lifetime tokens, today's tokens, and streaks | Local Codex App Server: `account/usage/read` |
| Dynamic quota windows, reset times, and full-reset credits | Local Codex App Server: `account/rateLimits/read` |
| Fallback token totals when App Server data is unavailable | Local Codex session files only |

The fallback does not authenticate to a web endpoint and does not leave the computer.

## Private assets

Public assets in `assets/` are original, redistributable project assets. Personal artwork with valid usage rights belongs outside the repository:

```text
%LOCALAPPDATA%\CodexQuotaWidget\assets
```

Supported local filenames are `character-card.png`, `character.png`, and `icon.ico`. The widget prefers these files when present, then falls back to the bundled assets. Set `CODEX_QUOTA_USE_BUNDLED_ASSETS=1` to bypass local artwork temporarily.

## FAQ

### Codex is installed somewhere else

Set `CODEX_CLI_PATH` to the full path of `codex.exe`, then run the widget again.

### The widget says I need to sign in or cannot refresh

Open Codex for Windows, sign in, and click **Refresh**. Network errors, expired Codex sign-in, or App Server changes can prevent a current account response.

### Why do I see older values between refreshes?

The 5-second check only observes Codex process state and cached data. Click **Refresh**, reopen/wake the widget, or wait for the 10-minute forced account refresh.

### Does this start with Windows?

No. The project intentionally creates no startup registration. A desktop shortcut is optional and runs only when you open it.

### Is this an official OpenAI tool?

No. It uses the official local App Server interface exposed by Codex, but it is an independent project.

## Manual commands

Run the snapshot reader directly:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Get-CodexQuotaSnapshot.ps1 -Json -ForceProfileRefresh
```

Create a shortcut for the current extracted folder:

```powershell
cmd.exe /c .\scripts\Install-DesktopShortcut.cmd
```

Build a portable release archive:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Build-Release.ps1 -Version 0.4.0 -OutputDirectory .\dist
```

## Project structure

```text
.codex-plugin/                 Plugin manifest
assets/                        Original public artwork and preview
scripts/                       Widget, App Server reader, assets, installer, and release scripts
skills/                        Codex skill entry point
tests/Run-Tests.ps1            Lightweight Windows PowerShell test suite
README.zh-CN.md                Simplified Chinese documentation
CONTRIBUTING.md                Development and contribution guidance
```

## Development

Windows PowerShell 5.1 is the supported minimum runtime. Run the full suite before proposing a change:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for localization, privacy, asset, and release requirements.

## License

[MIT License](LICENSE), Copyright (c) 2026 pimin.
