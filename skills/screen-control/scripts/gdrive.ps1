# Google Drive helpers (Drive API v3, resumable upload): upload files, share links, browse/create folders.
#
#   gdrive.ps1 upload  -File "C:\out\video.mp4" [-Name "My video.mp4"] [-ParentId <folderId>] [-Share anyone|none]
#                      [-ShareRole reader|writer] [-MimeType ...] -TokenFile "C:\google-token.json"
#   gdrive.ps1 share   -FileId <id> [-Role reader|writer] [-Type anyone|user|domain] [-Email a@b.com] [-Domain example.com]
#   gdrive.ps1 mkdir   -Name "Project X" [-ParentId <folderId>]
#   gdrive.ps1 list    [-ParentId <folderId>] [-Name "part of name"] [-Count 20]
#   gdrive.ps1 folders [-Name "part of name"] [-Count 20]
#   gdrive.ps1 detect  (is Google Drive for desktop installed / syncing on this PC?)
#
# Tokens: -TokenFile (JSON with access_token; optionally refresh_token, client_id, client_secret, expires_at) or
# -AccessToken, or -ClientId -ClientSecret -RefreshToken. See SKILL.md "Google API tokens".
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('upload', 'share', 'mkdir', 'list', 'folders', 'detect')]
    [string]$Action,
    [string]$File,
    [string]$Name,
    [string]$ParentId,
    [string]$FileId,
    [string]$MimeType,
    [string]$Share,
    [ValidateSet('reader', 'writer', 'commenter')][string]$ShareRole = 'reader',
    [ValidateSet('anyone', 'user', 'domain')][string]$Type = 'anyone',
    [ValidateSet('reader', 'writer', 'commenter')][string]$Role = 'reader',
    [string]$Email,
    [string]$Domain,
    [int]$Count = 20,
    [string]$AccessToken,
    [string]$TokenFile,
    [string]$ClientId,
    [string]$ClientSecret,
    [string]$RefreshToken
)

. (Join-Path $PSScriptRoot 'common.ps1')

$script:DriveApi = 'https://www.googleapis.com/drive/v3'
$script:DriveUploadApi = 'https://www.googleapis.com/upload/drive/v3'

function Add-Permission([string]$Id, [string]$Token, [string]$PType, [string]$PRole, [string]$PEmail, [string]$PDomain) {
    $body = @{ type = $PType; role = $PRole }
    if ($PType -eq 'user') { if (-not $PEmail) { throw '-Email is required for -Type user.' }; $body.emailAddress = $PEmail }
    if ($PType -eq 'domain') { if (-not $PDomain) { throw '-Domain is required for -Type domain.' }; $body.domain = $PDomain }
    $p = Invoke-GoogleApi -Uri "$script:DriveApi/files/$([uri]::EscapeDataString($Id))/permissions?supportsAllDrives=true&fields=id,type,role" -Method Post -AccessToken $Token -Body $body
    return $p
}

function Get-DriveFileInfo([string]$Id, [string]$Token) {
    return Invoke-GoogleApi -Uri "$script:DriveApi/files/$([uri]::EscapeDataString($Id))?supportsAllDrives=true&fields=id,name,mimeType,size,webViewLink,webContentLink" -AccessToken $Token
}

