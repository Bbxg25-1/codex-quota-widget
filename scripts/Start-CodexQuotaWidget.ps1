param(
  [string]$CodexHome = (Join-Path $env:USERPROFILE ".codex"),
  [int]$RefreshSeconds = 5
)

$snapshotScript = Join-Path $PSScriptRoot "Get-CodexQuotaSnapshot.ps1"
$assetScript = Join-Path $PSScriptRoot "WidgetAssets.ps1"
$localizationScript = Join-Path $PSScriptRoot "WidgetLocalization.ps1"
$messageScript = Join-Path $PSScriptRoot "WidgetMessages.ps1"
. $localizationScript
. $snapshotScript
. $assetScript
. $messageScript
$script:CodexQuotaLanguage = Resolve-CodexQuotaLanguage

$script:SingleInstanceMutexName = "Local\CodexQuotaWidget.SingleInstance"
$script:ShowEventName = "Local\CodexQuotaWidget.ShowWindow"
$script:SingleInstanceMutex = $null
$script:ShowEvent = $null
$script:IsSingleInstanceOwner = $false

$createdNew = $false
$script:SingleInstanceMutex = New-Object System.Threading.Mutex($true, $script:SingleInstanceMutexName, [ref]$createdNew)
if (-not $createdNew) {
  try {
    $existingEvent = [System.Threading.EventWaitHandle]::OpenExisting($script:ShowEventName)
    [void]$existingEvent.Set()
    $existingEvent.Dispose()
  } catch {
  }
  return
}

$script:IsSingleInstanceOwner = $true
$script:ShowEvent = New-Object System.Threading.EventWaitHandle($false, [System.Threading.EventResetMode]::AutoReset, $script:ShowEventName)

$script:StartupLogPath = Join-Path $env:LOCALAPPDATA "CodexQuotaWidget\startup-error.log"

function Write-CodexQuotaStartupLog {
  param([string]$Message)

  try {
    $logDir = Split-Path -Parent $script:StartupLogPath
    if (-not (Test-Path -LiteralPath $logDir)) {
      [void](New-Item -ItemType Directory -Path $logDir -Force)
    }
    $stamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    Add-Content -LiteralPath $script:StartupLogPath -Value "[$stamp] $Message" -Encoding UTF8
  } catch {
  }
}

function Close-CodexQuotaStartupFailure {
  param([string]$Message)

  Write-CodexQuotaStartupLog $Message
  try {
    [void][System.Windows.Forms.MessageBox]::Show(
      "Codex 额度小窗启动失败。`n`n$Message`n`n详细日志：$script:StartupLogPath",
      "Codex 额度小窗",
      [System.Windows.Forms.MessageBoxButtons]::OK,
      [System.Windows.Forms.MessageBoxIcon]::Error
    )
  } catch {
  }
  if ($script:IsSingleInstanceOwner -and $null -ne $script:SingleInstanceMutex) {
    try { $script:SingleInstanceMutex.ReleaseMutex() } catch {}
    $script:SingleInstanceMutex.Dispose()
  }
  if ($null -ne $script:ShowEvent) {
    $script:ShowEvent.Dispose()
  }
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

try {
  Add-Type -ReferencedAssemblies @("System.Windows.Forms", "System.Drawing") -ErrorAction Stop -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace CodexQuotaWidget {
  public class RoundedPanel : Panel {
    public int Radius { get; set; }
    public Color FillColor { get; set; }
    public Color StrokeColor { get; set; }
    public int StrokeWidth { get; set; }

    public RoundedPanel() {
      this.Radius = 16;
      this.FillColor = Color.White;
      this.StrokeColor = Color.FromArgb(230, 224, 216);
      this.StrokeWidth = 1;
      this.SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.SupportsTransparentBackColor, true);
      this.DoubleBuffered = true;
      this.BackColor = Color.Transparent;
      this.UpdateStyles();
    }

    protected override void OnPaint(PaintEventArgs e) {
      base.OnPaint(e);
      e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
      Rectangle rect = new Rectangle(0, 0, this.Width - 1, this.Height - 1);
      using (GraphicsPath path = RoundRect(rect, this.Radius))
      using (SolidBrush fill = new SolidBrush(this.FillColor))
      using (Pen stroke = new Pen(this.StrokeColor, this.StrokeWidth)) {
        e.Graphics.FillPath(fill, path);
        e.Graphics.DrawPath(stroke, path);
      }
    }

    private static GraphicsPath RoundRect(Rectangle bounds, int radius) {
      int diameter = radius * 2;
      GraphicsPath path = new GraphicsPath();
      path.AddArc(bounds.X, bounds.Y, diameter, diameter, 180, 90);
      path.AddArc(bounds.Right - diameter, bounds.Y, diameter, diameter, 270, 90);
      path.AddArc(bounds.Right - diameter, bounds.Bottom - diameter, diameter, diameter, 0, 90);
      path.AddArc(bounds.X, bounds.Bottom - diameter, diameter, diameter, 90, 90);
      path.CloseFigure();
      return path;
    }
  }

  public class PercentBar : Control {
    private double percent = 0;
    public double Percent {
      get { return percent; }
      set {
        percent = Math.Max(0, Math.Min(100, value));
        this.Invalidate();
      }
    }

    public Color TrackColor { get; set; }
    public Color FillColor { get; set; }
    public Color GlowColor { get; set; }
    public int Radius { get; set; }

    public PercentBar() {
      this.TrackColor = Color.FromArgb(235, 230, 224);
      this.FillColor = Color.FromArgb(47, 93, 80);
      this.GlowColor = Color.FromArgb(247, 168, 200);
      this.Radius = 7;
      this.SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.SupportsTransparentBackColor, true);
      this.DoubleBuffered = true;
      this.Height = 14;
      this.UpdateStyles();
    }

    protected override void OnPaint(PaintEventArgs e) {
      base.OnPaint(e);
      e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
      Rectangle track = new Rectangle(0, 0, this.Width - 1, this.Height - 1);
      using (GraphicsPath trackPath = RoundRect(track, this.Radius))
      using (SolidBrush trackBrush = new SolidBrush(this.TrackColor)) {
        e.Graphics.FillPath(trackBrush, trackPath);
      }

      int fillWidth = (int)Math.Round((this.Width - 1) * (this.Percent / 100.0));
      if (fillWidth > 0) {
        Rectangle fill = new Rectangle(0, 0, Math.Max(fillWidth, this.Height), this.Height - 1);
        using (GraphicsPath fillPath = RoundRect(fill, this.Radius))
        using (LinearGradientBrush brush = new LinearGradientBrush(fill, this.FillColor, this.GlowColor, LinearGradientMode.Horizontal)) {
          e.Graphics.FillPath(brush, fillPath);
        }
      }
    }

    private static GraphicsPath RoundRect(Rectangle bounds, int radius) {
      int diameter = radius * 2;
      GraphicsPath path = new GraphicsPath();
      path.AddArc(bounds.X, bounds.Y, diameter, diameter, 180, 90);
      path.AddArc(bounds.Right - diameter, bounds.Y, diameter, diameter, 270, 90);
      path.AddArc(bounds.Right - diameter, bounds.Bottom - diameter, diameter, diameter, 0, 90);
      path.AddArc(bounds.X, bounds.Bottom - diameter, diameter, diameter, 90, 90);
      path.CloseFigure();
      return path;
    }
  }

}
'@
} catch {
  Close-CodexQuotaStartupFailure "自定义控件编译失败：$($_.Exception.Message)"
  return
}

