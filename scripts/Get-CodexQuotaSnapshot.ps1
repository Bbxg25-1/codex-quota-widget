param(
  [switch]$Json,
  [switch]$ForceProfileRefresh,
  [string]$CodexHome = (Join-Path $env:USERPROFILE ".codex"),
  [int]$MaxFiles = 24,
  [int]$TailLines = 1200
)

if ($null -eq (Get-Command -Name Get-CodexQuotaWindowLabel -ErrorAction SilentlyContinue)) {
  . (Join-Path $PSScriptRoot "WidgetLocalization.ps1")
}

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
$script:CodexAppServerCache = $null
$script:CodexAppServerCacheAt = [DateTimeOffset]::MinValue
$script:CodexAppServerLastStatus = "not-requested"
$script:CodexProcessCachedPid = $null
$script:CodexProcessCachedResult = $false
$script:CodexProcessCheckedAt = [DateTimeOffset]::MinValue
$script:TokenCountEventCache = @{}

function Test-CodexDesktopProcessRecord {
  param([object]$ProcessRecord)

  if ($null -eq $ProcessRecord -or [int64]$ProcessRecord.MainWindowHandle -eq 0) {
    return $false
  }

  $processName = [string]$ProcessRecord.ProcessName
  if ($processName -ieq "Codex") {
    return $true
  }

  if ($processName -ine "ChatGPT") {
    return $false
  }

  try {
    $path = [string]$ProcessRecord.Path
  } catch {
    return $false
  }

  return -not [string]::IsNullOrWhiteSpace($path) -and $path -like "*OpenAI.Codex_*"
}

function Test-CodexProcess {
  $now = [DateTimeOffset]::Now
  if (($now - $script:CodexProcessCheckedAt).TotalSeconds -lt 2) {
    return $script:CodexProcessCachedResult
  }

  if ($null -ne $script:CodexProcessCachedPid) {
    $cachedProcess = Get-Process -Id $script:CodexProcessCachedPid -ErrorAction SilentlyContinue
    if ($null -ne $cachedProcess -and (Test-CodexDesktopProcessRecord $cachedProcess)) {
      $script:CodexProcessCheckedAt = $now
      $script:CodexProcessCachedResult = $true
      return $true
    }
    $script:CodexProcessCachedPid = $null
  }

  foreach ($process in @(Get-Process -ErrorAction SilentlyContinue)) {
    if (Test-CodexDesktopProcessRecord $process) {
      $script:CodexProcessCachedPid = $process.Id
      $script:CodexProcessCheckedAt = $now
      $script:CodexProcessCachedResult = $true
      return $true
    }
  }

  $script:CodexProcessCheckedAt = $now
  $script:CodexProcessCachedResult = $false
  return $false
}

function ConvertFrom-UnixSeconds {
  param([object]$Value)

  if ($null -eq $Value) {
    return $null
  }

  try {
    $offset = [DateTimeOffset]::FromUnixTimeSeconds([int64]$Value)
    return [System.TimeZoneInfo]::ConvertTime($offset, $script:CodexQuotaDisplayTimeZone).DateTime
  } catch {
    return $null
  }
}

function ConvertTo-CodexQuotaDisplayTime {
  param([object]$Value)

  if ($null -eq $Value) {
    return $null
  }

  try {
    $offset = [DateTimeOffset]::Parse([string]$Value)
    return [System.TimeZoneInfo]::ConvertTime($offset, $script:CodexQuotaDisplayTimeZone).DateTime
  } catch {
    return $null
  }
}

function ConvertTo-CodexQuotaDisplayText {
  param([object]$Value)

  $displayTime = ConvertTo-CodexQuotaDisplayTime $Value
  if ($null -ne $displayTime) {
    return $displayTime.ToString("yyyy-MM-dd HH:mm:ss")
  }

  if ($null -ne $Value) {
    return [string]$Value
  }

  return $null
}

function Get-PercentValue {
  param([object]$Value)

  if ($null -eq $Value) {
    return $null
  }

  try {
    $number = [double]$Value
    if ($number -lt 0) { return 0.0 }
    if ($number -gt 100) { return 100.0 }
    return [Math]::Round($number, 1)
  } catch {
    return $null
  }
}

