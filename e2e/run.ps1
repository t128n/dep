# Installs Tagalong on this machine and walks it through real deployments. It changes the hosts
# file, certificate store, services and C:\apps, so run it only on a throwaway server.
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot
$sim = "$env:RUNNER_TEMP\sim"
$home_ = "$env:ProgramData\tagalong"
$tagalong = "$home_\bin\tagalong.exe"

function Check($name, $got, $want) {
  if ("$got" -ne "$want") {
    Get-Content "$home_\logs\*.log" -ErrorAction SilentlyContinue | Write-Host
    Get-ChildItem C:\apps\*\logs\*.log -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "--- $_"; Get-Content $_ | Select-Object -Last 30 | Write-Host }
    throw "$name`: got '$got', want '$want'"
  }
  Write-Host "ok   $name"
}
function Get-Page($path, $port = 18080) { & curl.exe -q -s --max-time 5 "http://127.0.0.1:$port/$path" }
function Publish($version, $mode = '') {
  Push-Location "$repo\e2e\app"
  try {
    Set-Content values.go "package main`nfunc init() { version = `"$version`"; mode = `"$mode`" }"
    node "$repo\pack\pack.mjs" demo $version out | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'pack failed' }
    Move-Item "out\demo-$version-windows-x64.zip" "$sim\demo\" -Force
  } finally { Remove-Item values.go -ErrorAction SilentlyContinue; Pop-Location }
}
function Poll($app) { & $tagalong poll $app | Out-Host; $LASTEXITCODE }

New-Item -ItemType Directory -Force "$sim\demo", "$sim\web" | Out-Null
$cert = New-SelfSignedCertificate -DnsName localhost, assets.test -CertStoreLocation Cert:\LocalMachine\My
$pass = ConvertTo-SecureString e2e -AsPlainText -Force
Export-PfxCertificate $cert -FilePath "$sim\cert.pfx" -Password $pass | Out-Null
Export-Certificate $cert -FilePath "$sim\cert.cer" | Out-Null
Import-Certificate "$sim\cert.cer" -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
Add-Content "$env:SystemRoot\System32\drivers\etc\hosts" "`n127.0.0.1 assets.test"
$github = Start-Process node -ArgumentList "$repo\e2e\github.mjs", "$sim\cert.pfx", 'e2e', $sim -PassThru -NoNewWindow