if ($Action -eq 'detect') {
    $found = @()
    $paths = @(
        "$env:ProgramFiles\Google\Drive File Stream",
        "${env:ProgramFiles(x86)}\Google\Drive File Stream",
        "$env:LOCALAPPDATA\Google\Drive File Stream",
        "$env:ProgramFiles\Google\Drive",
        "$env:LOCALAPPDATA\Google\Drive"
    )
    foreach ($p in $paths) { if (Test-Path -LiteralPath $p) { $found += $p } }
    $roots = @("$env:USERPROFILE") + @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | ForEach-Object { $_.Root })
    $folders = @()
    foreach ($r in $roots) {
        try {
            $folders += @(Get-ChildItem -LiteralPath $r -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^Google Drive$|^My Drive$|^Мой диск$|^Google Диск$' } | ForEach-Object { $_.FullName })
        } catch { }
    }
    $proc = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match 'GoogleDriveFS' } | ForEach-Object { $_.ProcessName })
    Write-JsonResult ([pscustomobject]@{
            action        = 'detect'
            installed     = ($found.Count -gt 0 -or $proc.Count -gt 0)
            installPaths  = @($found)
            running       = @($proc | Sort-Object -Unique)
            syncFolders   = @($folders | Sort-Object -Unique)
            note          = $(if ($folders.Count -gt 0) { 'Files copied into a sync folder are uploaded by Google Drive for desktop. Otherwise use: gdrive.ps1 upload -File ... -TokenFile ...' } else { 'No Google Drive sync folder found. Use the API: gdrive.ps1 upload -File ... -TokenFile ...' })
        })
}
elseif ($Action -eq 'upload') {
    if (-not $File) { throw 'upload requires -File <path>. Use a comma-separated list to upload several files.' }
    $token = Get-GoogleAccessToken -AccessToken $AccessToken -TokenFile $TokenFile -ClientId $ClientId -ClientSecret $ClientSecret -RefreshToken $RefreshToken
    $paths = @($File -split ',' | ForEach-Object { $_.Trim().Trim('"') } | Where-Object { $_ })
    $results = @(); $errors = @()
    foreach ($p in $paths) {
        try {
            if (-not (Test-Path -LiteralPath $p)) { throw "File not found: $p" }
            $full = [System.IO.Path]::GetFullPath($p)
            $len = (Get-Item -LiteralPath $full).Length
            if ($len -le 0) { throw "File is empty: $full" }
            $fname = if ($Name -and $paths.Count -eq 1) { $Name } else { [System.IO.Path]::GetFileName($full) }
            $meta = @{ name = $fname }
            if ($ParentId) { $meta.parents = @($ParentId) }
            if ($MimeType) { $meta.mimeType = $MimeType }
            $initUri = "$script:DriveUploadApi/files?uploadType=resumable&supportsAllDrives=true&fields=id,name,mimeType,size,webViewLink"
            try {
                $init = Invoke-WebRequest -Uri $initUri -Method Post -UseBasicParsing -TimeoutSec 60 -UserAgent $script:UserAgent -Headers @{
                    Authorization           = "Bearer $token"
                    'X-Upload-Content-Type' = $(if ($MimeType) { $MimeType } else { 'application/octet-stream' })
                    'X-Upload-Content-Length' = [string]$len
                } -ContentType 'application/json; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes(($meta | ConvertTo-Json -Depth 4 -Compress)))
            } catch {
                throw "Upload session failed: $(Get-HttpErrorText $_)"
            }
            $location = [string]$init.Headers['Location']
            if (-not $location) { throw 'Drive did not return an upload Location header.' }
            $up = Send-ResumableUpload -Location $location -FilePath $full -AccessToken $token -MimeType $(if ($MimeType) { $MimeType } else { 'application/octet-stream' })
            if (-not $up.json -or -not $up.json.id) { throw "Unexpected Drive response: $($up.raw)" }
            $fid = [string]$up.json.id
            $shared = $false; $shareError = $null
            if ($Share -eq 'anyone') {
                try { $null = Add-Permission $fid $token 'anyone' $ShareRole $null $null; $shared = $true }
                catch { $shareError = $_.Exception.Message }
            }
            $info = Get-DriveFileInfo $fid $token
            $results += [pscustomobject]@{
                id          = $fid
                name        = [string]$info.name
                bytes       = $len
                sizeMB      = [Math]::Round($len / 1MB, 2)
                webViewLink = [string]$info.webViewLink
                shared      = $shared
                shareError  = $shareError
                source      = $full
            }
        } catch { $errors += "$p : $($_.Exception.Message)" }
    }
    $out = [pscustomobject]@{ action = 'upload'; count = $results.Count; files = $results; errors = @($errors) }
    if ($results.Count -eq 0 -and $errors.Count -gt 0) { throw ($errors -join ' | ') }
    Write-JsonResult $out
}
elseif ($Action -eq 'share') {
    if (-not $FileId) { throw 'share requires -FileId.' }
    $token = Get-GoogleAccessToken -AccessToken $AccessToken -TokenFile $TokenFile -ClientId $ClientId -ClientSecret $ClientSecret -RefreshToken $RefreshToken
    $p = Add-Permission $FileId $token $Type $Role $Email $Domain
    $info = Get-DriveFileInfo $FileId $token
    Write-JsonResult ([pscustomobject]@{ action = 'share'; fileId = $FileId; permissionId = [string]$p.id; type = [string]$p.type; role = [string]$p.role; webViewLink = [string]$info.webViewLink; name = [string]$info.name })
}
elseif ($Action -eq 'mkdir') {
    if (-not $Name) { throw 'mkdir requires -Name.' }
    $token = Get-GoogleAccessToken -AccessToken $AccessToken -TokenFile $TokenFile -ClientId $ClientId -ClientSecret $ClientSecret -RefreshToken $RefreshToken
    $body = @{ name = $Name; mimeType = 'application/vnd.google-apps.folder' }
    if ($ParentId) { $body.parents = @($ParentId) }
    $f = Invoke-GoogleApi -Uri "$script:DriveApi/files?supportsAllDrives=true&fields=id,name,webViewLink" -Method Post -AccessToken $token -Body $body
    Write-JsonResult ([pscustomobject]@{ action = 'mkdir'; id = [string]$f.id; name = [string]$f.name; webViewLink = [string]$f.webViewLink; parentId = $ParentId })
}
elseif ($Action -eq 'folders' -or $Action -eq 'list') {
    $token = Get-GoogleAccessToken -AccessToken $AccessToken -TokenFile $TokenFile -ClientId $ClientId -ClientSecret $ClientSecret -RefreshToken $RefreshToken
    $q = @("trashed = false")
    if ($Action -eq 'folders') { $q += "mimeType = 'application/vnd.google-apps.folder'" }
    elseif ($ParentId) { $q += "'$($ParentId -replace "'", "\'")' in parents" }
    if ($Name) {
        $esc = ($Name -replace '\\', '\\\\' -replace "'", "\'")
        if ($Action -eq 'folders') { $q += "name contains '$esc'" } else { $q += "name contains '$esc'" }
    }
    $uri = "$script:DriveApi/files?supportsAllDrives=true&includeItemsFromAllDrives=true&pageSize=$([Math]::Min(100, [Math]::Max(1, $Count)))&fields=files(id,name,mimeType,size,modifiedTime,webViewLink)&orderBy=modifiedTime desc&q=$([uri]::EscapeDataString(($q -join ' and ')))"
    $r = Invoke-GoogleApi -Uri $uri -AccessToken $token
    $items = @($r.files | Where-Object { $_ } | ForEach-Object {
            [pscustomobject]@{
                id           = [string]$_.id
                name         = [string]$_.name
                kind         = $(if ([string]$_.mimeType -eq 'application/vnd.google-apps.folder') { 'folder' } else { 'file' })
                mimeType     = [string]$_.mimeType
                sizeMB       = $(if ($_.size) { [Math]::Round([double]$_.size / 1MB, 2) } else { $null })
                modifiedTime = [string]$_.modifiedTime
                webViewLink  = [string]$_.webViewLink
            }
        })
    Write-JsonResult ([pscustomobject]@{ action = $Action; parentId = $ParentId; query = $Name; count = $items.Count; items = $items })
}