function Get-LongValue {
  param([object]$Value)

  if ($null -eq $Value) {
    return 0
  }

  try {
    return [int64]$Value
  } catch {
    return 0
  }
}

function New-AccountUsageResult {
  param(
    [string]$Status,
    [string]$Message = $null
  )

  return [pscustomobject]@{
    status = $Status
    source = "codex-app-server"
    message = $Message
    lifetimeTokens = $null
    todayTokens = $null
    todayDate = $null
    peakDailyTokens = $null
    currentStreakDays = $null
    longestStreakDays = $null
    longestRunningTurnSec = $null
    totalThreads = $null
    statsAsOf = $null
    generatedAt = $null
    generatedAtLocal = $null
    dailyUsageBuckets = @()
  }
}

function ConvertFrom-CodexAccountUsageResult {
  param([object]$Result)

  if ($null -eq $Result -or $null -eq $Result.summary) {
    return New-AccountUsageResult -Status "no-stats" -Message "Codex App Server 未返回账户统计"
  }

  $todayDate = [System.TimeZoneInfo]::ConvertTime([DateTimeOffset]::Now, $script:CodexQuotaDisplayTimeZone).ToString("yyyy-MM-dd")
  $todayTokens = [int64]0
  $dailyBuckets = @()
  foreach ($bucket in @($Result.dailyUsageBuckets)) {
    if ($null -eq $bucket) {
      continue
    }

    $bucketDate = [string]$bucket.startDate
    $bucketTokens = Get-LongValue $bucket.tokens
    $dailyBuckets += [pscustomobject]@{
      startDate = $bucketDate
      tokens = $bucketTokens
    }
    if ($bucketDate -eq $todayDate) {
      $todayTokens = $bucketTokens
    }
  }

  $generatedAt = [DateTimeOffset]::Now
  return [pscustomobject]@{
    status = "ok"
    source = "codex-app-server"
    message = $null
    lifetimeTokens = Get-LongValue $Result.summary.lifetimeTokens
    todayTokens = $todayTokens
    todayDate = $todayDate
    peakDailyTokens = Get-LongValue $Result.summary.peakDailyTokens
    currentStreakDays = Get-LongValue $Result.summary.currentStreakDays
    longestStreakDays = Get-LongValue $Result.summary.longestStreakDays
    longestRunningTurnSec = Get-LongValue $Result.summary.longestRunningTurnSec
    totalThreads = $null
    statsAsOf = $generatedAt.ToString("o")
    generatedAt = $generatedAt.ToString("o")
    generatedAtLocal = [System.TimeZoneInfo]::ConvertTime($generatedAt, $script:CodexQuotaDisplayTimeZone).ToString("yyyy-MM-dd HH:mm:ss")
    dailyUsageBuckets = $dailyBuckets
  }
}

function Get-CodexCliPath {
  if (-not [string]::IsNullOrWhiteSpace($env:CODEX_CLI_PATH) -and
      (Test-Path -LiteralPath $env:CODEX_CLI_PATH)) {
    return $env:CODEX_CLI_PATH
  }

  $localBin = Join-Path $env:LOCALAPPDATA "OpenAI\Codex\bin"
  if (Test-Path -LiteralPath $localBin) {
    $candidate = Get-ChildItem -LiteralPath $localBin -Recurse -Filter "codex.exe" -File -ErrorAction SilentlyContinue |
      Sort-Object LastWriteTime -Descending |
      Select-Object -First 1
    if ($null -ne $candidate) {
      return $candidate.FullName
    }
  }

  $programApps = Join-Path $env:ProgramFiles "WindowsApps"
  if (Test-Path -LiteralPath $programApps) {
    $candidate = Get-ChildItem -LiteralPath $programApps -Recurse -Filter "codex.exe" -File -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -like "*OpenAI.Codex*" } |
      Sort-Object LastWriteTime -Descending |
      Select-Object -First 1
    if ($null -ne $candidate) {
      return $candidate.FullName
    }
  }

  return $null
}

