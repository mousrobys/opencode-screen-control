# Keyboard input: Unicode text typing, key combinations (hotkeys) and clipboard paste.
#
#   keyboard.ps1 type -Text "Hello, мир!" [-DelayMs 8]
#   keyboard.ps1 type -TextFile C:\path\to\text.txt
#   keyboard.ps1 key -Keys "CTRL+S" [-Repeat 1]
#   keyboard.ps1 key -Keys "CTRL+SHIFT+T"     keyboard.ps1 key -Keys "ALT+TAB"     keyboard.ps1 key -Keys "ENTER"
#   keyboard.ps1 paste -Text "long text" [-RestoreClipboard]
#
# -Keys tokens: CTRL, ALT, SHIFT, WIN, ENTER, TAB, ESC, SPACE, BACKSPACE, DELETE, INSERT,
# UP, DOWN, LEFT, RIGHT, HOME, END, PGUP, PGDN, F1..F24, PLUS, MINUS, COMMA, PERIOD, SLASH,
# BACKSLASH, LBRACKET, RBRACKET, SEMICOLON, QUOTE, BACKTICK, single letters A-Z and digits 0-9.
# Join tokens with '+' for a chord. Use paste for long or multi-line text (faster and more reliable).
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('type', 'key', 'paste')]
    [string]$Action,
    [string]$Text,
    [string]$TextFile,
    [string]$Keys,
    [int]$Repeat = 1,
    [int]$DelayMs = 8,
    [switch]$RestoreClipboard
)

. (Join-Path $PSScriptRoot 'common.ps1')

$keyMap = @{
    'ENTER' = 0x0D; 'RETURN' = 0x0D; 'TAB' = 0x09; 'ESC' = 0x1B; 'ESCAPE' = 0x1B; 'SPACE' = 0x20
    'BACKSPACE' = 0x08; 'BKSP' = 0x08; 'DELETE' = 0x2E; 'DEL' = 0x2E; 'INSERT' = 0x2D; 'INS' = 0x2D
    'UP' = 0x26; 'DOWN' = 0x28; 'LEFT' = 0x25; 'RIGHT' = 0x27
    'HOME' = 0x24; 'END' = 0x23; 'PGUP' = 0x21; 'PAGEUP' = 0x21; 'PGDN' = 0x22; 'PAGEDOWN' = 0x22
    'CTRL' = 0x11; 'CONTROL' = 0x11; 'ALT' = 0x12; 'SHIFT' = 0x10; 'WIN' = 0x5B; 'WINDOWS' = 0x5B; 'LWIN' = 0x5B
    'PRINTSCREEN' = 0x2C; 'PRTSC' = 0x2C; 'CAPSLOCK' = 0x14; 'NUMLOCK' = 0x90; 'SCROLLLOCK' = 0x91; 'APPS' = 0x5D
    'PLUS' = 0xBB; 'MINUS' = 0xBD; 'COMMA' = 0xBC; 'PERIOD' = 0xBE; 'SLASH' = 0xBF; 'BACKTICK' = 0xC0
    'LBRACKET' = 0xDB; 'BACKSLASH' = 0xDC; 'RBRACKET' = 0xDD; 'QUOTE' = 0xDE; 'SEMICOLON' = 0xBA
}
for ($i = 1; $i -le 24; $i++) { $keyMap["F$i"] = 0x6F + $i }
$extendedKeys = @(0x2D, 0x2E, 0x24, 0x23, 0x21, 0x22, 0x25, 0x26, 0x27, 0x28, 0x5B, 0x5C, 0x5D, 0x90, 0x2C, 0xA3, 0xA5)

function Resolve-KeyToken([string]$token) {
    $t = $token.Trim().ToUpperInvariant()
    if (-not $t) { throw 'Empty key in -Keys.' }
    if ($keyMap.ContainsKey($t)) { return [uint16]$keyMap[$t] }
    if ($t.Length -eq 1) {
        $c = [int][char]$t[0]
        if (($c -ge 48 -and $c -le 57) -or ($c -ge 65 -and $c -le 90)) { return [uint16]$c }
    }
    throw "Unknown key '$token'. Use names like ENTER, TAB, ESC, F5, CTRL, ALT, SHIFT, WIN, PLUS, MINUS, arrows, or single letters/digits."
}

