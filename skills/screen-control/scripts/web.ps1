# Web research and free media lookup. Read-only on the computer, but it sends requests to the internet.
#
#   web.ps1 search   -Query "opencode ai agent" [-Count 8] [-Engine ddg|bing]
#   web.ps1 fetch    -Url "https://example.com/page" [-MaxChars 4000] [-Html]
#   web.ps1 download -Url "https://site/file.zip" [-OutFile "C:\path\file.zip"] [-OutDir "C:\dir"]
#   web.ps1 image    -Query "red fox" [-Count 6] [-Download] [-Index 1] [-OutDir "C:\dir"]
#   web.ps1 image    -Url "https://site/photo.jpg" -Download [-OutFile "C:\path\photo.jpg"]
#   web.ps1 music    -Query "lofi hip hop" [-Count 6] [-Download] [-Index 1] [-OutDir "C:\dir"]
#
# Search: DuckDuckGo HTML (default, falls back to Bing). Images: Openverse (CC-licensed works, with attribution data).
# Music: Internet Archive audio search (check each item's license before publishing a video with it).
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('search', 'fetch', 'download', 'image', 'music')]
    [string]$Action,
    [string]$Query,
    [string]$Url,
    [string]$OutFile,
    [string]$OutDir,
    [int]$Count = 6,
    [int]$Index = 1,
    [int]$MaxChars = 4000,
    [ValidateSet('ddg', 'bing')][string]$Engine = 'ddg',
    [switch]$Download,
    [switch]$Html,
    [switch]$Json
)

. (Join-Path $PSScriptRoot 'common.ps1')

function Get-DefaultOutDir([string]$Kind) {
    $d = Join-Path $env:TEMP (Join-Path 'opencode\media' $Kind)
    if (-not (Test-Path -LiteralPath $d)) { [void](New-Item -ItemType Directory -Path $d -Force) }
    return $d
}

function Get-SafeFileName([string]$Name) {
    $n = [System.IO.Path]::GetFileName($Name)
    foreach ($ch in [System.IO.Path]::GetInvalidFileNameChars()) { $n = $n.Replace([string]$ch, '_') }
    if (-not $n) { $n = 'file' }
    if ($n.Length -gt 120) { $n = $n.Substring(0, 120) }
    return $n
}

function Save-UrlToFile([string]$Uri, [string]$Path) {
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) { [void](New-Item -ItemType Directory -Path $parent -Force) }
    $ProgressPreference = 'SilentlyContinue'
    # Do not advertise image/webp: many CDNs (Flickr etc.) then serve the original JPG/PNG that GDI+ and Photoshop can open.
    $r = Invoke-WebRequest -Uri $Uri -OutFile $Path -UseBasicParsing -TimeoutSec 180 -UserAgent $script:UserAgent -Headers @{ Accept = 'image/jpeg,image/png,image/gif,application/octet-stream,*/*;q=0.8' } -PassThru
    $ct = ''
    try { $ct = [string]$r.Headers['Content-Type'] } catch { }
    return [pscustomobject]@{ path = $Path; bytes = (Get-Item -LiteralPath $Path).Length; contentType = $ct }
}

