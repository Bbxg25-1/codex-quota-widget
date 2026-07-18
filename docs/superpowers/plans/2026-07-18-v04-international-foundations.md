# Codex Quota Widget v0.4.0 International Foundations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a bilingual, local-time-correct v0.4.0 with automated Windows tests, GitHub Release packaging, and contributor-ready documentation while preserving the current Codex App Server privacy model.

**Architecture:** Keep the existing PowerShell 5.1 and WinForms application. Add one focused localization module, isolate time-zone resolution in the snapshot layer, then consume stable localization keys from messages, UI, and shortcut installation. Keep distribution portable, but move generated ZIP files from Git to GitHub Releases through Windows workflows.

**Tech Stack:** Windows PowerShell 5.1, WinForms, Codex App Server stdio, GitHub Actions, GitHub CLI, Markdown, YAML.

## Global Constraints

- Account usage and rate limits must continue to use official local Codex App Server stdio methods.
- Never read, print, persist, or transmit an access token.
- Keep local session logs fallback-only and local.
- Keep single-instance behavior, Codex-aware visibility, manual refresh, and 10-minute forced refresh.
- Do not register startup tasks.
- Do not commit third-party character artwork.
- Keep Windows PowerShell 5.1 compatibility and UTF-8 BOM for PowerShell files containing non-ASCII text.
- Do not add Claude Code, another provider, Tauri, WinUI, Pester, signing, or package-manager distribution in v0.4.0.

---

### Task 1: Resolve The Display Time Zone Correctly

**Files:**
- Modify: `tests/Run-Tests.ps1`
- Modify: `scripts/Get-CodexQuotaSnapshot.ps1:9-15`

**Interfaces:**
- Produces: `Resolve-CodexQuotaDisplayTimeZone([string]$TimeZoneId) -> System.TimeZoneInfo`
- Produces: `$script:CodexQuotaDisplayTimeZone`, initialized from `CODEX_QUOTA_TIMEZONE` or the Windows local time zone.

- [ ] **Step 1: Add failing time-zone tests**

Add tests immediately after dot-sourcing the scripts. Preserve and restore the environment variable in `try/finally`:

```powershell
$originalTimeZoneOverride = $env:CODEX_QUOTA_TIMEZONE
try {
  $env:CODEX_QUOTA_TIMEZONE = "UTC"
  Assert-Equal (Resolve-CodexQuotaDisplayTimeZone).Id "UTC" "valid time-zone override"

  $env:CODEX_QUOTA_TIMEZONE = "Not/A/Windows/Zone"
  Assert-Equal (Resolve-CodexQuotaDisplayTimeZone).Id ([System.TimeZoneInfo]::Local.Id) "invalid time-zone override falls back to local"

  Remove-Item Env:CODEX_QUOTA_TIMEZONE -ErrorAction SilentlyContinue
  Assert-Equal (Resolve-CodexQuotaDisplayTimeZone).Id ([System.TimeZoneInfo]::Local.Id) "display time zone defaults to local"
} finally {
  if ($null -eq $originalTimeZoneOverride) {
    Remove-Item Env:CODEX_QUOTA_TIMEZONE -ErrorAction SilentlyContinue
  } else {
    $env:CODEX_QUOTA_TIMEZONE = $originalTimeZoneOverride
  }
}
```

- [ ] **Step 2: Run the suite and verify RED**

Run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

Expected: FAIL because `Resolve-CodexQuotaDisplayTimeZone` is not defined.

- [ ] **Step 3: Implement the resolver and replace the UTC+8 default**

At the top of `Get-CodexQuotaSnapshot.ps1`, define:

```powershell
function Resolve-CodexQuotaDisplayTimeZone {
  param([string]$TimeZoneId = $env:CODEX_QUOTA_TIMEZONE)

  if (-not [string]::IsNullOrWhiteSpace($TimeZoneId)) {
    try {
      return [System.TimeZoneInfo]::FindSystemTimeZoneById($TimeZoneId.Trim())
    } catch {
    }
  }

  return [System.TimeZoneInfo]::Local
}

$script:CodexQuotaDisplayTimeZone = Resolve-CodexQuotaDisplayTimeZone
```

