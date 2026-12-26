#Requires -RunAsAdministrator
# Installs or upgrades Tagalong. Run it from the folder that holds tagalong.exe.
param(
  [string]$Exe = (Join-Path $PSScriptRoot 'tagalong.exe'),
  [int]$PollSeconds = 60,
  [switch]$NoTask
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$winswUrl = 'https://github.com/winsw/winsw/releases/download/v2.12.0/WinSW.NET461.exe'
$winswSha = 'B5066B7BBDFBA1293E5D15CDA3CAAEA88FBEAB35BD5B38C41C913D492AADFC4F'
$root = if ($env:TAGALONG_HOME) { $env:TAGALONG_HOME } else { "$env:ProgramData\tagalong" }
$bin = "$root\bin"

if (-not (Test-Path -LiteralPath $Exe)) { throw "$Exe not found" }
Stop-ScheduledTask -TaskName Tagalong -ErrorAction SilentlyContinue
Get-Process tagalong -ErrorAction SilentlyContinue | Where-Object Path -eq "$bin\tagalong.exe" | Wait-Process -Timeout 30 -ErrorAction SilentlyContinue

# The folder is locked down before any program is put in it.
& $Exe init
if ($LASTEXITCODE -ne 0) { throw 'tagalong init failed' }
Copy-Item -LiteralPath $Exe -Destination "$bin\tagalong.exe" -Force

$winsw = "$bin\winsw.exe"
if (-not (Test-Path $winsw) -or (Get-FileHash $winsw).Hash -ne $winswSha) {
  $part = "$bin\winsw.partial"
  & "$env:SystemRoot\System32\curl.exe" -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --output $part $winswUrl
  if ($LASTEXITCODE -ne 0) { throw 'downloading WinSW failed' }
  if ((Get-FileHash $part).Hash -ne $winswSha) { Remove-Item $part; throw 'WinSW has the wrong SHA-256' }
  Move-Item $part $winsw -Force
}

$path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
if (($path -split ';') -notcontains $bin) { [Environment]::SetEnvironmentVariable('Path', "$path;$bin", 'Machine') }

if (-not $NoTask) {
  $action = New-ScheduledTaskAction -Execute "$bin\tagalong.exe" -Argument "run $PollSeconds"
  # The repeating trigger brings the agent back after a crash; IgnoreNew keeps it to one.
  $triggers = (New-ScheduledTaskTrigger -AtStartup), (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1))
  $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
  $principal = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\SYSTEM' -LogonType ServiceAccount -RunLevel Highest
  Register-ScheduledTask -TaskName Tagalong -Action $action -Trigger $triggers -Settings $settings -Principal $principal -Force | Out-Null
  Start-ScheduledTask -TaskName Tagalong
}
Write-Host "Tagalong is installed in $root. Add an app with $root\apps\<name>.toml"
