$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$assetScript = Join-Path $repoRoot "scripts\WidgetAssets.ps1"
$localizationScript = Join-Path $repoRoot "scripts\WidgetLocalization.ps1"
$messageScript = Join-Path $repoRoot "scripts\WidgetMessages.ps1"
$snapshotScript = Join-Path $repoRoot "scripts\Get-CodexQuotaSnapshot.ps1"

function Assert-Equal {
  param(
    [object]$Actual,
    [object]$Expected,
    [string]$Name
  )

  if ($Actual -ne $Expected) {
    throw "$Name failed. Expected '$Expected', got '$Actual'."
  }

  Write-Output "PASS: $Name"
}

function Assert-Contains {
  param(
    [string]$Actual,
    [string]$ExpectedFragment,
    [string]$Name
  )

  if ([string]::IsNullOrWhiteSpace($Actual) -or -not $Actual.Contains($ExpectedFragment)) {
    throw "$Name failed. Expected '$ExpectedFragment' in '$Actual'."
  }

  Write-Output "PASS: $Name"
}

. $assetScript
. $localizationScript
. $messageScript
. $snapshotScript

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

$codexDesktop = [pscustomobject]@{
  ProcessName = "ChatGPT"
  MainWindowHandle = [IntPtr]42
  Path = "C:\Program Files\WindowsApps\OpenAI.Codex_26.707.9981.0_x64__2p2nqsd0c76g0\app\ChatGPT.exe"
}
$classicDesktop = [pscustomobject]@{
  ProcessName = "ChatGPT"
  MainWindowHandle = [IntPtr]42
  Path = "C:\Program Files\WindowsApps\OpenAI.ChatGPT-Desktop_1.2026.190.0_x64__2p2nqsd0c76g0\app\ChatGPT.exe"
}
$codexWorker = [pscustomobject]@{
  ProcessName = "codex"
  MainWindowHandle = [IntPtr]::Zero
  Path = "C:\Users\test\AppData\Local\OpenAI\Codex\bin\build\codex.exe"
}
$legacyCodex = [pscustomobject]@{
  ProcessName = "Codex"
  MainWindowHandle = [IntPtr]42
  Path = "C:\Program Files\OpenAI\Codex\Codex.exe"
}
Assert-Equal (Test-CodexDesktopProcessRecord $codexDesktop) $true "current ChatGPT Codex desktop is detected"
Assert-Equal (Test-CodexDesktopProcessRecord $classicDesktop) $false "ChatGPT Classic is excluded"
Assert-Equal (Test-CodexDesktopProcessRecord $codexWorker) $false "background codex worker is excluded"
Assert-Equal (Test-CodexDesktopProcessRecord $legacyCodex) $true "legacy visible Codex desktop is detected"

Assert-Equal (Get-CodexQuotaWindowLabel -WindowMinutes 300) "5小时额度" "five-hour quota label"
Assert-Equal (Get-CodexQuotaWindowLabel -WindowMinutes 10080) "7天额度" "seven-day quota label"
Assert-Equal (Get-CodexQuotaWindowLabel -WindowMinutes 90) "90分钟额度" "custom-minute quota label"
Assert-Equal (Resolve-CodexQuotaLanguage -LanguageOverride "en") "en" "English override"
Assert-Equal (Resolve-CodexQuotaLanguage -LanguageOverride "zh-CN") "zh-CN" "Chinese override"
Assert-Equal (Resolve-CodexQuotaLanguage -LanguageOverride "bad" -UICulture ([Globalization.CultureInfo]::GetCultureInfo("zh-CN"))) "zh-CN" "invalid language override uses UI culture"
Assert-Equal (Resolve-CodexQuotaLanguage -LanguageOverride "" -UICulture ([Globalization.CultureInfo]::GetCultureInfo("fr-FR"))) "en" "non-Chinese UI culture uses English"

