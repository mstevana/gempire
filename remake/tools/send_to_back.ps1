# Puts a process's windows at the bottom of the Z order (behind every other window) without activating them.
# Used by godot_bg.sh for tool / agent Godot runs (user directive: on screen, normal size, behind the other windows,
# never focused; README "Run"). Polls for up to -Seconds, re-applying it since Godot may raise its window again
# while it starts up (window mode / size changes).
param([int]$ProcessId, [int]$Seconds = 20)
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class ZOrder {
    public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
    public static int ToBack(uint target) {
        int n = 0;
        EnumWindows((h, l) => {
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (pid == target && IsWindowVisible(h)) {
                // HWND_BOTTOM = 1; SWP_NOSIZE 1 | SWP_NOMOVE 2 | SWP_NOACTIVATE 0x10 | SWP_NOOWNERZORDER 0x200
                SetWindowPos(h, new IntPtr(1), 0, 0, 0, 0, 0x213); n++;
            }
            return true;
        }, IntPtr.Zero);
        return n;
    }
}
"@
$end = (Get-Date).AddSeconds($Seconds)
while ((Get-Date) -lt $end) {
    if (-not (Get-Process -Id $ProcessId -ErrorAction SilentlyContinue)) { break }
    [void][ZOrder]::ToBack([uint32]$ProcessId)
    Start-Sleep -Milliseconds 150
}
