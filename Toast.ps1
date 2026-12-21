param(
    [Parameter(Position = 0)]
    [ValidateSet('install', 'uninstall', 'test', 'lock', 'unlock', 'now')]
    [string]$Mode,
    [string]$TaskUser
)

$ErrorActionPreference = 'Stop'

$AppDir     = Join-Path $env:LOCALAPPDATA 'Toast'
$Installed  = Join-Path $AppDir 'Toast.ps1'
$LogFile    = Join-Path $AppDir 'toast.log'
$SnapFile   = Join-Path $AppDir 'windows.json'
$TaskLock   = 'Toast - Lock'
$Shortcut   = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Lock all screens.lnk'
$TaskUnlock = 'Toast - Unlock'
$OldTasks   = @(
    'Wintermelon screen lock save window position clone display',
    'Wintermelon screen unlock extend display restore window',
    'Wintermelon - Lock',
    'Wintermelon - Unlock'
)

New-Item -ItemType Directory -Force -Path $AppDir | Out-Null

function Log([string]$Message) {
    try {
        Add-Content -LiteralPath $LogFile -Value ('{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $Message)
    } catch { }
}

$NativeCode = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

[StructLayout(LayoutKind.Sequential)]
public struct POINT { public int X; public int Y; }

[StructLayout(LayoutKind.Sequential)]
public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

[StructLayout(LayoutKind.Sequential)]
public struct WINDOWPLACEMENT {
    public int length;
    public int flags;
    public int showCmd;
    public POINT ptMinPosition;
    public POINT ptMaxPosition;
    public RECT rcNormalPosition;
}

public class WinInfo {
    public long Hwnd { get; set; }
    public uint Pid { get; set; }
    public string Title { get; set; }
    public int ShowCmd { get; set; }
    public int Left { get; set; }
    public int Top { get; set; }
    public int Right { get; set; }
    public int Bottom { get; set; }
    public int NLeft { get; set; }
    public int NTop { get; set; }
    public int NRight { get; set; }
    public int NBottom { get; set; }
}

public static class WM {
    delegate bool EnumProc(IntPtr h, IntPtr l);

    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int index);
    [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder sb, int max);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool GetWindowPlacement(IntPtr h, ref WINDOWPLACEMENT p);
    [DllImport("user32.dll")] static extern bool SetWindowPlacement(IntPtr h, ref WINDOWPLACEMENT p);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] static extern int SetDisplayConfig(uint nPaths, IntPtr paths, uint nModes, IntPtr modes, uint flags);

    public static int Project(bool clone) {
        return SetDisplayConfig(0, IntPtr.Zero, 0, IntPtr.Zero, (uint)(0x80 | (clone ? 0x2 : 0x4)));
    }

    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int attr, out int val, int size);

    public static void Init() {
        try { SetProcessDpiAwarenessContext(new IntPtr(-4)); }
        catch (Exception) {
            try { SetProcessDPIAware(); } catch (Exception) { }
        }
    }

    public static int MonitorCount() { return GetSystemMetrics(80); }
    public static int VirtualWidth() { return GetSystemMetrics(78); }
    public static int VirtualHeight() { return GetSystemMetrics(79); }

    public static List<WinInfo> Capture() {
        List<WinInfo> list = new List<WinInfo>();
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            if (!IsWindowVisible(h)) return true;
            if (GetWindow(h, 4) != IntPtr.Zero) return true;
            if ((GetWindowLong(h, -20) & 0x80) != 0) return true;
            int cloaked = 0;
            DwmGetWindowAttribute(h, 14, out cloaked, 4);
            if (cloaked != 0) return true;
            int len = GetWindowTextLength(h);
            if (len == 0) return true;
            StringBuilder sb = new StringBuilder(len + 1);
            GetWindowText(h, sb, sb.Capacity);
            string title = sb.ToString();
            if (title == "Program Manager") return true;

            WINDOWPLACEMENT wp = new WINDOWPLACEMENT();
            wp.length = Marshal.SizeOf(typeof(WINDOWPLACEMENT));
            if (!GetWindowPlacement(h, ref wp)) return true;
            RECT r;
            if (!GetWindowRect(h, out r)) return true;
            uint pid;
            GetWindowThreadProcessId(h, out pid);

            WinInfo w = new WinInfo();
            w.Hwnd = h.ToInt64();
            w.Pid = pid;
            w.Title = title;
            w.ShowCmd = wp.showCmd;
            w.Left = r.Left; w.Top = r.Top; w.Right = r.Right; w.Bottom = r.Bottom;
            w.NLeft = wp.rcNormalPosition.Left; w.NTop = wp.rcNormalPosition.Top;
            w.NRight = wp.rcNormalPosition.Right; w.NBottom = wp.rcNormalPosition.Bottom;
            list.Add(w);
            return true;
        }, IntPtr.Zero);
        return list;
    }

    static bool Near(RECT c, WinInfo w) {
        return Math.Abs(c.Left - w.Left) < 8 && Math.Abs(c.Top - w.Top) < 8
            && Math.Abs(c.Right - w.Right) < 8 && Math.Abs(c.Bottom - w.Bottom) < 8;
    }

    public static bool Restore(WinInfo w) {
        IntPtr h = new IntPtr(w.Hwnd);
        if (!IsWindow(h)) return false;
        uint pid;
        GetWindowThreadProcessId(h, out pid);
        if (pid != w.Pid) return false;

        if (w.ShowCmd == 3) return RestoreMaximized(h, w);
        if (w.ShowCmd == 2) { SetNormalRect(h, w); return true; }

        RECT cur;
        GetWindowRect(h, out cur);
        if (Near(cur, w)) return true;
        SetWindowPos(h, IntPtr.Zero, w.Left, w.Top, w.Right - w.Left, w.Bottom - w.Top, 0x0004 | 0x0010);
        return true;
    }

    static void SetNormalRect(IntPtr h, WinInfo w) {
        WINDOWPLACEMENT wp = new WINDOWPLACEMENT();
        wp.length = Marshal.SizeOf(typeof(WINDOWPLACEMENT));
        if (!GetWindowPlacement(h, ref wp)) return;
        wp.rcNormalPosition.Left = w.NLeft; wp.rcNormalPosition.Top = w.NTop;
        wp.rcNormalPosition.Right = w.NRight; wp.rcNormalPosition.Bottom = w.NBottom;
        SetWindowPlacement(h, ref wp);
    }

    static bool RestoreMaximized(IntPtr h, WinInfo w) {
        RECT cur;
        GetWindowRect(h, out cur);
        if (Near(cur, w)) return true;

        int ncx = (w.NLeft + w.NRight) / 2;
        int ncy = (w.NTop + w.NBottom) / 2;
        bool normalOnSameMonitor = ncx >= w.Left && ncx <= w.Right && ncy >= w.Top && ncy <= w.Bottom;

        if (normalOnSameMonitor) {
            WINDOWPLACEMENT wp = new WINDOWPLACEMENT();
            wp.length = Marshal.SizeOf(typeof(WINDOWPLACEMENT));
            wp.showCmd = 3;
            wp.ptMinPosition.X = -1; wp.ptMinPosition.Y = -1;
            wp.ptMaxPosition.X = -1; wp.ptMaxPosition.Y = -1;
            wp.rcNormalPosition.Left = w.NLeft; wp.rcNormalPosition.Top = w.NTop;
            wp.rcNormalPosition.Right = w.NRight; wp.rcNormalPosition.Bottom = w.NBottom;
            SetWindowPlacement(h, ref wp);
        } else {
            ShowWindow(h, 9);
            int cx = (w.Left + w.Right) / 2;
            int cy = (w.Top + w.Bottom) / 2;
            SetWindowPos(h, IntPtr.Zero, cx - 400, cy - 300, 800, 600, 0x0004 | 0x0010);
            ShowWindow(h, 3);
        }
        return true;
    }
}
'@