$originalLanguageOverride = $env:CODEX_QUOTA_LANGUAGE
try {
  $env:CODEX_QUOTA_LANGUAGE = "en"
  Assert-Equal (Resolve-CodexQuotaLanguage -UICulture ([Globalization.CultureInfo]::GetCultureInfo("zh-CN"))) "en" "environment English overrides Chinese UI culture"

  $env:CODEX_QUOTA_LANGUAGE = "zh-CN"
  Assert-Equal (Resolve-CodexQuotaLanguage -UICulture ([Globalization.CultureInfo]::GetCultureInfo("fr-FR"))) "zh-CN" "environment Chinese overrides French UI culture"

  $env:CODEX_QUOTA_LANGUAGE = "bad"
  Assert-Equal (Resolve-CodexQuotaLanguage -UICulture ([Globalization.CultureInfo]::GetCultureInfo("fr-FR"))) "en" "invalid environment language uses French UI culture fallback"
} finally {
  if ($null -eq $originalLanguageOverride) {
    Remove-Item Env:CODEX_QUOTA_LANGUAGE -ErrorAction SilentlyContinue
  } else {
    $env:CODEX_QUOTA_LANGUAGE = $originalLanguageOverride
  }
}

$englishKeys = @(Get-CodexQuotaLocalizationKeys -Language "en" | Sort-Object)
$chineseKeys = @(Get-CodexQuotaLocalizationKeys -Language "zh-CN" | Sort-Object)
Assert-Equal ($englishKeys -join "|") ($chineseKeys -join "|") "localization dictionaries have matching keys"
Assert-Equal ($englishKeys -contains "quota.waitingRecord") $true "English localization includes stale reset key"
Assert-Equal (Get-CodexQuotaText -Key "quota.waitingRecord" -Language "en") "Waiting for new data" "English stale reset text"
Assert-Equal (Get-CodexQuotaText -Key "quota.waitingRecord" -Language "zh-CN") "等待新记录" "Chinese stale reset text"
Assert-Equal (Get-CodexQuotaWindowLabel -WindowMinutes 300 -Language "en") "5-hour quota" "English five-hour quota label"
Assert-Equal (Get-CodexQuotaWindowLabel -WindowMinutes 10080 -Language "zh-CN") "7天额度" "Chinese seven-day quota label"
Assert-Equal ((Get-CodexQuotaText -Key "quota.remaining" -Language "en") -f 52) "52% left" "English remaining quota"
Assert-Equal ((Get-CodexQuotaText -Key "status.streak" -Language "zh-CN") -f 17) "连续使用 17 天" "Chinese streak"

$staleQuotaWindow = [pscustomobject]@{ isStale = $true; resetsAtLocal = $null }
Assert-Equal (Get-CodexQuotaResetText -QuotaWindow $staleQuotaWindow -Language "en") "Waiting for new data" "widget presents stale reset in English"
Assert-Equal (Get-CodexQuotaResetText -QuotaWindow $staleQuotaWindow -Language "zh-CN") "等待新记录" "widget presents stale reset in Chinese"
$activeQuotaWindow = [pscustomobject]@{ isStale = $false; resetsAtLocal = "2026-07-19 12:34" }
Assert-Equal (Get-CodexQuotaResetText -QuotaWindow $activeQuotaWindow -Language "en") "Resets 2026-07-19 12:34" "widget presents active reset with localized caption"

$todayDate = [System.TimeZoneInfo]::ConvertTime([DateTimeOffset]::Now, $script:CodexQuotaDisplayTimeZone).ToString("yyyy-MM-dd")
$usagePayload = [pscustomobject]@{
  summary = [pscustomobject]@{
    lifetimeTokens = 333993320
    peakDailyTokens = 29779259
    longestRunningTurnSec = 3587
    currentStreakDays = 4
    longestStreakDays = 18
  }
  dailyUsageBuckets = @(
    [pscustomobject]@{ startDate = $todayDate; tokens = 7654321 },
    [pscustomobject]@{ startDate = "2026-07-14"; tokens = 1234567 }
  )
}
$accountUsage = ConvertFrom-CodexAccountUsageResult -Result $usagePayload
Assert-Equal $accountUsage.status "ok" "account usage status"
Assert-Equal $accountUsage.source "codex-app-server" "account usage source"
Assert-Equal $accountUsage.lifetimeTokens 333993320 "account lifetime tokens"
Assert-Equal $accountUsage.todayTokens 7654321 "account today tokens"
Assert-Equal $accountUsage.currentStreakDays 4 "account streak days"
Assert-Equal ($accountUsage.generatedAtLocal -match '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$') $true "account generated time uses language-neutral format"

