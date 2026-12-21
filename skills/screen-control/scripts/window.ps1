# Window management: list, inspect, focus, minimize, maximize, restore, close, wait, move.
#
#   window.ps1 list                                    -> all visible titled windows with bounds (read-only)
#   window.ps1 active                                  -> foreground window info (read-only)
#   window.ps1 info -Title "*Notepad*"                 -> info for the single matching window (read-only)
#   window.ps1 focus    -Title "*Блокнот*"             (also: -Process notepad, or -Handle 123456)
#   window.ps1 minimize -Title "*Блокнот*"             window.ps1 maximize|restore -Title "..."
#   window.ps1 close    -Title "*Блокнот*" [-Force]
#   window.ps1 wait     -Title "*Блокнот*" [-TimeoutSec 15]
#   window.ps1 move     -Title "*Блокнот*" -X 100 -Y 100 [-Width 800 -Height 600]
#
# -Title accepts PowerShell wildcards (* ?), matching is case-insensitive.
# When several windows match, the script errors and lists candidates: refine -Title/-Process or pass -Handle.
param(
    [Parameter(Position = 0)]
    [ValidateSet('list', 'active', 'info', 'focus', 'minimize', 'maximize', 'restore', 'close', 'wait', 'move')]
    [string]$Action = 'list',
    [string]$Title,
    [string]$Process,
    [long]$Handle = 0,
    [int]$TimeoutSec = 15,
    [int]$X = 0,
    [int]$Y = 0,
    [int]$Width = 0,
    [int]$Height = 0,
    [switch]$Force
)

. (Join-Path $PSScriptRoot 'common.ps1')

if ($Action -eq 'list') {
    Write-JsonResult @(Get-TopLevelWindows)
    exit 0
}

if ($Action -eq 'active') {
    $fg = [ScreenControl.Native]::GetForegroundWindow()
    if ($fg -eq [IntPtr]::Zero) {
        Write-JsonResult ([pscustomobject]@{ foreground = $false; note = 'No foreground window. The desktop is probably locked, on a secure screen, or the display is off.' })
        exit 0
    }
    Write-JsonResult (Get-WindowInfo -Handle $fg -ForegroundWindow $fg)
    exit 0
}

if ($Action -eq 'wait') {
    if ($Handle -eq 0 -and -not $Title -and -not $Process) { throw 'wait requires -Title, -Process or -Handle.' }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $deadline = $sw.Elapsed.TotalSeconds + [Math]::Max(0, $TimeoutSec)
    while ($true) {
        $m = @(Find-TargetWindows -Title $Title -Process $Process -Handle $Handle)
        if ($m.Count -ge 1) {
            $w = $m[0] | Add-Member -NotePropertyName waitedMs -NotePropertyValue ([int]$sw.ElapsedMilliseconds) -PassThru -Force
            Write-JsonResult $w
            exit 0
        }
        if ($sw.Elapsed.TotalSeconds -ge $deadline) {
            throw "Timed out after $TimeoutSec s waiting for a window (Title='$Title', Process='$Process', Handle=$Handle). Run window.ps1 list to see what is open."
        }
        Start-Sleep -Milliseconds 300
    }
}

$w = Resolve-TargetWindow -Title $Title -Process $Process -Handle $Handle
$h = [IntPtr]$w.handle

if ($Action -eq 'info') {
    Write-JsonResult $w
    exit 0
}

if ($Action -eq 'focus') {
    $ok = Set-WindowForeground -Handle $h
    Start-Sleep -Milliseconds 150
    $after = Get-WindowInfo -Handle $h -ForegroundWindow ([ScreenControl.Native]::GetForegroundWindow())
    $out = [pscustomobject]@{ action = 'focus'; ok = [bool]$ok; handle = $w.handle; title = $after.title; foreground = $after.foreground }
    Write-JsonResult $out
    if (-not $ok) { exit 2 }
    exit 0
}

if ($Action -eq 'minimize') {
    [void][ScreenControl.Native]::ShowWindow($h, 6) # SW_MINIMIZE
    Start-Sleep -Milliseconds 200
    Write-JsonResult ([pscustomobject]@{ action = 'minimize'; ok = [bool][ScreenControl.Native]::IsIconic($h); handle = $w.handle; title = $w.title })
    exit 0
}

if ($Action -eq 'maximize') {
    if ([ScreenControl.Native]::IsIconic($h)) { [void][ScreenControl.Native]::ShowWindow($h, 9) }
    [void][ScreenControl.Native]::ShowWindow($h, 3) # SW_MAXIMIZE
    Start-Sleep -Milliseconds 200
    $after = Get-WindowInfo -Handle $h -ForegroundWindow ([ScreenControl.Native]::GetForegroundWindow())
    Write-JsonResult ([pscustomobject]@{ action = 'maximize'; ok = [bool]$after.maximized; handle = $w.handle; title = $w.title; x = $after.x; y = $after.y; width = $after.width; height = $after.height })
    exit 0
}

if ($Action -eq 'restore') {
    [void][ScreenControl.Native]::ShowWindow($h, 9) # SW_RESTORE
    Start-Sleep -Milliseconds 200
    $after = Get-WindowInfo -Handle $h -ForegroundWindow ([ScreenControl.Native]::GetForegroundWindow())
    Write-JsonResult ([pscustomobject]@{ action = 'restore'; ok = [bool](-not $after.minimized); handle = $w.handle; title = $w.title; x = $after.x; y = $after.y; width = $after.width; height = $after.height; maximized = [bool]$after.maximized })
    exit 0
}

if ($Action -eq 'move') {
    if (-not ($PSBoundParameters.ContainsKey('X') -and $PSBoundParameters.ContainsKey('Y'))) { throw 'move requires -X and -Y.' }
    $nw = if ($Width -gt 0) { $Width } else { $w.width }
    $nh = if ($Height -gt 0) { $Height } else { $w.height }
    if ([ScreenControl.Native]::IsIconic($h)) { [void][ScreenControl.Native]::ShowWindow($h, 9) }
    [void][ScreenControl.Native]::MoveWindow($h, $X, $Y, $nw, $nh, $true)
    Start-Sleep -Milliseconds 200
    $after = Get-WindowInfo -Handle $h -ForegroundWindow ([ScreenControl.Native]::GetForegroundWindow())
    Write-JsonResult ([pscustomobject]@{ action = 'move'; ok = $true; handle = $w.handle; title = $w.title; x = $after.x; y = $after.y; width = $after.width; height = $after.height })
    exit 0
}

if ($Action -eq 'close') {
    # Graceful WM_CLOSE first; -Force terminates the owning process if the window stays open.
    [void][ScreenControl.Native]::PostMessage($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero)
    $closed = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Milliseconds 100
        if (-not [ScreenControl.Native]::IsWindow($h)) { $closed = $true; break }
    }
    $killed = $false
    if (-not $closed -and $Force) {
        try { Stop-Process -Id $w.pid -Force -ErrorAction Stop; $killed = $true } catch { }
        for ($i = 0; $i -lt 20; $i++) {
            Start-Sleep -Milliseconds 100
            if (-not [ScreenControl.Native]::IsWindow($h)) { $closed = $true; break }
        }
    }
    Write-JsonResult ([pscustomobject]@{ action = 'close'; ok = [bool]$closed; forced = [bool]$killed; handle = $w.handle; title = $w.title; pid = $w.pid })
    if (-not $closed) { exit 2 }
    exit 0
}
