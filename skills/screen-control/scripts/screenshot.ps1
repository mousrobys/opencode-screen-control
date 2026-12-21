# Captures the screen (or a region) to an image file and prints JSON with the path and geometry.
# Read-only action: safe to run without confirmation.
param(
    [string]$OutFile,
    [string]$Region,                              # "x,y,width,height" in physical pixels
    [string]$Screen = 'all',                      # all | primary | <1-based monitor index>
    [int]$MaxWidth = 0,                           # downscale so that width <= MaxWidth (0 = no scaling)
    [ValidateSet('png', 'jpg')][string]$Format = 'png',
    [int]$Quality = 85,
    [switch]$List
)

. (Join-Path $PSScriptRoot 'common.ps1')

$screens = @([System.Windows.Forms.Screen]::AllScreens)

if ($List) {
    $out = @()
    for ($i = 0; $i -lt $screens.Count; $i++) {
        $b = $screens[$i].Bounds
        $out += [pscustomobject]@{
            index   = $i + 1
            device  = $screens[$i].DeviceName
            x       = [int]$b.X
            y       = [int]$b.Y
            width   = [int]$b.Width
            height  = [int]$b.Height
            primary = [bool]$screens[$i].Primary
        }
    }
    Write-JsonResult $out
    exit 0
}

if ($Region) {
    $parts = @($Region -split '[,\s]+' | Where-Object { $_ -ne '' })
    if ($parts.Count -ne 4) { throw 'Region must be "x,y,width,height" in physical pixels.' }
    $rx = [int]$parts[0]; $ry = [int]$parts[1]; $rw = [int]$parts[2]; $rh = [int]$parts[3]
}
elseif ($Screen -eq 'primary') {
    $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $rx = [int]$b.X; $ry = [int]$b.Y; $rw = [int]$b.Width; $rh = [int]$b.Height
}
elseif ($Screen -match '^\d+$') {
    $idx = [int]$Screen
    if ($idx -lt 1 -or $idx -gt $screens.Count) { throw "Screen index $idx is out of range (1..$($screens.Count)). Use -List to see monitors." }
    $b = $screens[$idx - 1].Bounds
    $rx = [int]$b.X; $ry = [int]$b.Y; $rw = [int]$b.Width; $rh = [int]$b.Height
}
elseif ($Screen -eq 'all') {
    # Virtual desktop spanning every monitor (can include the negative-coordinate monitor on the left/top).
    $minX = ($screens | ForEach-Object { $_.Bounds.Left } | Measure-Object -Minimum).Minimum
    $minY = ($screens | ForEach-Object { $_.Bounds.Top } | Measure-Object -Minimum).Minimum
    $maxX = ($screens | ForEach-Object { $_.Bounds.Right } | Measure-Object -Maximum).Maximum
    $maxY = ($screens | ForEach-Object { $_.Bounds.Bottom } | Measure-Object -Maximum).Maximum
    $rx = [int]$minX; $ry = [int]$minY; $rw = [int]($maxX - $minX); $rh = [int]($maxY - $minY)
}
else {
    throw "Unknown -Screen value '$Screen'. Use 'all', 'primary' or a monitor index from -List."
}

if ($rw -le 0 -or $rh -le 0) { throw 'Capture width and height must be positive.' }

if (-not $OutFile) {
    $outDir = Join-Path $env:TEMP 'opencode\screen'
    if (-not (Test-Path -LiteralPath $outDir)) { [void](New-Item -ItemType Directory -Path $outDir -Force) }
    $OutFile = Join-Path $outDir ('shot-{0}.{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss-fff'), $Format)
}
else {
    $OutFile = [System.IO.Path]::GetFullPath($OutFile)
    $parent = Split-Path -Parent $OutFile
    if ($parent -and -not (Test-Path -LiteralPath $parent)) { [void](New-Item -ItemType Directory -Path $parent -Force) }
}

$bmp = [System.Drawing.Bitmap]::new($rw, $rh, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
try {
    $g.CopyFromScreen($rx, $ry, 0, 0, [System.Drawing.Size]::new($rw, $rh), [System.Drawing.CopyPixelOperation]::SourceCopy)
}
finally {
    $g.Dispose()
}

$final = $bmp
if ($MaxWidth -gt 0 -and $rw -gt $MaxWidth) {
    $nh = [int][Math]::Round($rh * $MaxWidth / $rw)
    $scaled = [System.Drawing.Bitmap]::new($MaxWidth, $nh, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $sg = [System.Drawing.Graphics]::FromImage($scaled)
    $sg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $sg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $sg.DrawImage($bmp, 0, 0, $MaxWidth, $nh)
    $sg.Dispose()
    $bmp.Dispose()
    $final = $scaled
}

$iw = $final.Width
$ih = $final.Height
try {
    if ($Format -eq 'jpg') {
        $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
        $ep = [System.Drawing.Imaging.EncoderParameters]::new(1)
        $ep.Param[0] = [System.Drawing.Imaging.EncoderParameter]::new([System.Drawing.Imaging.Encoder]::Quality, [int64]$Quality)
        $final.Save($OutFile, $codec, $ep)
        $ep.Dispose()
    }
    else {
        $final.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
    }
}
finally {
    $final.Dispose()
}

Write-JsonResult ([pscustomobject]@{
    path         = $OutFile
    imageWidth   = $iw
    imageHeight  = $ih
    screenX      = $rx
    screenY      = $ry
    screenWidth  = $rw
    screenHeight = $rh
    scale        = [Math]::Round($iw / $rw, 4)
    bytes        = (Get-Item -LiteralPath $OutFile).Length
})