$displayTextInput = [DateTimeOffset]::Parse("2026-07-19T01:02:03Z")
$expectedDisplayText = [System.TimeZoneInfo]::ConvertTime($displayTextInput, $script:CodexQuotaDisplayTimeZone).ToString("yyyy-MM-dd HH:mm:ss")
Assert-Equal (ConvertTo-CodexQuotaDisplayText $displayTextInput) $expectedDisplayText "snapshot display time uses language-neutral format"

$futureResetUnix = [DateTimeOffset]::Now.AddHours(1).ToUnixTimeSeconds()
$futureReset = New-RateLimitSnapshot ([pscustomobject]@{ used_percent = 25; window_minutes = 300; resets_at = $futureResetUnix })
$expectedFutureReset = (ConvertFrom-UnixSeconds $futureResetUnix).ToString("yyyy-MM-dd HH:mm")
Assert-Equal $futureReset.isStale $false "future reset is active"
Assert-Equal $futureReset.resetsAtLocal $expectedFutureReset "active reset uses language-neutral format"

$staleResetUnix = [DateTimeOffset]::Now.AddHours(-1).ToUnixTimeSeconds()
$staleReset = New-RateLimitSnapshot ([pscustomobject]@{ used_percent = 25; window_minutes = 300; resets_at = $staleResetUnix })
Assert-Equal $staleReset.isStale $true "past reset is stale"
Assert-Equal $staleReset.resetsAtLocal $null "stale reset omits presentation text from data layer"

$originalDisplayTimeZone = $script:CodexQuotaDisplayTimeZone
try {
  $script:CodexQuotaDisplayTimeZone = [System.TimeZoneInfo]::FindSystemTimeZoneById("Pacific Standard Time")
  $fallBackNow = [DateTimeOffset]::Parse("2026-11-01T08:45:00Z")
  $fallBackFutureResetUnix = [DateTimeOffset]::Parse("2026-11-01T09:15:00Z").ToUnixTimeSeconds()
  $fallBackPastResetUnix = [DateTimeOffset]::Parse("2026-11-01T08:15:00Z").ToUnixTimeSeconds()

  Assert-Equal ($null -ne (Get-Command -Name Test-CodexQuotaResetIsStale -ErrorAction SilentlyContinue)) $true "UTC reset stale helper exists"
  Assert-Equal (Test-CodexQuotaResetIsStale -ResetUnixSeconds $fallBackFutureResetUnix -Now $fallBackNow) $false "future reset remains active across Pacific fall-back"
  Assert-Equal (Test-CodexQuotaResetIsStale -ResetUnixSeconds $fallBackPastResetUnix -Now $fallBackNow) $true "past reset is stale across Pacific fall-back"

  $fallBackFutureReset = New-RateLimitSnapshot `
    ([pscustomobject]@{ used_percent = 25; window_minutes = 300; resets_at = $fallBackFutureResetUnix }) `
    -Now $fallBackNow
  Assert-Equal $fallBackFutureReset.isStale $false "snapshot uses UTC instant for fall-back staleness"
  Assert-Equal $fallBackFutureReset.resetsAtLocal "2026-11-01 01:15" "fall-back reset keeps local display time"
} finally {
  $script:CodexQuotaDisplayTimeZone = $originalDisplayTimeZone
}

$rateLimitPayload = [pscustomobject]@{
  rateLimits = [pscustomobject]@{
    limitId = "codex"
    planType = "plus"
    primary = [pscustomobject]@{ usedPercent = 9; windowDurationMins = 10080; resetsAt = 1784641726 }
    secondary = $null
    credits = [pscustomobject]@{ hasCredits = $false; balance = "0" }
  }
  rateLimitsByLimitId = [pscustomobject]@{
    codex = [pscustomobject]@{
      limitId = "codex"
      limitName = $null
      planType = "plus"
      primary = [pscustomobject]@{ usedPercent = 9; windowDurationMins = 10080; resetsAt = 1784641726 }
      secondary = $null
      credits = [pscustomobject]@{ hasCredits = $false; balance = "0" }
    }
  }
  rateLimitResetCredits = [pscustomobject]@{
    availableCount = 2
    credits = @(
      [pscustomobject]@{ title = "Full reset" },
      [pscustomobject]@{ title = "Full reset" }
    )
  }
}
$rateLimits = ConvertFrom-CodexRateLimitsResult -Result $rateLimitPayload
Assert-Equal $rateLimits.status "ok" "rate-limit status"
Assert-Equal $rateLimits.quotaWindows.Count 1 "single returned quota window"
Assert-Equal $rateLimits.quotaWindows[0].label "7天额度" "duration-derived quota label"
Assert-Equal $rateLimits.quotaWindows[0].remainingPercent 91 "quota remaining percent"
Assert-Equal $rateLimits.resetCredits.availableCount 2 "available reset credits"

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("codex-quota-widget-tests-" + [Guid]::NewGuid().ToString("N"))
$privateRoot = Join-Path $tempRoot "private"
$bundledRoot = Join-Path $tempRoot "bundled"

