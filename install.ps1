#Requires -RunAsAdministrator
param(
  [string]$Exe = (Join-Path $PSScriptRoot 'dep.exe'),
  [int]$PollSeconds = 60,
  [switch]$NoTask
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$winswUrl = 'https://github.com/winsw/winsw/releases/download/v2.12.0/WinSW.NET461.exe'
$winswSha = 'B5066B7BBDFBA1293E5D15CDA3CAAEA88FBEAB35BD5B38C41C913D492AADFC4F'
$root = if ($env:DEP_HOME) { $env:DEP_HOME } else { "$env:ProgramData\dep" }
$bin = "$root\bin"

if (-not (Test-Path -LiteralPath $Exe)) { throw "$Exe not found" }
Stop-ScheduledTask -TaskName dep -ErrorAction SilentlyContinue
Get-Process dep -ErrorAction SilentlyContinue | Where-Object Path -eq "$bin\dep.exe" | Wait-Process -Timeout 30 -ErrorAction SilentlyContinue

& $Exe init
if ($LASTEXITCODE -ne 0) { throw 'dep init failed' }
Copy-Item -LiteralPath $Exe -Destination "$bin\dep.exe" -Force

$winsw = "$bin\winsw.exe"
if (-not (Test-Path $winsw) -or (Get-FileHash $winsw).Hash -ne $winswSha) {
  $part = "$bin\winsw.partial"
  $proxyArgs = @(if ($env:HTTPS_PROXY) { '--ssl-revoke-best-effort' })
  & "$env:SystemRoot\System32\curl.exe" -q @proxyArgs --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --output $part $winswUrl
  if ($LASTEXITCODE -ne 0) { throw 'downloading WinSW failed' }
  if ((Get-FileHash $part).Hash -ne $winswSha) { Remove-Item $part; throw 'WinSW has the wrong SHA-256' }
  Move-Item $part $winsw -Force
}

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
