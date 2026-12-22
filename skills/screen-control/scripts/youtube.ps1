# YouTube helpers: read a channel's recent uploads, analyse the style of their descriptions (template for new
# uploads) and upload videos with YouTube Data API v3 (resumable upload; optional thumbnail and playlist).
#
#   youtube.ps1 channel  -Channel "@handle" [-Count 10]                recent videos + description lengths
#   youtube.ps1 template -Channel "@handle" [-Count 15]                description structure: length, hashtags, links, timestamps, repeated lines
#   youtube.ps1 upload   -File "C:\video\final.mp4" -Title "My video" -Description "..." [-Tags "a,b"] [-CategoryId 28]
#                        [-Privacy private|unlisted|public] [-Thumbnail "C:\thumb.jpg"] [-PlaylistId PL...] -TokenFile "C:\google-token.json"
#                        (or -AccessToken / -ClientId -ClientSecret -RefreshToken; or -DescriptionFile "C:\desc.txt")
#   youtube.ps1 update   -VideoId "VIDEO_ID" [-Title ...] [-Description ... | -DescriptionFile ...] [-Tags ...] [-CategoryId ...] [-Privacy ...]
#
# Notes: uploads made by an API project that has not passed YouTube's audit are locked to private. -Channel accepts
# @handle, a channel URL, a video URL, or a UC... channel id.
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('channel', 'template', 'upload', 'update')]
    [string]$Action,
    [string]$Channel,
    [int]$Count = 10,
    [string]$File,
    [string]$Title,
    [string]$Description,
    [string]$DescriptionFile,
    [string]$Tags,
    [int]$CategoryId = 0,
    [ValidateSet('private', 'unlisted', 'public')][string]$Privacy,
    [string]$Thumbnail,
    [string]$PlaylistId,
    [string]$VideoId,
    [string]$AccessToken,
    [string]$TokenFile,
    [string]$ClientId,
    [string]$ClientSecret,
    [string]$RefreshToken
)

. (Join-Path $PSScriptRoot 'common.ps1')

$script:BrowserUa = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'

function Get-ChannelId([string]$Ch) {
    if (-not $Ch) { throw 'This action requires -Channel (@handle, channel URL, video URL or UC... id).' }
    if ($Ch -match '^(UC[\w-]{22})$') { return $Matches[1] }
    if ($Ch -match 'channel/(UC[\w-]{22})') { return $Matches[1] }
    if ($Ch -match '^@') { $url = "https://www.youtube.com/$Ch" }
    elseif ($Ch -match '^https?://') { $url = $Ch }
    else { $url = "https://www.youtube.com/@$Ch" }
    try {
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 30 -UserAgent $script:BrowserUa -Headers @{ 'Accept-Language' = 'en-US,en;q=0.9' }
    } catch {
        throw "Cannot open '$url' ($($_.Exception.Message)). Pass the UC... channel id directly to skip page lookup."
    }
    $html = [string]$r.Content
    if ($html -match '"externalId":"(UC[\w-]{22})"') { return $Matches[1] }
    if ($html -match '"channelId":"(UC[\w-]{22})"') { return $Matches[1] }
    if ($html -match 'channel/(UC[\w-]{22})') { return $Matches[1] }
    throw "Could not find a channel id on '$url'."
}

function Get-ChannelVideos([string]$Ch, [int]$Max) {
    $id = Get-ChannelId $Ch
    $rssUrl = "https://www.youtube.com/feeds/videos.xml?channel_id=$id"
    try {
        $r = Invoke-WebRequest -Uri $rssUrl -UseBasicParsing -TimeoutSec 30 -UserAgent $script:BrowserUa
    } catch {
        throw "Cannot read the channel feed '$rssUrl' ($($_.Exception.Message)). Check the channel id / network access to youtube.com."
    }
    [xml]$xml = [string]$r.Content
    $ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
    $ns.AddNamespace('a', 'http://www.w3.org/2005/Atom')
    $ns.AddNamespace('yt', 'http://www.youtube.com/xml/schemas/2015')
    $ns.AddNamespace('media', 'http://search.yahoo.com/mrss/')
    $channelName = ''
    $tn = $xml.SelectSingleNode('//a:feed/a:title', $ns); if ($tn) { $channelName = $tn.InnerText }
    $out = @()
    foreach ($e in $xml.SelectNodes('//a:entry', $ns)) {
        if ($out.Count -ge $Max) { break }
        $vid = $e.SelectSingleNode('yt:videoId', $ns)
        $t = $e.SelectSingleNode('a:title', $ns)
        $pub = $e.SelectSingleNode('a:published', $ns)
        $desc = $e.SelectSingleNode('media:group/media:description', $ns)
        $st = $e.SelectSingleNode('media:group/media:community/media:statistics', $ns)
        $views = $null
        if ($st) { try { $views = [long]$st.GetAttribute('views') } catch { } }
        $out += [pscustomobject]@{
            videoId     = if ($vid) { $vid.InnerText } else { '' }
            title       = if ($t) { $t.InnerText } else { '' }
            published   = if ($pub) { $pub.InnerText } else { '' }
            views       = $views
            url         = 'https://www.youtube.com/watch?v=' + $(if ($vid) { $vid.InnerText } else { '' })
            description = if ($desc) { $desc.InnerText } else { '' }
        }
    }
    return [pscustomobject]@{ channelId = $id; channelName = $channelName; videos = $out }
}