try {
  New-Item -ItemType Directory -Path $privateRoot, $bundledRoot -Force | Out-Null
  $privateIcon = Join-Path $privateRoot "headshot.ico"
  $bundledIcon = Join-Path $bundledRoot "codex-quota-widget.ico"
  Set-Content -LiteralPath $privateIcon -Value "private" -Encoding Ascii
  Set-Content -LiteralPath $bundledIcon -Value "bundled" -Encoding Ascii

  $resolvedPrivate = Get-CodexQuotaAssetPath `
    -PrivateAssetsRoot $privateRoot `
    -BundledAssetsRoot $bundledRoot `
    -PrivateFileNames @("headshot.ico") `
    -BundledFileNames @("codex-quota-widget.ico")
  Assert-Equal $resolvedPrivate $privateIcon "private assets take priority"

  Remove-Item -LiteralPath $privateIcon -Force
  $resolvedBundled = Get-CodexQuotaAssetPath `
    -PrivateAssetsRoot $privateRoot `
    -BundledAssetsRoot $bundledRoot `
    -PrivateFileNames @("headshot.ico") `
    -BundledFileNames @("codex-quota-widget.ico")
  Assert-Equal $resolvedBundled $bundledIcon "bundled asset is fallback"

  $missing = Get-CodexQuotaAssetPath `
    -PrivateAssetsRoot $privateRoot `
    -BundledAssetsRoot $bundledRoot `
    -PrivateFileNames @("missing.png") `
    -BundledFileNames @("missing.png")
  Assert-Equal $missing $null "missing asset returns null"
} finally {
  Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}

Assert-Contains (Get-CodexQuotaProfileMessage -Status "no-auth") "ChatGPT 中登录 Codex" "no-auth guidance"
Assert-Contains (Get-CodexQuotaProfileMessage -Status "request-failed") "网络异常或登录已过期" "request failure guidance"
Assert-Contains (Get-CodexQuotaProfileMessage -Status "no-stats") "账户使用统计" "missing stats guidance"
Assert-Contains (Get-CodexQuotaSnapshotMessage -Status "no-token-count-found") "使用一次 Codex 后再刷新" "missing token record guidance"
Assert-Contains (Get-CodexQuotaAppServerMessage -Status "codex-not-found") "确认 Codex 已安装" "missing Codex guidance"
Assert-Contains (Get-CodexQuotaAppServerMessage -Status "request-failed") "无法读取额度窗口" "app-server failure guidance"
Assert-Contains (Get-CodexQuotaAccountMessage -Status "no-auth") "ChatGPT 中登录 Codex" "current account login guidance"
Assert-Contains (Get-CodexQuotaAccountMessage -Status "request-failed") "Codex 账户数据" "current account failure guidance"
Assert-Contains (Get-CodexQuotaAccountMessage -Status "no-stats") "账户使用统计" "current account stats guidance"
Assert-Contains (Get-CodexQuotaAccountMessage -Status "no-auth" -Language "en") "Sign in" "English account login guidance"

$requiredFiles = @(
  "README.md",
  "README.zh-CN.md",
  "CONTRIBUTING.md",
  "LICENSE",
  "RELEASE_NOTES.md",
  ".github\ISSUE_TEMPLATE\bug_report.yml",
  ".github\ISSUE_TEMPLATE\feature_request.yml",
  ".github\PULL_REQUEST_TEMPLATE.md",
  "assets\codex-quota-widget.png",
  "assets\codex-quota-widget.ico",
  "assets\preview-running.png",
  "scripts\Install-DesktopShortcut.cmd"
)
foreach ($relativePath in $requiredFiles) {
  $fullPath = Join-Path $repoRoot $relativePath
  Assert-Equal (Test-Path -LiteralPath $fullPath -PathType Leaf) $true "required file $relativePath"
}

