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
        [DllImport("winmm.dll")] public static extern uint timeBeginPeriod(uint uMilliseconds);
        [DllImport("winmm.dll")] public static extern uint timeEndPeriod(uint uMilliseconds);

        // 1 ms timer resolution makes Thread.Sleep(1) accurate (PowerShell's Start-Sleep -Milliseconds 1 is ~15 ms).
        public static void EnableHighResTimer() { try { timeBeginPeriod(1); } catch { } }

        public static void Sleep(int ms)
        {
            if (ms > 0) System.Threading.Thread.Sleep(ms);
        }

        private static INPUT MakeVkInput(ushort vk, bool down)
        {
            INPUT inp = new INPUT();
            inp.type = 1;
            inp.u.ki.wVk = vk;
            inp.u.ki.wScan = (ushort)MapVirtualKey(vk, 0);
            inp.u.ki.dwFlags = down ? 0u : 0x0002u;
            return inp;
        }

        private static INPUT MakeUnicodeInput(char ch, bool down)
        {
            INPUT inp = new INPUT();
            inp.type = 1;
            inp.u.ki.wVk = 0;
            inp.u.ki.wScan = (ushort)ch;
            inp.u.ki.dwFlags = 0x0004u | (down ? 0u : 0x0002u);
            return inp;
        }

        // Sends a whole string as batched SendInput calls (up to 32 characters per call) instead of
        // one P/Invoke + sleep per character. Returns the number of characters sent.
        public static int TypeText(string text, int delayMs)
        {
            // One SendInput call per character. Sending 30+ characters in one batch is slightly faster in theory
            // but WinUI apps (Windows 11 Notepad) drop or duplicate characters when Unicode input arrives that
            // fast, so each character (or surrogate pair) is submitted separately - still ~900 chars/s with no sleeps.
            if (string.IsNullOrEmpty(text)) return 0;
            int count = 0;
            int sz = Marshal.SizeOf(typeof(INPUT));
            for (int i = 0; i < text.Length; i++)
            {
                char ch = text[i];
                if (ch == '\r') continue;
                INPUT[] arr;
                if (ch == '\n') { arr = new INPUT[] { MakeVkInput(0x0D, true), MakeVkInput(0x0D, false) }; }
                else if (ch == '\t') { arr = new INPUT[] { MakeVkInput(0x09, true), MakeVkInput(0x09, false) }; }
                else if (char.IsHighSurrogate(ch) && i + 1 < text.Length && char.IsLowSurrogate(text[i + 1]))
                {
                    arr = new INPUT[] { MakeUnicodeInput(ch, true), MakeUnicodeInput(text[i + 1], true), MakeUnicodeInput(text[i + 1], false), MakeUnicodeInput(ch, false) };
                    i++;
                    count++;
                    SendInput((uint)arr.Length, arr, sz);
                    if (delayMs > 0) System.Threading.Thread.Sleep(delayMs);
                    continue;
                }
                else { arr = new INPUT[] { MakeUnicodeInput(ch, true), MakeUnicodeInput(ch, false) }; }
                SendInput((uint)arr.Length, arr, sz);
                count++;
                if (delayMs > 0) System.Threading.Thread.Sleep(delayMs);
            }
            return count;
        }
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
[ScreenControl.Native]::EnableHighResTimer()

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
        [ScreenControl.Native]::Sleep($delay)
    }
    [void][ScreenControl.Native]::SetCursorPos($X, $Y)
}

# --- HTTP helpers shared by web.ps1 / youtube.ps1 / gdrive.ps1 -----------------------------------
$script:UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36'

function Invoke-Http {
    param([string]$Uri, [string]$Method = 'GET', [string]$Body, [hashtable]$Headers, [int]$TimeoutSec = 30, [string]$ContentType)
    $p = @{ Uri = $Uri; Method = $Method; UseBasicParsing = $true; TimeoutSec = $TimeoutSec; UserAgent = $script:UserAgent }
    if ($PSBoundParameters.ContainsKey('Body')) { $p.Body = $Body }
    if ($Headers) { $p.Headers = $Headers }
    if ($ContentType) { $p.ContentType = $ContentType }
    return Invoke-WebRequest @p
}