function Get-DescriptionAnalysis([object[]]$Videos) {
    $n = $Videos.Count
    $lens = @($Videos | ForEach-Object { $_.description.Length })
    $lineCounts = @($Videos | ForEach-Object { @($_.description -split "`r?`n" | Where-Object { $_.Trim() }).Count })
    $hashtags = @{}; $links = @{}; $firstLines = @{}; $commonLines = @{}
    $withTimestamps = 0; $withLinks = 0; $withHashtags = 0; $withEmoji = 0; $withBlankLines = 0
    $wordCounts = @{}
    foreach ($v in $Videos) {
        $d = $v.description
        if (-not $d) { continue }
        foreach ($m in [regex]::Matches($d, '#[\p{L}\p{N}_]+')) { $k = $m.Value.ToLower(); if ($hashtags.ContainsKey($k)) { $hashtags[$k]++ } else { $hashtags[$k] = 1 } }
        foreach ($m in [regex]::Matches($d, 'https?://[^\s\)\]>"'']+')) { $k = ($m.Value -replace '[.,;]+$', '').ToLower(); if ($links.ContainsKey($k)) { $links[$k]++ } else { $links[$k] = 1 } }
        if ($d -match '(?m)(^|\s)\d{1,2}:\d{2}(\s|$)') { $withTimestamps++ }
        if ($d -match 'https?://') { $withLinks++ }
        if ($d -match '#[\p{L}\p{N}_]+') { $withHashtags++ }
        if ($d -match '[\uD800-\uDBFF][\uDC00-\uDFFF]|[\u2600-\u27BF]') { $withEmoji++ }
        if ($d -match "`r?`n\s*`r?`n") { $withBlankLines++ }
        $lines = @($d -split "`r?`n")
        $firstNonEmpty = ($lines | Where-Object { $_.Trim() } | Select-Object -First 1)
        if ($firstNonEmpty) { $k = $firstNonEmpty.Trim(); if ($firstLines.ContainsKey($k)) { $firstLines[$k]++ } else { $firstLines[$k] = 1 } }
        $seen = @{}
        foreach ($ln in $lines) {
            $k = $ln.Trim()
            if ($k.Length -lt 6 -or $k.Length -gt 90) { continue }
            if ($seen.ContainsKey($k)) { continue }
            $seen[$k] = 1
            if ($commonLines.ContainsKey($k)) { $commonLines[$k]++ } else { $commonLines[$k] = 1 }
        }
        foreach ($w in [regex]::Matches($d.ToLower(), '[\p{L}]{4,}')) {
            $k = $w.Value
            if ($k -in @('http', 'https', 'www', 'com', 'this', 'that', 'with', 'your', 'from', 'have', 'will', 'more', 'into', 'they', 'what', 'when', 'about')) { continue }
            if ($wordCounts.ContainsKey($k)) { $wordCounts[$k]++ } else { $wordCounts[$k] = 1 }
        }
    }
    function TopMap($map, [int]$min, [int]$max = 12) {
        return @($map.GetEnumerator() | Where-Object { $_.Value -ge $min } | Sort-Object @{ Expression = 'Value'; Descending = $true }, @{ Expression = 'Name'; Descending = $false } | Select-Object -First $max | ForEach-Object { [pscustomobject]@{ value = $_.Name; videos = $_.Value } })
    }
    $minRepeated = [Math]::Max(1, [int][Math]::Ceiling($n * 0.5))
    $samples = @($Videos | Where-Object { $_.description } | Select-Object -First 3 | ForEach-Object { [pscustomobject]@{ title = $_.title; length = $_.description.Length; description = $_.description } })
    $sortedLens = @($lens | Sort-Object)
    return [pscustomobject]@{
        videosAnalyzed        = $n
        lengthAvg             = if ($n) { [int](($lens | Measure-Object -Average).Average) } else { 0 }
        lengthMin             = if ($n) { $sortedLens[0] } else { 0 }
        lengthMax             = if ($n) { $sortedLens[$n - 1] } else { 0 }
        lengthMedian          = if ($n) { $sortedLens[[int][Math]::Floor($n / 2)] } else { 0 }
        linesAvg              = if ($n) { [int](($lineCounts | Measure-Object -Average).Average) } else { 0 }
        usesBlankLinesIn      = $withBlankLines
        timestampsIn          = $withTimestamps
        linksIn               = $withLinks
        hashtagsIn            = $withHashtags
        emojiIn               = $withEmoji
        topHashtags           = @(TopMap $hashtags 1)
        topLinks              = @(TopMap $links $minRepeated 8)
        repeatedLines         = @(TopMap $commonLines $minRepeated 15)
        commonOpeningLines    = @(TopMap $firstLines 1 5)
        frequentWords         = @(TopMap $wordCounts ([Math]::Max(2, [int][Math]::Ceiling($n * 0.4))) 15)
        samples               = $samples
    }
}