function ConvertFrom-CodexRateLimitWindow {
  param(
    [object]$Window,
    [string]$LimitId,
    [string]$LimitName,
    [string]$WindowKind
  )

  if ($null -eq $Window) {
    return $null
  }

  $snapshot = New-RateLimitSnapshot ([pscustomobject]@{
    used_percent = $Window.usedPercent
    window_minutes = $Window.windowDurationMins
    resets_at = $Window.resetsAt
  })
  $label = if (-not [string]::IsNullOrWhiteSpace($LimitName)) {
    $LimitName
  } else {
    Get-CodexQuotaWindowLabel -WindowMinutes ([int]$Window.windowDurationMins)
  }

  return [pscustomobject]@{
    limitId = $LimitId
    limitName = $LimitName
    windowKind = $WindowKind
    label = $label
    usedPercent = $snapshot.usedPercent
    remainingPercent = $snapshot.remainingPercent
    windowMinutes = $snapshot.windowMinutes
    resetsAtUnix = $snapshot.resetsAtUnix
    resetsAtLocal = $snapshot.resetsAtLocal
    isStale = $snapshot.isStale
  }
}

function ConvertFrom-CodexRateLimitsResult {
  param([object]$Result)

  if ($null -eq $Result) {
    return [pscustomobject]@{
      status = "no-stats"
      source = "codex-app-server"
      planType = $null
      quotaWindows = @()
      rateLimits = $null
      resetCredits = [pscustomobject]@{ availableCount = 0; credits = @() }
      rateLimitReachedType = $null
    }
  }

  $limitBuckets = @()
  if ($null -ne $Result.rateLimitsByLimitId) {
    foreach ($property in @($Result.rateLimitsByLimitId.PSObject.Properties)) {
      if ($null -ne $property.Value) {
        $limitBuckets += $property.Value
      }
    }
  }
  if ($limitBuckets.Count -eq 0 -and $null -ne $Result.rateLimits) {
    $limitBuckets += $Result.rateLimits
  }

  $quotaWindows = @()
  foreach ($bucket in $limitBuckets) {
    $quotaWindows += @(ConvertFrom-CodexRateLimitWindow -Window $bucket.primary -LimitId ([string]$bucket.limitId) -LimitName ([string]$bucket.limitName) -WindowKind "primary")
    $quotaWindows += @(ConvertFrom-CodexRateLimitWindow -Window $bucket.secondary -LimitId ([string]$bucket.limitId) -LimitName ([string]$bucket.limitName) -WindowKind "secondary")
  }
  $quotaWindows = @($quotaWindows | Where-Object { $null -ne $_ })

  $firstBucket = if ($limitBuckets.Count -gt 0) { $limitBuckets[0] } else { $null }
  $primary = if ($quotaWindows.Count -gt 0) { $quotaWindows[0] } else { $null }
  $secondary = if ($quotaWindows.Count -gt 1) { $quotaWindows[1] } else { $null }
  $resetCredits = [pscustomobject]@{
    availableCount = Get-LongValue $Result.rateLimitResetCredits.availableCount
    credits = @($Result.rateLimitResetCredits.credits)
  }

  return [pscustomobject]@{
    status = if ($quotaWindows.Count -gt 0) { "ok" } else { "no-stats" }
    source = "codex-app-server"
    planType = if ($null -ne $firstBucket) { $firstBucket.planType } else { $Result.rateLimits.planType }
    quotaWindows = $quotaWindows
    rateLimits = if ($null -ne $firstBucket) {
      [pscustomobject]@{
        limitId = $firstBucket.limitId
        primary = $primary
        secondary = $secondary
        credits = $firstBucket.credits
      }
    } else {
      $null
    }
    resetCredits = $resetCredits
    rateLimitReachedType = $Result.rateLimitReachedType
  }
}

function Write-CodexAppServerMessage {
  param(
    [System.IO.StreamWriter]$Writer,
    [object]$Payload
  )

  $Writer.WriteLine(($Payload | ConvertTo-Json -Depth 12 -Compress))
  $Writer.Flush()
}