$colors = @{
  Shell = [System.Drawing.Color]::FromArgb(255, 246, 250)
  Card = [System.Drawing.Color]::FromArgb(255, 253, 250)
  CardSoft = [System.Drawing.Color]::FromArgb(255, 248, 252)
  Border = [System.Drawing.Color]::FromArgb(239, 213, 226)
  Ink = [System.Drawing.Color]::FromArgb(31, 35, 33)
  Muted = [System.Drawing.Color]::FromArgb(105, 112, 108)
  SoftMuted = [System.Drawing.Color]::FromArgb(139, 128, 133)
  CodexGreen = [System.Drawing.Color]::FromArgb(47, 93, 80)
  AccentPink = [System.Drawing.Color]::FromArgb(247, 168, 200)
  AccentLavender = [System.Drawing.Color]::FromArgb(176, 166, 245)
  Warm = [System.Drawing.Color]::FromArgb(244, 176, 112)
  Alert = [System.Drawing.Color]::FromArgb(219, 95, 104)
  Track = [System.Drawing.Color]::FromArgb(236, 230, 224)
}

$script:CodexQuotaFontName = if ($script:CodexQuotaLanguage -eq "zh-CN") { "Microsoft YaHei UI" } else { "Segoe UI" }
try {
  [void](New-Object System.Drawing.FontFamily($script:CodexQuotaFontName))
} catch {
  $script:CodexQuotaFontName = "Segoe UI"
}

$pluginRoot = Split-Path -Parent $PSScriptRoot
$assetsRoot = Join-Path $pluginRoot "assets"
$privateAssetsRoot = Get-CodexQuotaPrivateAssetsRoot
$characterPath = Get-CodexQuotaAssetPath `
  -PrivateAssetsRoot $privateAssetsRoot `
  -BundledAssetsRoot $assetsRoot `
  -PrivateFileNames @("character-card.png", "character.png") `
  -BundledFileNames @()
$headshotIconPath = Get-CodexQuotaAssetPath `
  -PrivateAssetsRoot $privateAssetsRoot `
  -BundledAssetsRoot $assetsRoot `
  -PrivateFileNames @("icon.ico") `
  -BundledFileNames @("codex-quota-widget.ico")
$layoutOffsetX = 132
$script:backdropBox = $null
$script:ManualHidden = $false
$script:WidgetIconIsCustom = $false
$script:Refreshing = $false
$script:DraggingWindow = $false

function Format-Number {
  param([object]$Value)
  if ($null -eq $Value) { return "-" }
  try { return "{0:N0}" -f [double]$Value } catch { return "$Value" }
}

function Percent-Or-Zero {
  param([object]$Value)
  if ($null -eq $Value) { return 0.0 }
  try { return [double]$Value } catch { return 0.0 }
}

function Set-BarPalette {
  param(
    [CodexQuotaWidget.PercentBar]$Bar,
    [object]$Remaining
  )

  $remainingValue = Percent-Or-Zero $Remaining
  if ($remainingValue -lt 15) {
    $Bar.FillColor = $colors.Alert
    $Bar.GlowColor = $colors.AccentPink
  } elseif ($remainingValue -lt 40) {
    $Bar.FillColor = $colors.Warm
    $Bar.GlowColor = $colors.AccentPink
  } else {
    $Bar.FillColor = $colors.CodexGreen
    $Bar.GlowColor = $colors.AccentLavender
  }
}

function New-Label {
  param(
    [string]$Text,
    [int]$X,
    [int]$Y,
    [int]$Width,
    [int]$Height = 20,
    [int]$Size = 9,
    [string]$Weight = "Regular",
    [System.Drawing.Color]$Color = $colors.Ink
  )

  $label = New-Object System.Windows.Forms.Label
  $label.Text = $Text
  $label.Location = New-Object System.Drawing.Point($X, $Y)
  $label.Size = New-Object System.Drawing.Size($Width, $Height)
  $label.Font = New-Object System.Drawing.Font($script:CodexQuotaFontName, $Size, [System.Drawing.FontStyle]$Weight)
  $label.ForeColor = $Color
  $label.BackColor = [System.Drawing.Color]::Transparent
  return $label
}

function New-RoundedPanel {
  param(
    [int]$X,
    [int]$Y,
    [int]$Width,
    [int]$Height,
    [System.Drawing.Color]$Fill,
    [int]$Radius = 14
  )

  $panel = New-Object CodexQuotaWidget.RoundedPanel
  $panel.Location = New-Object System.Drawing.Point($X, $Y)
  $panel.Size = New-Object System.Drawing.Size($Width, $Height)
  $panel.FillColor = $Fill
  $panel.BackColor = $Fill
  $panel.StrokeColor = $colors.Border
  $panel.Radius = $Radius
  return $panel
}

function Get-ImageOrNull {
  param([string]$Path)

  if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path)) {
    return $null
  }

  try {
    return [System.Drawing.Image]::FromFile($Path)
  } catch {
    return $null
  }
}