$blockedAssets = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot "assets") -File |
  Where-Object { $_.Name -match "(?i)taffy|bilibili" })
Assert-Equal $blockedAssets.Count 0 "public assets exclude third-party character files"

$readme = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "README.md")
Assert-Equal $readme.StartsWith("# Codex Quota Widget") $true "README starts with English title"
Assert-Contains $readme "README.zh-CN.md" "README links Chinese translation"
Assert-Contains $readme "Security and privacy" "README security section"
Assert-Contains $readme "Quick start" "README quick start"
Assert-Contains $readme 'Why `ExecutionPolicy Bypass`' "README execution policy explanation"
Assert-Contains $readme "FAQ" "README FAQ"
Assert-Contains $readme "MIT License" "README license"
Assert-Equal $readme.Contains("backend-api/wham/profiles/me") $false "README removes private profile endpoint"
Assert-Contains $readme "account/usage/read" "README documents official account usage method"
Assert-Contains $readme "dynamic quota windows" "README documents dynamic quota windows"
Assert-Contains $readme "CODEX_QUOTA_LANGUAGE" "README documents language override"
Assert-Contains $readme "CODEX_QUOTA_TIMEZONE" "README documents time-zone override"
Assert-Contains $readme "5-second" "README documents cached process checks"
Assert-Contains $readme "10-minute" "README documents forced account refresh"
Assert-Equal $readme.Contains("must extract to") $false "README has no mandatory extraction path"

$chineseReadme = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "README.zh-CN.md")
Assert-Contains $chineseReadme "README.md" "Chinese README links English translation"
Assert-Contains $chineseReadme "安全与隐私说明" "Chinese README security section"
Assert-Contains $chineseReadme "三步快速开始" "Chinese README quick start"
Assert-Contains $chineseReadme '为什么使用 `ExecutionPolicy Bypass`' "Chinese README execution policy explanation"
Assert-Contains $chineseReadme "常见问题" "Chinese README FAQ"
Assert-Contains $chineseReadme "MIT License" "Chinese README license"
Assert-Contains $chineseReadme "account/usage/read" "Chinese README documents official account usage method"
Assert-Contains $chineseReadme "CODEX_QUOTA_LANGUAGE" "Chinese README documents language override"
Assert-Contains $chineseReadme "CODEX_QUOTA_TIMEZONE" "Chinese README documents time-zone override"
Assert-Contains $chineseReadme "5 秒" "Chinese README documents cached process checks"
Assert-Contains $chineseReadme "10 分钟" "Chinese README documents forced account refresh"
Assert-Equal $chineseReadme.Contains("必须解压到") $false "Chinese README has no mandatory extraction path"

$contributing = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "CONTRIBUTING.md")
Assert-Contains $contributing "PowerShell 5.1" "contribution guide documents PowerShell version"
Assert-Contains $contributing "Run-Tests.ps1" "contribution guide documents tests"
Assert-Contains $contributing "UTF-8 BOM" "contribution guide documents BOM requirement"
Assert-Contains $contributing "localization" "contribution guide documents localization parity"
Assert-Contains $contributing "App Server" "contribution guide documents App Server invariant"
Assert-Contains $contributing "access token" "contribution guide documents token privacy invariant"
Assert-Contains $contributing "Build-Release.ps1" "contribution guide documents release construction"
Assert-Contains $contributing "third-party" "contribution guide documents asset restriction"

$bugTemplate = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot ".github\ISSUE_TEMPLATE\bug_report.yml")
Assert-Contains $bugTemplate "Do not paste credentials or tokens" "bug template protects credentials"
$prTemplate = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot ".github\PULL_REQUEST_TEMPLATE.md")
Assert-Contains $prTemplate "Tests" "PR template has test checklist"
Assert-Contains $prTemplate "Privacy" "PR template has privacy checklist"
Assert-Contains $prTemplate "Localization" "PR template has localization checklist"
Assert-Contains $prTemplate "Screenshot" "PR template has UI screenshot checklist"

$manifest = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot ".codex-plugin\plugin.json") | ConvertFrom-Json
Assert-Equal $manifest.interface.logo "./assets/codex-quota-widget.png" "manifest uses public logo"
Assert-Contains $manifest.version "0.4.0+codex." "manifest v0.4.0 cachebuster"
Assert-Equal $manifest.interface.longDescription.Contains("5 小时和 7 天") $false "manifest removes fixed quota-window promise"