function Invoke-KeyCombo([string]$combo) {
    $tokens = @($combo -split '\+' | Where-Object { $_.Trim() -ne '' })
    if ($tokens.Count -eq 0) { throw 'Empty -Keys value.' }
    $vks = @($tokens | ForEach-Object { Resolve-KeyToken $_ })
    foreach ($vk in $vks) { [ScreenControl.Native]::Key($vk, $true, ($extendedKeys -contains [int]$vk)); Start-Sleep -Milliseconds 12 }
    Start-Sleep -Milliseconds 25
    for ($i = $vks.Count - 1; $i -ge 0; $i--) {
        $vk = $vks[$i]
        [ScreenControl.Native]::Key($vk, $false, ($extendedKeys -contains [int]$vk)); Start-Sleep -Milliseconds 12
    }
}

function Get-InputText {
    if ($TextFile) {
        if (-not (Test-Path -LiteralPath $TextFile)) { throw "TextFile not found: $TextFile" }
        return [System.IO.File]::ReadAllText($TextFile, [System.Text.Encoding]::UTF8)
    }
    if ($null -eq $Text) { throw "Action '$Action' requires -Text or -TextFile." }
    return $Text
}

if ($Action -eq 'type') {
    $value = Get-InputText
    for ($i = 0; $i -lt $value.Length; $i++) {
        $code = [int]$value[$i]
        if ($code -eq 13) { continue }                      # CR of CRLF: ignore, LF sends Enter
        elseif ($code -eq 10) {
            if ($null -eq $script:vkEnter) { $script:vkEnter = [uint16]0x0D }
            [ScreenControl.Native]::Key([uint16]0x0D, $true, $false); Start-Sleep -Milliseconds 10
            [ScreenControl.Native]::Key([uint16]0x0D, $false, $false)
        }
        elseif ($code -eq 9) {
            [ScreenControl.Native]::Key([uint16]0x09, $true, $false); Start-Sleep -Milliseconds 10
            [ScreenControl.Native]::Key([uint16]0x09, $false, $false)
        }
        else {
            [ScreenControl.Native]::UnicodeChar($value[$i], $true)
            [ScreenControl.Native]::UnicodeChar($value[$i], $false)
        }
        if ($DelayMs -gt 0) { Start-Sleep -Milliseconds $DelayMs }
    }
    Write-JsonResult ([pscustomobject]@{ action = 'type'; chars = $value.Length; ok = $true })
}
elseif ($Action -eq 'key') {
    if (-not $Keys) { throw 'Action key requires -Keys (for example "CTRL+S" or "ENTER").' }
    if ($Repeat -lt 1) { throw '-Repeat must be at least 1.' }
    for ($i = 0; $i -lt $Repeat; $i++) {
        Invoke-KeyCombo $Keys
        if ($i -lt $Repeat - 1) { Start-Sleep -Milliseconds 60 }
    }
    Write-JsonResult ([pscustomobject]@{ action = 'key'; keys = $Keys; repeat = $Repeat; ok = $true })
}
elseif ($Action -eq 'paste') {
    $value = Get-InputText
    $prev = $null
    $hadPrev = $false
    if ($RestoreClipboard) {
        try { $prev = Get-Clipboard -Raw -ErrorAction Stop; $hadPrev = ($null -ne $prev) } catch { }
    }
    Set-Clipboard -Value $value
    Start-Sleep -Milliseconds 150
    Invoke-KeyCombo 'CTRL+V'
    Start-Sleep -Milliseconds 200
    if ($RestoreClipboard -and $hadPrev) {
        try { Set-Clipboard -Value $prev } catch { }
    }
    Write-JsonResult ([pscustomobject]@{ action = 'paste'; chars = $value.Length; clipboardRestored = [bool]($RestoreClipboard -and $hadPrev); ok = $true })
}