function Read-CodexAppServerMessage {
  param(
    [System.Diagnostics.Process]$Process,
    [int]$TimeoutMilliseconds
  )

  $readTask = $Process.StandardOutput.ReadLineAsync()
  if (-not $readTask.Wait([Math]::Max(1, $TimeoutMilliseconds))) {
    throw "Codex App Server response timed out"
  }
  $line = $readTask.Result
  if ($null -eq $line) {
    throw "Codex App Server closed its output stream"
  }
  if ([string]::IsNullOrWhiteSpace($line)) {
    return $null
  }
  return $line | ConvertFrom-Json -ErrorAction Stop
}

function Get-CodexAppServerSnapshot {
  param(
    [int]$CacheSeconds = 600,
    [switch]$ForceRefresh
  )

  $now = [DateTimeOffset]::Now
  if (-not $ForceRefresh) {
    if ($null -ne $script:CodexAppServerCache) {
      $script:CodexAppServerLastStatus = $script:CodexAppServerCache.status
      return $script:CodexAppServerCache
    }
    $script:CodexAppServerLastStatus = "not-requested"
    return $null
  }

  $codexCli = Get-CodexCliPath
  if ([string]::IsNullOrWhiteSpace($codexCli)) {
    $script:CodexAppServerLastStatus = "codex-not-found"
    return $script:CodexAppServerCache
  }

  $process = $null
  try {
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = $codexCli
    $startInfo.Arguments = "app-server"
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardInput = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.CreateNoWindow = $true
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $startInfo
    if (-not $process.Start()) {
      throw "Codex App Server failed to start"
    }

    Write-CodexAppServerMessage -Writer $process.StandardInput -Payload @{
      id = 1
      method = "initialize"
      params = @{
        clientInfo = @{ name = "codex-quota-widget"; version = "0.4.0" }
        capabilities = $null
      }
    }

    $deadline = [DateTimeOffset]::Now.AddSeconds(20)
    $initialized = $false
    while (-not $initialized) {
      $remaining = [int][Math]::Max(1, ($deadline - [DateTimeOffset]::Now).TotalMilliseconds)
      $message = Read-CodexAppServerMessage -Process $process -TimeoutMilliseconds $remaining
      if ($null -ne $message -and $message.id -eq 1) {
        if ($null -ne $message.error) {
          throw [string]$message.error.message
        }
        $initialized = $true
      }
    }

    Write-CodexAppServerMessage -Writer $process.StandardInput -Payload @{
      method = "initialized"
      params = @{}
    }
    Write-CodexAppServerMessage -Writer $process.StandardInput -Payload @{
      id = 2
      method = "account/usage/read"
    }
    Write-CodexAppServerMessage -Writer $process.StandardInput -Payload @{
      id = 3
      method = "account/rateLimits/read"
    }

    $usageResponse = $null
    $rateLimitsResponse = $null
    while ($null -eq $usageResponse -or $null -eq $rateLimitsResponse) {
      $remaining = [int][Math]::Max(1, ($deadline - [DateTimeOffset]::Now).TotalMilliseconds)
      $message = Read-CodexAppServerMessage -Process $process -TimeoutMilliseconds $remaining
      if ($null -eq $message) {
        continue
      }
      if ($message.id -eq 2) {
        $usageResponse = $message
      } elseif ($message.id -eq 3) {
        $rateLimitsResponse = $message
      }
    }

    $accountUsage = if ($null -ne $usageResponse.result) {
      ConvertFrom-CodexAccountUsageResult -Result $usageResponse.result
    } else {
      New-AccountUsageResult -Status "request-failed" -Message ([string]$usageResponse.error.message)
    }
    $rateLimits = if ($null -ne $rateLimitsResponse.result) {
      ConvertFrom-CodexRateLimitsResult -Result $rateLimitsResponse.result
    } else {
      ConvertFrom-CodexRateLimitsResult -Result $null
    }

    $result = [pscustomobject]@{
      status = if ($accountUsage.status -eq "ok" -or $rateLimits.status -eq "ok") { "ok" } else { "request-failed" }
      accountUsage = $accountUsage
      rateLimits = $rateLimits
    }
    $script:CodexAppServerCache = $result
    $script:CodexAppServerCacheAt = $now
    $script:CodexAppServerLastStatus = $result.status
    return $result
  } catch {
    $script:CodexAppServerLastStatus = "request-failed"
    if ($null -ne $script:CodexAppServerCache) {
      return $script:CodexAppServerCache
    }
    return [pscustomobject]@{
      status = "request-failed"
      accountUsage = New-AccountUsageResult -Status "request-failed" -Message $_.Exception.Message
      rateLimits = ConvertFrom-CodexRateLimitsResult -Result $null
    }
  } finally {
    if ($null -ne $process) {
      try { $process.StandardInput.Close() } catch {}
      if (-not $process.HasExited) {
        try { $process.Kill() } catch {}
      }
      $process.Dispose()
    }
  }
}

