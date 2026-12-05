# Registers the launcher task: starts Kia VPN with full rights without a prompt, also on battery power.
param([Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string]$User, [string]$Name = 'Kia VPN', [string]$Level = 'Highest')
$ErrorActionPreference = 'Stop'
$action = New-ScheduledTaskAction -Execute $Exe -WorkingDirectory (Split-Path $Exe)
$trigger = New-ScheduledTaskTrigger -Once -At ([datetime]'2000-01-01 00:00')
$principal = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel $Level
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -StartWhenAvailable
Register-ScheduledTask -TaskName $Name -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