function Get-WidgetIcon {
  param([string]$Path)

  if (-not [string]::IsNullOrWhiteSpace($Path) -and (Test-Path -LiteralPath $Path)) {
    try {
      $script:WidgetIconIsCustom = $true
      return New-Object System.Drawing.Icon($Path)
    } catch {
      $script:WidgetIconIsCustom = $false
    }
  }

  return [System.Drawing.SystemIcons]::Information
}

function New-PictureBox {
  param(
    [System.Drawing.Image]$Image,
    [int]$X,
    [int]$Y,
    [int]$Width,
    [int]$Height
  )

  $box = New-Object System.Windows.Forms.PictureBox
  $box.Image = $Image
  $box.Location = New-Object System.Drawing.Point($X, $Y)
  $box.Size = New-Object System.Drawing.Size($Width, $Height)
  $box.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
  $box.BackColor = [System.Drawing.Color]::Transparent
  return $box
}

function New-RoundRectPath {
  param(
    [int]$X,
    [int]$Y,
    [int]$Width,
    [int]$Height,
    [int]$Radius
  )

  $diameter = $Radius * 2
  $path = New-Object System.Drawing.Drawing2D.GraphicsPath
  $path.AddArc($X, $Y, $diameter, $diameter, 180, 90)
  $path.AddArc(($X + $Width - $diameter), $Y, $diameter, $diameter, 270, 90)
  $path.AddArc(($X + $Width - $diameter), ($Y + $Height - $diameter), $diameter, $diameter, 0, 90)
  $path.AddArc($X, ($Y + $Height - $diameter), $diameter, $diameter, 90, 90)
  $path.CloseFigure()
  return $path
}

function Draw-RoundRect {
  param(
    [System.Drawing.Graphics]$Graphics,
    [int]$X,
    [int]$Y,
    [int]$Width,
    [int]$Height,
    [int]$Radius,
    [System.Drawing.Color]$Fill,
    [System.Drawing.Color]$Stroke
  )

  $path = New-RoundRectPath $X $Y $Width $Height $Radius
  $brush = New-Object System.Drawing.SolidBrush($Fill)
  $pen = New-Object System.Drawing.Pen($Stroke, 1)
  $Graphics.FillPath($brush, $path)
  $Graphics.DrawPath($pen, $path)
  $pen.Dispose()
  $brush.Dispose()
  $path.Dispose()
}

function Draw-QuotaBar {
  param(
    [System.Drawing.Graphics]$Graphics,
    [int]$X,
    [int]$Y,
    [int]$Width,
    [int]$Height,
    [double]$Percent,
    [System.Drawing.Color]$Fill
  )

  Draw-RoundRect $Graphics $X $Y $Width $Height 6 $colors.Track ([System.Drawing.Color]::FromArgb(226, 218, 222))
  $fillWidth = [Math]::Round($Width * ([Math]::Max(0, [Math]::Min(100, $Percent)) / 100.0))
  if ($fillWidth -lt 3) {
    return
  }

  $path = New-RoundRectPath $X $Y ([int]$fillWidth) $Height 6
  $rect = New-Object System.Drawing.Rectangle($X, $Y, [int]$fillWidth, $Height)
  $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    $rect,
    $Fill,
    $colors.AccentPink,
    [System.Drawing.Drawing2D.LinearGradientMode]::Horizontal
  )
  $Graphics.FillPath($brush, $path)
  $brush.Dispose()
  $path.Dispose()
}

function New-BackdropImage {
  param(
    [object]$PrimaryRemaining = $null,
    [object]$SecondaryRemaining = $null,
    [bool]$ShowSecondaryPanel = $false,
    [System.Drawing.Color]$PrimaryFill = $colors.CodexGreen,
    [System.Drawing.Color]$SecondaryFill = $colors.CodexGreen
  )

  $bitmap = New-Object System.Drawing.Bitmap($form.Width, $form.Height)
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

  $bounds = New-Object System.Drawing.Rectangle(0, 0, $form.Width, $form.Height)
  $bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    $bounds,
    [System.Drawing.Color]::FromArgb(255, 250, 244, 249),
    [System.Drawing.Color]::FromArgb(255, 246, 228, 255),
    28
  )
  $rose = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(86, 255, 197, 224))
  $lav = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(66, 204, 202, 255))
  $spark = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(140, $colors.AccentPink), 2)

  $graphics.FillRectangle($bg, $bounds)
  $graphics.FillEllipse($rose, -48, 28, 166, 166)
  $graphics.FillEllipse($lav, 52, 262, 136, 136)
  $graphics.FillEllipse($rose, 414, -42, 166, 166)
  $graphics.DrawLine($spark, 482, 46, 501, 65)
  $graphics.DrawLine($spark, 501, 46, 482, 65)

  Draw-RoundRect $graphics ($layoutOffsetX + 8) 18 400 322 20 $colors.Card $colors.Border
  Draw-RoundRect $graphics ($layoutOffsetX + 22) 200 356 48 12 $colors.CardSoft $colors.Border
  if ($ShowSecondaryPanel) {
    Draw-RoundRect $graphics ($layoutOffsetX + 22) 254 356 48 12 $colors.CardSoft $colors.Border
  }

  if ($null -ne $PrimaryRemaining) {
    Draw-QuotaBar $graphics ($layoutOffsetX + 34) 232 322 10 ([double]$PrimaryRemaining) $PrimaryFill
  }
  if ($ShowSecondaryPanel -and $null -ne $SecondaryRemaining) {
    Draw-QuotaBar $graphics ($layoutOffsetX + 34) 286 322 10 ([double]$SecondaryRemaining) $SecondaryFill
  }

  $spark.Dispose()
  $rose.Dispose()
  $lav.Dispose()
  $bg.Dispose()
  $graphics.Dispose()
  return $bitmap
}