function Read-DescriptionParam {
    if ($DescriptionFile) {
        if (-not (Test-Path -LiteralPath $DescriptionFile)) { throw "Description file not found: $DescriptionFile" }
        return [System.IO.File]::ReadAllText($DescriptionFile, [System.Text.Encoding]::UTF8).Trim()
    }
    return $Description
}

if ($Action -eq 'channel') {
    $res = Get-ChannelVideos $Channel $Count
    $rows = @($res.videos | ForEach-Object { [pscustomobject]@{ videoId = $_.videoId; title = $_.title; published = $_.published; views = $_.views; descriptionLength = $_.description.Length; url = $_.url; descriptionPreview = $(if ($_.description.Length -gt 600) { $_.description.Substring(0, 600) + '...' } else { $_.description }) } })
    Write-JsonResult ([pscustomobject]@{ action = 'channel'; channel = $Channel; channelId = $res.channelId; channelName = $res.channelName; count = $rows.Count; videos = $rows })
}
elseif ($Action -eq 'template') {
    $res = Get-ChannelVideos $Channel $Count
    if ($res.videos.Count -eq 0) { throw 'The channel feed has no videos to analyse.' }
    $a = Get-DescriptionAnalysis $res.videos
    Write-JsonResult ([pscustomobject]@{ action = 'template'; channel = $Channel; channelId = $res.channelId; channelName = $res.channelName; analysis = $a })
}
elseif ($Action -eq 'upload') {
    if (-not $File -or -not (Test-Path -LiteralPath $File)) { throw 'upload requires -File <existing video file>.' }
    if (-not $Title) { throw 'upload requires -Title.' }
    $full = [System.IO.Path]::GetFullPath($File)
    $desc = [string](Read-DescriptionParam)
    if (-not $desc) { $desc = '' }
    $ext = [System.IO.Path]::GetExtension($full).ToLower()
    $mime = switch ($ext) { '.mp4' { 'video/mp4' } '.mov' { 'video/quicktime' } '.avi' { 'video/x-msvideo' } '.mkv' { 'video/x-matroska' } '.webm' { 'video/webm' } '.wmv' { 'video/x-ms-wmv' } '.flv' { 'video/x-flv' } '.m4v' { 'video/x-m4v' } default { 'application/octet-stream' } }
    $len = (Get-Item -LiteralPath $full).Length
    $token = Get-GoogleAccessToken -AccessToken $AccessToken -TokenFile $TokenFile -ClientId $ClientId -ClientSecret $ClientSecret -RefreshToken $RefreshToken

    $snippet = @{ title = $Title; description = $desc; categoryId = $(if ($CategoryId -gt 0) { [string]$CategoryId } else { '28' }) }
    if ($Tags) { $snippet.tags = @($Tags -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
    $meta = @{ snippet = $snippet; status = @{ privacyStatus = $(if ($Privacy) { $Privacy } else { 'private' }); selfDeclaredMadeForKids = $false } }
    $metaJson = $meta | ConvertTo-Json -Depth 6 -Compress

    $initUri = 'https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status'
    try {
        $init = Invoke-WebRequest -Uri $initUri -Method Post -UseBasicParsing -TimeoutSec 60 -Headers @{
            Authorization            = "Bearer $token"
            'X-Upload-Content-Type'  = $mime
            'X-Upload-Content-Length' = [string]$len
        } -ContentType 'application/json; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes($metaJson))
    } catch {
        throw "YouTube upload session failed: $(Get-HttpErrorText $_)"
    }
    $location = [string]$init.Headers['Location']
    if (-not $location) { throw 'YouTube did not return an upload Location header.' }

    $up = Send-ResumableUpload -Location $location -FilePath $full -AccessToken $token -MimeType $mime
    if (-not $up.json -or -not $up.json.id) { throw "Unexpected YouTube response: $($up.raw)" }
    $vid = [string]$up.json.id

    $thumbUploaded = $false; $playlistAdded = $false; $warnings = @()
    if ($Thumbnail) {
        if (-not (Test-Path -LiteralPath $Thumbnail)) { $warnings += "Thumbnail file not found: $Thumbnail" }
        else {
            try {
                $tb = [System.IO.File]::ReadAllBytes([System.IO.Path]::GetFullPath($Thumbnail))
                $tr = Invoke-WebRequest -Uri ("https://www.googleapis.com/upload/youtube/v3/thumbnails/set?videoId=$vid&uploadType=media") -Method Post -UseBasicParsing -TimeoutSec 60 -Headers @{ Authorization = "Bearer $token" } -ContentType 'image/jpeg' -Body $tb
                $thumbUploaded = $true
            } catch {
                $warnings += "Thumbnail upload failed: $(Get-HttpErrorText $_)"
            }
        }
    }
    if ($PlaylistId) {
        try {
            $null = Invoke-GoogleApi -Uri 'https://www.googleapis.com/youtube/v3/playlistItems?part=snippet' -Method Post -AccessToken $token -Body @{
                snippet = @{ playlistId = $PlaylistId; resourceId = @{ kind = 'youtube#video'; videoId = $vid } }
            }
            $playlistAdded = $true
        } catch { $warnings += "Playlist insert failed: $($_.Exception.Message)" }
    }
    Write-JsonResult ([pscustomobject]@{
            action         = 'upload'
            videoId        = $vid
            url            = "https://www.youtube.com/watch?v=$vid"
            studioUrl      = "https://studio.youtube.com/video/$vid/edit"
            title          = $Title
            privacy        = [string]$up.json.status.privacyStatus
            uploadStatus   = [string]$up.json.status.uploadStatus
            bytes          = $len
            sizeMB         = [Math]::Round($len / 1MB, 2)
            durationSec    = $up.json.contentDetails.duration
            thumbnailSet   = $thumbUploaded
            playlistAdded  = $playlistAdded
            warnings       = @($warnings)
            note           = 'If privacy is "private" even though you asked for public/unlisted, the API project has not passed YouTube''s audit yet - publish from YouTube Studio, or upload with the browser.'
        })
}
elseif ($Action -eq 'update') {
    if (-not $VideoId) { throw 'update requires -VideoId.' }
    $token = Get-GoogleAccessToken -AccessToken $AccessToken -TokenFile $TokenFile -ClientId $ClientId -ClientSecret $ClientSecret -RefreshToken $RefreshToken
    $cur = Invoke-GoogleApi -Uri ("https://www.googleapis.com/youtube/v3/videos?part=snippet,status&id=$([uri]::EscapeDataString($VideoId))") -AccessToken $token
    if (-not $cur -or @($cur.items).Count -eq 0) { throw "Video not found or not accessible: $VideoId" }
    $item = $cur.items[0]
    $sn = @{ title = [string]$item.snippet.title; description = [string]$item.snippet.description; categoryId = [string]$item.snippet.categoryId }
    if ($item.snippet.tags) { $sn.tags = @($item.snippet.tags) }
    if ($Title) { $sn.title = $Title }
    $newDesc = Read-DescriptionParam
    if ($null -ne $newDesc -and ($Description -or $DescriptionFile)) { $sn.description = [string]$newDesc }
    if ($CategoryId -gt 0) { $sn.categoryId = [string]$CategoryId }
    if ($Tags) { $sn.tags = @($Tags -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
    $st = @{ privacyStatus = [string]$item.status.privacyStatus }
    if ($Privacy) { $st.privacyStatus = $Privacy }
    $upd = Invoke-GoogleApi -Uri 'https://www.googleapis.com/youtube/v3/videos?part=snippet,status' -Method Put -AccessToken $token -Body @{ id = $VideoId; snippet = $sn; status = $st }
    Write-JsonResult ([pscustomobject]@{ action = 'update'; videoId = $VideoId; title = [string]$upd.snippet.title; privacy = [string]$upd.status.privacyStatus; tags = @($upd.snippet.tags); descriptionLength = ([string]$upd.snippet.description).Length })
}
