# Image helpers: YouTube-style thumbnails / previews and resizing, using only GDI+ (no dependencies).
# For Adobe Photoshop-based thumbnails see photoshop.ps1 (uses the Photoshop COM API when it is installed).
#
#   image.ps1 make-thumb -Image "C:\bg.jpg" -Title "My video title" [-Subtitle "episode 12"] -OutFile "C:\thumb.jpg" [-Width 1280 -Height 720]
#   image.ps1 resize     -Image "C:\in.png" -OutFile "C:\out.jpg" [-Width 1280] [-Height 720] [-Quality 90]
#   image.ps1 info       -Image "C:\in.png"
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('make-thumb', 'resize', 'info')]
    [string]$Action,
    [string]$Image,
    [string]$OutFile,
    [string]$Title = '',
    [string]$Subtitle = '',
    [int]$Width = 1280,
    [int]$Height = 0,
    [int]$Quality = 90,
    [string]$Accent = '#22d3ee'
)

. (Join-Path $PSScriptRoot 'common.ps1')

function Get-BrushFromHex([string]$Hex, [int]$Alpha = 255) {
    $h = $Hex.TrimStart('#')
    if ($h.Length -eq 3) { $h = '' + $h[0] + $h[0] + $h[1] + $h[1] + $h[2] + $h[2] }
    $r = [Convert]::ToInt32($h.Substring(0, 2), 16); $g = [Convert]::ToInt32($h.Substring(2, 2), 16); $b = [Convert]::ToInt32($h.Substring(4, 2), 16)
    return [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb($Alpha, $r, $g, $b))
}

function Save-Bitmap([System.Drawing.Bitmap]$Bmp, [string]$Path, [bool]$AsJpg) {
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) { [void](New-Item -ItemType Directory -Path $parent -Force) }
    if ($AsJpg) {
        $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
        $ep = [System.Drawing.Imaging.EncoderParameters]::new(1)
        $ep.Param[0] = [System.Drawing.Imaging.EncoderParameter]::new([System.Drawing.Imaging.Encoder]::Quality, [int64]$Quality)
        $Bmp.Save($Path, $codec, $ep); $ep.Dispose()
    } else {
        $Bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    }
}

function Get-WrappedLines([System.Drawing.Graphics]$G, [string]$Text, [System.Drawing.Font]$Font, [int]$MaxWidth) {
    $lines = @()
    if (-not $Text) { return $lines }
    foreach ($para in ($Text -replace "`r", '' -split "`n")) {
        $words = @($para -split '\s+' | Where-Object { $_ -ne '' })
        if ($words.Count -eq 0) { $lines += ''; continue }
        $cur = ''
        foreach ($w in $words) {
            $try = if ($cur) { "$cur $w" } else { $w }
            $sz = $G.MeasureString($try, $Font)
            if ($sz.Width -le $MaxWidth -or -not $cur) { $cur = $try }
            else { $lines += $cur; $cur = $w }
        }
        if ($cur) { $lines += $cur }
    }
    return $lines
}

function Open-Image([string]$Path) {
    try { return [System.Drawing.Image]::FromFile($Path) }
    catch {
        $kind = 'unknown'
        try {
            $fs = [System.IO.File]::OpenRead($Path); $b = New-Object byte[] 12; [void]$fs.Read($b, 0, 12); $fs.Dispose()
            if ($b[0] -eq 0x52 -and $b[1] -eq 0x49 -and $b[8] -eq 0x57 -and $b[9] -eq 0x45 -and $b[10] -eq 0x42 -and $b[11] -eq 0x50) { $kind = 'WebP' }
        } catch { }
        if ($kind -eq 'WebP') { throw "Image is WebP, which GDI+ cannot decode: $Path. Download a JPG/PNG instead (web.ps1 image -Download picks a JPEG when available) or convert it with Photoshop/ffmpeg." }
        throw "Cannot open image '$Path': $($_.Exception.Message)"
    }
}
if (-not $Image) { throw "Action '$Action' requires -Image." }
if (-not (Test-Path -LiteralPath $Image)) { throw "Image not found: $Image" }
$imgFull = [System.IO.Path]::GetFullPath($Image)

