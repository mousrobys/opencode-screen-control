# Mouse inspection and control. Coordinates are physical pixels on the virtual desktop
# (monitors left of / above the primary screen have negative coordinates).
#
#   mouse.ps1 pos                                      -> cursor position (read-only)
#   mouse.ps1 move -X 500 -Y 300 [-DurationMs 250]
#   mouse.ps1 click  [-X 500 -Y 300] [-Button left|right|middle] [-Count 1]
#   mouse.ps1 dclick [-X 500 -Y 300]     mouse.ps1 rclick [-X 500 -Y 300]     mouse.ps1 mclick [-X 500 -Y 300]
#   mouse.ps1 down|up [-Button left|right|middle]
#   mouse.ps1 scroll [-X 500 -Y 300] -Amount -3        (positive = up / away, negative = down / toward)
#   mouse.ps1 drag -X 100 -Y 100 -X2 400 -Y2 300 [-Button left] [-DurationMs 500]
param(
    [Parameter(Position = 0)]
    [ValidateSet('pos', 'move', 'click', 'dclick', 'rclick', 'mclick', 'down', 'up', 'scroll', 'drag')]
    [string]$Action = 'pos',
    [int]$X = 0,
    [int]$Y = 0,
    [int]$X2 = 0,
    [int]$Y2 = 0,
    [ValidateSet('left', 'right', 'middle')][string]$Button = 'left',
    [int]$Count = 0,
    [int]$Amount = -3,
    [int]$DurationMs = 250,
    [int]$SettleMs = 80
)

. (Join-Path $PSScriptRoot 'common.ps1')

$hasStart = $PSBoundParameters.ContainsKey('X') -or $PSBoundParameters.ContainsKey('Y')
if ($PSBoundParameters.ContainsKey('X') -ne $PSBoundParameters.ContainsKey('Y')) { throw 'Pass both -X and -Y.' }

$downFlags = @{ left = 0x0002; right = 0x0008; middle = 0x0020 }
$upFlags = @{ left = 0x0004; right = 0x0010; middle = 0x0040 }

function Send-Mouse([uint32]$Flags, [int]$Data = 0) {
    [ScreenControl.Native]::mouse_event($Flags, 0, 0, $Data, [UIntPtr]::Zero)
}

if ($Action -eq 'pos') {
    Write-JsonResult (Get-CursorPoint)
}
elseif ($Action -eq 'move') {
    if (-not $hasStart) { throw 'move requires -X and -Y.' }
    Move-CursorSmooth -X $X -Y $Y -DurationMs $DurationMs
    Start-Sleep -Milliseconds $SettleMs
    $p = Get-CursorPoint
    Write-JsonResult ([pscustomobject]@{ action = 'move'; x = $p.x; y = $p.y })
}
elseif ($Action -in @('click', 'dclick', 'rclick', 'mclick')) {
    if ($Action -eq 'dclick') { $btn = 'left'; $n = 2 }
    elseif ($Action -eq 'rclick') { $btn = 'right'; $n = 1 }
    elseif ($Action -eq 'mclick') { $btn = 'middle'; $n = 1 }
    else { $btn = $Button; $n = 1 }
    if ($Count -gt 0) { $n = $Count }
    if ($hasStart) {
        [void][ScreenControl.Native]::SetCursorPos($X, $Y)
        Start-Sleep -Milliseconds $SettleMs
    }
    for ($i = 0; $i -lt $n; $i++) {
        Send-Mouse ([uint32]$downFlags[$btn])
        Start-Sleep -Milliseconds 30
        Send-Mouse ([uint32]$upFlags[$btn])
        if ($i -lt $n - 1) { Start-Sleep -Milliseconds 70 }
    }
    $p = Get-CursorPoint
    Write-JsonResult ([pscustomobject]@{ action = $Action; button = $btn; count = $n; x = $p.x; y = $p.y })
}
elseif ($Action -in @('down', 'up')) {
    if ($hasStart) {
        [void][ScreenControl.Native]::SetCursorPos($X, $Y)
        Start-Sleep -Milliseconds $SettleMs
    }
    if ($Action -eq 'down') { Send-Mouse ([uint32]$downFlags[$Button]) } else { Send-Mouse ([uint32]$upFlags[$Button]) }
    $p = Get-CursorPoint
    Write-JsonResult ([pscustomobject]@{ action = $Action; button = $Button; x = $p.x; y = $p.y })
}
elseif ($Action -eq 'scroll') {
    if ($hasStart) {
        [void][ScreenControl.Native]::SetCursorPos($X, $Y)
        Start-Sleep -Milliseconds $SettleMs
    }
    Send-Mouse ([uint32]0x0800) ([int]($Amount * 120))
    Start-Sleep -Milliseconds 60
    $p = Get-CursorPoint
    Write-JsonResult ([pscustomobject]@{ action = 'scroll'; amount = $Amount; x = $p.x; y = $p.y })
}
elseif ($Action -eq 'drag') {
    if (-not $hasStart) { throw 'drag requires start -X and -Y.' }
    if (-not ($PSBoundParameters.ContainsKey('X2') -and $PSBoundParameters.ContainsKey('Y2'))) { throw 'drag requires -X2 and -Y2.' }
    [void][ScreenControl.Native]::SetCursorPos($X, $Y)
    Start-Sleep -Milliseconds $SettleMs
    Send-Mouse ([uint32]$downFlags[$Button])
    Start-Sleep -Milliseconds 100
    $steps = [Math]::Max(2, [int]($DurationMs / 15))
    $delay = [Math]::Max(1, [int]($DurationMs / $steps))
    for ($i = 1; $i -le $steps; $i++) {
        $t = $i / $steps
        $cx = [int][Math]::Round($X + ($X2 - $X) * $t)
        $cy = [int][Math]::Round($Y + ($Y2 - $Y) * $t)
        [void][ScreenControl.Native]::SetCursorPos($cx, $cy)
        Start-Sleep -Milliseconds $delay
    }
    [void][ScreenControl.Native]::SetCursorPos($X2, $Y2)
    Start-Sleep -Milliseconds 100
    Send-Mouse ([uint32]$upFlags[$Button])
    Start-Sleep -Milliseconds 60
    Write-JsonResult ([pscustomobject]@{ action = 'drag'; button = $Button; fromX = $X; fromY = $Y; toX = $X2; toY = $Y2 })
}