function Test-CodexQuotaResetIsStale {
  param(
    [object]$ResetUnixSeconds,
    [DateTimeOffset]$Now = [DateTimeOffset]::UtcNow
  )

  if ($null -eq $ResetUnixSeconds) {
    return $false
  }

  try {
    $resetInstant = [DateTimeOffset]::FromUnixTimeSeconds([int64]$ResetUnixSeconds)
  } catch {
    return $false
  }

  return $resetInstant -lt $Now.ToUniversalTime()
}

function New-RateLimitSnapshot {
  param(
    [object]$Limit,
    [DateTimeOffset]$Now = [DateTimeOffset]::UtcNow
  )

  if ($null -eq $Limit) {
    return $null
  }

  $used = Get-PercentValue $Limit.used_percent
  $remaining = $null
  if ($null -ne $used) {
    $remaining = [Math]::Round((100.0 - $used), 1)
  }

  $resetLocal = ConvertFrom-UnixSeconds $Limit.resets_at
  $resetText = $null
  $isStale = Test-CodexQuotaResetIsStale -ResetUnixSeconds $Limit.resets_at -Now $Now
  if ($null -ne $resetLocal -and -not $isStale) {
    $resetText = $resetLocal.ToString("yyyy-MM-dd HH:mm")
  }

  return [pscustomobject]@{
    label = Get-CodexQuotaWindowLabel -WindowMinutes ([int]$Limit.window_minutes)
    usedPercent = $used
    remainingPercent = $remaining
    windowMinutes = $Limit.window_minutes
    resetsAtUnix = $Limit.resets_at
    resetsAtLocal = $resetText
    isStale = $isStale
  }
}

function Get-LastTokenCountEventInFile {
  param(
    [string]$FilePath,
    [int]$TailLines
  )

  $maxBytes = [Math]::Max(65536, $TailLines * 4096)
  $tailBytes = 262144

  while ($true) {
    try {
      $stream = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    } catch {
      return $null
    }

    try {
      $bytesToRead = [int][Math]::Min($stream.Length, [Math]::Min($tailBytes, $maxBytes))
      if ($bytesToRead -le 0) {
        return $null
      }
      $coveredWholeFile = $bytesToRead -ge $stream.Length

      $buffer = New-Object byte[] $bytesToRead
      [void]$stream.Seek(-1 * $bytesToRead, [System.IO.SeekOrigin]::End)
      [void]$stream.Read($buffer, 0, $bytesToRead)
      $text = [System.Text.Encoding]::UTF8.GetString($buffer)
    } finally {
      $stream.Dispose()
    }

    $lines = @($text -split "`r?`n")

    for ($index = $lines.Count - 1; $index -ge 0; $index--) {
      $line = $lines[$index]
      if (-not $line -or $line.IndexOf('"token_count"') -lt 0) {
        continue
      }

      try {
        $event = $line | ConvertFrom-Json -ErrorAction Stop
      } catch {
        continue
      }

      if ($event.type -eq "event_msg" -and $event.payload.type -eq "token_count") {
        return $event
      }
    }

    if ($coveredWholeFile -or $bytesToRead -ge $maxBytes) {
      return $null
    }
    $tailBytes = $tailBytes * 4
  }
}