function Refresh-Backdrop {
  param(
    [object]$PrimaryRemaining = $null,
    [object]$SecondaryRemaining = $null,
    [bool]$ShowSecondaryPanel = $false,
    [System.Drawing.Color]$PrimaryFill = $colors.CodexGreen,
    [System.Drawing.Color]$SecondaryFill = $colors.CodexGreen
  )

  if ($null -eq $script:backdropBox) {
    return
  }

  $oldImage = $script:backdropBox.Image
  $script:backdropBox.Image = New-BackdropImage `
    -PrimaryRemaining $PrimaryRemaining `
    -SecondaryRemaining $SecondaryRemaining `
    -ShowSecondaryPanel $ShowSecondaryPanel `
    -PrimaryFill $PrimaryFill `
    -SecondaryFill $SecondaryFill
  if ($null -ne $oldImage) {
    $oldImage.Dispose()
  }
}

$form = New-Object System.Windows.Forms.Form
$form.Text = Get-CodexQuotaText -Key "app.kicker" -Language $script:CodexQuotaLanguage
$form.Size = New-Object System.Drawing.Size(552, 360)
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
$form.TopMost = $true
$form.ShowInTaskbar = $false
$form.BackColor = $colors.Shell
$widgetIcon = Get-WidgetIcon $headshotIconPath
$form.Icon = $widgetIcon
$form.Add_Paint({
  param($sender, $event)
  $g = $event.Graphics
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $rect = New-Object System.Drawing.Rectangle(0, 0, $sender.Width, $sender.Height)
  $bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    $rect,
    [System.Drawing.Color]::FromArgb(255, 250, 244, 249),
    [System.Drawing.Color]::FromArgb(255, 247, 230, 255),
    28
  )
  $rose = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(74, 255, 198, 224))
  $lav = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(58, 208, 204, 255))

  $g.FillRectangle($bg, $rect)
  $g.FillEllipse($rose, -46, 30, 164, 164)
  $g.FillEllipse($lav, 64, 260, 128, 128)
  $g.FillEllipse($rose, 418, -38, 156, 156)

  $bg.Dispose()
  $rose.Dispose()
  $lav.Dispose()
})

$workingArea = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$form.Location = New-Object System.Drawing.Point(($workingArea.Right - $form.Width - 18), ($workingArea.Top + 28))

$script:backdropBox = New-Object System.Windows.Forms.PictureBox
$script:backdropBox.Location = New-Object System.Drawing.Point(0, 0)
$script:backdropBox.Size = New-Object System.Drawing.Size($form.Width, $form.Height)
$script:backdropBox.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Normal
$script:backdropBox.BackColor = $colors.Shell
$form.Controls.Add($script:backdropBox)
Refresh-Backdrop
$script:backdropBox.SendToBack()

$card = New-RoundedPanel 8 8 400 322 $colors.Card 20
$card.Left = $card.Left + $layoutOffsetX
$card.Top = $card.Top + 10
$card.Add_Paint({
  param($sender, $event)
  $g = $event.Graphics
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

  $rect = New-Object System.Drawing.Rectangle(0, 0, $sender.Width, $sender.Height)
  $wash = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    $rect,
    [System.Drawing.Color]::FromArgb(78, 255, 226, 240),
    [System.Drawing.Color]::FromArgb(44, 236, 229, 255),
    35
  )

  $pinkBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(42, $colors.AccentPink))
  $lavBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(36, $colors.AccentLavender))
  $linePen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(120, $colors.AccentPink), 2)

  $g.FillRectangle($wash, $rect)
  $g.FillEllipse($pinkBrush, 314, -34, 116, 116)
  $g.FillEllipse($lavBrush, 334, 68, 48, 48)
  $g.FillEllipse($pinkBrush, -34, 246, 102, 102)
  $g.DrawLine($linePen, 336, 26, 356, 46)
  $g.DrawLine($linePen, 356, 26, 336, 46)

  $wash.Dispose()
  $pinkBrush.Dispose()
  $lavBrush.Dispose()
  $linePen.Dispose()
})

$form.Controls.Add($card)

$characterImage = Get-ImageOrNull $characterPath
$characterBox = $null
$characterFallback = $null

if ($null -ne $characterImage) {
  $characterBox = New-PictureBox $characterImage 16 224 122 122
  $form.Controls.Add($characterBox)
} else {
  $characterFallback = New-RoundedPanel 16 218 122 128 ([System.Drawing.Color]::FromArgb(255, 239, 247)) 28
  $characterFallback.StrokeColor = [System.Drawing.Color]::FromArgb(235, 188, 211)
  $characterFallback.Add_Paint({
    param($sender, $event)
    $g = $event.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $panelBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 252, 253))
    $trackBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 226, 234))
    $greenBrush = New-Object System.Drawing.SolidBrush($colors.CodexGreen)
    $lav = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(184, 174, 248))
    $outline = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(225, 196, 214), 2)
    $symbolFont = New-Object System.Drawing.Font("Segoe UI", 15, [System.Drawing.FontStyle]::Bold)

    $g.FillEllipse($lav, 16, 10, 28, 28)
    $g.FillEllipse($greenBrush, 79, 16, 18, 18)
    $g.FillRectangle($panelBrush, 18, 34, 86, 72)
    $g.DrawRectangle($outline, 18, 34, 86, 72)
    $g.FillRectangle($trackBrush, 30, 52, 60, 10)
    $g.FillRectangle($greenBrush, 30, 52, 44, 10)
    $g.FillRectangle($trackBrush, 30, 72, 60, 10)
    $g.FillRectangle($lav, 30, 72, 30, 10)
    $g.DrawString("Q", $symbolFont, $panelBrush, 22, 10)

    $panelBrush.Dispose()
    $trackBrush.Dispose()
    $greenBrush.Dispose()
    $lav.Dispose()
    $outline.Dispose()
    $symbolFont.Dispose()
  })
  $form.Controls.Add($characterFallback)
}

$upperArm = $null
$lowerArm = $null

$close = New-Object System.Windows.Forms.Button
$close.Text = Get-CodexQuotaText -Key "action.close" -Language $script:CodexQuotaLanguage
$close.Location = New-Object System.Drawing.Point(360, 18)
$close.Size = New-Object System.Drawing.Size(28, 24)
$close.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$close.FlatAppearance.BorderSize = 0
$close.BackColor = $colors.Card
$close.ForeColor = $colors.Muted
$close.Font = New-Object System.Drawing.Font($script:CodexQuotaFontName, $(if ($script:CodexQuotaLanguage -eq "en") { 6 } else { 8 }), [System.Drawing.FontStyle]::Regular)
$close.Add_Click({
  $script:ManualHidden = $true
  $form.Hide()
})

$kicker = New-Label (Get-CodexQuotaText -Key "app.kicker" -Language $script:CodexQuotaLanguage) 22 20 120 18 8 "Bold" $colors.CodexGreen

function Set-RefreshButtonText {
  param([string]$Text)

  $rightEdge = $refreshButton.Right
  $refreshButton.Text = $Text
  $textSize = [System.Windows.Forms.TextRenderer]::MeasureText($Text, $refreshButton.Font)
  $newWidth = [Math]::Max($refreshButtonWidth, $textSize.Width + 14)
  $refreshButton.Width = $newWidth
  $refreshButton.Left = $rightEdge - $newWidth
}

$refreshButton = New-Object System.Windows.Forms.Button
$refreshButton.Text = Get-CodexQuotaText -Key "action.refresh" -Language $script:CodexQuotaLanguage
$refreshButtonWidth = if ($script:CodexQuotaLanguage -eq "en") { 64 } else { 38 }
$refreshButton.Location = New-Object System.Drawing.Point((356 - $refreshButtonWidth), 18)
$refreshButton.Size = New-Object System.Drawing.Size($refreshButtonWidth, 24)
$refreshButton.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$refreshButton.FlatAppearance.BorderSize = 0
$refreshButton.BackColor = [System.Drawing.Color]::FromArgb(255, 244, 248)
$refreshButton.ForeColor = $colors.CodexGreen
$refreshButton.Font = New-Object System.Drawing.Font($script:CodexQuotaFontName, $(if ($script:CodexQuotaLanguage -eq "en") { 6 } else { 7 }), [System.Drawing.FontStyle]::Bold)
$refreshButton.Cursor = [System.Windows.Forms.Cursors]::Hand
Set-RefreshButtonText (Get-CodexQuotaText -Key "action.refresh" -Language $script:CodexQuotaLanguage)
$refreshButton.Add_Click({
  if ($script:Refreshing) {
    return
  }

  $script:Refreshing = $true
  $refreshButton.Enabled = $false
  Set-RefreshButtonText (Get-CodexQuotaText -Key "action.refreshing" -Language $script:CodexQuotaLanguage)
  Start-CodexAppServerBackgroundRefresh
})

$title = New-Label "" 22 42 240 28 13 "Bold" $colors.Ink
$title.Visible = $false
$status = New-Label (Get-CodexQuotaText -Key "status.waiting" -Language $script:CodexQuotaLanguage) 22 66 356 18 8 "Regular" $colors.Muted

$totalCaption = New-Label (Get-CodexQuotaText -Key "usage.total" -Language $script:CodexQuotaLanguage) 22 92 180 16 8 "Bold" $colors.SoftMuted
$totalValue = New-Label "-" 22 110 356 32 21 "Bold" $colors.Ink
$totalMeta = New-Label (Get-CodexQuotaText -Key "usage.today" -Language $script:CodexQuotaLanguage) 22 146 180 16 8 "Bold" $colors.SoftMuted
$todayValue = New-Label "-" 22 160 356 24 13 "Bold" $colors.Ink

$primaryPanel = New-RoundedPanel 22 190 356 48 $colors.CardSoft 12
$secondaryPanel = New-RoundedPanel 22 244 356 48 $colors.CardSoft 12

$quotaNameFontSize = if ($script:CodexQuotaLanguage -eq "en") { 7 } else { 8 }
$primaryName = New-Label (Get-CodexQuotaText -Key "quota.default" -Language $script:CodexQuotaLanguage) 34 199 88 18 $quotaNameFontSize "Bold" $colors.Ink
$primaryPercent = New-Label ((Get-CodexQuotaText -Key "quota.remaining" -Language $script:CodexQuotaLanguage) -f "--") 120 199 72 18 8 "Bold" $colors.CodexGreen
$primaryBar = New-Object CodexQuotaWidget.PercentBar
$primaryBar.Location = New-Object System.Drawing.Point(34, 222)
$primaryBar.Size = New-Object System.Drawing.Size(322, 12)
$primaryBar.TrackColor = $colors.Track
$primaryBar.BackColor = $colors.Track
$primaryBar.Visible = $false
$primaryReset = New-Label ((Get-CodexQuotaText -Key "quota.reset" -Language $script:CodexQuotaLanguage) -f "-") 174 199 200 18 7 "Regular" $colors.Muted

$secondaryName = New-Label (Get-CodexQuotaText -Key "quota.default" -Language $script:CodexQuotaLanguage) 34 253 88 18 $quotaNameFontSize "Bold" $colors.Ink
$secondaryPercentFontSize = if ($script:CodexQuotaLanguage -eq "en") { 7 } else { 8 }
$secondaryPercent = New-Label ((Get-CodexQuotaText -Key "quota.remaining" -Language $script:CodexQuotaLanguage) -f "--") 120 253 72 18 $secondaryPercentFontSize "Bold" $colors.CodexGreen
$secondaryBar = New-Object CodexQuotaWidget.PercentBar
$secondaryBar.Location = New-Object System.Drawing.Point(34, 276)
$secondaryBar.Size = New-Object System.Drawing.Size(322, 12)
$secondaryBar.TrackColor = $colors.Track
$secondaryBar.BackColor = $colors.Track
$secondaryBar.Visible = $false
$secondaryReset = New-Label ((Get-CodexQuotaText -Key "quota.reset" -Language $script:CodexQuotaLanguage) -f "-") 174 253 200 18 7 "Regular" $colors.Muted
$secondaryName.Visible = $false
$secondaryPercent.Visible = $false
$secondaryReset.Visible = $false

$threadLabel = New-Label ("{0} -" -f (Get-CodexQuotaText -Key "status.lastRequest" -Language $script:CodexQuotaLanguage)) 22 300 356 18 8 "Regular" $colors.Muted
$sourceLabel = New-Label "" 22 318 356 16 7 "Regular" $colors.SoftMuted
$sourceLabel.Visible = $false

$shiftedControls = @(
  $close,
  $kicker,
  $refreshButton,
  $title,
  $status,
  $totalCaption,
  $totalValue,
  $totalMeta,
  $todayValue,
  $primaryPanel,
  $secondaryPanel,
  $primaryName,
  $primaryPercent,
  $primaryBar,
  $primaryReset,
  $secondaryName,
  $secondaryPercent,
  $secondaryBar,
  $secondaryReset,
  $threadLabel,
  $sourceLabel
)

foreach ($control in $shiftedControls) {
  $control.Left = $control.Left + $layoutOffsetX
  $control.Top = $control.Top + 10
}
$secondaryResetDefaultLeft = $secondaryReset.Left

$card.Visible = $false
$primaryPanel.Visible = $false
$secondaryPanel.Visible = $false

foreach ($control in @($kicker, $title, $status, $totalCaption, $totalValue, $totalMeta, $todayValue, $threadLabel, $sourceLabel)) {
  $control.BackColor = $colors.Card
}

foreach ($control in @($primaryName, $primaryPercent, $primaryReset, $secondaryName, $secondaryPercent, $secondaryReset)) {
  $control.BackColor = $colors.CardSoft
}
$form.Controls.AddRange(@(
  $close,
  $kicker,
  $refreshButton,
  $title,
  $status,
  $totalCaption,
  $totalValue,
  $totalMeta,
  $todayValue,
  $primaryPanel,
  $secondaryPanel,
  $primaryName,
  $primaryPercent,
  $primaryBar,
  $primaryReset,
  $secondaryName,
  $secondaryPercent,
  $secondaryBar,
  $secondaryReset,
  $threadLabel,
  $sourceLabel
))
foreach ($control in @($kicker, $refreshButton, $title, $status, $totalCaption, $totalValue, $totalMeta, $todayValue, $primaryName, $primaryPercent, $primaryReset, $secondaryName, $secondaryPercent, $secondaryReset, $threadLabel, $sourceLabel, $upperArm, $lowerArm)) {
  if ($null -eq $control) {
    continue
  }
  $control.BringToFront()
}
if ($null -ne $characterBox) { $characterBox.BringToFront() }
if ($null -ne $characterFallback) { $characterFallback.BringToFront() }
$close.BringToFront()
$refreshButton.BringToFront()

$script:dragging = $false
$script:dragOriginMouse = New-Object System.Drawing.Point(0, 0)
$script:dragOriginForm = New-Object System.Drawing.Point(0, 0)
$script:lastDragMoveTick = 0
$dragStart = {
  param($sender, $event)
  if ($event.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
    $script:dragging = $true
    $script:DraggingWindow = $true
    $script:dragOriginMouse = [System.Windows.Forms.Control]::MousePosition
    $script:dragOriginForm = $form.Location
    $script:lastDragMoveTick = 0
    $sender.Capture = $true
  }
}
$dragMove = {
  param($sender, $event)
  if (-not $script:dragging) {
    return
  }

  $now = [System.Environment]::TickCount
  if ($script:lastDragMoveTick -ne 0 -and ($now - $script:lastDragMoveTick) -lt 8) {
    return
  }

  $script:lastDragMoveTick = $now
  $mouse = [System.Windows.Forms.Control]::MousePosition
  $dx = $mouse.X - $script:dragOriginMouse.X
  $dy = $mouse.Y - $script:dragOriginMouse.Y
  $form.Location = New-Object System.Drawing.Point(($script:dragOriginForm.X + $dx), ($script:dragOriginForm.Y + $dy))
}
$dragEnd = {
  param($sender, $event)
  $script:dragging = $false
  $script:DraggingWindow = $false
  $sender.Capture = $false
}

foreach ($control in @(
  $form,
  $script:backdropBox,
  $characterBox,
  $characterFallback,
  $kicker,
  $status,
  $totalCaption,
  $totalValue,
  $totalMeta,
  $todayValue,
  $primaryName,
  $primaryPercent,
  $primaryReset,
  $secondaryName,
  $secondaryPercent,
  $secondaryReset,
  $threadLabel,
  $sourceLabel
)) {
  if ($null -eq $control) {
    continue
  }
  $control.Cursor = [System.Windows.Forms.Cursors]::SizeAll
  $control.Add_MouseDown($dragStart)
  $control.Add_MouseMove($dragMove)
  $control.Add_MouseUp($dragEnd)
}

$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Icon = $widgetIcon
$notify.Text = Get-CodexQuotaText -Key "app.kicker" -Language $script:CodexQuotaLanguage
$notify.Visible = $true
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$showItem = $menu.Items.Add((Get-CodexQuotaText -Key "tray.show" -Language $script:CodexQuotaLanguage))
$exitItem = $menu.Items.Add((Get-CodexQuotaText -Key "tray.exit" -Language $script:CodexQuotaLanguage))
$showItem.Add_Click({
  $script:ManualHidden = $false
  $form.Show()
  $form.Activate()
  Update-Widget
  Start-CodexAppServerBackgroundRefresh
})
$exitItem.Add_Click({ $form.Close() })
$notify.ContextMenuStrip = $menu
$notify.Add_DoubleClick({
  $script:ManualHidden = $false
  $form.Show()
  $form.Activate()
  Update-Widget
  Start-CodexAppServerBackgroundRefresh
})

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = [Math]::Max(1, $RefreshSeconds) * 1000

function Update-Widget {
  if ($script:DraggingWindow) {
    return
  }

  $snapshot = Get-CodexQuotaSnapshot -CodexHome $CodexHome

  if (-not $snapshot.codexRunning) {
    $script:ManualHidden = $false
    if ($notify.Visible) {
      $notify.Visible = $false
    }
    if ($form.Visible) {
      $form.Hide()
    }
    return
  }

  if (-not $notify.Visible) {
    $notify.Visible = $true
  }

  if (-not $form.Visible -and -not $script:ManualHidden) {
    $form.Show()
    $form.Activate()
    Start-CodexAppServerBackgroundRefresh
  }

  if ($snapshot.status -ne "ok") {
    if ($null -ne $snapshot.profileUsage -and $snapshot.profileUsage.status -ne "ok") {
      $status.Text = Get-CodexQuotaAccountMessage -Status $snapshot.profileUsage.status -Language $script:CodexQuotaLanguage
    } else {
      $status.Text = Get-CodexQuotaSnapshotMessage -Status $snapshot.status -Language $script:CodexQuotaLanguage
    }
    $totalValue.Text = "-"
    $todayValue.Text = "-"
    $primaryBar.Percent = 0
    $secondaryBar.Percent = 0
    $primaryBar.Hide()
    $secondaryBar.Hide()
    $primaryPercent.Text = (Get-CodexQuotaText -Key "quota.remaining" -Language $script:CodexQuotaLanguage) -f "--"
    $secondaryPercent.Text = (Get-CodexQuotaText -Key "quota.remaining" -Language $script:CodexQuotaLanguage) -f "--"
    $primaryName.Text = Get-CodexQuotaText -Key "quota.default" -Language $script:CodexQuotaLanguage
    $secondaryName.Text = Get-CodexQuotaText -Key "quota.default" -Language $script:CodexQuotaLanguage
    $primaryReset.Text = (Get-CodexQuotaText -Key "quota.reset" -Language $script:CodexQuotaLanguage) -f "-"
    $secondaryReset.Text = (Get-CodexQuotaText -Key "quota.reset" -Language $script:CodexQuotaLanguage) -f "-"
    $secondaryReset.Left = $secondaryResetDefaultLeft
    $secondaryName.Visible = $false
    $secondaryPercent.Visible = $false
    $secondaryReset.Visible = $false
    $threadLabel.Text = "{0} -" -f (Get-CodexQuotaText -Key "status.lastRequest" -Language $script:CodexQuotaLanguage)
    $sourceLabel.Text = ""
    Refresh-Backdrop
    return
  }

  $quotaWindows = @($snapshot.quotaWindows)
  if ($quotaWindows.Count -eq 0 -and $null -ne $snapshot.rateLimits) {
    if ($null -ne $snapshot.rateLimits.primary) { $quotaWindows += $snapshot.rateLimits.primary }
    if ($null -ne $snapshot.rateLimits.secondary) { $quotaWindows += $snapshot.rateLimits.secondary }
  }
  $primary = if ($quotaWindows.Count -gt 0) { $quotaWindows[0] } else { $null }
  $secondary = if ($quotaWindows.Count -gt 1) { $quotaWindows[1] } else { $null }
  $profileUsage = $snapshot.profileUsage
  $hasProfileUsage = $null -ne $profileUsage -and $profileUsage.status -eq "ok"
  $status.Text = "{0}: {1}" -f (Get-CodexQuotaText -Key "status.updated" -Language $script:CodexQuotaLanguage), $snapshot.timestamp

  if ($hasProfileUsage) {
    $totalValue.Text = Format-Number $profileUsage.lifetimeTokens
    $todayValue.Text = Format-Number $profileUsage.todayTokens
  } else {
    $totalValue.Text = "-"
    $todayValue.Text = Format-Number $snapshot.todayUsage.totalTokens
    if ($null -ne $profileUsage) {
      $status.Text = Get-CodexQuotaAccountMessage -Status $profileUsage.status -Language $script:CodexQuotaLanguage
    }
  }
  $primaryName.Text = Get-CodexQuotaText -Key "quota.default" -Language $script:CodexQuotaLanguage
  $secondaryName.Text = Get-CodexQuotaText -Key "quota.default" -Language $script:CodexQuotaLanguage
  $primaryPercent.Text = (Get-CodexQuotaText -Key "quota.remaining" -Language $script:CodexQuotaLanguage) -f "--"
  $secondaryPercent.Text = (Get-CodexQuotaText -Key "quota.remaining" -Language $script:CodexQuotaLanguage) -f "--"
  $primaryReset.Text = (Get-CodexQuotaText -Key "quota.reset" -Language $script:CodexQuotaLanguage) -f "-"
  $secondaryReset.Text = ""
  $secondaryReset.Left = $secondaryResetDefaultLeft
  $primaryBar.Percent = 0
  $secondaryBar.Percent = 0
  $primaryBackdropRemaining = $null
  $secondaryBackdropRemaining = $null
  $showSecondaryPanel = $false
  $primaryBackdropFill = $colors.CodexGreen
  $secondaryBackdropFill = $colors.CodexGreen
  $secondaryBar.Hide()

  if ($null -ne $primary) {
    $primaryName.Text = Get-CodexQuotaWindowLabel -WindowMinutes $primary.windowMinutes -Language $script:CodexQuotaLanguage
    Set-BarPalette $primaryBar $primary.remainingPercent
    $primaryBar.Percent = Percent-Or-Zero $primary.remainingPercent
    $primaryBackdropRemaining = Percent-Or-Zero $primary.remainingPercent
    $primaryBackdropFill = $primaryBar.FillColor
    $primaryPercent.Text = (Get-CodexQuotaText -Key "quota.remaining" -Language $script:CodexQuotaLanguage) -f $primary.remainingPercent
    $primaryReset.Text = Get-CodexQuotaResetText -QuotaWindow $primary -Language $script:CodexQuotaLanguage
  }

  if ($null -ne $secondary) {
    $showSecondaryPanel = $true
    $secondaryName.Text = Get-CodexQuotaWindowLabel -WindowMinutes $secondary.windowMinutes -Language $script:CodexQuotaLanguage
    Set-BarPalette $secondaryBar $secondary.remainingPercent
    $secondaryBar.Percent = Percent-Or-Zero $secondary.remainingPercent
    $secondaryBackdropRemaining = Percent-Or-Zero $secondary.remainingPercent
    $secondaryBackdropFill = $secondaryBar.FillColor
    $secondaryPercent.Text = (Get-CodexQuotaText -Key "quota.remaining" -Language $script:CodexQuotaLanguage) -f $secondary.remainingPercent
    $secondaryReset.Text = Get-CodexQuotaResetText -QuotaWindow $secondary -Language $script:CodexQuotaLanguage
  } elseif ($null -ne $snapshot.resetCredits -and $snapshot.resetCredits.availableCount -gt 0) {
    $showSecondaryPanel = $true
    $secondaryBar.Hide()
    $secondaryName.Text = Get-CodexQuotaText -Key "quota.fullReset" -Language $script:CodexQuotaLanguage
    $secondaryPercent.Text = (Get-CodexQuotaText -Key "quota.availableCount" -Language $script:CodexQuotaLanguage) -f $snapshot.resetCredits.availableCount
    $secondaryReset.Left = $secondaryResetDefaultLeft + 20
    $secondaryReset.Text = Get-CodexQuotaText -Key "quota.account" -Language $script:CodexQuotaLanguage
  }
  $secondaryName.Visible = $showSecondaryPanel
  $secondaryPercent.Visible = $showSecondaryPanel
  $secondaryReset.Visible = $showSecondaryPanel

  if ($null -eq $primary -and $null -eq $secondary -and $snapshot.appServerStatus -notin @("ok", "not-requested")) {
    $status.Text = Get-CodexQuotaAppServerMessage -Status $snapshot.appServerStatus -Language $script:CodexQuotaLanguage
  }

  if ($hasProfileUsage) {
    $streakText = Get-CodexQuotaText -Key "status.streak" -Language $script:CodexQuotaLanguage
    if ($script:CodexQuotaLanguage -eq "zh-CN") {
      $threadLabel.Text = $streakText -f $profileUsage.currentStreakDays
    } else {
      $threadLabel.Text = "{0}: {1}" -f $streakText, $profileUsage.currentStreakDays
    }
    $sourceLabel.Text = ""
  } else {
    $threadLabel.Text = Get-CodexQuotaText -Key "status.waiting" -Language $script:CodexQuotaLanguage
    $sourceLabel.Text = ""
  }
  Refresh-Backdrop `
    -PrimaryRemaining $primaryBackdropRemaining `
    -SecondaryRemaining $secondaryBackdropRemaining `
    -ShowSecondaryPanel $showSecondaryPanel `
    -PrimaryFill $primaryBackdropFill `
    -SecondaryFill $secondaryBackdropFill
}