$testWorkflowPath = Join-Path $repoRoot ".github\workflows\test.yml"
$releaseWorkflowPath = Join-Path $repoRoot ".github\workflows\release.yml"
Assert-Equal (Test-Path -LiteralPath $testWorkflowPath -PathType Leaf) $true "test workflow exists"
Assert-Equal (Test-Path -LiteralPath $releaseWorkflowPath -PathType Leaf) $true "release workflow exists"

$testWorkflow = Get-Content -Raw -Encoding UTF8 $testWorkflowPath
Assert-Contains $testWorkflow "windows-latest" "test workflow uses Windows"
Assert-Contains $testWorkflow "powershell.exe" "test workflow uses Windows PowerShell"
Assert-Contains $testWorkflow "Run-Tests.ps1" "test workflow runs repository tests"

$releaseWorkflow = Get-Content -Raw -Encoding UTF8 $releaseWorkflowPath
Assert-Contains $releaseWorkflow "windows-latest" "release workflow uses Windows"
Assert-Contains $releaseWorkflow "powershell.exe" "release workflow uses Windows PowerShell"
Assert-Contains $releaseWorkflow "Run-Tests.ps1" "release workflow runs repository tests"
Assert-Contains $releaseWorkflow "Build-Release.ps1" "release workflow builds the package"
Assert-Contains $releaseWorkflow '${{ runner.temp }}\release' "release workflow uses the runner temp directory"
Assert-Contains $releaseWorkflow "softprops/action-gh-release" "release workflow publishes the package"

$gitignore = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot ".gitignore")
Assert-Contains $gitignore "dist/" "generated release archives are ignored"

$buildSource = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "scripts\Build-Release.ps1")
Assert-Contains $buildSource '[string]$Version = "0.4.0"' "release builder defaults to v0.4.0"
Assert-Contains $buildSource '"README.zh-CN.md"' "release builder includes Chinese README"
Assert-Contains $buildSource '"CONTRIBUTING.md"' "release builder includes contribution guide"

