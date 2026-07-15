# Codex App Server v0.3.0 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Upgrade the widget to the current Codex App Server account APIs and ChatGPT-hosted Codex desktop runtime.

**Architecture:** Keep the existing PowerShell/WinForms application, replace private HTTP profile access with one short-lived stdio App Server session, and isolate response conversion in pure helpers. Render quota rows from duration-derived labels while preserving the existing snapshot shape for compatibility.

**Tech Stack:** Windows PowerShell 5.1, .NET `System.Diagnostics.Process`, JSON-RPC over newline-delimited stdio, WinForms, GitHub.

## Global Constraints

- Version is `0.3.0` with one Codex cachebuster suffix.
- No direct access-token reads or private ChatGPT profile endpoint calls.
- No startup registration and no cost estimation.
- Public releases contain no third-party character artwork.
- Manual refresh and first display bypass the ten-minute cache.

---

### Task 1: Contract Tests

**Files:**
- Modify: `tests/Run-Tests.ps1`
- Test: `tests/Run-Tests.ps1`

- [ ] Add failing tests for `Test-CodexDesktopProcessRecord`, `Get-CodexQuotaWindowLabel`, `ConvertFrom-CodexAccountUsageResult`, and `ConvertFrom-CodexRateLimitsResult`.
- [ ] Add static assertions that the private endpoint and hard-coded UI quota names are absent.
- [ ] Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1` and confirm failure is caused by missing v0.3.0 helpers.

### Task 2: App Server Data Layer

**Files:**
- Modify: `scripts/Get-CodexQuotaSnapshot.ps1`
- Test: `tests/Run-Tests.ps1`

- [ ] Add pure converters for account usage, quota-window labels, rate-limit maps, and reset credits.
- [ ] Add a stdio JSON-RPC client that sends `initialize`, `initialized`, `account/usage/read`, and `account/rateLimits/read`.
- [ ] Remove direct auth-file and private HTTPS endpoint handling.
- [ ] Keep local session data only as a fallback.
- [ ] Run the tests and confirm all parser and source assertions pass.

### Task 3: Current Desktop Runtime and UI

**Files:**
- Modify: `scripts/Get-CodexQuotaSnapshot.ps1`
- Modify: `scripts/Start-CodexQuotaWidget.ps1`
- Modify: `scripts/WidgetMessages.ps1`
- Test: `tests/Run-Tests.ps1`

- [ ] Detect the visible ChatGPT process from the `OpenAI.Codex_` package and legacy Codex windows.
- [ ] Set quota-row labels from the snapshot's dynamic `quotaWindows` array.
- [ ] Use the second row for reset credits when only one quota window is returned.
- [ ] Update status copy from personal-profile wording to Codex account wording.
- [ ] Run the complete test suite.

### Task 4: Plugin and Release Documentation

**Files:**
- Modify: `.codex-plugin/plugin.json`
- Modify: `README.md`
- Modify: `RELEASE_NOTES.md`
- Modify: `skills/codex-quota-widget/SKILL.md`
- Modify: `scripts/Build-Release.ps1`
- Create: `dist/codex-quota-widget-v0.3.0.zip`

- [ ] Update all Chinese and English descriptions for the current App Server source and dynamic windows.
- [ ] Update release version defaults and build the ZIP.
- [ ] Run plugin validation and verify the ZIP contains no blocked assets.

### Task 5: Live Verification and GitHub Publish

**Files:**
- Modify: `.codex-plugin/plugin.json` through the cachebuster helper.

- [ ] Run a forced live JSON snapshot and verify account usage and dynamic quota output.
- [ ] Run tests, plugin validation, release build, `git diff --check`, and inspect `git diff`.
- [ ] Update the plugin cachebuster, reinstall the personal plugin, and rerun validation.
- [ ] Commit, push `agent/update-codex-v03`, and create a draft pull request.
- [ ] Start the widget and verify a single visible instance.