$script:AppServerRefreshPowerShell = $null
$script:AppServerRefreshHandle = $null

$script:AppServerPollTimer = New-Object System.Windows.Forms.Timer
$script:AppServerPollTimer.Interval = 500
$script:AppServerPollTimer.Add_Tick({
  if ($null -eq $script:AppServerRefreshHandle -or -not $script:AppServerRefreshHandle.IsCompleted) {
    return
  }

  $script:AppServerPollTimer.Stop()
  $result = $null
  try {
    $output = $script:AppServerRefreshPowerShell.EndInvoke($script:AppServerRefreshHandle)
    if ($output.Count -gt 0) {
      $result = $output[$output.Count - 1]
    }
  } catch {
  } finally {
    $script:AppServerRefreshPowerShell.Dispose()
    $script:AppServerRefreshPowerShell = $null
    $script:AppServerRefreshHandle = $null
  }

  if ($null -ne $result) {
    $script:CodexAppServerCache = $result
    $script:CodexAppServerCacheAt = [DateTimeOffset]::Now
    $script:CodexAppServerLastStatus = $result.status
  }
  if ($script:Refreshing) {
    $script:Refreshing = $false
    Set-RefreshButtonText (Get-CodexQuotaText -Key "action.refresh" -Language $script:CodexQuotaLanguage)
    $refreshButton.Enabled = $true
  }
  Update-Widget
})