$widgetSource = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "scripts\Start-CodexQuotaWidget.ps1")
$installerSource = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "scripts\Install-DesktopShortcut.ps1")
Assert-Equal $widgetSource.Contains('$logoBox') $false "widget has no top logo control"
Assert-Equal $widgetSource.Contains('柔粉模式') $false "widget has no mode badge"
Assert-Equal $widgetSource.Contains("class NativeDrag") $false "widget avoids failed native drag helper"
Assert-Equal $widgetSource.Contains('{ get; set; } =') $false "widget Add-Type source supports Windows PowerShell C# compiler"
Assert-Contains $widgetSource 'Add-Type -ReferencedAssemblies @("System.Windows.Forms", "System.Drawing") -ErrorAction Stop -TypeDefinition' "widget Add-Type references WinForms and Drawing"
Assert-Contains $widgetSource "[System.Windows.Forms.Control]::MousePosition" "widget uses screen-coordinate dragging"
Assert-Contains $widgetSource '$script:dragOriginForm' "widget stores drag origin form position"
Assert-Equal ($widgetSource.Contains('$form.Left = $form.Left +') -or $widgetSource.Contains('$form.Top = $form.Top +')) $false "widget avoids incremental scripted drag repositioning"
Assert-Equal $widgetSource.Contains('New-Label "5小时额度"') $false "widget does not hard-code primary window label"
Assert-Equal $widgetSource.Contains('New-Label "7天额度"') $false "widget does not hard-code secondary window label"
Assert-Contains $widgetSource '$secondaryReset.Left = $secondaryResetDefaultLeft + 20' "reset-credit text has dedicated spacing"
Assert-Contains $widgetSource 'if ($null -ne $PrimaryRemaining) {' "backdrop draws the primary quota bar only when quota data exists"
Assert-Contains $widgetSource '$primaryBackdropRemaining = Percent-Or-Zero $primary.remainingPercent' "primary bar uses the remaining quota percentage"
Assert-Contains $widgetSource '-PrimaryRemaining $primaryBackdropRemaining' "widget passes remaining quota to the backdrop"
Assert-Contains $widgetSource 'if ($ShowSecondaryPanel) {' "backdrop hides the empty secondary quota panel"
Assert-Contains $widgetSource '$showSecondaryPanel = $false' "secondary quota row defaults to hidden"
Assert-Contains $widgetSource '$showSecondaryPanel = $true' "real secondary data enables the secondary quota row"
Assert-Contains $widgetSource '$secondaryName.Visible = $showSecondaryPanel' "secondary quota labels follow row visibility"
Assert-Contains $widgetSource 'WidgetLocalization.ps1' "widget sources localization"
Assert-Contains $widgetSource '$script:CodexQuotaLanguage = Resolve-CodexQuotaLanguage' "widget resolves language once"
Assert-Contains $widgetSource 'Get-CodexQuotaText -Key "action.refresh"' "widget localizes refresh action"
Assert-Contains $widgetSource 'Get-CodexQuotaWindowLabel -WindowMinutes $primary.windowMinutes -Language $script:CodexQuotaLanguage' "widget localizes primary quota label"
Assert-Contains $widgetSource 'Get-CodexQuotaResetText -QuotaWindow $primary -Language $script:CodexQuotaLanguage' "widget localizes stale primary reset"
Assert-Contains $widgetSource 'Get-CodexQuotaResetText -QuotaWindow $secondary -Language $script:CodexQuotaLanguage' "widget localizes stale secondary reset"
Assert-Equal $widgetSource.Contains('New-Label "CODEX 额度"') $false "widget removes embedded Chinese kicker"
Assert-Equal $widgetSource.Contains('$refreshButton.Text = "刷新"') $false "widget removes embedded Chinese refresh action"
Assert-Contains $widgetSource '$refreshButtonWidth = if ($script:CodexQuotaLanguage -eq "en") { 64 } else { 38 }' "English refreshing action has room"
Assert-Contains $widgetSource '$refreshButton.Location = New-Object System.Drawing.Point((356 - $refreshButtonWidth), 18)' "refresh action keeps its existing right edge"
Assert-Contains $widgetSource '$quotaNameFontSize = if ($script:CodexQuotaLanguage -eq "en") { 7 } else { 8 }' "English minute quota label uses the fitting font size"
Assert-Contains $widgetSource '$secondaryPercentFontSize = if ($script:CodexQuotaLanguage -eq "en") { 7 } else { 8 }' "English reset-credit count uses the fitting font size"
Assert-Contains $installerSource 'WidgetLocalization.ps1' "installer sources localization"
Assert-Contains $installerSource 'Get-CodexQuotaText -Key "shortcut.name"' "installer localizes shortcut name"
Assert-Contains $installerSource 'Get-CodexQuotaText -Key "shortcut.description"' "installer localizes shortcut description"
Assert-Contains $installerSource '$PSBoundParameters.ContainsKey("ShortcutName")' "installer preserves explicitly bound shortcut name"

$snapshotSource = Get-Content -Raw -Encoding UTF8 $snapshotScript
Assert-Equal $snapshotSource.Contains("backend-api/wham/profiles/me") $false "private profile endpoint is removed"
Assert-Equal $snapshotSource.Contains('method = "account/usage/read"') $true "official account usage method is used"
Assert-Contains $snapshotSource 'clientInfo = @{ name = "codex-quota-widget"; version = "0.4.0" }' "app-server initialize uses v0.4.0 client version"
Assert-Equal $snapshotSource.Contains('method = "initialized"') $true "app-server initialized notification is sent"
Assert-Equal $snapshotSource.Contains('"--listen"') $false "experimental websocket transport is removed"
Assert-Contains $snapshotSource '$script:CodexProcessCachedPid' "codex process check caches the last matching pid"
Assert-Contains $snapshotSource '$script:TokenCountEventCache' "token-count lookup caches per-file results"
Assert-Contains $snapshotSource '$tailBytes = 262144' "token-count lookup reads file tails progressively"
Assert-Contains $widgetSource 'Start-CodexAppServerBackgroundRefresh' "widget refreshes app-server data in the background"
Assert-Equal $widgetSource.Contains('Update-Widget -ForceProfileRefresh') $false "widget never blocks the UI thread on a forced app-server fetch"

