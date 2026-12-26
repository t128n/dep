# Installs Tagalong on this machine and walks it through real deployments. It changes the hosts
# file, certificate store, users, services and C:\apps, so run it only on a throwaway server.
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot
$sim = "$env:RUNNER_TEMP\sim"
$root = "$env:ProgramData\tagalong"
$tagalong = "$root\bin\tagalong.exe"
$demo = 'C:\apps\demo'

function Check($name, $got, $want) {
  if ("$got" -eq "$want") { return Write-Host "ok   $name" }
  Get-Content "$root\logs\*.log", 'C:\apps\*\logs\*.log' -Tail 40 -ErrorAction SilentlyContinue | Write-Host
  throw "$name`: got '$got', want '$want'"
}
function Get-Page($path, $port = 18080) { & curl.exe -q -s --max-time 5 "http://127.0.0.1:$port/$path" }
function Invoke-Tagalong { & $tagalong @args | Out-Host; $LASTEXITCODE }
function Wait-For($what, $test) {
  $deadline = (Get-Date).AddMinutes(3)
  while (-not (& $test)) { if ((Get-Date) -gt $deadline) { Check $what 'nothing' 'an answer' }; Start-Sleep -Milliseconds 50 }
  Write-Host "ok   $what"
}
function Publish($version, $mode = '') {
  Push-Location "$repo\e2e\app"
  Set-Content values.go "package main`nfunc init() { version = `"$version`"; mode = `"$mode`" }"
  node "$repo\pack\pack.mjs" demo $version out | Out-Host
  if ($LASTEXITCODE -ne 0) { throw 'pack failed' }
  Move-Item "out\demo-$version-windows-x64.zip" "$sim\demo\" -Force
  Pop-Location
}
function Deploy($version) {
  Publish $version
  Check "deploy $version" (Invoke-Tagalong poll demo) 0
  Check "$version answers" (Get-Page version) $version
  Check "$version can upload" (Get-Page upload) '<nil>'
}
function Set-App($name, $service = '') {
  Set-Content "$root\apps\$name.toml" "host = `"localhost:8443`"`ntoken = `"secret:github`"`nrepo = `"acme/$name`"`nasset = `"$name-{version}-windows-x64.zip`"`nkeep = 2`nhealth_timeout = 15`n[resources.db]`nurl = `"secret:demo-db`"`n[service]`n$service"
}

New-Item -ItemType Directory -Force "$sim\demo", "$sim\web", "$sim\squat" | Out-Null
$cert = New-SelfSignedCertificate -DnsName localhost, assets.test -CertStoreLocation Cert:\LocalMachine\My
Export-PfxCertificate $cert -FilePath "$sim\cert.pfx" -Password (ConvertTo-SecureString e2e -AsPlainText -Force) | Out-Null
Export-Certificate $cert -FilePath "$sim\cert.cer" | Import-Certificate -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
Add-Content "$env:SystemRoot\System32\drivers\etc\hosts" "`n127.0.0.1 assets.test"
$github = Start-Process node -ArgumentList "$repo\e2e\github.mjs", "$sim\cert.pfx", 'e2e', $sim -PassThru -NoNewWindow

try {
  & "$repo\install.ps1" -Exe "$repo\tagalong.exe" -NoTask
  choco install nssm -y --no-progress | Out-Host
  Copy-Item 'C:\ProgramData\chocolatey\lib\NSSM\tools\nssm.exe' "$root\bin\"
  foreach ($s in @('github', 'e2e-token'), @('demo-db', 'postgres://p&w"<%x%'), @('account', 'Svc-9!demoPw')) { $s[1] | & $tagalong secret set $s[0] }
  Check 'secrets aren''t readable on disk' (Select-String -Path "$root\secrets\*" -Pattern 'postgres' -Quiet) ''
  foreach ($u in 'svc-demo', 'squatter') { New-LocalUser $u -Password (ConvertTo-SecureString 'Svc-9!demoPw' -AsPlainText -Force) | Out-Null }

  Set-App demo
  Publish 0.0.1 sick
  Check 'a sick first release is reported' (Invoke-Tagalong poll demo) 1
  Deploy 0.1.0
  Check 'runs as its own account' (Get-Page who) 'NT SERVICE\tagalong-demo'
  Check 'secret arrives intact' (Get-Page secret) 'postgres://p&w"<%x%'
  Check 'the migration has another account' (Get-Content "$demo\data\_app\migrated.txt") '0.1.0 by NT SERVICE\tagalong-demo-release'
  Check 'the rest of the app is read-only' (Get-Page stray) 'true'
  Check 'nothing new' (Invoke-Tagalong poll demo) 0
  Check 'polling used the ETag' (Test-Path "$sim\not-modified.txt") 'True'
  foreach ($mode in 'sick', 'crash', 'bad-migration') {
    Publish "0.2.$((++$n))" $mode
    Check "$mode is reported" (Invoke-Tagalong poll demo) 1
    Check "after $mode the old version is back" (Get-Page version) 0.1.0
  }

  $open = { param($path) (Get-Acl $path).Access | Where-Object { $_.IdentityReference -notmatch 'Administrators$|SYSTEM$|tagalong-demo$' } }
  Check 'nobody else can open the app folder' @(& $open $demo).Count 0
  Check 'nobody else can open Tagalong''s folder' @(& $open $root).Count 0
  Check 'the app can''t replace its volumes' @((Get-Acl "$demo\data").Access | Where-Object { $_.IdentityReference -match 'tagalong-demo$' -and $_.FileSystemRights -match 'Write|Modify|Full' }).Count 0
  $acl = Get-Acl "$sim\squat"; $acl.SetOwner([Security.Principal.NTAccount]'squatter'); Set-Acl "$sim\squat" $acl
  $env:TAGALONG_HOME = "$sim\squat"; $code = Invoke-Tagalong init; $env:TAGALONG_HOME = $null
  Check 'a folder someone else owns is refused' $code 1

  # Every manager must do the same job, and moving between them must keep the data.
  $minor = 3
  foreach ($manager in 'native', 'nssm', 'winsw') {
    Set-App demo "manager = `"$manager`"`nname = `"Demo-$manager`"`naccount = `".\\svc-demo`"`npassword = `"secret:account`""
    Deploy "0.$minor.0"
    Check "$manager uses the account" (Get-Page who) "$env:COMPUTERNAME\svc-demo"
    Check "$manager passes variables" (Get-Page secret) 'postgres://p&w"<%x%'
    Check "$manager is the only service" ((Get-Service Demo-*, tagalong-demo -ErrorAction SilentlyContinue).Name -join ',') "Demo-$manager"
    Check "$manager hides its settings" @((Get-Acl "HKLM:\SYSTEM\CurrentControlSet\Services\Demo-$manager").Access | Where-Object { $_.IdentityReference -match 'Users$|Everyone' }).Count 0
    Publish "0.$minor.1" crash
    Check "$manager notices a crash" (Invoke-Tagalong poll demo) 1
    Check "$manager comes back" (Get-Page version) "0.$minor.0"
    $minor++
  }
  Check 'rollback' (Invoke-Tagalong rollback demo) 0
  Check 'rollback restores the manager too' ((Get-Service Demo-*).Name -join ',') 'Demo-nssm'
  Check 'rollback stays' (Invoke-Tagalong poll demo) 0
  Check 'still rolled back' (Get-Page version) 0.4.0
  Set-App demo
  Check 'unpin' (Invoke-Tagalong unpin demo) 0
  Deploy 0.6.0
  Set-App demo "account = `"$env:COMPUTERNAME\\$env:USERNAME`"`npassword = `"secret:account`""
  Publish 0.6.1
  Check 'an administrator account is refused' (Invoke-Tagalong poll demo) 1
  Set-App demo 'name = "Spooler"'
  Check 'another service is refused' (Invoke-Tagalong poll demo) 1
  Check 'and left alone' (Get-Service Spooler).Status 'Running'
  Check 'and the app still runs' (Get-Page version) 0.6.0
  Set-App demo
  Check 'old deployments are pruned' @(Get-ChildItem "$demo\deployments").Count 2

  Publish 0.7.0
  $p = Start-Process $tagalong -ArgumentList 'poll', 'demo' -PassThru -NoNewWindow
  Wait-For 'the deploy reaches its switch' { Select-String -Path "$root\logs\demo.log" -Pattern 'ApplicationStop 0.7.0' -Quiet }
  & taskkill.exe /F /T /PID $p.Id | Out-Host
  Check 'the killed deploy left its mark' (Get-Content "$root\state\demo.json" -Raw | ConvertFrom-Json).in_progress.target.version 0.7.0
  Check 'the next poll recovers and deploys' (Invoke-Tagalong poll demo) 0
  Check 'version after the crash' (Get-Page version) 0.7.0
  Check 'every upload survived' ((Get-ChildItem "$demo\data\uploads").Name -join ',') '0.1.0.txt,0.3.0.txt,0.4.0.txt,0.5.0.txt,0.6.0.txt'

  Push-Location "$repo\e2e\nodeapp"
  node "$repo\pack\pack.mjs" web 1.0.0 out | Out-Host
  Move-Item out\web-1.0.0-windows-x64.zip "$sim\web\"
  Pop-Location
  Set-App web
  & "$repo\install.ps1" -Exe "$repo\tagalong.exe" -PollSeconds 10
  Wait-For 'the background task deploys a Node app' { Get-Page '' 18081 }
  Check 'the Node app runs its own Node' (Get-Page '' 18081) 'C:\apps\web\deployments\1\node.exe'
  Get-Process tagalong | Stop-Process -Force
  Wait-For 'the agent comes back after a crash' { Get-Process tagalong -ErrorAction SilentlyContinue }
  Check 'the token went only to the API' (Get-Content "$sim\problems.txt" -ErrorAction SilentlyContinue) ''
  $null = Invoke-Tagalong status
  Write-Host 'all end-to-end checks passed'
} finally {
  Stop-ScheduledTask -TaskName Tagalong -ErrorAction SilentlyContinue
  Stop-Process $github -ErrorAction SilentlyContinue
}
