function Get-CodexQuotaProfileMessage {
  param(
    [string]$Status,
    [string]$Language = "zh-CN"
  )

  switch ($Status) {
    "no-auth" { $key = "message.account.no-auth" }
    "request-failed" { $key = "message.account.request-failed" }
    "no-stats" { $key = "message.account.no-stats" }
    default { $key = "message.account.default" }
  }

  return Get-CodexQuotaText -Key $key -Language $Language
}

function Get-CodexQuotaAccountMessage {
  param(
    [string]$Status,
    [string]$Language = "zh-CN"
  )

  switch ($Status) {
    "no-auth" { $key = "message.account.no-auth" }
    "request-failed" { $key = "message.account.request-failed" }
    "no-stats" { $key = "message.account.no-stats" }
    default { $key = "message.account.default" }
  }

  return Get-CodexQuotaText -Key $key -Language $Language
}

function Get-CodexQuotaSnapshotMessage {
  param(
    [string]$Status,
    [string]$Language = "zh-CN"
  )

  switch ($Status) {
    "no-token-count-found" { $key = "message.snapshot.no-token-count-found" }
    default { $key = "message.snapshot.default" }
  }

  return Get-CodexQuotaText -Key $key -Language $Language
}

function Get-CodexQuotaAppServerMessage {
  param(
    [string]$Status,
    [string]$Language = "zh-CN"
  )

  switch ($Status) {
    "codex-not-found" { $key = "message.app-server.codex-not-found" }
    "request-failed" { $key = "message.app-server.request-failed" }
    default { $key = "message.app-server.default" }
  }

  return Get-CodexQuotaText -Key $key -Language $Language
}