function Get-LatestTokenCountEvent {
  param(
    [string]$SessionsRoot,
    [int]$MaxFiles,
    [int]$TailLines
  )

  if (-not (Test-Path -LiteralPath $SessionsRoot)) {
    return $null
  }

  $files = Get-ChildItem -LiteralPath $SessionsRoot -Recurse -Filter "*.jsonl" -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First $MaxFiles

  foreach ($file in $files) {
    $event = Get-CachedLastTokenCountEvent -File $file -TailLines $TailLines
    if ($null -ne $event) {
      return [pscustomobject]@{
        file = $file.FullName
        event = $event
      }
    }
  }

  return $null
}

function Get-CachedLastTokenCountEvent {
  param(
    [System.IO.FileInfo]$File,
    [int]$TailLines
  )

  $cached = $script:TokenCountEventCache[$File.FullName]
  if ($null -ne $cached -and $cached.LastWriteTimeUtc -eq $File.LastWriteTimeUtc -and $cached.Length -eq $File.Length) {
    return $cached.Event
  }

  $event = Get-LastTokenCountEventInFile -FilePath $File.FullName -TailLines $TailLines
  $script:TokenCountEventCache[$File.FullName] = @{
    LastWriteTimeUtc = $File.LastWriteTimeUtc
    Length = $File.Length
    Event = $event
  }
  return $event
}

function Get-LocalTokenTotals {
  param(
    [string]$SessionsRoot,
    [int]$TailLines
  )

  if (-not (Test-Path -LiteralPath $SessionsRoot)) {
    return [pscustomobject]@{
      sessionCount = 0
      inputTokens = 0
      cachedInputTokens = 0
      outputTokens = 0
      reasoningOutputTokens = 0
      totalTokens = 0
    }
  }

  $sessionCount = 0
  $inputTokens = [int64]0
  $cachedInputTokens = [int64]0
  $outputTokens = [int64]0
  $reasoningOutputTokens = [int64]0
  $totalTokens = [int64]0

  $files = Get-ChildItem -LiteralPath $SessionsRoot -Recurse -Filter "*.jsonl" -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending
  foreach ($file in $files) {
    $event = Get-CachedLastTokenCountEvent -File $file -TailLines $TailLines
    if ($null -eq $event) {
      continue
    }

    $usage = $event.payload.info.total_token_usage
    if ($null -eq $usage) {
      continue
    }

    $sessionCount += 1
    $inputTokens += Get-LongValue $usage.input_tokens
    $cachedInputTokens += Get-LongValue $usage.cached_input_tokens
    $outputTokens += Get-LongValue $usage.output_tokens
    $reasoningOutputTokens += Get-LongValue $usage.reasoning_output_tokens
    $totalTokens += Get-LongValue $usage.total_tokens
  }

  return [pscustomobject]@{
    sessionCount = $sessionCount
    inputTokens = $inputTokens
    cachedInputTokens = $cachedInputTokens
    outputTokens = $outputTokens
    reasoningOutputTokens = $reasoningOutputTokens
    totalTokens = $totalTokens
  }
}

function Get-TodayTokenTotals {
  param([string]$SessionsRoot)

  if (-not (Test-Path -LiteralPath $SessionsRoot)) {
    return [pscustomobject]@{
      eventCount = 0
      totalTokens = 0
      inputTokens = 0
      cachedInputTokens = 0
      outputTokens = 0
      reasoningOutputTokens = 0
    }
  }

  $today = [System.TimeZoneInfo]::ConvertTime([DateTimeOffset]::Now, $script:CodexQuotaDisplayTimeZone).Date
  $eventCount = 0
  $inputTokens = [int64]0
  $cachedInputTokens = [int64]0
  $outputTokens = [int64]0
  $reasoningOutputTokens = [int64]0
  $totalTokens = [int64]0

  $files = Get-ChildItem -LiteralPath $SessionsRoot -Recurse -Filter "*.jsonl" -File -ErrorAction SilentlyContinue |
    Where-Object { [System.TimeZoneInfo]::ConvertTime([DateTimeOffset]$_.LastWriteTime, $script:CodexQuotaDisplayTimeZone).Date -ge $today }
  foreach ($file in $files) {
    try {
      $stream = [System.IO.File]::Open($file.FullName, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
      $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::UTF8)
    } catch {
      continue
    }

    try {
      while (($line = $reader.ReadLine()) -ne $null) {
        if (-not $line -or $line.IndexOf('"token_count"') -lt 0) {
          continue
        }

        try {
          $event = $line | ConvertFrom-Json -ErrorAction Stop
        } catch {
          continue
        }

        if ($event.type -ne "event_msg" -or $event.payload.type -ne "token_count") {
          continue
        }

        $eventTime = ConvertTo-CodexQuotaDisplayTime $event.timestamp
        if ($null -eq $eventTime -or $eventTime.Date -ne $today) {
          continue
        }

        $usage = $event.payload.info.last_token_usage
        if ($null -eq $usage) {
          continue
        }

        $eventCount += 1
        $inputTokens += Get-LongValue $usage.input_tokens
        $cachedInputTokens += Get-LongValue $usage.cached_input_tokens
        $outputTokens += Get-LongValue $usage.output_tokens
        $reasoningOutputTokens += Get-LongValue $usage.reasoning_output_tokens
        $totalTokens += Get-LongValue $usage.total_tokens
      }
    } finally {
      $reader.Dispose()
      $stream.Dispose()
    }
  }

  return [pscustomobject]@{
    eventCount = $eventCount
    totalTokens = $totalTokens
    inputTokens = $inputTokens
    cachedInputTokens = $cachedInputTokens
    outputTokens = $outputTokens
    reasoningOutputTokens = $reasoningOutputTokens
  }
}