function Start-CodexAppServerBackgroundRefresh {
  if ($null -ne $script:AppServerRefreshHandle) {
    return
  }

  $ps = [PowerShell]::Create()
  [void]$ps.AddScript('param($snapshotScriptPath) . $snapshotScriptPath; Get-CodexAppServerSnapshot -ForceRefresh')
  [void]$ps.AddArgument($snapshotScript)
  $script:AppServerRefreshPowerShell = $ps
  $script:AppServerRefreshHandle = $ps.BeginInvoke()
  $script:AppServerPollTimer.Start()
}

$timer.Add_Tick({ Update-Widget })

$profileRefreshTimer = New-Object System.Windows.Forms.Timer
$profileRefreshTimer.Interval = 10 * 60 * 1000
$profileRefreshTimer.Add_Tick({
  Start-CodexAppServerBackgroundRefresh
})

$showSignalTimer = New-Object System.Windows.Forms.Timer
$showSignalTimer.Interval = 500
$showSignalTimer.Add_Tick({
  if ($null -eq $script:ShowEvent -or -not $script:ShowEvent.WaitOne(0)) {
    return
  }

  $script:ManualHidden = $false
  if (Test-CodexProcess) {
    if (-not $form.Visible) {
      $form.Show()
    }
    $form.WindowState = [System.Windows.Forms.FormWindowState]::Normal
    $form.Activate()
    Update-Widget
    Start-CodexAppServerBackgroundRefresh
  }
})

