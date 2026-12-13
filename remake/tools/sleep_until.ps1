<#
Put the PC in standby and wake it at a given time (used when the Claude usage limit is close: wake a few minutes
after the limit resets so the session's resume job can restart the agents).
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\sleep_until.ps1 -WakeAt "2026-10-04T04:23:00"
    ... -WakeAt <time> -NoSleep     (only register the wake task, for testing)
Registers the per-user task "GE remake wake" (WakeToRun) that, at -WakeAt, holds the system and display awake for
-AwakeMinutes (a timer wake otherwise drops back to sleep after ~2 minutes without input). Needs wake timers enabled
in the power plan (powercfg: "Allow wake timers" = Enable).
#>
param(
    [Parameter(Mandatory = $true)][datetime]$WakeAt,
    [int]$AwakeMinutes = 20,
    [switch]$NoSleep
)

$name = "GE remake wake"
$hold = "Add-Type -Name P -Namespace W -MemberDefinition '[DllImport(""kernel32.dll"")] public static extern uint SetThreadExecutionState(uint f);'; " +
        "[W.P]::SetThreadExecutionState([uint32]2147483651) | Out-Null; Start-Sleep -Seconds $($AwakeMinutes * 60)"
$action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -Command `"$hold`""
$trigger = New-ScheduledTaskTrigger -Once -At $WakeAt
$settings = New-ScheduledTaskSettingsSet -WakeToRun -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
    -ExecutionTimeLimit (New-TimeSpan -Minutes ($AwakeMinutes + 5))
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
$t = Get-ScheduledTask -TaskName $name
"wake task: {0} at {1}, WakeToRun={2}" -f $t.TaskName, $WakeAt, $t.Settings.WakeToRun

if (-not $NoSleep) {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.Application]::SetSuspendState([System.Windows.Forms.PowerState]::Suspend, $false, $false) | Out-Null
}