function ConvertFrom-HtmlText {
    param([string]$Html)
    if ($null -eq $Html) { return '' }
    $t = $Html -replace '(?s)<(script|style|noscript)[^>]*>.*?</\1>', ' '
    $t = $t -replace '<br\s*/?>', "`n" -replace '</(p|div|li|h[1-6]|tr|section|article)>', "`n"
    $t = $t -replace '<[^>]+>', ' '
    $t = [System.Net.WebUtility]::HtmlDecode($t)
    $t = $t -replace '[ \t\u00A0]+', ' ' -replace '(\r?\n\s*){2,}', "`n"
    return $t.Trim()
}

# Exchanges a Google OAuth refresh token for a short-lived access token.
function Get-GoogleAccessToken {
    param([string]$AccessToken, [string]$TokenFile, [string]$ClientId, [string]$ClientSecret, [string]$RefreshToken)
    if ($AccessToken) { return $AccessToken }
    if ($TokenFile -and (Test-Path -LiteralPath $TokenFile)) {
        $t = Get-Content -LiteralPath $TokenFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($t.access_token -and $t.expires_at -and ([DateTimeOffset]::FromUnixTimeSeconds([long]$t.expires_at) -gt [DateTimeOffset]::UtcNow.AddSeconds(60))) { return [string]$t.access_token }
        if ($t.refresh_token) {
            if (-not $RefreshToken) { $RefreshToken = [string]$t.refresh_token }
            if (-not $ClientId) { $ClientId = [string]$t.client_id }
            if (-not $ClientSecret) { $ClientSecret = [string]$t.client_secret }
        }
        if (-not $RefreshToken -and $t.access_token) { return [string]$t.access_token }
    }
    if ($RefreshToken -and $ClientId -and $ClientSecret) {
        $resp = Invoke-RestMethod -Uri 'https://oauth2.googleapis.com/token' -Method Post -TimeoutSec 30 -Body @{
            client_id = $ClientId; client_secret = $ClientSecret; refresh_token = $RefreshToken; grant_type = 'refresh_token'
        }
        if ($TokenFile) {
            $out = @{ access_token = $resp.access_token; expires_at = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + [long]$resp.expires_in; refresh_token = $RefreshToken; client_id = $ClientId; client_secret = $ClientSecret }
            ($out | ConvertTo-Json -Compress) | Set-Content -LiteralPath $TokenFile -Encoding UTF8
        }
        return [string]$resp.access_token
    }
    throw 'Google access token required. Pass -AccessToken, -TokenFile (JSON with access_token, optional refresh_token/client_id/client_secret), or -ClientId -ClientSecret -RefreshToken. See SKILL.md "Google API tokens".'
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

# Sends an entire file with a raw HTTP(S) PUT over TcpClient/SslStream. HttpWebRequest cannot parse the
# 308 "Resume Incomplete" status that Google resumable upload sessions return, so we speak HTTP ourselves.
function ConvertFrom-ChunkedBytes {
    param([byte[]]$Bytes)
    $ms = New-Object System.IO.MemoryStream
    $pos = 0
    while ($pos -lt $Bytes.Length) {
        $crlf = -1
        for ($i = $pos; $i -lt $Bytes.Length - 1; $i++) { if ($Bytes[$i] -eq 13 -and $Bytes[$i + 1] -eq 10) { $crlf = $i; break } }
        if ($crlf -lt 0) { break }
        $sizeHex = ([System.Text.Encoding]::ASCII.GetString($Bytes, $pos, $crlf - $pos)) -replace ';.*$', ''
        $size = 0
        try { $size = [Convert]::ToInt32($sizeHex.Trim(), 16) } catch { break }
        $pos = $crlf + 2
        if ($size -le 0) { break }
        if ($pos + $size -gt $Bytes.Length) { $size = $Bytes.Length - $pos }
        $ms.Write($Bytes, $pos, $size)
        $pos += $size + 2
    }
    return $ms.ToArray()
}

function Send-FilePut {
    param([string]$Uri, [string]$FilePath, [hashtable]$Headers, [string]$ContentType = 'application/octet-stream', [long]$Offset = 0)
    $u = [uri]$Uri
    $isHttps = ($u.Scheme -eq 'https')
    $hostName = $u.Host
    $port = if ($u.Port -gt 0) { $u.Port } elseif ($isHttps) { 443 } else { 80 }
    $path = $u.PathAndQuery
    $len = (Get-Item -LiteralPath $FilePath).Length
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $iar = $client.BeginConnect($hostName, $port, $null, $null)
        if (-not $iar.AsyncWaitHandle.WaitOne(30000)) { throw "Connection to $hostName`:$port timed out." }
        $client.EndConnect($iar)
        $client.ReceiveTimeout = 600000
        $client.SendTimeout = 600000
        $net = $client.GetStream()
        if ($isHttps) {
            $ssl = New-Object System.Net.Security.SslStream($net, $false)
            $ssl.AuthenticateAsClient($hostName, $null, [System.Security.Authentication.SslProtocols]::Tls12, $false)
            $net = $ssl
        }
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append("PUT $path HTTP/1.1`r`n")
        [void]$sb.Append("Host: $($u.Authority)`r`n")
        [void]$sb.Append("Content-Type: $ContentType`r`n")
        [void]$sb.Append("Content-Length: $($len - $Offset)`r`n")
        [void]$sb.Append("Connection: close`r`n")
        if ($Headers) { foreach ($k in $Headers.Keys) { [void]$sb.Append("$k`: $($Headers[$k])`r`n") } }
        [void]$sb.Append("`r`n")
        $hb = [System.Text.Encoding]::ASCII.GetBytes($sb.ToString())
        $net.Write($hb, 0, $hb.Length)
        $fs = [System.IO.File]::OpenRead($FilePath)
        try {
            [void]$fs.Seek($Offset, [System.IO.SeekOrigin]::Begin)
            $buf = New-Object byte[] 262144
            while (($n = $fs.Read($buf, 0, $buf.Length)) -gt 0) { $net.Write($buf, 0, $n) }
        } finally { $fs.Dispose() }
        $net.Flush()
        # Response headers, byte by byte until CRLFCRLF.
        $headMs = New-Object System.IO.MemoryStream
        $b1 = New-Object byte[] 1
        while ($headMs.Length -le 65536) {
            $n = $net.Read($b1, 0, 1)
            if ($n -le 0) { break }
            $headMs.WriteByte($b1[0])
            $L = [int]$headMs.Length
            if ($L -ge 4) {
                $arr = $headMs.GetBuffer()
                if ($arr[$L - 4] -eq 13 -and $arr[$L - 3] -eq 10 -and $arr[$L - 2] -eq 13 -and $arr[$L - 1] -eq 10) { break }
            }
        }
        $headTxt = [System.Text.Encoding]::ASCII.GetString($headMs.ToArray())
        $headMs.Dispose()
        $lines = $headTxt -split "`r`n"
        $code = 0
        if ($lines[0] -match '^HTTP/\d(?:\.\d)?\s+(\d{3})') { $code = [int]$Matches[1] }
        $hdrs = @{}
        for ($i = 1; $i -lt $lines.Count; $i++) {
            $idx = $lines[$i].IndexOf(':')
            if ($idx -gt 0) { $hdrs[$lines[$i].Substring(0, $idx).Trim()] = $lines[$i].Substring($idx + 1).Trim() }
        }
        $bodyMs = New-Object System.IO.MemoryStream
        $rb = New-Object byte[] 65536
        while (($n = $net.Read($rb, 0, $rb.Length)) -gt 0) { $bodyMs.Write($rb, 0, $n) }
        $bodyBytes = $bodyMs.ToArray()
        $chunked = $false
        foreach ($k in $hdrs.Keys) { if ($k -ieq 'Transfer-Encoding' -and $hdrs[$k] -match 'chunked') { $chunked = $true } }
        if ($chunked) { $bodyBytes = ConvertFrom-ChunkedBytes $bodyBytes }
        $body = [System.Text.Encoding]::UTF8.GetString($bodyBytes)
        return [pscustomobject]@{ status = $code; body = $body; headers = $hdrs }
    } finally {
        try { $client.Close() } catch { }
    }
}
# Uploads a file into a Google resumable upload session (Location URL), resuming after 308 responses.
function Send-ResumableUpload {
    param([string]$Location, [string]$FilePath, [string]$AccessToken, [string]$MimeType = 'application/octet-stream', [int]$MaxRounds = 8)
    $len = (Get-Item -LiteralPath $FilePath).Length
    if ($len -le 0) { throw "File is empty: $FilePath" }
    $offset = [long]0
    $last = $null
    for ($round = 0; $round -lt $MaxRounds; $round++) {
        $range = "bytes $offset-$($len - 1)/$len"
        $h = @{ Authorization = "Bearer $AccessToken"; 'Content-Range' = $range }
        $last = Send-FilePut -Uri $Location -FilePath $FilePath -Headers $h -ContentType $MimeType -Offset $offset
        if ($last.status -in @(200, 201, 202)) {
            $obj = $null
            try { $obj = $last.body | ConvertFrom-Json } catch { }
            return [pscustomobject]@{ status = $last.status; json = $obj; raw = $last.body; rounds = $round + 1 }
        }
        if ($last.status -eq 308) {
            $rg = ''
            foreach ($k in $last.headers.Keys) { if ($k -ieq 'Range') { $rg = [string]$last.headers[$k] } }
            if ($rg -match 'bytes=0-(\d+)') { $offset = [long]$Matches[1] + 1 } else { $offset = [long]0 }
            continue
        }
        throw "Resumable upload failed (HTTP $($last.status)): $($last.body)"
    }
    throw "Resumable upload did not finish after $MaxRounds attempts (last HTTP $($last.status))."
}

