# Video and audio helpers built on ffmpeg / ffprobe (also used together with CapCut, see SKILL.md).
# ffmpeg is looked up in: $env:FFMPEG_PATH, PATH, %LOCALAPPDATA%\Microsoft\WinGet\Links, common tool folders.
# Every action prints one line of JSON. Outputs default to %TEMP%\opencode\media\video\.
#
#   video.ps1 probe         -File "C:\clip.mp4"
#   video.ps1 trim          -File in.mp4 [-Start 00:00:02] [-End 00:00:08] [-OutFile out.mp4] [-Reencode]
#   video.ps1 concat        -Files "a.mp4,b.mp4,c.mp4" [-OutFile out.mp4] [-Reencode]
#   video.ps1 extract-audio -File in.mp4 [-OutFile out.mp3] [-Bitrate 192k]
#   video.ps1 add-music     -File in.mp4 -Audio music.mp3 [-OutFile out.mp4] [-Volume 0.3] [-Mix] [-NoLoop]
#   video.ps1 speed         -File in.mp4 -Factor 1.25 [-OutFile out.mp4]
#   video.ps1 thumbnail     -File in.mp4 [-Time 00:00:03] [-OutFile frame.jpg] [-Width 1280]
#   video.ps1 capcut        (find the installed CapCut editor; launch it with app.ps1 start -Target <exe>)
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('probe', 'trim', 'concat', 'extract-audio', 'add-music', 'speed', 'thumbnail', 'capcut')]
    [string]$Action,
    [string]$File,
    [string]$Files,
    [string]$Audio,
    [string]$Start,
    [string]$End,
    [string]$Time = '00:00:01',
    [string]$OutFile,
    [string]$Bitrate = '192k',
    [int]$Width = 0,
    [double]$Factor = 1,
    [double]$Volume = 0.3,
    [switch]$Reencode,
    [switch]$Mix,
    [switch]$NoLoop
)

. (Join-Path $PSScriptRoot 'common.ps1')

function Resolve-Tool([string]$Name) {
    $candidates = @()
    if ($Name -eq 'ffmpeg' -and $env:FFMPEG_PATH) { $candidates += $env:FFMPEG_PATH }
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $candidates += $cmd.Source }
    $candidates += (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\$Name.exe")
    $candidates += (Join-Path $env:ProgramData "chocolatey\bin\$Name.exe")
    foreach ($c in $candidates) { if ($c -and (Test-Path -LiteralPath $c)) { return $c } }
    # Fall back to ffmpeg bundled with CapCut (limited encoder set, but has ffprobe next to it).
    $cc = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'CapCut\Apps') -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | ForEach-Object { Join-Path $_.FullName ($Name + '.exe') } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($cc) { return $cc }
    throw "$Name not found. Install ffmpeg (https://ffmpeg.org/download.html) or set FFMPEG_PATH."
}

$ffmpeg = Resolve-Tool 'ffmpeg'
$ffprobe = Resolve-Tool 'ffprobe'

# Old ffmpeg builds (before 2013) do not know -hide_banner - detect once.
$script:FfPrefix = @()
$prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
try {
    $null = & $ffmpeg -hide_banner -version 2>&1
    if ($LASTEXITCODE -eq 0) { $script:FfPrefix = @('-hide_banner') }
} finally { $ErrorActionPreference = $prevEap }

function Invoke-FFmpeg {
    param([string[]]$Arguments)
    $all = @('-y') + $script:FfPrefix + @('-loglevel', 'error') + $Arguments
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try {
        $out = & $ffmpeg @all 2>&1 | ForEach-Object { [string]$_ }
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    if ($code -ne 0) {
        $msg = (@($out) | Select-Object -Last 4) -join ' | '
        throw "ffmpeg failed (exit $code): $msg"
    }
}

function Get-MediaInfo([string]$Path) {
    $raw = & $ffprobe -v error -print_format json -show_format -show_streams $Path 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $raw) { throw "ffprobe could not read '$Path'." }
    $j = ($raw -join "`n") | ConvertFrom-Json
    $v = @($j.streams | Where-Object { $_.codec_type -eq 'video' } | Select-Object -First 1)
    $a = @($j.streams | Where-Object { $_.codec_type -eq 'audio' } | Select-Object -First 1)
    $res = $null
    if ($v.Count -gt 0) {
        $fps = $null
        foreach ($r in @($v[0].avg_frame_rate, $v[0].r_frame_rate)) {
            if ($r -and $r -match '^(\d+)/(\d+)$' -and [int]$Matches[2] -gt 0 -and [int]$Matches[1] -gt 0) { $fps = [Math]::Round([double]$Matches[1] / [double]$Matches[2], 2); break }
        }
        $res = [pscustomobject]@{ codec = [string]$v[0].codec_name; width = [int]$v[0].width; height = [int]$v[0].height; fps = $fps }
    }
    return [pscustomobject]@{
        path     = $Path
        duration = if ($j.format.duration) { [Math]::Round([double]$j.format.duration, 2) } else { $null }
        sizeMB   = if ($j.format.size) { [Math]::Round([double]$j.format.size / 1MB, 2) } else { $null }
        bitrate  = if ($j.format.bit_rate) { [int]$j.format.bit_rate } else { $null }
        video    = $res
        audio    = if ($a.Count -gt 0) { [pscustomobject]@{ codec = [string]$a[0].codec_name; sampleRate = [string]$a[0].sample_rate; channels = [int]$a[0].channels } } else { $null }
    }
}