if ($Action -eq 'info') {
    $im = (Open-Image $imgFull)
    try { Write-JsonResult ([pscustomobject]@{ action = 'info'; path = $imgFull; width = $im.Width; height = $im.Height; format = $im.RawFormat.ToString(); bytes = (Get-Item -LiteralPath $imgFull).Length }) } finally { $im.Dispose() }
}
elseif ($Action -eq 'resize') {
    if (-not $OutFile) { throw 'resize requires -OutFile.' }
    $out = [System.IO.Path]::GetFullPath($OutFile)
    $im = (Open-Image $imgFull)
    $sw = $im.Width; $sh = $im.Height
    try {
        if ($Width -gt 0 -and $Height -gt 0) { $nw = $Width; $nh = $Height }
        elseif ($Width -gt 0) { $nw = $Width; $nh = [int][Math]::Round($sh * $Width / $sw) }
        else { $nh = $Height; $nw = [int][Math]::Round($sw * $Height / $sh) }
        $bmp = [System.Drawing.Bitmap]::new($nw, $nh, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try {
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $g.DrawImage($im, 0, 0, $nw, $nh)
        } finally { $g.Dispose(); $im.Dispose() }
        try { Save-Bitmap $bmp $out ([System.IO.Path]::GetExtension($out) -match '^\.jpe?g$') } finally { $bmp.Dispose() }
        Write-JsonResult ([pscustomobject]@{ action = 'resize'; path = $out; sourceWidth = $sw; sourceHeight = $sh; width = $nw; height = $nh; bytes = (Get-Item -LiteralPath $out).Length })
    } finally { }
}
elseif ($Action -eq 'make-thumb') {
    if ($Height -le 0) { $Height = 720 }
    $out = if ($OutFile) { [System.IO.Path]::GetFullPath($OutFile) } else {
        $d = Join-Path $env:TEMP 'opencode\media\thumbs'
        if (-not (Test-Path -LiteralPath $d)) { [void](New-Item -ItemType Directory -Path $d -Force) }
        Join-Path $d ('thumb-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.jpg')
    }
    if ($Width -lt 320 -or $Height -lt 180) { throw '-Width/-Height are too small (minimum 320x180, YouTube uses 1280x720).' }
    $src = (Open-Image $imgFull)
    $bmp = [System.Drawing.Bitmap]::new($Width, $Height, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $disposables = @()
    try {
        # Background: scale to cover the canvas, center-crop.
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $scale = [Math]::Max($Width / $src.Width, $Height / $src.Height)
        $dw = [int][Math]::Ceiling($src.Width * $scale); $dh = [int][Math]::Ceiling($src.Height * $scale)
        $g.DrawImage($src, [int](($Width - $dw) / 2), [int](($Height - $dh) / 2), $dw, $dh)

        # Dark gradient over the lower part for readable text.
        $gradTop = [int]($Height * 0.42)
        $rect = [System.Drawing.Rectangle]::new(0, $gradTop, $Width, $Height - $gradTop)
        $c1 = [System.Drawing.Color]::FromArgb(0, 5, 8, 18)
        $c2 = [System.Drawing.Color]::FromArgb(225, 5, 8, 18)
        $grad = [System.Drawing.Drawing2D.LinearGradientBrush]::new($rect, $c1, $c2, [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
        $g.FillRectangle($grad, $rect)
        # Top-left soft shade.
        $topRect = [System.Drawing.Rectangle]::new(0, 0, $Width, [int]($Height * 0.25))
        $tg = [System.Drawing.Drawing2D.LinearGradientBrush]::new($topRect, [System.Drawing.Color]::FromArgb(110, 0, 0, 0), [System.Drawing.Color]::FromArgb(0, 0, 0, 0), [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
        $g.FillRectangle($tg, $topRect)

        $margin = [int]($Width * 0.05)
        $maxTextWidth = $Width - 2 * $margin
        $titleFont = [System.Drawing.Font]::new('Segoe UI', [single]($Width * 0.052), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
        $subFont = [System.Drawing.Font]::new('Segoe UI', [single]($Width * 0.026), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
        $disposables += @($grad, $tg, $titleFont, $subFont)

        $subLines = @(); if ($Subtitle) { $subLines = @(Get-WrappedLines $g $Subtitle $subFont $maxTextWidth | Select-Object -First 2) }
        $titleLines = @(); if ($Title) { $titleLines = @(Get-WrappedLines $g $Title $titleFont $maxTextWidth | Select-Object -First 3) }
        $lineH = [single]($titleFont.GetHeight($g) * 1.04)
        $subH = [single]($subFont.GetHeight($g) * 1.15)
        $blockH = [single]($titleLines.Count * $lineH + $(if ($subLines.Count) { 10 + $subLines.Count * $subH } else { 0 }))
        $y = [single]($Height - [int]($Height * 0.075) - $blockH)

        $shadow = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(170, 0, 0, 0))
        $white = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::White)
        $subBrush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(226, 226, 232))
        $accentBrush = Get-BrushFromHex $Accent
        $disposables += @($shadow, $white, $subBrush, $accentBrush)

        if ($titleLines.Count -gt 0) {
            # Accent bar above the title.
            $barH = [Math]::Max(4, [int]($Width * 0.006)); $barW = [int]($Width * 0.055)
            $g.FillRectangle($accentBrush, $margin, [int]($y - $barH - 12), $barW, $barH)
        }
        foreach ($ln in $titleLines) {
            $g.DrawString($ln, $titleFont, $shadow, [single]($margin + 3), [single]($y + 3))
            $g.DrawString($ln, $titleFont, $white, [single]$margin, [single]$y)
            $y += $lineH
        }
        if ($subLines.Count -gt 0) {
            $y += 6
            foreach ($ln in $subLines) {
                $g.DrawString($ln, $subFont, $shadow, [single]($margin + 2), [single]($y + 2))
                $g.DrawString($ln, $subFont, $subBrush, [single]$margin, [single]$y)
                $y += $subH
            }
        }
    }
    finally {
        $g.Dispose(); $src.Dispose()
        foreach ($d in $disposables) { try { $d.Dispose() } catch { } }
    }
    try { Save-Bitmap $bmp $out ([System.IO.Path]::GetExtension($out) -notmatch '^\.png$') } finally { $bmp.Dispose() }
    Write-JsonResult ([pscustomobject]@{ action = 'make-thumb'; path = $out; width = $Width; height = $Height; bytes = (Get-Item -LiteralPath $out).Length; title = $Title })
}
