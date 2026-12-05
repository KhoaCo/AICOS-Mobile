# Run the Flutter app against the Railway gateway (CapheNha).
# Usage:  pwsh ./scripts/run-railway.ps1
# Optional: -DeviceId <serial>
[CmdletBinding()]
param(
    [string]$DeviceId,
    [string]$Gateway = 'https://gateway-production-1cc8bc43.up.railway.app',
    [string]$TenantCode = 'caphenha'
)
$ErrorActionPreference = 'Stop'
$repository = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $PSScriptRoot 'lib/AicosLocalConnection.psm1') -Force -DisableNameChecking
$tools = Get-AicosLocalTools -Repository $repository
$devices = @(Get-AicosDevices -Adb $tools.Adb | Where-Object { $_.State -eq 'device' })
if ($DeviceId) { $devices = @($devices | Where-Object { $_.Id -eq $DeviceId }) }
if ($devices.Count -eq 0) { throw 'No authorized Android device. Connect USB and accept USB debugging.' }
if ($devices.Count -gt 1) { throw 'Multiple Android devices. Add -DeviceId <serial>.' }
$flutter = $tools.Flutter
if (-not $flutter) { $flutter = (Get-Command flutter -ErrorAction Stop).Source }
Push-Location $repository
try {
    & $flutter run -d $devices[0].Id `
        '--dart-define=AICOS_MAIN_API=true' `
        "--dart-define=AICOS_MAIN_BASE_URL=$Gateway" `
        "--dart-define=AICOS_MAIN_TENANT_CODE=$TenantCode"
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
