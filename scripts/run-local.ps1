[CmdletBinding()]
param(
    [string]$DeviceId,
    [switch]$PrepareOnly,
    [switch]$WatchOnly,
    [ValidateRange(1, 65535)][int]$Port = 8081,
    [string]$TenantCode = 'aicos-cashier-local',
    [ValidateRange(0, 120)][int]$WaitSeconds = 30
)
$ErrorActionPreference = 'Stop'
$repository = Split-Path $PSScriptRoot -Parent
$watchScript = Join-Path $PSScriptRoot 'watch-local.ps1'
if ($WatchOnly) {
    if ($PrepareOnly) { throw 'Choose either PrepareOnly or WatchOnly.' }
    & $watchScript -DeviceId $DeviceId -Port $Port -DevicePort $Port -TenantCode $TenantCode
    exit $LASTEXITCODE
}
Import-Module (Join-Path $PSScriptRoot 'lib/AicosLocalConnection.psm1') -Force -DisableNameChecking
$tools = Get-AicosLocalTools -Repository $repository
$deadline = [DateTime]::UtcNow.AddSeconds($WaitSeconds)
$reported = ''
do {
    $backend = Test-AicosGateway -Port $Port -TenantCode $TenantCode
    if ($backend.Ready) { break }
    if ($backend.Stage -ne $reported) {
        Write-Output ('WAIT: ' + $backend.Stage + ' is not ready. Waiting for the existing Backend.')
        $reported = $backend.Stage
    }
    if ([DateTime]::UtcNow -ge $deadline) {
        throw ($backend.Stage + ' is not ready. Start Docker Desktop/Backend. No containers or database were changed.')
    }
    Start-Sleep -Seconds 2
} while ($true)

$devices = @(Get-AicosDevices -Adb $tools.Adb | Where-Object { $_.State -eq 'device' })
if ($DeviceId) { $devices = @($devices | Where-Object { $_.Id -eq $DeviceId }) }
if ($devices.Count -eq 0) { throw 'No authorized Android device. Connect USB and accept USB debugging.' }
if (-not $PrepareOnly -and $devices.Count -gt 1) { throw 'Multiple Android devices. Add -DeviceId <serial>.' }
foreach ($device in $devices) {
    $null = Ensure-AicosReverse -Adb $tools.Adb -DeviceId $device.Id -DevicePort $Port -HostPort $Port
    $probe = Test-AicosAndroidHttp -Adb $tools.Adb -DeviceId $device.Id -DevicePort $Port
    if ($probe.State -eq 'Fail') { throw 'Android cannot reach Gateway although the port mapping exists. Run scripts/check-local.ps1.' }
    Write-Output ("PASS: " + $device.Id + " -> Gateway 127.0.0.1:$Port; Android HTTP: " + $probe.State)
}
if ($PrepareOnly) { return }
$flutter = $tools.Flutter
if (-not $flutter) { $flutter = (Get-Command flutter -ErrorAction Stop).Source }
if (-not (Test-Path -LiteralPath $flutter)) { throw 'Flutter SDK was not found. Check android/local.properties.' }
$watcher = $null
Push-Location $repository
try {
    $watcher = Start-Job -ArgumentList $watchScript, $devices[0].Id, $Port, $TenantCode -ScriptBlock {
        param($scriptPath, $serial, $apiPort, $tenant)
        & $scriptPath -DeviceId $serial -Port $apiPort -DevicePort $apiPort -TenantCode $tenant
    }
    & $flutter run -d $devices[0].Id '--dart-define=AICOS_MAIN_API=true' "--dart-define=AICOS_MAIN_BASE_URL=http://127.0.0.1:$Port" "--dart-define=AICOS_MAIN_TENANT_CODE=$TenantCode"
    $flutterExit = $LASTEXITCODE
} finally {
    if ($null -ne $watcher) {
        Stop-Job -Job $watcher -ErrorAction SilentlyContinue
        Remove-Job -Job $watcher -Force -ErrorAction SilentlyContinue
    }
    Pop-Location
}
exit $flutterExit
