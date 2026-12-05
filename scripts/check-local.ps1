[CmdletBinding()]
param([string]$DeviceId, [ValidateRange(1, 65535)][int]$Port = 8080,
    [string]$TenantCode = 'aicos-cashier-local')
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib/AicosLocalConnection.psm1') -Force -DisableNameChecking
$tools = Get-AicosLocalTools -Repository (Split-Path $PSScriptRoot -Parent)
$backend = Test-AicosGateway -Port $Port -TenantCode $TenantCode
Write-Output ('Host Gateway/Identity: ' + $backend.Stage)
$devices = @(Get-AicosDevices -Adb $tools.Adb)
if ($DeviceId) { $devices = @($devices | Where-Object { $_.Id -eq $DeviceId }) }
$authorized = @($devices | Where-Object { $_.State -eq 'device' })
if ($authorized.Count -eq 0) { throw 'No authorized Android device. Check USB debugging.' }
$ready = $backend.Ready
foreach ($device in $authorized) {
    # Read-only command: intentionally never establishes or removes mappings.
    $mapping = @(& $tools.Adb -s $device.Id reverse --list)
    $mapped = $LASTEXITCODE -eq 0 -and (Test-AicosReverseMapping -Lines $mapping -DevicePort $Port -HostPort $Port)
    if (-not $mapped) { $ready = $false; Write-Output ("FAIL: USB $($device.Id) reverse $Port missing"); continue }
    $probe = Test-AicosAndroidHttp -Adb $tools.Adb -DeviceId $device.Id -DevicePort $Port
    Write-Output ("USB $($device.Id): mapping PASS; Android HTTP: " + $probe.State + ' ' + $probe.StatusCode)
    if ($probe.State -eq 'Fail') { $ready = $false }
}
if (-not $ready) { exit 1 }