$widgetPath = Join-Path $repoRoot "scripts\Start-CodexQuotaWidget.ps1"
Assert-Equal ([regex]::IsMatch($widgetSource, '\$\w+\.Paint\.Add\(')) $false "widget registers Paint handlers via Add_Paint"
Assert-Equal ([regex]::IsMatch($widgetSource, 'System\.Drawing\.Font\(.*,\s*"?\$?\w*(Regular|Bold|Italic)"')) $false "widget passes FontStyle enum instead of ambiguous string"

$compileProbe = @"
`$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
`$src = Get-Content -Raw -Encoding UTF8 -LiteralPath '$widgetPath'
`$block = [regex]::Match(`$src, "(?s)-TypeDefinition @'(.*?)'@").Groups[1].Value
Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition `$block
[void](New-Object CodexQuotaWidget.RoundedPanel)
[void](New-Object CodexQuotaWidget.PercentBar)
'COMPILE-OK'
"@
$probeFile = Join-Path ([System.IO.Path]::GetTempPath()) "cqw-compile-probe.ps1"
Set-Content -LiteralPath $probeFile -Value $compileProbe -Encoding UTF8
try {
  $probeResult = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $probeFile 2>&1 | Out-String
} finally {
  Remove-Item -LiteralPath $probeFile -Force -ErrorAction SilentlyContinue
}
Assert-Contains $probeResult "COMPILE-OK" "widget custom controls compile under Windows PowerShell Add-Type"

$smokeLog = Join-Path $env:LOCALAPPDATA "CodexQuotaWidget\startup-error.log"
$smokeStderr = Join-Path ([System.IO.Path]::GetTempPath()) "cqw-smoke-stderr.txt"
$smokeStdout = Join-Path ([System.IO.Path]::GetTempPath()) "cqw-smoke-stdout.txt"
$mutexFree = $false
$smokeMutex = New-Object System.Threading.Mutex($false, "Local\CodexQuotaWidget.SingleInstance")
try { $mutexFree = $smokeMutex.WaitOne(0) } catch { $mutexFree = $false }
if ($mutexFree) { $smokeMutex.ReleaseMutex() }
$smokeMutex.Dispose()

if (-not $mutexFree) {
  Write-Output "SKIP: widget starts without errors (another instance is already running)"
} else {
  Remove-Item -LiteralPath $smokeLog -Force -ErrorAction SilentlyContinue
  $smokeProcess = Start-Process powershell.exe `
    -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$widgetPath`"" `
    -RedirectStandardError $smokeStderr -RedirectStandardOutput $smokeStdout -WindowStyle Hidden -PassThru
  try {
    Start-Sleep -Seconds 10
    $smokeErrors = @()
    if (Test-Path -LiteralPath $smokeStderr) {
      $smokeErrors = @(Get-Content -LiteralPath $smokeStderr | Where-Object { $_ -match '所在位置|At line:|FullyQualifiedErrorId' })
    }
    Assert-Equal $smokeErrors.Count 0 "widget starts without PowerShell errors"
    Assert-Equal (Test-Path -LiteralPath $smokeLog) $false "widget startup produces no error log"
  } finally {
    if (-not $smokeProcess.HasExited) {
      try { Stop-Process -Id $smokeProcess.Id -Force -ErrorAction SilentlyContinue } catch {}
    }
    Remove-Item -LiteralPath $smokeStderr, $smokeStdout -Force -ErrorAction SilentlyContinue
  }
}

foreach ($scriptFile in Get-ChildItem -LiteralPath (Join-Path $repoRoot "scripts") -Filter "*.ps1" -File) {
  $bytes = [System.IO.File]::ReadAllBytes($scriptFile.FullName)
  $utf8Text = [System.Text.Encoding]::UTF8.GetString($bytes)
  $containsNonAscii = $utf8Text.ToCharArray() | Where-Object { [int]$_ -gt 127 } | Select-Object -First 1
  if ($null -ne $containsNonAscii) {
    $hasUtf8Bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    Assert-Equal $hasUtf8Bom $true "Windows PowerShell UTF-8 BOM $($scriptFile.Name)"
  }

  $tokens = $null
  $parseErrors = $null
  [void][System.Management.Automation.Language.Parser]::ParseFile(
    $scriptFile.FullName,
    [ref]$tokens,
    [ref]$parseErrors
  )
  Assert-Equal $parseErrors.Count 0 "PowerShell parse $($scriptFile.Name)"
}

Write-Output "All tests passed."