Remove the `China Standard Time` initialization block. Keep every existing conversion routed through `$script:CodexQuotaDisplayTimeZone`.

- [ ] **Step 4: Run the full suite and verify GREEN**

Expected: all tests pass and the previous China-time assumption is gone.

- [ ] **Step 5: Commit the time-zone fix**

```powershell
git add tests/Run-Tests.ps1 scripts/Get-CodexQuotaSnapshot.ps1
git commit -m "fix: use the local quota display time zone"
```

### Task 2: Add A Tested Localization Core

**Files:**
- Create: `scripts/WidgetLocalization.ps1`
- Modify: `tests/Run-Tests.ps1`
- Modify: `scripts/Get-CodexQuotaSnapshot.ps1:1-15,231-244`
- Modify: `scripts/WidgetMessages.ps1`

**Interfaces:**
- Produces: `Resolve-CodexQuotaLanguage([string]$LanguageOverride, [CultureInfo]$UICulture) -> "en" | "zh-CN"`
- Produces: `Get-CodexQuotaText([string]$Key, [string]$Language) -> string`
- Produces: `Get-CodexQuotaLocalizationKeys([string]$Language) -> string[]`
- Produces: `Get-CodexQuotaWindowLabel([int]$WindowMinutes, [string]$Language) -> string`
- Consumes: `WidgetMessages.ps1` calls `Get-CodexQuotaText` for status-specific messages.

- [ ] **Step 1: Add failing language and dictionary tests**

Dot-source `WidgetLocalization.ps1` before messages and snapshot, then add:

```powershell
Assert-Equal (Resolve-CodexQuotaLanguage -LanguageOverride "en") "en" "English override"
Assert-Equal (Resolve-CodexQuotaLanguage -LanguageOverride "zh-CN") "zh-CN" "Chinese override"
Assert-Equal (Resolve-CodexQuotaLanguage -LanguageOverride "bad" -UICulture ([Globalization.CultureInfo]::GetCultureInfo("zh-CN"))) "zh-CN" "invalid language override uses UI culture"
Assert-Equal (Resolve-CodexQuotaLanguage -UICulture ([Globalization.CultureInfo]::GetCultureInfo("fr-FR"))) "en" "non-Chinese UI culture uses English"

$englishKeys = @(Get-CodexQuotaLocalizationKeys -Language "en" | Sort-Object)
$chineseKeys = @(Get-CodexQuotaLocalizationKeys -Language "zh-CN" | Sort-Object)
Assert-Equal ($englishKeys -join "|") ($chineseKeys -join "|") "localization dictionaries have matching keys"
Assert-Equal (Get-CodexQuotaWindowLabel -WindowMinutes 300 -Language "en") "5-hour quota" "English five-hour quota label"
Assert-Equal (Get-CodexQuotaWindowLabel -WindowMinutes 10080 -Language "zh-CN") "7天额度" "Chinese seven-day quota label"
Assert-Contains (Get-CodexQuotaAccountMessage -Status "no-auth" -Language "en") "Sign in" "English account login guidance"
```

- [ ] **Step 2: Run the suite and verify RED**

Expected: FAIL because `WidgetLocalization.ps1` and the language parameters do not exist.

- [ ] **Step 3: Create the localization module**

Implement two complete, key-identical ordered dictionaries for `en` and `zh-CN`. Include keys for:

```text
app.kicker, action.refresh, action.refreshing, action.close,
status.waiting, status.updated, status.lastRequest, status.streak,
usage.total, usage.today, quota.default, quota.other, quota.remaining,
quota.reset, quota.none, quota.fullReset, quota.availableCount,
quota.account, tray.show, tray.exit, shortcut.name, shortcut.description,
message.account.no-auth, message.account.request-failed,
message.account.no-stats, message.account.default,
message.snapshot.no-token-count-found, message.snapshot.default,
message.app-server.codex-not-found, message.app-server.request-failed,
message.app-server.default
```

