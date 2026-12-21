# Application control: start programs / open documents / open URLs, list windowed processes, stop processes.
#
#   app.ps1 start -Target "notepad"                                  (launch an executable on PATH)
#   app.ps1 start -Target "notepad" -Arguments "C:\temp\note.txt"
#   app.ps1 start -Target "C:\Windows\System32\calc.exe"
#   app.ps1 start -Target "ms-settings:display"                      (shell URI)
#   app.ps1 start -Target "https://opencode.ai" -WindowWaitMs 0      (default browser; no process window to wait for)
#   app.ps1 running                                                  -> processes that own a visible titled window (read-only)
#   app.ps1 stop -Name notepad [-Force]                              -> graceful close, then kill with -Force
#   app.ps1 stop -Id 1234 [-Force]
#
# Launching and stopping programs change system state: get user confirmation first.
param(
    [Parameter(Position = 0)]
    [ValidateSet('start', 'running', 'stop')]
    [string]$Action = 'running',
    [Parameter(Position = 1)]
    [string]$Target,
    [string]$Arguments,
    [string]$WorkingDirectory,
    [string]$Name,
    [int]$Id = 0,
    [switch]$Force,
    [int]$WindowWaitMs = 4000
)

. (Join-Path $PSScriptRoot 'common.ps1')

if ($Action -eq 'running') {
    $out = @(Get-TopLevelWindows | ForEach-Object {
        [pscustomobject]@{ pid = $_.pid; process = $_.process; title = $_.title; handle = $_.handle; x = $_.x; y = $_.y; width = $_.width; height = $_.height; minimized = $_.minimized }
    })
    Write-JsonResult $out
    exit 0
}

if ($Action -eq 'start') {
    if (-not $Target) { throw 'start requires -Target (executable, document path or URI).' }
    $params = @{ FilePath = $Target; PassThru = $true }
    if ($Arguments) { $params['ArgumentList'] = $Arguments }
    if ($WorkingDirectory) { $params['WorkingDirectory'] = $WorkingDirectory }
    $proc = Start-Process @params

    if ($null -eq $proc) {
        Write-JsonResult ([pscustomobject]@{ action = 'start'; target = $Target; started = $true; pid = $null; hasWindow = $false; note = 'Shell launch returned no process handle (typical for URIs or shell verbs). Use window.ps1 wait/list to find the window.' })
        exit 0
    }

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try { [void]$proc.WaitForInputIdle(1000) } catch { }
    $hasWindow = $false
    while ($sw.ElapsedMilliseconds -lt $WindowWaitMs) {
        try { $proc.Refresh() } catch { break }
        if ($proc.HasExited) { break }
        if ($proc.MainWindowHandle -ne [IntPtr]::Zero) { $hasWindow = $true; break }
        Start-Sleep -Milliseconds 150
    }
    $exited = $false
    try { $proc.Refresh(); $exited = $proc.HasExited } catch { $exited = $true }
    $info = [pscustomobject]@{
        action        = 'start'
        target        = $Target
        started       = $true
        pid           = $proc.Id
        process       = $(try { $proc.ProcessName } catch { $null })
        hasWindow     = $hasWindow
        mainWindow    = $(if ($hasWindow) { $proc.MainWindowHandle.ToInt64() } else { 0 })
        windowTitle   = $(if ($hasWindow) { $proc.MainWindowTitle } else { '' })
        exited        = $exited
        waitedMs      = [int]$sw.ElapsedMilliseconds
        note          = $(if ($exited -and -not $hasWindow) { 'The started process exited immediately. This is normal for Store/UWP apps and app execution aliases (Notepad, Calculator, Paint, Photos, Settings): the launcher hands off to another process. Find the real window with: window.ps1 wait -Title "*<Title>*" -Process <name>  or  window.ps1 list.' } else { '' })
    }
    Write-JsonResult $info
    exit 0
}

if ($Action -eq 'stop') {
    if (-not $Name -and $Id -le 0) { throw 'stop requires -Name (wildcard, e.g. notepad) or -Id.' }
    $procs = @()
    if ($Id -gt 0) { $procs = @(Get-Process -Id $Id -ErrorAction Stop) }
    else { $procs = @(Get-Process -Name $Name -ErrorAction Stop) }
    $results = @()
    foreach ($p in $procs) {
        $graceful = $false
        $killed = $false
        try {
            if ($p.MainWindowHandle -ne [IntPtr]::Zero) {
                $graceful = [bool]$p.CloseMainWindow()
                if ($graceful) { [void]$p.WaitForExit(2500) }
            }
            $p.Refresh()
            if (-not $p.HasExited -and $Force) {
                Stop-Process -Id $p.Id -Force -ErrorAction Stop
                $killed = $true
                [void]$p.WaitForExit(1500)
            }
        }
        catch { }
        $stillRunning = $true
        try { $p.Refresh(); $stillRunning = -not $p.HasExited } catch { $stillRunning = $false }
        $results += [pscustomobject]@{ pid = $p.Id; process = $p.ProcessName; gracefulClose = $graceful; killed = $killed; stillRunning = $stillRunning }
    }
    Write-JsonResult $results
    if (@($results | Where-Object { $_.stillRunning }).Count -gt 0) { exit 2 }
    exit 0
}