# Calls a Google API endpoint with JSON and turns API errors into readable one-line messages.
function Invoke-GoogleApi {
    param([string]$Uri, [string]$Method = 'GET', $Body, [string]$AccessToken, [string]$ContentType = 'application/json; charset=utf-8', [int]$TimeoutSec = 120)
    $json = $null
    if ($null -ne $Body) { if ($Body -is [string]) { $json = $Body } else { $json = $Body | ConvertTo-Json -Depth 10 -Compress } }
    $p = @{ Uri = $Uri; Method = $Method; UseBasicParsing = $true; TimeoutSec = $TimeoutSec; Headers = @{ Authorization = "Bearer $AccessToken" } }
    if ($null -ne $json) { $p.Body = [System.Text.Encoding]::UTF8.GetBytes($json); $p.ContentType = $ContentType }
    try { $r = Invoke-WebRequest @p; $txt = [string]$r.Content }
    catch {
        throw "Google API error: $(Get-HttpErrorText $_)"
    }
    if (-not $txt) { return $null }
    try { return ($txt | ConvertFrom-Json) } catch { return $txt }
}

# Extracts a readable message from an Invoke-WebRequest error (Google API errors come back as JSON).
function Get-HttpErrorText {
    param($ErrorRecord)
    $msg = [string]$ErrorRecord.Exception.Message
    $body = ''
    try { if ($ErrorRecord.ErrorDetails -and $ErrorRecord.ErrorDetails.Message) { $body = [string]$ErrorRecord.ErrorDetails.Message } } catch { }
    if (-not $body) {
        $resp = $null
        try { $resp = $ErrorRecord.Exception.Response } catch { }
        if ($resp) {
            try { $sr = New-Object System.IO.StreamReader($resp.GetResponseStream()); $body = $sr.ReadToEnd(); $sr.Dispose() } catch { }
        }
    }
    if ($body) {
        $parsed = $false
        try {
            $ej = $body | ConvertFrom-Json
            if ($ej.error.message) {
                $t = [string]$ej.error.message
                if ($ej.error.errors -and $ej.error.errors[0].reason) { $t += " [$($ej.error.errors[0].reason)]" }
                $msg = $t; $parsed = $true
            } elseif ($ej.error -is [string]) { $msg = "$msg ($($ej.error))"; $parsed = $true }
        } catch { }
        if (-not $parsed) {
            $flat = ($body -replace '\\s+', ' ').Trim()
            if ($flat.Length -gt 240) { $flat = $flat.Substring(0, 240) + '...' }
            if ($flat) { $msg = "$msg ($flat)" }
        }
    }
    return $msg
}