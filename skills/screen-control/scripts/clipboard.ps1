# Clipboard access (text only).
#
#   clipboard.ps1 get              -> JSON { text, length }   (read-only, but may contain secrets)
#   clipboard.ps1 set -Text "abc"  -> puts text on the clipboard (changes state: confirm first)
#   clipboard.ps1 set -TextFile C:\path\to\text.txt
param(
    [Parameter(Position = 0)]
    [ValidateSet('get', 'set')]
    [string]$Action = 'get',
    [string]$Text,
    [string]$TextFile
)

. (Join-Path $PSScriptRoot 'common.ps1')

if ($Action -eq 'get') {
    $value = ''
    try { $value = [string](Get-Clipboard -Raw -ErrorAction Stop) } catch { $value = '' }
    if ($null -eq $value) { $value = '' }
    Write-JsonResult ([pscustomobject]@{ text = $value; length = $value.Length })
}
else {
    if ($TextFile) {
        if (-not (Test-Path -LiteralPath $TextFile)) { throw "TextFile not found: $TextFile" }
        $value = [System.IO.File]::ReadAllText($TextFile, [System.Text.Encoding]::UTF8)
    }
    elseif ($null -ne $Text) { $value = $Text }
    else { throw 'Action set requires -Text or -TextFile.' }
    Set-Clipboard -Value $value
    Write-JsonResult ([pscustomobject]@{ action = 'set'; length = $value.Length; ok = $true })
}
