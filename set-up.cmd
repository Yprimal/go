@echo off
rem Opened on a person's computer. It asks for that computer's code, changes it for the copier and its pass,
rem and starts the set-up. Nothing is carried to the computer: this file comes by a link, and holds no secret.
title Set-up
echo.
echo   Setting up the copying on this computer.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t = Get-Content -Raw -Encoding UTF8 '%~f0'; Invoke-Expression (($t -split '(?m)^#START#\r?$', 2)[1])"
set done=%errorlevel%
echo.
if not defined PRIMAL_CODE pause
exit /b %done%
#START#
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
$slot = 'https://script.google.com/macros/s/AKfycbxWxB_JLJWqqU4tZOpqmleKvaUSRMrnPwZLe_t1fJImAmklQUwX2a0iRV6KyNh3E6Ye/exec'
$code = $env:PRIMAL_CODE
if (-not $code) { $code = Read-Host '  Type the code for this computer and press Enter' }
$code = ($code.ToUpper() -replace '[^A-Z0-9]', '')
if ($code.Length -ne 8) { Write-Host '  PROBLEM  A code has eight letters and numbers. Open this file again and type it once more.'; exit 2 }
Write-Host '  Asking for this computer''s place ...'
try {
    $a = Invoke-RestMethod -Uri $slot -Method Post -ContentType 'application/json' -Body (@{what = 'claim'; code = $code} | ConvertTo-Json) -TimeoutSec 180
} catch {
    Write-Host ('  PROBLEM  The set-up could not be reached. Is this computer on the internet? (' + $_.Exception.Message + ')'); exit 2
}
if (-not $a.ok) {
    if ($a.why -eq 'no') { Write-Host '  PROBLEM  That code is not known, or it was used already. Ask for a new one.' } else { Write-Host ('  PROBLEM  ' + $a.why) }
    exit 2
}
$dir = Join-Path $env:TEMP ('copy-set-up-' + $a.pc)
if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
New-Item -ItemType Directory -Force $dir | Out-Null
foreach ($f in $a.files) {
    if ($f.name -notmatch '^[A-Za-z0-9][A-Za-z0-9._ -]*$') { continue }
    [IO.File]::WriteAllBytes((Join-Path $dir $f.name), [Convert]::FromBase64String($f.data))
}
if (-not (Test-Path (Join-Path $dir 'SET-UP.cmd'))) { Write-Host '  PROBLEM  The program did not come whole. Nothing was changed on this computer.'; exit 2 }
[IO.File]::WriteAllText((Join-Path $dir 'slot.json'), (@{slot = $slot; pc = $a.pc; pass = $a.pass} | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
Write-Host ('  This computer is ' + $a.pc + '.')
$env:PRIMAL_FROM_LINK = '1'
& cmd /c ('"' + (Join-Path $dir 'SET-UP.cmd') + '" < NUL')
$ended = $LASTEXITCODE
Set-Location $env:TEMP
Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue
exit $ended