function Load-Native {
    if (-not ('WM' -as [type])) {
        $dll = Join-Path $AppDir 'wm.dll'
        if (Test-Path -LiteralPath $dll) { Add-Type -Path $dll }
        else { Add-Type -TypeDefinition $NativeCode -Language CSharp }
    }
    [WM]::Init()
}

function Set-Projection([string]$Kind) {
    $code = [WM]::Project($Kind -eq 'clone')
    Log ("switch to {0}: result {1}, active monitors now {2}" -f $Kind, $code, [WM]::MonitorCount())
}

function ConvertTo-WinInfo($j) {
    $w = New-Object WinInfo
    foreach ($n in 'Hwnd', 'Pid', 'Title', 'ShowCmd', 'Left', 'Top', 'Right', 'Bottom', 'NLeft', 'NTop', 'NRight', 'NBottom') {
        $w.$n = $j.$n
    }
    return $w
}

function Lock-Now {
    Invoke-Exclusive { Do-Lock }
    $deadline = (Get-Date).AddSeconds(10)
    while ([WM]::MonitorCount() -gt 1 -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 250 }
    if ([WM]::MonitorCount() -gt 1) { Log 'now: screens did NOT mirror, locking anyway' }
    else { Log 'now: screens mirrored, locking'; Start-Sleep -Milliseconds 300 }
    Start-Process -FilePath (Join-Path $env:windir 'System32\rundll32.exe') -ArgumentList 'user32.dll,LockWorkStation'
}