try {
  & "$repo\install.ps1" -Exe "$repo\tagalong.exe" -NoTask
  $owners = (Get-Acl $home_).Access.IdentityReference.Value | Sort-Object
  Check 'only administrators and the system can open the home folder' ($owners -join ',') 'BUILTIN\Administrators,NT AUTHORITY\SYSTEM'

  'e2e-token' | & $tagalong secret set github
  Check 'secret saved' $LASTEXITCODE 0
  'postgres://p&w"<ü' | Set-Content "$sim\secret.txt" -Encoding utf8NoBOM
  cmd /c "`"$tagalong`" secret set demo-db < `"$sim\secret.txt`""
  Check 'secret isn''t readable on disk' ((Get-Content "$home_\secrets\demo-db" -Raw) -match 'postgres') 'False'
  $common = "host = `"localhost:8443`"`ntoken = `"secret:github`"`n"
  Set-Content "$home_\apps\demo.toml" ($common + "repo = `"acme/demo`"`nasset = `"demo-{version}-windows-x64.zip`"`nkeep = 2`nhealth_timeout = 15`n[resources.db]`nurl = `"secret:demo-db`"")

  Publish 0.1.0
  Check 'first deploy' (Poll demo) 0
  Check 'version' (Get-Page version) 0.1.0
  Check 'runs as its own account' (Get-Page who) 'NT SERVICE\tagalong-demo'
  Check 'secret arrives intact' (Get-Page secret) 'postgres://p&w"<ü'
  Check 'migration ran as another low-privilege account' (Get-Content C:\apps\demo\data\_app\migrated.txt) '0.1.0 by NT SERVICE\tagalong-demo-release'
  Check 'declared folder is writable' (Get-Page upload) '<nil>'
  Check 'the rest of the app is read-only' (Get-Page stray) 'true'
  Check 'nothing new' (Poll demo) 0
  Check 'polling used the ETag' (Test-Path "$sim\not-modified.txt") 'True'

  Publish 0.2.0 sick
  Check 'sick release is reported' (Poll demo) 1
  Check 'old version is back' (Get-Page version) 0.1.0
  Publish 0.3.0 crash
  Check 'crashing release is reported' (Poll demo) 1
  Check 'old version is back again' (Get-Page version) 0.1.0
  Publish 0.4.0 bad-migration
  Check 'failed migration is reported' (Poll demo) 1
  Check 'old version never stopped' (Get-Page version) 0.1.0

  # What an app with a hole in it could try: turn its own folders into links the agent follows.
  $acl = (Get-Acl C:\apps\demo\data).Access | Where-Object { $_.IdentityReference -like 'NT SERVICE*' -and $_.FileSystemRights -match 'Write|Modify|FullControl' }
  Check 'the app can''t replace its volumes' @($acl).Count 0
  Check 'other users can''t open the app folder' (((Get-Acl C:\apps\demo).Access.IdentityReference.Value | Sort-Object -Unique) -join ',') 'BUILTIN\Administrators,NT AUTHORITY\SYSTEM,NT SERVICE\tagalong-demo,NT SERVICE\tagalong-demo-release'
  New-LocalUser squatter -Password (ConvertTo-SecureString 'Sq-9!attEr77' -AsPlainText -Force) | Out-Null
  New-Item -ItemType Directory "$sim\squat" | Out-Null
  $a = Get-Acl "$sim\squat"; $a.SetOwner([Security.Principal.NTAccount]'squatter'); Set-Acl "$sim\squat" $a
  $env:TAGALONG_HOME = "$sim\squat"; & $tagalong init 2>$null; $code = $LASTEXITCODE; $env:TAGALONG_HOME = $null
  Check 'a folder someone else owns is refused' $code 1

  foreach ($v in '0.5.0', '0.6.0', '0.7.0') {
    Publish $v
    Check "deploy $v" (Poll demo) 0
    Check "version $v" (Get-Page version) $v
    Check "upload in $v" (Get-Page upload) '<nil>'
  }
  Check 'old deployments are pruned' (Get-ChildItem C:\apps\demo\deployments).Count 2
  Check 'uploads of every version survived pruning' ((Get-ChildItem C:\apps\demo\data\uploads).Name -join ',') '0.1.0.txt,0.5.0.txt,0.6.0.txt,0.7.0.txt'

  & $tagalong rollback demo | Out-Host
  Check 'rollback' (Get-Page version) 0.6.0
  Check 'rollback stays' (Poll demo) 0
  Check 'still rolled back' (Get-Page version) 0.6.0
  & $tagalong unpin demo

  Publish 0.8.0
  $p = Start-Process $tagalong -ArgumentList 'poll', 'demo' -PassThru -NoNewWindow
  $deadline = (Get-Date).AddMinutes(3)
  while (-not (Select-String -Path "$home_\logs\demo.log" -Pattern 'ApplicationStop 0.8.0' -Quiet)) {
    if ((Get-Date) -gt $deadline) { throw 'the deploy never reached ApplicationStop' }
    Start-Sleep -Milliseconds 50
  }
  & taskkill.exe /F /T /PID $p.Id | Out-Host
  Check 'the killed deploy left its mark' ((Get-Content "$home_\state\demo.json" -Raw | ConvertFrom-Json).in_progress.version) 0.8.0
  Check 'the next poll recovers and deploys' (Poll demo) 0
  Check 'version after the crash' (Get-Page version) 0.8.0
  Check 'uploads survived the crash' (Get-ChildItem C:\apps\demo\data\uploads).Count 4

  Push-Location "$repo\e2e\nodeapp"
  node "$repo\pack\pack.mjs" web 1.0.0 out | Out-Host
  Move-Item out\web-1.0.0-windows-x64.zip "$sim\web\"
  Pop-Location
  Set-Content "$home_\apps\web.toml" ($common + "repo = `"acme/web`"`nasset = `"web-{version}-windows-x64.zip`"")
  & "$repo\install.ps1" -Exe "$repo\tagalong.exe" -PollSeconds 10
  $deadline = (Get-Date).AddMinutes(3)
  while (-not (Get-Page '' 18081)) {
    if ((Get-Date) -gt $deadline) { Check 'the background task deploys the Node app' 'nothing' 'an answer' }
    Start-Sleep 2
  }
  Check 'the Node app runs its own Node' ((Get-Page '' 18081) -like 'C:\apps\web\deployments\1\app\node.exe') 'True'
  Get-Process tagalong | Stop-Process -Force
  $deadline = (Get-Date).AddMinutes(3)
  while (-not (Get-Process tagalong -ErrorAction SilentlyContinue)) {
    if ((Get-Date) -gt $deadline) { throw 'the agent did not come back after a crash' }
    Start-Sleep 2
  }
  Write-Host 'ok   the agent comes back after a crash'
  Check 'the mock saw no token problems' (Test-Path "$sim\problems.txt") 'False'
  & $tagalong status | Out-Host
  Write-Host 'all end-to-end checks passed'
} finally {
  Stop-ScheduledTask -TaskName Tagalong -ErrorAction SilentlyContinue
  Stop-Process $github -ErrorAction SilentlyContinue
}