function Get-VideoEncoder {
    $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $enc = (& $ffmpeg @FfPrefix -encoders 2>&1 | Out-String) } finally { $ErrorActionPreference = $prev }
    if ($enc -match '\blibx264\b') { return @('-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-pix_fmt', 'yuv420p') }
    if ($enc -match '\blibopenh264\b') { return @('-c:v', 'libopenh264', '-b:v', '4M') }
    if ($enc -match '\bh264_nvenc\b') { return @('-c:v', 'h264_nvenc', '-preset', 'p4', '-cq', '23', '-pix_fmt', 'yuv420p') }
    if ($enc -match '\bmpeg4\b') { return @('-c:v', 'mpeg4', '-q:v', '4') }
    throw 'No usable H.264/MPEG-4 encoder found in this ffmpeg build. Install a full ffmpeg build and set FFMPEG_PATH.'
}

function Resolve-OutPath([string]$Given, [string]$DefaultName) {
    if ($Given) {
        $p = [System.IO.Path]::GetFullPath($Given)
        $parent = Split-Path -Parent $p
        if ($parent -and -not (Test-Path -LiteralPath $parent)) { [void](New-Item -ItemType Directory -Path $parent -Force) }
        return $p
    }
    $dir = Join-Path $env:TEMP 'opencode\media\video'
    if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
    return (Join-Path $dir $DefaultName)
}

function Assert-File([string]$Path) {
    if (-not $Path) { throw "Action '$Action' requires -File." }
    if (-not (Test-Path -LiteralPath $Path)) { throw "File not found: $Path" }
    return [System.IO.Path]::GetFullPath($Path)
}

function ConvertTo-Seconds([string]$Ts) {
    if (-not $Ts) { return $null }
    $parts = @($Ts -split ':')
    $sec = 0.0
    foreach ($p in $parts) { $sec = $sec * 60 + [double]::Parse($p, [System.Globalization.CultureInfo]::InvariantCulture) }
    return $sec
}