function Get-CodexQuotaSnapshot {
  param(
    [string]$CodexHome = (Join-Path $env:USERPROFILE ".codex"),
    [int]$MaxFiles = 24,
    [int]$TailLines = 1200,
    [int]$TotalTailLines = 200,
    [switch]$ForceProfileRefresh
  )

  $sessionsRoot = Join-Path $CodexHome "sessions"
  $latest = Get-LatestTokenCountEvent -SessionsRoot $sessionsRoot -MaxFiles $MaxFiles -TailLines $TailLines
  $appServerSnapshot = Get-CodexAppServerSnapshot -ForceRefresh:$ForceProfileRefresh
  $profileUsage = if ($null -ne $appServerSnapshot) {
    $appServerSnapshot.accountUsage
  } else {
    New-AccountUsageResult -Status "not-requested" -Message "等待刷新 Codex 账户统计"
  }
  $appServerRateLimitResult = if ($null -ne $appServerSnapshot) { $appServerSnapshot.rateLimits } else { $null }
  $hasProfileUsage = $profileUsage.status -eq "ok"
  $localTotals = $null
  $todayTotals = $null
  if ($hasProfileUsage) {
    $todayTotals = [pscustomobject]@{
      eventCount = $null
      totalTokens = $profileUsage.todayTokens
      inputTokens = $null
      cachedInputTokens = $null
      outputTokens = $null
      reasoningOutputTokens = $null
      source = "codex-app-server"
    }
  } elseif ($script:CodexAppServerLastStatus -ne "not-requested") {
    $localTotals = Get-LocalTokenTotals -SessionsRoot $sessionsRoot -TailLines $TotalTailLines
    $todayTotals = Get-TodayTokenTotals -SessionsRoot $sessionsRoot
  } else {
    # 账户数据尚未请求（后台握手进行中）：先显示占位，避免在 UI 线程上做全量会话扫描
    $todayTotals = [pscustomobject]@{
      eventCount = $null
      totalTokens = $null
      inputTokens = $null
      cachedInputTokens = $null
      outputTokens = $null
      reasoningOutputTokens = $null
      source = "pending"
    }
  }
  $running = Test-CodexProcess

  if ($null -eq $latest) {
    return [pscustomobject]@{
      codexRunning = $running
      status = if ($hasProfileUsage) { "ok" } else { "no-token-count-found" }
      sourceFile = $null
      timestamp = $profileUsage.generatedAtLocal
      appServerStatus = $script:CodexAppServerLastStatus
      rateLimitSource = if ($null -ne $appServerRateLimitResult) { $appServerRateLimitResult.source } else { $null }
      rateLimits = if ($null -ne $appServerRateLimitResult) { $appServerRateLimitResult.rateLimits } else { $null }
      quotaWindows = if ($null -ne $appServerRateLimitResult) { @($appServerRateLimitResult.quotaWindows) } else { @() }
      resetCredits = if ($null -ne $appServerRateLimitResult) { $appServerRateLimitResult.resetCredits } else { $null }
      planType = if ($null -ne $appServerRateLimitResult) { $appServerRateLimitResult.planType } else { $null }
      tokenUsage = $null
      profileUsage = $profileUsage
      localTotals = $localTotals
      todayUsage = $todayTotals
    }
  }

  $event = $latest.event
  $timestampLocal = $null
  try {
    $timestampLocal = ConvertTo-CodexQuotaDisplayText $event.timestamp
    if ($null -eq $timestampLocal) {
      throw "Cannot parse timestamp"
    }
  } catch {
    $timestampLocal = $event.timestamp
  }

  if ($hasProfileUsage -and $null -ne $profileUsage.generatedAtLocal) {
    $timestampLocal = $profileUsage.generatedAtLocal
  }

  $rateLimitSource = "local-token-count"
  $rateLimits = [pscustomobject]@{
    limitId = $event.payload.rate_limits.limit_id
    primary = New-RateLimitSnapshot $event.payload.rate_limits.primary
    secondary = New-RateLimitSnapshot $event.payload.rate_limits.secondary
    credits = $event.payload.rate_limits.credits
  }
  $quotaWindows = @()
  if ($null -ne $rateLimits.primary) { $quotaWindows += $rateLimits.primary }
  if ($null -ne $rateLimits.secondary) { $quotaWindows += $rateLimits.secondary }
  $resetCredits = $null
  $planType = $null
  $rateLimitReachedType = $event.payload.rate_limits.rate_limit_reached_type
  if ($null -ne $appServerRateLimitResult -and $appServerRateLimitResult.status -eq "ok") {
    $rateLimitSource = $appServerRateLimitResult.source
    $rateLimits = $appServerRateLimitResult.rateLimits
    $quotaWindows = @($appServerRateLimitResult.quotaWindows)
    $resetCredits = $appServerRateLimitResult.resetCredits
    $planType = $appServerRateLimitResult.planType
    $rateLimitReachedType = $appServerRateLimitResult.rateLimitReachedType
  }

  return [pscustomobject]@{
    codexRunning = $running
    status = "ok"
    sourceFile = $latest.file
    timestamp = $timestampLocal
    appServerStatus = $script:CodexAppServerLastStatus
    rateLimitReachedType = $rateLimitReachedType
    rateLimitSource = $rateLimitSource
    rateLimits = $rateLimits
    quotaWindows = $quotaWindows
    resetCredits = $resetCredits
    planType = $planType
    tokenUsage = [pscustomobject]@{
      total = $event.payload.info.total_token_usage
      last = $event.payload.info.last_token_usage
      modelContextWindow = $event.payload.info.model_context_window
    }
    profileUsage = $profileUsage
    localTotals = $localTotals
    todayUsage = $todayTotals
  }
}

if ($MyInvocation.InvocationName -ne ".") {
  $snapshot = Get-CodexQuotaSnapshot -CodexHome $CodexHome -MaxFiles $MaxFiles -TailLines $TailLines -ForceProfileRefresh:$ForceProfileRefresh

  if ($Json) {
    $snapshot | ConvertTo-Json -Depth 12
  } else {
    "Codex 是否运行：$($snapshot.codexRunning)"
    "状态：$($snapshot.status)"
    "账户统计更新时间：$($snapshot.timestamp)"
    if ($null -ne $snapshot.profileUsage -and $snapshot.profileUsage.status -eq "ok") {
      "总 Token 使用量：$($snapshot.profileUsage.lifetimeTokens)"
    }
    "今日使用 Token：$($snapshot.todayUsage.totalTokens)"
    foreach ($window in @($snapshot.quotaWindows)) {
      "$($window.label)：剩余 $($window.remainingPercent)%，重置时间 $($window.resetsAtLocal)"
    }
    if ($null -ne $snapshot.resetCredits -and $snapshot.resetCredits.availableCount -gt 0) {
      "可用完整重置：$($snapshot.resetCredits.availableCount) 次"
    }
  }
}
