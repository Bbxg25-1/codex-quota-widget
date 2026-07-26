$script:CodexQuotaLocalizations = [ordered]@{
  "en" = [ordered]@{
    "app.kicker" = "Codex quota"
    "action.refresh" = "Refresh"
    "action.refreshing" = "Refreshing..."
    "action.close" = "Close"
    "status.waiting" = "Waiting for data"
    "status.updated" = "Updated"
    "status.lastRequest" = "Last request"
    "status.streak" = "Current streak"
    "usage.total" = "All-time tokens"
    "usage.today" = "Today"
    "quota.default" = "Quota window"
    "quota.other" = "{0} quota"
    "quota.remaining" = "{0}% left"
    "quota.reset" = "Resets {0}"
    "quota.waitingRecord" = "Waiting for new data"
    "quota.none" = "No quota windows available"
    "quota.fullReset" = "Full reset"
    "quota.availableCount" = "{0} available"
    "quota.account" = "Account quota"
    "tray.show" = "Show quota widget"
    "tray.exit" = "Exit"
    "shortcut.name" = "Codex Quota Widget"
    "shortcut.description" = "View your Codex account usage and quota windows."
    "message.account.no-auth" = "Codex sign-in was not detected. Sign in to Codex in ChatGPT first."
    "message.account.request-failed" = "Could not read Codex account data. Your network may be unavailable or your sign-in may have expired."
    "message.account.no-stats" = "Codex has not returned account usage statistics yet. Refresh again shortly."
    "message.account.default" = "Codex account data is unavailable right now. Refresh again shortly."
    "message.snapshot.no-token-count-found" = "No Codex request record was found. Use Codex once, then refresh."
    "message.snapshot.default" = "Codex is running and waiting for available statistics."
    "message.app-server.codex-not-found" = "Codex was not found. Confirm that Codex is installed."
    "message.app-server.request-failed" = "Could not read quota windows. Your Codex version may not support them or app-server may have failed to start."
    "message.app-server.default" = "Quota windows are unavailable right now. Refresh again shortly."
  }
  "zh-CN" = [ordered]@{
    "app.kicker" = "Codex 额度"
    "action.refresh" = "刷新"
    "action.refreshing" = "正在刷新..."
    "action.close" = "关闭"
    "status.waiting" = "正在等待数据"
    "status.updated" = "已更新"
    "status.lastRequest" = "最后请求"
    "status.streak" = "连续使用 {0} 天"
    "usage.total" = "累计令牌"
    "usage.today" = "今日"
    "quota.default" = "额度窗口"
    "quota.other" = "{0}额度"
    "quota.remaining" = "剩余 {0}%"
    "quota.reset" = "重置于 {0}"
    "quota.waitingRecord" = "等待新记录"
    "quota.none" = "暂无可用额度窗口"
    "quota.fullReset" = "完整重置"
    "quota.availableCount" = "可用 {0} 次"
    "quota.account" = "账户额度"
    "tray.show" = "显示额度窗口"
    "tray.exit" = "退出"
    "shortcut.name" = "Codex 额度窗口"
    "shortcut.description" = "查看 Codex 账户使用情况和额度窗口。"
    "message.account.no-auth" = "未检测到 Codex 登录状态，请先在 ChatGPT 中登录 Codex。"
    "message.account.request-failed" = "读取 Codex 账户数据失败，可能是网络异常或登录已过期。"
    "message.account.no-stats" = "Codex 暂未返回账户使用统计，请稍后刷新。"
    "message.account.default" = "暂时无法读取 Codex 账户数据，请稍后刷新。"
    "message.snapshot.no-token-count-found" = "尚未检测到 Codex 请求记录，使用一次 Codex 后再刷新。"
    "message.snapshot.default" = "Codex 正在运行，正在等待可用统计。"
    "message.app-server.codex-not-found" = "未找到 Codex 程序，请确认 Codex 已安装。"
    "message.app-server.request-failed" = "无法读取额度窗口，可能是 Codex 版本不支持或 app-server 启动失败。"
    "message.app-server.default" = "额度窗口暂不可用，请稍后刷新。"
  }
}

function Resolve-CodexQuotaLanguage {
  param(
    [string]$LanguageOverride = $env:CODEX_QUOTA_LANGUAGE,
    [Globalization.CultureInfo]$UICulture = [Globalization.CultureInfo]::CurrentUICulture
  )

  if (-not [string]::IsNullOrWhiteSpace($LanguageOverride)) {
    switch ($LanguageOverride.Trim().ToLowerInvariant()) {
      "en" { return "en" }
      "zh-cn" { return "zh-CN" }
    }
  }

  if ($null -ne $UICulture -and $UICulture.Name -like "zh*") {
    return "zh-CN"
  }

  return "en"
}

function Get-CodexQuotaResetText {
  param(
    [object]$QuotaWindow,
    [string]$Language = "zh-CN"
  )

  if ($null -ne $QuotaWindow -and $QuotaWindow.isStale) {
    return Get-CodexQuotaText -Key "quota.waitingRecord" -Language $Language
  }

  return (Get-CodexQuotaText -Key "quota.reset" -Language $Language) -f $QuotaWindow.resetsAtLocal
}

function Get-CodexQuotaText {
  param(
    [string]$Key,
    [string]$Language = "zh-CN"
  )

  $currentDictionary = $null
  if ($script:CodexQuotaLocalizations.Contains($Language)) {
    $currentDictionary = $script:CodexQuotaLocalizations[$Language]
  }

  if ($null -ne $currentDictionary -and $currentDictionary.Contains($Key)) {
    return $currentDictionary[$Key]
  }

  $englishDictionary = $script:CodexQuotaLocalizations["en"]
  if ($englishDictionary.Contains($Key)) {
    return $englishDictionary[$Key]
  }

  throw "Unknown Codex quota localization key '$Key'."
}

function Get-CodexQuotaLocalizationKeys {
  param([string]$Language = "zh-CN")

  if ($script:CodexQuotaLocalizations.Contains($Language)) {
    return [string[]]@($script:CodexQuotaLocalizations[$Language].Keys)
  }

  return [string[]]@($script:CodexQuotaLocalizations["en"].Keys)
}

function Get-CodexQuotaWindowLabel {
  param(
    [int]$WindowMinutes,
    [string]$Language = "zh-CN"
  )

  if ($WindowMinutes -le 0) {
    return Get-CodexQuotaText -Key "quota.default" -Language $Language
  }

  if (($WindowMinutes % 1440) -eq 0) {
    $duration = "$([int]($WindowMinutes / 1440))-day"
    if ($Language -eq "zh-CN") {
      $duration = "$([int]($WindowMinutes / 1440))天"
    }
  } elseif (($WindowMinutes % 60) -eq 0) {
    $duration = "$([int]($WindowMinutes / 60))-hour"
    if ($Language -eq "zh-CN") {
      $duration = "$([int]($WindowMinutes / 60))小时"
    }
  } else {
    $duration = "${WindowMinutes}-minute"
    if ($Language -eq "zh-CN") {
      $duration = "${WindowMinutes}分钟"
    }
  }

  $format = Get-CodexQuotaText -Key "quota.other" -Language $Language
  return $format -f $duration
}