if ($Action -eq 'capcut') {
    $found = @()
    $roots = @((Join-Path $env:LOCALAPPDATA 'CapCut\Apps'), (Join-Path ${env:ProgramFiles} 'CapCut'), (Join-Path ${env:ProgramFiles(x86)} 'CapCut'))
    foreach ($r in $roots) {
        if (Test-Path -LiteralPath $r) {
            $found += @(Get-ChildItem -LiteralPath $r -Recurse -Filter 'CapCut.exe' -ErrorAction SilentlyContinue | Select-Object -First 20)
        }
    }
    $cmd = Get-Command 'CapCut.exe' -ErrorAction SilentlyContinue
    if ($cmd) { $found += Get-Item -LiteralPath $cmd.Source -ErrorAction SilentlyContinue }
    $best = $found | Where-Object { $_ -and $_.FullName } | Sort-Object { try { [version]($_.Directory.Name -replace '[^\d\.].*$', '') } catch { [version]'0.0' } } -Descending | Select-Object -First 1
    if (-not $best) { throw 'CapCut is not installed (not found under %LOCALAPPDATA%\CapCut\Apps or Program Files).' }
    Write-JsonResult ([pscustomobject]@{
            action   = 'capcut'
            found    = $true
            exe      = $best.FullName
            version  = $best.Directory.Name
            hint     = 'Launch with: app.ps1 start -Target "' + $best.FullName + '". Editing steps (import, split, captions, transitions, export) are GUI actions - see the CapCut section in SKILL.md.'
            ffmpegAt = (Join-Path $best.DirectoryName 'ffmpeg.exe')
        })
}
elseif ($Action -eq 'probe') {
    $f = Assert-File $File
    $info = Get-MediaInfo $f
    $info | Add-Member -NotePropertyName action -NotePropertyValue 'probe' -PassThru | Select-Object action, path, duration, sizeMB, bitrate, video, audio | ForEach-Object { Write-JsonResult $_ }
}
elseif ($Action -eq 'trim') {
    $f = Assert-File $File
    $info = Get-MediaInfo $f
    $startSec = if ($Start) { ConvertTo-Seconds $Start } else { 0 }
    $endSec = if ($End) { ConvertTo-Seconds $End } else { [double]$info.duration }
    if ($endSec -le $startSec) { throw '-End must be greater than -Start.' }
    $dur = $endSec - $startSec
    $out = Resolve-OutPath $OutFile ([System.IO.Path]::GetFileNameWithoutExtension($f) + '-trim.mp4')
    $args2 = @('-ss', [string]$startSec, '-i', $f, '-t', [string]$dur)
    if ($Reencode) { $args2 += (Get-VideoEncoder) + @('-c:a', 'aac', '-strict', '-2', '-b:a', '192k') } else { $args2 += @('-c', 'copy') }
    $args2 += @('-movflags', '+faststart', $out)
    Invoke-FFmpeg $args2
    $o = Get-MediaInfo $out
    Write-JsonResult ([pscustomobject]@{ action = 'trim'; path = $o.path; startSec = $startSec; durationSec = $o.duration; sizeMB = $o.sizeMB; reencoded = [bool]$Reencode })
}
elseif ($Action -eq 'concat') {
    if (-not $Files) { throw 'concat requires -Files "a.mp4,b.mp4,...".' }
    $list = @($Files -split ',' | ForEach-Object { $_.Trim().Trim('"') } | Where-Object { $_ })
    if ($list.Count -lt 2) { throw 'concat needs at least two files.' }
    $full = @()
    foreach ($p in $list) { if (-not (Test-Path -LiteralPath $p)) { throw "File not found: $p" }; $full += [System.IO.Path]::GetFullPath($p) }
    $out = Resolve-OutPath $OutFile ('concat-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.mp4')
    $listFile = Join-Path $env:TEMP ('sc-concat-' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
    try {
        $lines = $full | ForEach-Object { "file '" + ($_ -replace "'", "'\''" -replace '\\', '/') + "'" }
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllLines($listFile, [string[]]$lines, $utf8NoBom)
        $args2 = @('-f', 'concat', '-safe', '0', '-i', $listFile)
        if ($Reencode) { $args2 += (Get-VideoEncoder) + @('-c:a', 'aac', '-strict', '-2', '-b:a', '192k') } else { $args2 += @('-c', 'copy') }
        $args2 += @('-movflags', '+faststart', $out)
        try { Invoke-FFmpeg $args2 }
        catch {
            if ($Reencode) { throw }
            # Different codecs/parameters: fall back to re-encoding.
            $args2 = @('-f', 'concat', '-safe', '0', '-i', $listFile) + (Get-VideoEncoder) + @('-c:a', 'aac', '-strict', '-2', '-b:a', '192k', '-movflags', '+faststart', $out)
            Invoke-FFmpeg $args2
        }
    }
    finally { Remove-Item -LiteralPath $listFile -Force -ErrorAction SilentlyContinue }
    $o = Get-MediaInfo $out
    Write-JsonResult ([pscustomobject]@{ action = 'concat'; path = $o.path; inputs = $full.Count; durationSec = $o.duration; sizeMB = $o.sizeMB })
}
elseif ($Action -eq 'extract-audio') {
    $f = Assert-File $File
    $out = Resolve-OutPath $OutFile ([System.IO.Path]::GetFileNameWithoutExtension($f) + '.mp3')
    Invoke-FFmpeg @('-i', $f, '-vn', '-acodec', 'libmp3lame', '-b:a', $Bitrate, $out)
    Write-JsonResult ([pscustomobject]@{ action = 'extract-audio'; path = $out; bytes = (Get-Item -LiteralPath $out).Length })
}
elseif ($Action -eq 'add-music') {
    $f = Assert-File $File
    if (-not $Audio) { throw 'add-music requires -Audio <music file>.' }
    if (-not (Test-Path -LiteralPath $Audio)) { throw "Audio file not found: $Audio" }
    $audioFull = [System.IO.Path]::GetFullPath($Audio)
    $vi = Get-MediaInfo $f
    $ai = Get-MediaInfo $audioFull
    $out = Resolve-OutPath $OutFile ([System.IO.Path]::GetFileNameWithoutExtension($f) + '-music.mp4')
    $volText = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0}', $Volume)
    $outDur = if (-not $NoLoop -and $ai.duration -gt 0 -and $vi.duration -gt $ai.duration) { [double]$vi.duration } else { $null }

    $audioArgs = @()
    if ($outDur) {
        # Repeat the music file through the concat demuxer until it covers the video (works with every ffmpeg build).
        $reps = [Math]::Min(200, [int][Math]::Ceiling($outDur / [double]$ai.duration) + 1)
        $listFile = Join-Path $env:TEMP ('sc-loop-' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
        $line = "file '" + ($audioFull -replace "'", "'\''" -replace '\\', '/') + "'"
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllLines($listFile, [string[]]@(1..$reps | ForEach-Object { $line }), $utf8NoBom)
        $audioArgs = @('-f', 'concat', '-safe', '0', '-i', $listFile)
    } else {
        $audioArgs = @('-i', $audioFull)
    }
    try {
        if ($Mix -and $vi.audio) {
            $fc = "[1:a]volume=$volText[m];[0:a][m]amix=inputs=2:duration=first:dropout_transition=2[a]"
            $args2 = @('-i', $f) + $audioArgs + @('-filter_complex', $fc, '-map', '0:v:0', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-strict', '-2', '-b:a', '192k', '-shortest', '-movflags', '+faststart', $out)
        } else {
            $fc = "[1:a]volume=$volText[a]"
            $args2 = @('-i', $f) + $audioArgs + @('-filter_complex', $fc, '-map', '0:v:0', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-strict', '-2', '-b:a', '192k', '-shortest', '-movflags', '+faststart', $out)
        }
        Invoke-FFmpeg $args2
    }
    finally {
        if ($listFile -and (Test-Path -LiteralPath $listFile)) { Remove-Item -LiteralPath $listFile -Force -ErrorAction SilentlyContinue }
    }
    $o = Get-MediaInfo $out
    Write-JsonResult ([pscustomobject]@{ action = 'add-music'; path = $o.path; durationSec = $o.duration; sizeMB = $o.sizeMB; mixedWithOriginal = [bool]($Mix -and $vi.audio); looped = [bool]$outDur; volume = $Volume })
}
elseif ($Action -eq 'speed') {
    $f = Assert-File $File
    if ($Factor -le 0.1 -or $Factor -gt 8) { throw '-Factor must be between 0.1 and 8 (0.5 = half speed, 2 = double speed).' }
    $info = Get-MediaInfo $f
    $out = Resolve-OutPath $OutFile ([System.IO.Path]::GetFileNameWithoutExtension($f) + '-x' + ([string]$Factor).Replace(',', '.') + '.mp4')
    $fInv = [string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0}', $Factor)
    # atempo accepts 0.5..2.0 per instance - chain instances for larger factors.
    $filters = @(); $rem = $Factor
    while ($rem -gt 2.0) { $filters += 'atempo=2.0'; $rem = $rem / 2.0 }
    while ($rem -lt 0.5) { $filters += 'atempo=0.5'; $rem = $rem / 0.5 }
    $filters += ('atempo=' + ([string]::Format([System.Globalization.CultureInfo]::InvariantCulture, '{0}', $rem)))
    $atempo = $filters -join ','
    if ($info.audio) {
        $fc = "[0:v]setpts=PTS/$fInv[v];[0:a]$atempo[a]"
        $args2 = @('-i', $f, '-filter_complex', $fc, '-map', '[v]', '-map', '[a]') + (Get-VideoEncoder) + @('-c:a', 'aac', '-strict', '-2', '-b:a', '192k', '-movflags', '+faststart', $out)
    } else {
        $args2 = @('-i', $f, '-vf', "setpts=PTS/$fInv", '-an') + (Get-VideoEncoder) + @('-movflags', '+faststart', $out)
    }
    Invoke-FFmpeg $args2
    $o = Get-MediaInfo $out
    Write-JsonResult ([pscustomobject]@{ action = 'speed'; path = $o.path; factor = $Factor; durationSec = $o.duration; sizeMB = $o.sizeMB })
}
elseif ($Action -eq 'thumbnail') {
    $f = Assert-File $File
    $out = Resolve-OutPath $OutFile ([System.IO.Path]::GetFileNameWithoutExtension($f) + '-frame.jpg')
    $vf = if ($Width -gt 0) { "scale=${Width}:-1" } else { 'scale=trunc(iw/2)*2:trunc(ih/2)*2' }
    $args2 = @('-ss', $Time, '-i', $f, '-vframes', '1', '-vf', $vf, '-q:v', '2', $out)
    try { Invoke-FFmpeg $args2 }
    catch {
        # Very short clip or seek past the end: grab the first frame.
        Invoke-FFmpeg @('-i', $f, '-vframes', '1', '-vf', $vf, '-q:v', '2', $out)
    }
    $bmp = [System.Drawing.Image]::FromFile($out)
    try { $w = $bmp.Width; $h = $bmp.Height } finally { $bmp.Dispose() }
    Write-JsonResult ([pscustomobject]@{ action = 'thumbnail'; path = $out; width = $w; height = $h; bytes = (Get-Item -LiteralPath $out).Length })
}
