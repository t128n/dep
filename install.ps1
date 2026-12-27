#Requires -RunAsAdministrator
param(
  [string]$Exe = (Join-Path $PSScriptRoot 'dep.exe'),
  [int]$PollSeconds = 60,
  [switch]$NoTask
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = if ($env:DEP_HOME) { $env:DEP_HOME } else { "$env:ProgramData\dep" }
$bin = "$root\bin"

$nssm = Join-Path $PSScriptRoot 'nssm.exe'
foreach ($file in $Exe, $nssm) { if (-not (Test-Path -LiteralPath $file)) { throw "$file not found; both come in dep's release zip" } }
Stop-ScheduledTask -TaskName dep -ErrorAction SilentlyContinue
Get-Process dep -ErrorAction SilentlyContinue | Where-Object Path -eq "$bin\dep.exe" | Wait-Process -Timeout 30 -ErrorAction SilentlyContinue

& $Exe init
if ($LASTEXITCODE -ne 0) { throw 'dep init failed' }
Copy-Item -LiteralPath $Exe -Destination "$bin\dep.exe" -Force
Copy-Item -LiteralPath $nssm -Destination "$bin\nssm.exe" -Force

$path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
if (($path -split ';') -notcontains $bin) { [Environment]::SetEnvironmentVariable('Path', "$path;$bin", 'Machine') }

if ($env:HTTPS_PROXY -and -not [Environment]::GetEnvironmentVariable('HTTPS_PROXY', 'Machine')) {
  Write-Warning "HTTPS_PROXY is only set for your account, so background polling can't use it. Set it for the whole server and run this again:
  [Environment]::SetEnvironmentVariable('HTTPS_PROXY', `$env:HTTPS_PROXY, 'Machine')"
}

if (-not $NoTask) {
  $action = New-ScheduledTaskAction -Execute "$bin\dep.exe" -Argument "run $PollSeconds"
  $triggers = (New-ScheduledTaskTrigger -AtStartup), (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1))
  $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
  $principal = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\SYSTEM' -LogonType ServiceAccount -RunLevel Highest
  Register-ScheduledTask -TaskName dep -Action $action -Trigger $triggers -Settings $settings -Principal $principal -Force | Out-Null
  Start-ScheduledTask -TaskName dep
}
Write-Host "dep is installed in $root. Add an app with $root\apps\<name>.toml"