function Search-DuckDuckGo([string]$Q, [int]$N) {
    $body = @{ q = $Q; kl = 'wt-wt' }
    $r = Invoke-WebRequest -Uri 'https://html.duckduckgo.com/html/' -Method Post -Body $body -UseBasicParsing -TimeoutSec 30 -UserAgent $script:UserAgent
    $html = $r.Content
    $links = [regex]::Matches($html, '(?s)<a[^>]*class="result__a"[^>]*href="([^"]+)"[^>]*>(.*?)</a>')
    $snips = [regex]::Matches($html, '(?s)class="result__snippet"[^>]*>(.*?)</a>')
    $out = @()
    for ($i = 0; $i -lt $links.Count -and $out.Count -lt $N; $i++) {
        $href = [System.Net.WebUtility]::HtmlDecode($links[$i].Groups[1].Value)
        if ($href -match 'uddg=([^&]+)') { $href = [uri]::UnescapeDataString($Matches[1]) }
        if ($href -match '^//') { $href = 'https:' + $href }
        $title = (ConvertFrom-HtmlText $links[$i].Groups[2].Value) -replace "`n", ' '
        $snip = ''
        if ($i -lt $snips.Count) { $snip = (ConvertFrom-HtmlText $snips[$i].Groups[1].Value) -replace "`n", ' ' }
        if ($href -match '^https?://' -and $href -notmatch 'duckduckgo\.com') {
            $out += [pscustomobject]@{ title = $title.Trim(); url = $href; snippet = $snip.Trim() }
        }
    }
    return $out
}

function Search-Bing([string]$Q, [int]$N) {
    $u = 'https://www.bing.com/search?q=' + [uri]::EscapeDataString($Q) + '&setlang=en&count=' + $N
    $r = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 30 -UserAgent $script:UserAgent
    $out = @()
    foreach ($m in [regex]::Matches($r.Content, '(?s)<li class="b_algo".*?<h2[^>]*>\s*<a[^>]*href="([^"]+)"[^>]*>(.*?)</a>(.*?)</li>')) {
        if ($out.Count -ge $N) { break }
        $href = [System.Net.WebUtility]::HtmlDecode($m.Groups[1].Value)
        $title = (ConvertFrom-HtmlText $m.Groups[2].Value) -replace "`n", ' '
        $snip = ''
        $pm = [regex]::Match($m.Groups[3].Value, '(?s)<p[^>]*>(.*?)</p>')
        if ($pm.Success) { $snip = (ConvertFrom-HtmlText $pm.Groups[1].Value) -replace "`n", ' ' }
        if ($href -match '^https?://') { $out += [pscustomobject]@{ title = $title.Trim(); url = $href; snippet = $snip.Trim() } }
    }
    return $out
}