$form.Add_FormClosed({
  $timer.Stop()
  $timer.Dispose()
  $profileRefreshTimer.Stop()
  $profileRefreshTimer.Dispose()
  $showSignalTimer.Stop()
  $showSignalTimer.Dispose()
  $script:AppServerPollTimer.Stop()
  $script:AppServerPollTimer.Dispose()
  if ($null -ne $script:AppServerRefreshPowerShell) {
    try { $script:AppServerRefreshPowerShell.Stop() } catch {}
    try { $script:AppServerRefreshPowerShell.Dispose() } catch {}
    $script:AppServerRefreshPowerShell = $null
    $script:AppServerRefreshHandle = $null
  }
  $notify.Visible = $false
  $notify.Dispose()
  if ($null -ne $characterImage) { $characterImage.Dispose() }
  if ($script:WidgetIconIsCustom -and $null -ne $widgetIcon) { $widgetIcon.Dispose() }
  if ($null -ne $script:backdropBox -and $null -ne $script:backdropBox.Image) { $script:backdropBox.Image.Dispose() }
  if ($null -ne $script:ShowEvent) { $script:ShowEvent.Dispose() }
  if ($script:IsSingleInstanceOwner -and $null -ne $script:SingleInstanceMutex) {
    try { $script:SingleInstanceMutex.ReleaseMutex() } catch {}
    $script:SingleInstanceMutex.Dispose()
  }
})

$timer.Start()
$profileRefreshTimer.Start()
$showSignalTimer.Start()
[void](Update-Widget)
Start-CodexAppServerBackgroundRefresh
if ($Error.Count -gt 0) {
  $details = ($Error | ForEach-Object { $_.ToString() }) -join "`n  "
  Write-CodexQuotaStartupLog "启动期间发生 $($Error.Count) 个非终止错误：`n  $details"
}
[void][System.Windows.Forms.Application]::Run($form)