Use `-f` placeholders only after retrieving a trusted built-in format string. Implement language resolution exactly as specified: explicit supported override, then `zh*` UI culture, otherwise English. A missing current-language key falls back to English; an unknown key throws to expose programming mistakes.

- [ ] **Step 4: Route quota labels and messages through localization**

Source `WidgetLocalization.ps1` from the standalone snapshot script when its functions are not already available. Move `Get-CodexQuotaWindowLabel` into the localization module and produce English labels as `N-day quota`, `N-hour quota`, and `N-minute quota`. Add optional `Language` parameters to the four public message helpers and map statuses to localization keys.

- [ ] **Step 5: Run the full suite and verify GREEN**

Expected: all old Chinese assertions and all new English/key-parity assertions pass.

- [ ] **Step 6: Commit the localization core**

```powershell
git add scripts/WidgetLocalization.ps1 scripts/WidgetMessages.ps1 scripts/Get-CodexQuotaSnapshot.ps1 tests/Run-Tests.ps1
git commit -m "feat: add English and Chinese localization core"
```

### Task 3: Localize The Widget And Shortcut

**Files:**
- Modify: `scripts/Start-CodexQuotaWidget.ps1`
- Modify: `scripts/Install-DesktopShortcut.ps1`
- Modify: `tests/Run-Tests.ps1`

**Interfaces:**
- Consumes: `$script:CodexQuotaLanguage = Resolve-CodexQuotaLanguage`
- Consumes: `Get-CodexQuotaText -Key <key> -Language $script:CodexQuotaLanguage`
- Preserves: current WinForms dimensions, dragging logic, timers, mutex, wake event, and asset selection.

- [ ] **Step 1: Add failing source and behavior tests**

Add assertions that both entry scripts source `WidgetLocalization.ps1`, the widget resolves a language once, visible Chinese literals are removed from control construction, and shortcut metadata uses localization keys. Also verify representative formatted strings:

```powershell
Assert-Equal ((Get-CodexQuotaText -Key "quota.remaining" -Language "en") -f 52) "52% left" "English remaining quota"
Assert-Equal ((Get-CodexQuotaText -Key "status.streak" -Language "zh-CN") -f 17) "连续使用 17 天" "Chinese streak"
Assert-Contains $widgetSource 'Get-CodexQuotaText -Key "action.refresh"' "widget localizes refresh action"
Assert-Contains $installerSource 'Get-CodexQuotaText -Key "shortcut.description"' "installer localizes shortcut description"
```

- [ ] **Step 2: Run the suite and verify RED**

Expected: FAIL because UI and installer literals are still embedded.

- [ ] **Step 3: Source localization and replace UI literals**

Resolve the language once before creating controls. Replace captions, button states, tray text, quota defaults, reset text, account-update text, and error-helper calls with stable keys. Pass the selected language to quota-window conversion so English users receive English duration labels. Keep dynamic values formatted with the existing invariant numeric formatter.

Set the font preference to `Microsoft YaHei UI` for Chinese and `Segoe UI` for English, with the existing fallback behavior. Do not resize or move controls unless an English string is visibly clipped during final validation.

- [ ] **Step 4: Localize shortcut creation safely**

Source localization from the installer. If `ShortcutName` was not explicitly supplied, use `shortcut.name`; use `shortcut.description` for metadata. Remove both known default shortcut names before writing the selected localized shortcut so switching languages does not leave duplicates.

- [ ] **Step 5: Run the full suite and verify GREEN**

Expected: all localization and existing single-instance/source checks pass.

- [ ] **Step 6: Commit localized entry points**

```powershell
git add scripts/Start-CodexQuotaWidget.ps1 scripts/Install-DesktopShortcut.ps1 tests/Run-Tests.ps1
git commit -m "feat: localize the widget and desktop shortcut"
```

### Task 4: Automate Tests And GitHub Releases