if ($Action -eq 'search') {
    if (-not $Query) { throw 'search requires -Query.' }
    if ($Count -lt 1) { throw '-Count must be at least 1.' }
    $results = @()
    $used = $Engine
    if ($Engine -eq 'ddg') {
        try { $results = @(Search-DuckDuckGo $Query $Count) } catch { $results = @() }
        if ($results.Count -eq 0) { $used = 'bing'; $results = @(Search-Bing $Query $Count) }
    } else {
        try { $results = @(Search-Bing $Query $Count) } catch { $results = @() }
        if ($results.Count -eq 0) { $used = 'ddg'; $results = @(Search-DuckDuckGo $Query $Count) }
    }
    if ($results.Count -eq 0) { throw "No results for '$Query' (search engines returned nothing or blocked the request)." }
    Write-JsonResult ([pscustomobject]@{ action = 'search'; engine = $used; query = $Query; count = $results.Count; results = $results })
}
elseif ($Action -eq 'fetch') {
    if (-not $Url) { throw 'fetch requires -Url.' }
    if ($Url -notmatch '^https?://') { throw 'Only http(s) URLs are supported.' }
    $r = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 40 -UserAgent $script:UserAgent -MaximumRedirection 5
    $raw = [string]$r.Content
    $title = ''
    $tm = [regex]::Match($raw, '(?is)<title[^>]*>(.*?)</title>')
    if ($tm.Success) { $title = [System.Net.WebUtility]::HtmlDecode(($tm.Groups[1].Value -replace '\s+', ' ')).Trim() }
    if ($Html) {
        $text = $raw
        if ($MaxChars -gt 0 -and $text.Length -gt $MaxChars) { $text = $text.Substring(0, $MaxChars) }
    } else {
        $text = ConvertFrom-HtmlText $raw
        if ($MaxChars -gt 0 -and $text.Length -gt $MaxChars) { $text = $text.Substring(0, $MaxChars) + "`n...[truncated]" }
    }
    Write-JsonResult ([pscustomobject]@{ action = 'fetch'; url = $Url; status = [int]$r.StatusCode; title = $title; text = $text })
}
elseif ($Action -eq 'download') {
    if (-not $Url) { throw 'download requires -Url.' }
    if ($Url -notmatch '^https?://') { throw 'Only http(s) URLs are supported.' }
    if (-not $OutFile) {
        $dir = if ($OutDir) { $OutDir } else { Get-DefaultOutDir 'downloads' }
        $name = 'download.bin'
        try { $u = [uri]$Url; if ($u.AbsolutePath -and $u.AbsolutePath -ne '/') { $name = Get-SafeFileName ([uri]::UnescapeDataString($u.AbsolutePath)) } } catch { }
        $OutFile = Join-Path $dir $name
    } else {
        $OutFile = [System.IO.Path]::GetFullPath($OutFile)
    }
    $s = Save-UrlToFile $Url $OutFile
    Write-JsonResult ([pscustomobject]@{ action = 'download'; url = $Url; path = $s.path; bytes = $s.bytes; contentType = $s.contentType })
}
elseif ($Action -eq 'image') {
function Test-ImageFile([string]$Path) {
    try {
        $fs = [System.IO.File]::OpenRead($Path)
        try {
            $b = New-Object byte[] 12
            $n = $fs.Read($b, 0, 12)
        } finally { $fs.Dispose() }
        if ($n -ge 3 -and $b[0] -eq 0xFF -and $b[1] -eq 0xD8 -and $b[2] -eq 0xFF) { return 'jpg' }
        if ($n -ge 8 -and $b[0] -eq 0x89 -and $b[1] -eq 0x50 -and $b[2] -eq 0x4E -and $b[3] -eq 0x47) { return 'png' }
        if ($n -ge 4 -and $b[0] -eq 0x47 -and $b[1] -eq 0x49 -and $b[2] -eq 0x46) { return 'gif' }
        if ($n -ge 2 -and $b[0] -eq 0x42 -and $b[1] -eq 0x4D) { return 'bmp' }
        if ($n -ge 12 -and $b[0] -eq 0x52 -and $b[1] -eq 0x49 -and $b[2] -eq 0x46 -and $b[3] -eq 0x46 -and $b[8] -eq 0x57 -and $b[9] -eq 0x45 -and $b[10] -eq 0x42 -and $b[11] -eq 0x50) { return 'webp' }
    } catch { }
    return 'unknown'
}

    $imgDir = if ($OutDir) { $OutDir } else { Get-DefaultOutDir 'images' }
    if ($Url) {
        # Direct download of a known image URL.
        if (-not $Download) { Write-JsonResult ([pscustomobject]@{ action = 'image'; url = $Url; note = 'Pass -Download to save this URL to disk.' }); exit 0 }
        $target = if ($OutFile) { [System.IO.Path]::GetFullPath($OutFile) } else { Join-Path $imgDir (Get-SafeFileName ([uri]::UnescapeDataString(([uri]$Url).AbsolutePath))) }
        $s = Save-UrlToFile $Url $target
        Write-JsonResult ([pscustomobject]@{ action = 'image'; mode = 'direct'; url = $Url; path = $s.path; bytes = $s.bytes; contentType = $s.contentType })
        exit 0
    }
    if (-not $Query) { throw 'image requires -Query (or -Url).' }
    $u = 'https://api.openverse.org/v1/images/?q=' + [uri]::EscapeDataString($Query) + '&page_size=' + $Count + '&license_type=commercial&mature=false&extension=jpg'
    $r = Invoke-RestMethod -Uri $u -Headers @{ 'User-Agent' = 'screen-control-skill/2.0 (https://github.com/mousrobys/opencode-screen-control)' } -TimeoutSec 30
    $items = @()
    foreach ($it in @($r.results)) {
        $items += [pscustomobject]@{
            title       = [string]$it.title
            creator     = [string]$it.creator
            license     = [string]$it.license + ' ' + [string]$it.license_version
            source      = [string]$it.source
            url         = [string]$it.url
            thumbnail   = [string]$it.thumbnail
            width       = $it.width
            height      = $it.height
            page        = [string]$it.foreign_landing_url
            attribution = ('"{0}" by {1} — {2} ({3})' -f $it.title, $it.creator, $it.source, $it.license)
        }
    }
    if ($items.Count -eq 0) { throw "No images found for '$Query'." }
    $saved = $null
    if ($Download) {
        if ($Index -lt 1 -or $Index -gt $items.Count) { throw "-Index $Index is out of range (1..$($items.Count))." }
        $preferred = @{ jpg = 1; png = 2; gif = 3; bmp = 4; webp = 5; unknown = 6 }
        $best = $null
        $fallbackFiles = @()
        # Some CDNs (Rawpixel etc.) serve WebP even for ".jpg" URLs, which GDI+ cannot open.
        # Try up to 6 results starting from -Index and keep the first JPEG/PNG/GIF/BMP; WebP is kept only as a last resort.
        for ($k = $Index - 1; $k -lt $items.Count -and $k -lt ($Index - 1 + 6); $k++) {
            $pick = $items[$k]
            $ext = '.jpg'
            try { $p = ([uri]$pick.url).AbsolutePath; if ([System.IO.Path]::GetExtension($p)) { $ext = [System.IO.Path]::GetExtension($p) } } catch { }
            $finalTarget = if ($OutFile -and $k -eq ($Index - 1) -and -not $best) { [System.IO.Path]::GetFullPath($OutFile) } else { Join-Path $imgDir (Get-SafeFileName ($pick.title + $ext)) }
            $tmpTarget = Join-Path $imgDir ('cand-' + [guid]::NewGuid().ToString('N').Substring(0, 8) + $ext)
            try { $s = Save-UrlToFile $pick.url $tmpTarget } catch { continue }
            $fmt = Test-ImageFile $s.path
            $cand = [pscustomobject]@{ path = $s.path; bytes = $s.bytes; format = $fmt; attribution = $pick.attribution; license = $pick.license; page = $pick.page; resultIndex = $k + 1; url = $pick.url }
            if ($fmt -in @('jpg', 'png', 'gif', 'bmp')) {
                if (Test-Path -LiteralPath $finalTarget) { Remove-Item -LiteralPath $finalTarget -Force -ErrorAction SilentlyContinue }
                Move-Item -LiteralPath $s.path -Destination $finalTarget -Force
                $cand.path = $finalTarget
                if ($best -and $best.path -ne $finalTarget -and (Test-Path -LiteralPath $best.path)) { Remove-Item -LiteralPath $best.path -Force -ErrorAction SilentlyContinue }
                $best = $cand
                break
            }
            if ($null -eq $best -or $preferred[$fmt] -lt $preferred[$best.format]) {
                if ($best -and (Test-Path -LiteralPath $best.path)) { Remove-Item -LiteralPath $best.path -Force -ErrorAction SilentlyContinue }
                $best = $cand
            } else {
                Remove-Item -LiteralPath $s.path -Force -ErrorAction SilentlyContinue
            }
        }
        if ($best) {
            if ($best.format -in @('webp', 'unknown')) {
                # Rejected candidates are gone; keep only the best fallback.
                if ($best.path -like '*cand-*') {
                    $tmpFinal = if ($OutFile) { [System.IO.Path]::GetFullPath($OutFile) } else { Join-Path $imgDir (Get-SafeFileName ('image-' + (Get-Date -Format 'HHmmss') + '.webp')) }
                    Move-Item -LiteralPath $best.path -Destination $tmpFinal -Force
                    $best.path = $tmpFinal
                }
                $best | Add-Member -NotePropertyName note -NotePropertyValue 'This CDN serves WebP or an unknown format; GDI+ (image.ps1) may not open it - try another -Index or convert it.'
            }
            $saved = $best
        }
    }
    Write-JsonResult ([pscustomobject]@{ action = 'image'; query = $Query; count = $items.Count; results = $items; saved = $saved })
}
elseif ($Action -eq 'music') {
    if (-not $Query) { throw 'music requires -Query.' }
    $musDir = if ($OutDir) { $OutDir } else { Get-DefaultOutDir 'music' }
    $q = 'mediatype:audio AND (' + $Query + ')'
    $u = 'https://archive.org/advancedsearch.php?q=' + [uri]::EscapeDataString($q) +
         '&fl%5B%5D=identifier&fl%5B%5D=title&fl%5B%5D=creator&fl%5B%5D=year&fl%5B%5D=licenseurl&fl%5B%5D=downloads&fl%5B%5D=description' +
         '&sort%5B%5D=downloads+desc&rows=' + [Math]::Max(1, $Count) + '&page=1&output=json'
    $r = Invoke-RestMethod -Uri $u -UserAgent $script:UserAgent -TimeoutSec 30
    $items = @()
    foreach ($d in @($r.response.docs)) {
        $meta = $null
        try { $meta = Invoke-RestMethod -Uri ('https://archive.org/metadata/' + [string]$d.identifier) -UserAgent $script:UserAgent -TimeoutSec 30 } catch { }
        $files = @()
        if ($meta) {
            foreach ($f in @($meta.files)) {
                if ([string]$f.name -match '\.(mp3|ogg|m4a|flac|opus)$' -and [string]$f.name -notmatch '(^|/)(__ia_thumb|spectrogram)') {
                    $files += [pscustomobject]@{
                        name  = [string]$f.name
                        format = [string]$f.format
                        sizeMB = if ($f.size) { [Math]::Round([double]$f.size / 1MB, 1) } else { $null }
                        lengthSec = if ($f.length) { [Math]::Round([double]$f.length, 0) } else { $null }
                        url   = 'https://archive.org/download/' + [string]$d.identifier + '/' + [uri]::EscapeDataString([string]$f.name).Replace('%2F', '/')
                    }
                }
            }
        }
        $creator = $d.creator; if ($creator -is [array]) { $creator = $creator -join ', ' }
        $title = $d.title; if ($title -is [array]) { $title = $title -join ' ' }
        $items += [pscustomobject]@{
            identifier  = [string]$d.identifier
            title       = [string]$title
            creator     = [string]$creator
            year        = [string]$d.year
            license     = [string]$d.licenseurl
            downloads   = $d.downloads
            page        = 'https://archive.org/details/' + [string]$d.identifier
            audioFiles  = $files
        }
    }
    if ($items.Count -eq 0) { throw "No audio found for '$Query'." }
    $saved = $null
    if ($Download) {
        if ($Index -lt 1 -or $Index -gt $items.Count) { throw "-Index $Index is out of range (1..$($items.Count))." }
        $pick = $items[$Index - 1]
        if ($pick.audioFiles.Count -eq 0) { throw "Item '$($pick.identifier)' has no downloadable audio files." }
        $best = $pick.audioFiles | Sort-Object { if ($_.sizeMB) { [double]$_.sizeMB } else { 1e9 } } | Select-Object -First 1
        $target = if ($OutFile) { [System.IO.Path]::GetFullPath($OutFile) } else { Join-Path $musDir (Get-SafeFileName $best.name) }
        $s = Save-UrlToFile $best.url $target
        $saved = [pscustomobject]@{ path = $s.path; bytes = $s.bytes; track = $best.name; source = $pick.page; license = $pick.license }
    }
    Write-JsonResult ([pscustomobject]@{ action = 'music'; query = $Query; count = $items.Count; results = $items; saved = $saved })
}
