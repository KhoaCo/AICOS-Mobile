[CmdletBinding()]
param(
    [string]$DeviceId,
    [ValidateRange(1, 65535)][int]$DevicePort = 8081,
    [ValidateRange(1, 65535)][int]$Port = 8081,
    [string]$TenantCode = 'aicos-cashier-local',
    [ValidateRange(1, 60)][int]$IntervalSeconds = 3,
    [ValidateRange(0, 1000000)][int]$Iterations = 0
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib/AicosLocalConnection.psm1') -Force -DisableNameChecking
$tools = Get-AicosLocalTools -Repository (Split-Path $PSScriptRoot -Parent)
$lastState = ''
$verifiedDevices = @{}
$backendCheck = [DateTime]::MinValue
$backend = $null
$ready = $false
$cycle = 0
Write-Output 'AICOS_CONNECTING'
while ($Iterations -eq 0 -or $cycle -lt $Iterations) {
    $cycle++
    $ready = $false
    try {
        if ($null -eq $backend -or -not $backend.Ready -or ([DateTime]::UtcNow - $backendCheck).TotalSeconds -ge 15) {
            $backend = Test-AicosGateway -Port $Port -TenantCode $TenantCode
            $backendCheck = [DateTime]::UtcNow
        }
        if (-not $backend.Ready) { throw ($backend.Stage + ' is not ready. Start Docker/Backend; no containers were changed.') }
        $devices = @(Get-AicosDevices -Adb $tools.Adb)
        if ($DeviceId) { $devices = @($devices | Where-Object { $_.Id -eq $DeviceId }) }
        $authorized = @($devices | Where-Object { $_.State -eq 'device' })
        $authorizedIds = @($authorized | ForEach-Object { $_.Id })
        foreach ($known in @($verifiedDevices.Keys)) {
            if ($known -notin $authorizedIds) { $verifiedDevices.Remove($known) }
        }
        if ($authorized.Count -eq 0) { throw 'No authorized Android device. Reconnect USB and accept USB debugging.' }
        foreach ($device in $authorized) {
            $restored = Ensure-AicosReverse -Adb $tools.Adb -DeviceId $device.Id -DevicePort $DevicePort -HostPort $Port
            if ($restored -or -not $verifiedDevices.ContainsKey($device.Id) -or
                ([DateTime]::UtcNow - $verifiedDevices[$device.Id].CheckedAt).TotalSeconds -ge 15) {
                $probe = Test-AicosAndroidHttp -Adb $tools.Adb -DeviceId $device.Id -DevicePort $DevicePort
                if ($probe.State -eq 'Fail') {
                    if ($probe.StatusCode -gt 0) { throw ("Android Gateway health returned HTTP " + $probe.StatusCode + '. Check Backend readiness.') }
                    throw 'Android connection failed. Check USB/device state and Gateway; mapping alone is not enough.'
                }
                if ($restored -or -not $verifiedDevices.ContainsKey($device.Id)) {
                    Write-Output ("PASS: USB $($device.Id) tcp:$DevicePort -> tcp:$Port; Android HTTP: " + $probe.State)
                }
                $verifiedDevices[$device.Id] = @{ State = $probe.State; CheckedAt = [DateTime]::UtcNow }
            }
        }
        $ready = $true
        $state = 'Ready:' + (($authorizedIds | Sort-Object) -join ',')
        if ($state -ne $lastState) { Write-Output 'AICOS_READY' }
    } catch {
        # All thrown messages above are fixed diagnostics, never raw server responses.
        $state = 'Waiting:' + $_.Exception.Message
        if ($state -ne $lastState) {
            Write-Output 'AICOS_CONNECTING'
            Write-Output ('WAIT: ' + $_.Exception.Message)
        }
    }
    $lastState = $state
    if ($Iterations -eq 0 -or $cycle -lt $Iterations) { Start-Sleep -Seconds $IntervalSeconds }
}
if (-not $ready) { exit 1 }