**Files:**
- Create: `.github/workflows/test.yml`
- Create: `.github/workflows/release.yml`
- Modify: `.gitignore`
- Modify: `scripts/Build-Release.ps1`
- Modify: `tests/Run-Tests.ps1`
- Delete: `dist/codex-quota-widget-v0.2.0.zip`
- Delete: `dist/codex-quota-widget-v0.3.0.zip`

**Interfaces:**
- CI entry point: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1`
- Release builder: `Build-Release.ps1 -Version <semver> -OutputDirectory <path>`
- Release trigger: pushed tag matching `v*`.

- [ ] **Step 1: Add failing repository automation tests**

Require both workflow files, assert `windows-latest`, `powershell.exe`, and `Run-Tests.ps1` are present, assert release workflow calls `Build-Release.ps1` and `softprops/action-gh-release`, and assert `.gitignore` contains `dist/`. Update the release-builder assertion to v0.4.0.

- [ ] **Step 2: Run the suite and verify RED**

Expected: FAIL because workflow files do not exist and `dist/` is not ignored.

- [ ] **Step 3: Add the Windows test workflow**

Configure push to `main`, pull requests, `actions/checkout@v4`, and one Windows PowerShell test step. Set the workflow permissions to `contents: read`.

- [ ] **Step 4: Add the tag release workflow**

Configure tag trigger `v*`, `contents: write`, checkout, tests, version extraction from `GITHUB_REF_NAME`, package build into `${{ runner.temp }}\release`, and `softprops/action-gh-release@v2` with `generate_release_notes: true` and the generated ZIP path.

- [ ] **Step 5: Stop tracking generated archives**

Add `dist/` to `.gitignore`, remove the two tracked ZIP files without rewriting history, and set `Build-Release.ps1` default version to `0.4.0`. Keep the caller-provided output directory. At this task boundary, the package still contains the existing v0.3.0 document set; Task 5 adds the new bilingual documents to the package after creating them.

- [ ] **Step 6: Run tests and build a disposable package**

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
$out = Join-Path $env:TEMP "codex-quota-widget-v04-plan-check"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Build-Release.ps1 -Version 0.4.0 -OutputDirectory $out
```

Expected: tests pass and one `codex-quota-widget-v0.4.0.zip` is produced outside the repository.

- [ ] **Step 7: Commit automation and release cleanup**

```powershell
git add .github/workflows .gitignore scripts/Build-Release.ps1 tests/Run-Tests.ps1
git add -u dist
git commit -m "ci: automate Windows tests and GitHub releases"
```

### Task 5: Publish English And Chinese Project Documentation

**Files:**
- Rewrite: `README.md`
- Create: `README.zh-CN.md`
- Create: `CONTRIBUTING.md`
- Create: `.github/ISSUE_TEMPLATE/bug_report.yml`
- Create: `.github/ISSUE_TEMPLATE/feature_request.yml`
- Create: `.github/PULL_REQUEST_TEMPLATE.md`
- Modify: `.codex-plugin/plugin.json`
- Modify: `RELEASE_NOTES.md`
- Modify: `scripts/Build-Release.ps1`
- Modify: `tests/Run-Tests.ps1`

**Interfaces:**
- English documentation entry point: `README.md`
- Chinese documentation entry point: `README.zh-CN.md`
- Plugin version: `0.4.0+codex.<timestamp>`

- [ ] **Step 1: Add failing documentation and version tests**

Require all new community files. Assert that `README.md` starts with an English title and links to `README.zh-CN.md`; assert the Chinese README links back, both describe local-time/language overrides, both distinguish the 5-second process check from the 10-minute forced account refresh, and neither documents a mandatory extraction path. Require manifest and builder versions to begin with `0.4.0`.

- [ ] **Step 2: Run the suite and verify RED**

Expected: FAIL because bilingual and community files do not exist and versions remain 0.3.0.

- [ ] **Step 3: Rewrite the two READMEs**

Keep the current factual sections: privacy, features, quick start, ExecutionPolicy explanation, data sources, private assets, FAQ, manual commands, project structure, development, and license. Make English primary and Chinese a complete translation. Add language links and badges for Windows tests, latest release, Windows, PowerShell 5.1+, and MIT.