function Add-Shortcut {
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut($Shortcut)
    $l.TargetPath  = 'conhost.exe'
    $l.Arguments   = '--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" now' -f $Installed
    $l.Hotkey      = 'CTRL+ALT+L'
    $l.WindowStyle = 7
    $l.Save()
}

function Restore-All($snap) {
    $ok = 0
    foreach ($j in @($snap.windows)) {
        try {
            if ([WM]::Restore((ConvertTo-WinInfo $j))) { $ok++ }
        } catch {
            Log ("could not restore '{0}': {1}" -f $j.Title, $_.Exception.Message)
        }
    }
    return $ok
}

function Do-Lock {
    $n = [WM]::MonitorCount()
    if ($n -lt 2) {
        Log "lock: only $n monitor(s) active, nothing to do"
        return
    }
    $items = [WM]::Capture()
    $doc = [pscustomobject]@{
        savedAt  = (Get-Date).ToString('s')
        monitors = $n
        vw       = [WM]::VirtualWidth()
        vh       = [WM]::VirtualHeight()
        windows  = @($items)
    }
    $doc | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $SnapFile -Encoding UTF8
    Log "lock: saved $(@($items).Count) windows on $n monitors"
    Set-Projection 'clone'
}

function Do-Unlock {
    if (-not (Test-Path -LiteralPath $SnapFile)) {
        Log 'unlock: no saved layout, nothing to do'
        return
    }
    $snap = Get-Content -LiteralPath $SnapFile -Raw -Encoding UTF8 | ConvertFrom-Json
    Set-Projection 'extend'

    $ready = $false
    $deadline = (Get-Date).AddSeconds(25)
    do {
        if ([WM]::MonitorCount() -ge [int]$snap.monitors -and
            [WM]::VirtualWidth() -eq [int]$snap.vw -and
            [WM]::VirtualHeight() -eq [int]$snap.vh) { $ready = $true; break }
        Start-Sleep -Milliseconds 100
    } while ((Get-Date) -lt $deadline)

    if ($ready) { Log 'unlock: monitors are back' }
    else        { Log 'unlock: monitors did not fully come back in 25s, restoring anyway' }

    Start-Sleep -Milliseconds 400
    $a = Restore-All $snap
    Start-Sleep -Seconds 1
    $b = Restore-All $snap
    Log "unlock: restored $a windows (second pass checked $b)"

    Remove-Item -LiteralPath $SnapFile -Force
}

function Invoke-Exclusive([scriptblock]$Work) {
    $m = New-Object System.Threading.Mutex($false, 'Local\ToastLock')
    $got = $false
    try {
        try { $got = $m.WaitOne(60000) }
        catch [System.Threading.AbandonedMutexException] { $got = $true }
        if (-not $got) { Log 'could not get the lock within 60s, giving up'; return }
        & $Work
    } finally {
        if ($got) { $m.ReleaseMutex() }
        $m.Dispose()
    }
}

