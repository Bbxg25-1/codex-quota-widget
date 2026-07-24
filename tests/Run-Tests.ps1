$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$assetScript = Join-Path $repoRoot "scripts\WidgetAssets.ps1"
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
. $messageScript
. $snapshotScript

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

$requiredFiles = @(
  "README.md",
  "LICENSE",
  "RELEASE_NOTES.md",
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
Assert-Contains $readme "安全与隐私说明" "README security section"
Assert-Contains $readme "三步快速开始" "README quick start"
Assert-Contains $readme "为什么使用 ExecutionPolicy Bypass" "README execution policy explanation"
Assert-Contains $readme "常见问题" "README FAQ"
Assert-Contains $readme "MIT License" "README license"
Assert-Equal $readme.Contains("backend-api/wham/profiles/me") $false "README removes private profile endpoint"
Assert-Contains $readme "account/usage/read" "README documents official account usage method"
Assert-Contains $readme "动态额度窗口" "README documents dynamic quota windows"

$manifest = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot ".codex-plugin\plugin.json") | ConvertFrom-Json
Assert-Equal $manifest.interface.logo "./assets/codex-quota-widget.png" "manifest uses public logo"
Assert-Contains $manifest.version "0.3.0+codex." "manifest v0.3.0 cachebuster"
Assert-Equal $manifest.interface.longDescription.Contains("5 小时和 7 天") $false "manifest removes fixed quota-window promise"

$buildSource = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "scripts\Build-Release.ps1")
Assert-Contains $buildSource '[string]$Version = "0.3.0"' "release builder defaults to v0.3.0"

$widgetSource = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "scripts\Start-CodexQuotaWidget.ps1")
Assert-Equal $widgetSource.Contains('$logoBox') $false "widget has no top logo control"
Assert-Equal $widgetSource.Contains('柔粉模式') $false "widget has no mode badge"
Assert-Equal $widgetSource.Contains("class NativeDrag") $false "widget avoids failed native drag helper"
Assert-Contains $widgetSource "[System.Windows.Forms.Control]::MousePosition" "widget uses screen-coordinate dragging"
Assert-Contains $widgetSource '$script:dragOriginForm' "widget stores drag origin form position"
Assert-Equal ($widgetSource.Contains('$form.Left = $form.Left +') -or $widgetSource.Contains('$form.Top = $form.Top +')) $false "widget avoids incremental scripted drag repositioning"
Assert-Equal $widgetSource.Contains('New-Label "5小时额度"') $false "widget does not hard-code primary window label"
Assert-Equal $widgetSource.Contains('New-Label "7天额度"') $false "widget does not hard-code secondary window label"

$widgetPath = Join-Path $repoRoot "scripts\Start-CodexQuotaWidget.ps1"
$typeBlock = [regex]::Match($widgetSource, "(?s)Add-Type[^@]*@'(.*?)'@").Groups[1].Value
Assert-Equal ([regex]::IsMatch($typeBlock, '\{\s*get;\s*set;\s*\}\s*=')) $false "widget C# avoids C# 6 auto-property initializers"
Assert-Contains $widgetSource "-ReferencedAssemblies System.Drawing, System.Windows.Forms" "widget Add-Type references drawing and forms assemblies"
Assert-Equal ([regex]::IsMatch($widgetSource, '\$\w+\.Paint\.Add\(')) $false "widget registers Paint handlers via Add_Paint"
Assert-Equal ([regex]::IsMatch($widgetSource, 'System\.Drawing\.Font\(.*,\s*"?\$?\w*(Regular|Bold|Italic)"')) $false "widget passes FontStyle enum instead of ambiguous string"

$compileProbe = @"
`$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
`$src = Get-Content -Raw -Encoding UTF8 -LiteralPath '$widgetPath'
`$block = [regex]::Match(`$src, "(?s)Add-Type[^@]*@'(.*?)'@").Groups[1].Value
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
Assert-Contains $widgetSource '$secondaryReset.Left = $secondaryResetDefaultLeft + 20' "reset-credit text has dedicated spacing"

$snapshotSource = Get-Content -Raw -Encoding UTF8 $snapshotScript
Assert-Equal $snapshotSource.Contains("backend-api/wham/profiles/me") $false "private profile endpoint is removed"
Assert-Equal $snapshotSource.Contains('method = "account/usage/read"') $true "official account usage method is used"
Assert-Equal $snapshotSource.Contains('method = "initialized"') $true "app-server initialized notification is sent"
Assert-Equal $snapshotSource.Contains('"--listen"') $false "experimental websocket transport is removed"
Assert-Contains $snapshotSource '$script:CodexProcessCachedPid' "codex process check caches the last matching pid"
Assert-Contains $snapshotSource '$script:TokenCountEventCache' "token-count lookup caches per-file results"
Assert-Contains $snapshotSource '$tailBytes = 262144' "token-count lookup reads file tails progressively"
Assert-Contains $widgetSource 'Start-CodexAppServerBackgroundRefresh' "widget refreshes app-server data in the background"
Assert-Equal $widgetSource.Contains('Update-Widget -ForceProfileRefresh') $false "widget never blocks the UI thread on a forced app-server fetch"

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