Document installation into any writable folder, the optional variables `CODEX_CLI_PATH`, `CODEX_QUOTA_LANGUAGE`, `CODEX_QUOTA_TIMEZONE`, and `CODEX_QUOTA_USE_BUNDLED_ASSETS`, plus the exact refresh semantics.

- [ ] **Step 4: Add contribution and GitHub templates**

`CONTRIBUTING.md` must document PowerShell 5.1, running tests, UTF-8 BOM requirements, localization-key parity, App Server/privacy invariants, release construction, and prohibited third-party assets. Bug templates must explicitly say not to paste credentials or tokens. PR templates must include tests, privacy, localization, and UI screenshot checkboxes.

- [ ] **Step 5: Bump v0.4.0 metadata, package contents, and notes**

Set `.codex-plugin/plugin.json` to a fresh `0.4.0+codex.YYYYMMDDHHMMSS` version. Add `README.zh-CN.md` and `CONTRIBUTING.md` to the release builder's `$items` list. Add bilingual v0.4.0 release notes describing local time zones, English/Chinese UI, CI/Releases, portable installation, and unchanged privacy behavior.

- [ ] **Step 6: Run the full suite and verify GREEN**

Expected: every documentation, metadata, privacy, parser, and localization test passes.

- [ ] **Step 7: Commit public project documentation**

```powershell
git add README.md README.zh-CN.md CONTRIBUTING.md .github/ISSUE_TEMPLATE .github/PULL_REQUEST_TEMPLATE.md .codex-plugin/plugin.json RELEASE_NOTES.md scripts/Build-Release.ps1 tests/Run-Tests.ps1
git commit -m "docs: prepare the bilingual v0.4.0 project"
```

### Task 6: Verify The Release And Update GitHub Metadata

**Files:**
- Modify only if verification finds a defect in files already covered by Tasks 1-5.

**Interfaces:**
- Repository: `Bbxg25-1/codex-quota-widget`
- Release artifact: `codex-quota-widget-v0.4.0.zip`

- [ ] **Step 1: Run full automated verification**

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
git diff --check
git status --short
```

Expected: all tests pass, no whitespace errors, and no uncommitted implementation files.

- [ ] **Step 2: Build and inspect a clean release ZIP**

Build into a fresh temporary directory, expand it, and verify it contains `.codex-plugin`, `assets`, `scripts`, `skills`, both READMEs, `CONTRIBUTING.md`, `LICENSE`, and `RELEASE_NOTES.md`. Verify it contains no `dist`, `.git`, test fixture, `taffy`, or `bilibili` path.

- [ ] **Step 3: Run a manual Windows smoke test**

With Codex running, launch `scripts/Start-CodexQuotaWidget.ps1` once in Chinese and once in English using `CODEX_QUOTA_LANGUAGE`. Confirm total tokens, today tokens, quota windows, reset times, refresh, dragging, and close behavior. Launch a second copy and confirm it wakes the existing window instead of creating another process.

- [ ] **Step 4: Update GitHub description and topics**

```powershell
gh repo edit Bbxg25-1/codex-quota-widget --description "A private, bilingual Windows widget for Codex token usage and quota windows via the official local App Server."
gh repo edit Bbxg25-1/codex-quota-widget --add-topic codex --add-topic openai-codex --add-topic codex-usage --add-topic codex-quota --add-topic windows --add-topic desktop-widget --add-topic powershell
```

- [ ] **Step 5: Push the implementation commits**

```powershell
git push origin main
```

Expected: GitHub Actions reports a passing Windows test workflow on `main`.

- [ ] **Step 6: Create v0.4.0 only after main CI passes**

```powershell
git tag -a v0.4.0 -m "Codex Quota Widget v0.4.0"
git push origin v0.4.0
gh run watch --repo Bbxg25-1/codex-quota-widget
gh release view v0.4.0 --repo Bbxg25-1/codex-quota-widget
```

Expected: the release workflow succeeds and the GitHub Release exposes `codex-quota-widget-v0.4.0.zip`.