function Rotate-Log {
    if ((Test-Path -LiteralPath $LogFile) -and ((Get-Item -LiteralPath $LogFile).Length -gt 512KB)) {
        Move-Item -LiteralPath $LogFile -Destination ($LogFile + '.old') -Force
    }
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Restart-AsAdmin([string]$ModeName) {
    $user = '{0}\{1}' -f $env:USERDOMAIN, $env:USERNAME
    Write-Host 'Windows will ask for permission once (needed to create the scheduled tasks)...'
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -ArgumentList (
        '-NoProfile -ExecutionPolicy Bypass -File "{0}" {1} -TaskUser "{2}"' -f $PSCommandPath, $ModeName, $user)
}

function Remove-Tasks {
    foreach ($t in ($OldTasks + $TaskLock + $TaskUnlock)) {
        try { Unregister-ScheduledTask -TaskName $t -Confirm:$false -ErrorAction Stop } catch { }
    }
}

function Install-Toast {
    if (-not $TaskUser) { Add-Shortcut }
    if (-not (Test-Admin)) { Restart-AsAdmin 'install'; return }
    $user = if ($TaskUser) { $TaskUser } else { '{0}\{1}' -f $env:USERDOMAIN, $env:USERNAME }

    if ($PSCommandPath -ne $Installed) { Copy-Item -LiteralPath $PSCommandPath -Destination $Installed -Force }

    Remove-Tasks

    $dll = Join-Path $AppDir 'wm.dll'
    Remove-Item -LiteralPath $dll -Force -ErrorAction SilentlyContinue
    Add-Type -TypeDefinition $NativeCode -Language CSharp -OutputAssembly $dll -OutputType Library

    $cls      = Get-CimClass -Namespace 'Root/Microsoft/Windows/TaskScheduler' -ClassName 'MSFT_TaskSessionStateChangeTrigger'
    $onLock   = New-CimInstance -CimClass $cls -ClientOnly -Property @{ StateChange = 7; UserId = $user; Enabled = $true }
    $onUnlock = New-CimInstance -CimClass $cls -ClientOnly -Property @{ StateChange = 8; UserId = $user; Enabled = $true }
    $onLogon  = New-ScheduledTaskTrigger -AtLogOn -User $user

    $fmt       = '--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" {1}'
    $actLock   = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument ($fmt -f $Installed, 'lock')
    $actUnlock = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument ($fmt -f $Installed, 'unlock')
    $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
    $settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                    -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances Parallel

    Register-ScheduledTask -TaskName $TaskLock -Action $actLock -Trigger $onLock `
        -Principal $principal -Settings $settings -Description 'Toast: save windows, mirror displays on lock' | Out-Null
    Register-ScheduledTask -TaskName $TaskUnlock -Action $actUnlock -Trigger @($onUnlock, $onLogon) `
        -Principal $principal -Settings $settings -Description 'Toast: extend displays, restore windows on unlock' | Out-Null

    Log "installed for $user"
    Write-Host ''
    Write-Host 'Installed.' -ForegroundColor Green
    Write-Host 'Lock with Ctrl+Alt+L or the "Lock all screens" desktop icon (not Win+L).'
    Write-Host "Log file: $LogFile"
}

function Uninstall-Toast {
    if (-not $TaskUser) { Remove-Item -LiteralPath $Shortcut -Force -ErrorAction SilentlyContinue }
    if (-not (Test-Admin)) { Restart-AsAdmin 'uninstall'; return }
    Remove-Tasks
    Log 'uninstalled'
    Write-Host ''
    Write-Host 'Uninstalled. The two tasks are gone.' -ForegroundColor Green
    Write-Host "You can delete this folder if you want everything gone: $AppDir"
}

if (-not $Mode) {
    Write-Host 'Toast'
    Write-Host '  Install.bat    set it up'
    Write-Host '  Test.bat       preview without locking'
    Write-Host '  Uninstall.bat  remove it'
    exit 0
}

try {
    switch ($Mode) {
        'install'   { Install-Toast }
        'uninstall' { Uninstall-Toast }
        'lock'      { Rotate-Log; Load-Native; Invoke-Exclusive { Do-Lock } }
        'unlock'    { Rotate-Log; Load-Native; Invoke-Exclusive { Do-Unlock } }
        'now'       { Rotate-Log; Load-Native; Lock-Now }
        'test' {
            Load-Native
            Write-Host 'Mirroring the displays for about 10 seconds, then switching back.'
            Write-Host 'Your screens will flicker. Please do not touch anything until it says Done.'
            Invoke-Exclusive { Do-Lock }
            Start-Sleep -Seconds 10
            Invoke-Exclusive { Do-Unlock }
            Write-Host 'Done. Check that your windows are back where they were.' -ForegroundColor Green
            Write-Host "Details: $LogFile"
        }
    }
} catch {
    Log ('ERROR in {0}: {1} (line {2})' -f $Mode, $_.Exception.Message, $_.InvocationInfo.ScriptLineNumber)
    Write-Host ('Something went wrong: ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host "Details: $LogFile"
    if ($TaskUser) { Read-Host 'Press Enter to close' | Out-Null }
    exit 1
}

if ($TaskUser) { Read-Host 'Press Enter to close' | Out-Null }
