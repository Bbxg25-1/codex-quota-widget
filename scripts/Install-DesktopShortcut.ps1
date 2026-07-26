param(
  [string]$ShortcutName = "Codex额度查看小窗口.lnk"
)

$scriptPath = Join-Path $PSScriptRoot "Start-CodexQuotaWidget.ps1"
$pluginRoot = Split-Path -Parent $PSScriptRoot
$assetsRoot = Join-Path $pluginRoot "assets"
. (Join-Path $PSScriptRoot "WidgetLocalization.ps1")
. (Join-Path $PSScriptRoot "WidgetAssets.ps1")
$language = Resolve-CodexQuotaLanguage
if (-not $PSBoundParameters.ContainsKey("ShortcutName")) {
  $ShortcutName = "$(Get-CodexQuotaText -Key "shortcut.name" -Language $language).lnk"
}

$iconPath = Get-CodexQuotaAssetPath `
  -BundledAssetsRoot $assetsRoot `
  -PrivateFileNames @("icon.ico") `
  -BundledFileNames @("codex-quota-widget.ico")
$desktop = [Environment]::GetFolderPath("Desktop")
$shortcutPath = Join-Path $desktop $ShortcutName
foreach ($defaultShortcutName in @(
  "$(Get-CodexQuotaText -Key "shortcut.name" -Language "en").lnk",
  "$(Get-CodexQuotaText -Key "shortcut.name" -Language "zh-CN").lnk",
  "Codex额度查看小窗口.lnk"
) | Select-Object -Unique) {
  $defaultShortcutPath = Join-Path $desktop $defaultShortcutName
  if ($defaultShortcutPath -ne $shortcutPath -and (Test-Path -LiteralPath $defaultShortcutPath)) {
    Remove-Item -LiteralPath $defaultShortcutPath -Force
  }
}

$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = "powershell.exe"
$shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptPath`""
$shortcut.WorkingDirectory = $PSScriptRoot
$shortcut.WindowStyle = 7
$shortcut.Description = Get-CodexQuotaText -Key "shortcut.description" -Language $language
if (Test-Path -LiteralPath $iconPath) {
  $shortcut.IconLocation = $iconPath
}
$shortcut.Save()

Write-Output "Created shortcut: $shortcutPath"
