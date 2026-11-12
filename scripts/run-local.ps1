[CmdletBinding()]
param(
    [string]$DeviceId,
    [switch]$PrepareOnly
)

$ErrorActionPreference = 'Stop'
$repository = Split-Path $PSScriptRoot -Parent
$propertiesPath = Join-Path $repository 'android/local.properties'
$properties = if (Test-Path -LiteralPath $propertiesPath) { Get-Content -LiteralPath $propertiesPath } else { @() }

function Get-LocalSdk([string]$Name) {
    $line = $properties | Where-Object { $_.StartsWith($Name + '=') } | Select-Object -First 1
    if ($line) { return $line.Substring($Name.Length + 1).Replace('\\', '\').Replace('\:', ':') }
}

$androidSdk = Get-LocalSdk 'sdk.dir'
if (-not $androidSdk) { $androidSdk = Join-Path $env:LOCALAPPDATA 'Android/sdk' }
$adb = Join-Path $androidSdk 'platform-tools/adb.exe'
if (-not (Test-Path -LiteralPath $adb)) { throw 'Android SDK adb.exe was not found. Configure android/local.properties first.' }

$gateway = 'http://127.0.0.1:8081'
foreach ($path in @('/health/live', '/api/v1/identity/branches/active?tenantCode=aicos-cashier-local')) {
    try {
        $response = Invoke-WebRequest -UseBasicParsing -Uri ($gateway + $path) -TimeoutSec 8
        if ($response.StatusCode -ne 200) { throw 'Unexpected status' }
    } catch {
        throw 'Gateway/Identity is not ready at 127.0.0.1:8081. Start the existing AICOS Backend, then run this script again. No containers were changed.'
    }
}

$rows = & $adb devices
if ($LASTEXITCODE -ne 0) { throw 'Cannot query Android devices.' }
$devices = @($rows | ForEach-Object { if ($_ -match '^(\S+)\s+device\s*$') { $Matches[1] } })
if ($DeviceId) {
    if ($devices -notcontains $DeviceId) { throw 'The requested Android device is not authorized/connected. Check USB debugging and the phone authorization prompt.' }
    $devices = @($DeviceId)
}
if ($devices.Count -eq 0) { throw 'No authorized Android device. Connect the phone/emulator and accept USB debugging before running.' }
if (-not $PrepareOnly -and $devices.Count -gt 1) { throw 'Multiple Android devices detected. Run .\scripts\run-local.ps1 -DeviceId <serial>.' }

foreach ($serial in $devices) {
    & $adb -s $serial reverse tcp:8081 tcp:8081 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw ('Cannot configure API port forwarding on ' + $serial) }
    $reverse = & $adb -s $serial reverse --list
    if ($LASTEXITCODE -ne 0 -or -not ($reverse -match '\btcp:8081\s+tcp:8081\b')) { throw 'API port forwarding verification failed.' }
    Write-Output ('PASS: ' + $serial + ' -> Gateway 127.0.0.1:8081')
}
if ($PrepareOnly) { return }

$flutterSdk = Get-LocalSdk 'flutter.sdk'
$flutter = if ($flutterSdk) { Join-Path $flutterSdk 'bin/flutter.bat' } else { (Get-Command flutter -ErrorAction Stop).Source }
if (-not (Test-Path -LiteralPath $flutter)) { throw 'Flutter SDK was not found. Configure android/local.properties first.' }
Push-Location $repository
$portWatcher = $null
try {
    # Own this job only for the lifetime of this Flutter run. Never restart adb
    # or change other ports; reconnecting USB can remove reverse mappings.
    $portWatcher = Start-Job -ArgumentList $adb, $devices[0] -ScriptBlock {
        param($adbPath, $serial)
        while ($true) {
            $deviceState = & $adbPath -s $serial get-state 2>$null
            if ($LASTEXITCODE -eq 0 -and $deviceState -eq 'device') {
                $mapping = & $adbPath -s $serial reverse --list 2>$null
                if ($LASTEXITCODE -eq 0 -and -not ($mapping -match '\btcp:8081\s+tcp:8081\b')) {
                    & $adbPath -s $serial reverse tcp:8081 tcp:8081 2>$null | Out-Null
                }
            }
            Start-Sleep -Seconds 5
        }
    }
    & $flutter run -d $devices[0] '--dart-define=AICOS_MAIN_API=true' '--dart-define=AICOS_MAIN_BASE_URL=http://127.0.0.1:8081'
    $flutterExit = $LASTEXITCODE
} finally {
    if ($null -ne $portWatcher) {
        Stop-Job -Job $portWatcher -ErrorAction SilentlyContinue
        Remove-Job -Job $portWatcher -Force -ErrorAction SilentlyContinue
    }
    Pop-Location
}
exit $flutterExit
