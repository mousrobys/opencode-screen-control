# Shared helpers for the screen-control skill. Dot-source from sibling scripts:
#   . (Join-Path $PSScriptRoot 'common.ps1')
# Everything here assumes Windows PowerShell 5.1+ / PowerShell 7+ on Windows.

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

if (-not ('ScreenControl.Native' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;

namespace ScreenControl
{
    public static class Native
    {
        [StructLayout(LayoutKind.Sequential)]
        public struct POINT { public int X; public int Y; }

        [StructLayout(LayoutKind.Sequential)]
        public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

        [StructLayout(LayoutKind.Sequential)]
        public struct MOUSEINPUT { public int dx; public int dy; public uint mouseData; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

        [StructLayout(LayoutKind.Sequential)]
        public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

        [StructLayout(LayoutKind.Explicit)]
        public struct INPUTUNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }

        [StructLayout(LayoutKind.Sequential)]
        public struct INPUT { public uint type; public INPUTUNION u; }

        public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        [DllImport("user32.dll", SetLastError = true)] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll", SetLastError = true)] public static extern bool SetProcessDpiAwarenessContext(IntPtr value);
        [DllImport("user32.dll", SetLastError = true)] public static extern bool SetCursorPos(int X, int Y);
        [DllImport("user32.dll", SetLastError = true)] public static extern bool GetCursorPos(out POINT lpPoint);
        [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, int dwData, UIntPtr dwExtraInfo);
        [DllImport("user32.dll", SetLastError = true)] public static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);
        [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint uCode, uint uMapType);
        [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
        [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowTextLength(IntPtr hWnd);
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
        [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr hWnd, int X, int Y, int nWidth, int nHeight, bool bRepaint);
        [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);
        [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

        public static void EnableDpiAwareness()
        {
            // Per-monitor v2 where available, otherwise fall back to system DPI awareness.
            try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return; } catch { }
            try { SetProcessDPIAware(); } catch { }
        }

        public static string GetTitle(IntPtr hWnd)
        {
            int len = GetWindowTextLength(hWnd);
            if (len <= 0) return "";
            StringBuilder sb = new StringBuilder(len + 2);
            GetWindowText(hWnd, sb, sb.Capacity);
            return sb.ToString();
        }

        public static IntPtr[] GetVisibleWindows()
        {
            System.Collections.Generic.List<IntPtr> found = new System.Collections.Generic.List<IntPtr>();
            EnumWindows(delegate(IntPtr h, IntPtr l)
            {
                if (IsWindowVisible(h) && GetWindowTextLength(h) > 0) found.Add(h);
                return true;
            }, IntPtr.Zero);
            return found.ToArray();
        }

        public static void Key(ushort vk, bool down, bool extended)
        {
            INPUT inp = new INPUT();
            inp.type = 1;
            inp.u.ki.wVk = vk;
            inp.u.ki.wScan = (ushort)MapVirtualKey(vk, 0);
            uint flags = 0;
            if (extended) flags |= 0x0001;
            if (!down) flags |= 0x0002;
            inp.u.ki.dwFlags = flags;
            SendInput(1, new INPUT[] { inp }, Marshal.SizeOf(typeof(INPUT)));
        }

        public static void UnicodeChar(char ch, bool down)
        {
            INPUT inp = new INPUT();
            inp.type = 1;
            inp.u.ki.wVk = 0;
            inp.u.ki.wScan = (ushort)ch;
            inp.u.ki.dwFlags = 0x0004 | (down ? 0u : 0x0002u);
            SendInput(1, new INPUT[] { inp }, Marshal.SizeOf(typeof(INPUT)));
        }
    }
}
'@
}

# Physical-pixel coordinates everywhere: make this process DPI aware before any
# screen/metrics call.
[void][ScreenControl.Native]::EnableDpiAwareness()

function Write-JsonResult {
    param($InputObject, [int]$Depth = 6)
    ConvertTo-Json -InputObject $InputObject -Compress -Depth $Depth
}

function Get-CursorPoint {
    $pt = [ScreenControl.Native+POINT]::new()
    [void][ScreenControl.Native]::GetCursorPos([ref]$pt)
    return [pscustomobject]@{ x = [int]$pt.X; y = [int]$pt.Y }
}

function Get-WindowInfo {
    param([IntPtr]$Handle, [IntPtr]$ForegroundWindow = [IntPtr]::Zero)
    $rect = [ScreenControl.Native+RECT]::new()
    [void][ScreenControl.Native]::GetWindowRect($Handle, [ref]$rect)
    [uint32]$wpid = 0
    [void][ScreenControl.Native]::GetWindowThreadProcessId($Handle, [ref]$wpid)
    $procName = ''
    try { $procName = (Get-Process -Id $wpid -ErrorAction Stop).ProcessName } catch { }
    return [pscustomobject]@{
        handle     = $Handle.ToInt64()
        title      = [ScreenControl.Native]::GetTitle($Handle)
        process    = $procName
        pid        = [int]$wpid
        x          = [int]$rect.Left
        y          = [int]$rect.Top
        width      = [int]($rect.Right - $rect.Left)
        height     = [int]($rect.Bottom - $rect.Top)
        minimized  = [ScreenControl.Native]::IsIconic($Handle)
        maximized  = [ScreenControl.Native]::IsZoomed($Handle)
        foreground = ($Handle -eq $ForegroundWindow)
    }
}

function Get-TopLevelWindows {
    $fg = [ScreenControl.Native]::GetForegroundWindow()
    $result = @()
    foreach ($h in [ScreenControl.Native]::GetVisibleWindows()) {
        $result += Get-WindowInfo -Handle $h -ForegroundWindow $fg
    }
    return $result
}

function Find-TargetWindows {
    param([string]$Title, [string]$Process, [long]$Handle = 0)
    if ($Handle -ne 0) {
        $h = [IntPtr]$Handle
        if (-not [ScreenControl.Native]::IsWindow($h)) { throw "No window with handle $Handle exists." }
        return @(Get-WindowInfo -Handle $h -ForegroundWindow ([ScreenControl.Native]::GetForegroundWindow()))
    }
    $matched = @(Get-TopLevelWindows)
    if ($Title) { $matched = @($matched | Where-Object { $_.title -like $Title }) }
    if ($Process) { $matched = @($matched | Where-Object { $_.process -like $Process }) }
    return $matched
}

function Resolve-TargetWindow {
    param([string]$Title, [string]$Process, [long]$Handle = 0)
    if ($Handle -eq 0 -and -not $Title -and -not $Process) {
        throw 'Specify -Title, -Process or -Handle to identify a window.'
    }
    $m = @(Find-TargetWindows -Title $Title -Process $Process -Handle $Handle)
    if ($m.Count -eq 0) {
        throw "No visible window matches (Title='$Title', Process='$Process'). Run window.ps1 list to see open windows."
    }
    if ($m.Count -gt 1) {
        $cand = ($m | ForEach-Object { "handle=$($_.handle) pid=$($_.pid) process=$($_.process) title='$($_.title)'" }) -join '; '
        throw "Several windows match ($($m.Count)): $cand. Refine -Title/-Process or pass -Handle."
    }
    return $m[0]
}

function Move-CursorSmooth {
    param([int]$X, [int]$Y, [int]$DurationMs = 0)
    if ($DurationMs -le 0) {
        [void][ScreenControl.Native]::SetCursorPos($X, $Y)
        return
    }
    $start = Get-CursorPoint
    $steps = [Math]::Max(2, [int]($DurationMs / 15))
    $delay = [Math]::Max(1, [int]($DurationMs / $steps))
    for ($i = 1; $i -le $steps; $i++) {
        $t = $i / $steps
        $ease = $t * $t * (3 - 2 * $t) # smoothstep
        $cx = [int][Math]::Round($start.x + ($X - $start.x) * $ease)
        $cy = [int][Math]::Round($start.y + ($Y - $start.y) * $ease)
        [void][ScreenControl.Native]::SetCursorPos($cx, $cy)
        Start-Sleep -Milliseconds $delay
    }
    [void][ScreenControl.Native]::SetCursorPos($X, $Y)
}

function Set-WindowForeground {
    param([IntPtr]$Handle)
    if ([ScreenControl.Native]::IsIconic($Handle)) {
        [void][ScreenControl.Native]::ShowWindow($Handle, 9) # SW_RESTORE
    } else {
        [void][ScreenControl.Native]::ShowWindow($Handle, 5) # SW_SHOW
    }
    Start-Sleep -Milliseconds 60
    if ([ScreenControl.Native]::GetForegroundWindow() -eq $Handle) { return $true }

    [uint32]$tmp = 0
    $fgThread = [ScreenControl.Native]::GetWindowThreadProcessId([ScreenControl.Native]::GetForegroundWindow(), [ref]$tmp)
    $targetThread = [ScreenControl.Native]::GetWindowThreadProcessId($Handle, [ref]$tmp)
    $curThread = [ScreenControl.Native]::GetCurrentThreadId()
    [void][ScreenControl.Native]::AttachThreadInput($curThread, $fgThread, $true)
    [void][ScreenControl.Native]::AttachThreadInput($curThread, $targetThread, $true)
    [void][ScreenControl.Native]::BringWindowToTop($Handle)
    [void][ScreenControl.Native]::SetForegroundWindow($Handle)
    [void][ScreenControl.Native]::SetFocus($Handle)
    [void][ScreenControl.Native]::AttachThreadInput($curThread, $targetThread, $false)
    [void][ScreenControl.Native]::AttachThreadInput($curThread, $fgThread, $false)
    Start-Sleep -Milliseconds 80

    if ([ScreenControl.Native]::GetForegroundWindow() -ne $Handle) {
        # Foreground lock workaround: a synthetic ALT tap lets the caller switch focus.
        [ScreenControl.Native]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
        [ScreenControl.Native]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
        [void][ScreenControl.Native]::SetForegroundWindow($Handle)
        Start-Sleep -Milliseconds 120
    }
    return ([ScreenControl.Native]::GetForegroundWindow() -eq $Handle)
}
