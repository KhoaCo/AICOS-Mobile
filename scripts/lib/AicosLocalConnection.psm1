Set-StrictMode -Version 2.0

function Get-AicosLocalTools {
    param([Parameter(Mandatory = $true)][string]$Repository)
    $propertiesPath = Join-Path $Repository 'android/local.properties'
    $properties = if (Test-Path -LiteralPath $propertiesPath) { Get-Content -LiteralPath $propertiesPath } else { @() }
    $settings = @{}
    foreach ($line in $properties) {
        if ($line -match '^(sdk.dir|flutter.sdk)=(.+)$') {
            $settings[$Matches[1]] = $Matches[2].Replace('\\', '\').Replace('\:', ':')
        }
    }
    $androidSdk = $settings['sdk.dir']
    if (-not $androidSdk) { $androidSdk = Join-Path $env:LOCALAPPDATA 'Android/sdk' }
    $adb = Join-Path $androidSdk 'platform-tools/adb.exe'
    if (-not (Test-Path -LiteralPath $adb)) { throw 'Android SDK adb.exe not found. Check android/local.properties.' }
    $flutter = if ($settings['flutter.sdk']) { Join-Path $settings['flutter.sdk'] 'bin/flutter.bat' } else { $null }
    [pscustomobject]@{ Adb = $adb; Flutter = $flutter }
}

function Invoke-AicosAdb {
    param([string]$Adb, [string[]]$Arguments)
    # Capture native stderr without echoing raw device/network output.
    $ErrorActionPreference = 'Continue'
    $lines = @(& $Adb @Arguments 2>&1 | ForEach-Object { $_.ToString() })
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Lines = $lines }
}

function Get-AicosDevices {
    param([string]$Adb)
    $result = Invoke-AicosAdb -Adb $Adb -Arguments @('devices')
    if ($result.ExitCode -ne 0) { throw 'Cannot query Android devices.' }
    foreach ($line in $result.Lines) {
        if ($line -match '^(\S+)\s+(device|offline|unauthorized)\b') {
            [pscustomobject]@{ Id = $Matches[1]; State = $Matches[2] }
        }
    }
}

function Test-AicosReverseMapping {
    param([string[]]$Lines, [int]$DevicePort = 8080, [int]$HostPort = 8080)
    [bool]@($Lines | Where-Object { $_ -match "^\S+\s+tcp:$DevicePort\s+tcp:$HostPort\s*$" }).Count
}

function Ensure-AicosReverse {
    param([string]$Adb, [string]$DeviceId,
        [ValidateRange(1, 65535)][int]$DevicePort = 8080,
        [ValidateRange(1, 65535)][int]$HostPort = 8080)
    $result = Invoke-AicosAdb -Adb $Adb -Arguments @('-s', $DeviceId, 'reverse', '--list')
    if ($result.ExitCode -ne 0) { throw 'Cannot read port mappings. Check USB authorization.' }
    if (Test-AicosReverseMapping -Lines $result.Lines -DevicePort $DevicePort -HostPort $HostPort) { return $false }
    if (@($result.Lines | Where-Object { $_ -match "^\S+\s+tcp:$DevicePort\s+\S+\s*$" }).Count -gt 0) {
        throw "Device port $DevicePort already maps elsewhere. No existing mapping was replaced."
    }
    $result = Invoke-AicosAdb -Adb $Adb -Arguments @('-s', $DeviceId, 'reverse', "tcp:$DevicePort", "tcp:$HostPort")
    if ($result.ExitCode -ne 0) { throw 'Cannot restore USB port forwarding.' }
    $result = Invoke-AicosAdb -Adb $Adb -Arguments @('-s', $DeviceId, 'reverse', '--list')
    if ($result.ExitCode -ne 0 -or -not (Test-AicosReverseMapping -Lines $result.Lines -DevicePort $DevicePort -HostPort $HostPort)) {
        throw 'USB port forwarding verification failed.'
    }
    return $true
}

function Test-AicosGateway {
    param([ValidateRange(1, 65535)][int]$Port = 8080, [string]$TenantCode = 'aicos-cashier-local')
    $paths = @('/health/live', ('/api/v1/identity/branches/active?tenantCode=' + [Uri]::EscapeDataString($TenantCode)))
    for ($index = 0; $index -lt $paths.Count; $index++) {
        try {
            $response = Invoke-WebRequest -UseBasicParsing -Uri ("http://127.0.0.1:$Port" + $paths[$index]) -TimeoutSec 5 -MaximumRedirection 0 -ErrorAction Stop
            if ($response.StatusCode -ne 200) { throw 'Unexpected status' }
        } catch {
            return [pscustomobject]@{ Ready = $false; Stage = @('Gateway', 'Identity')[$index] }
        }
    }
    [pscustomobject]@{ Ready = $true; Stage = 'Ready' }
}

function Test-AicosAndroidHttp {
    param([string]$Adb, [string]$DeviceId, [ValidateRange(1, 65535)][int]$DevicePort = 8080)
    $tool = Invoke-AicosAdb -Adb $Adb -Arguments @('-s', $DeviceId, 'shell', '-T', 'command -v curl')
    if ($tool.ExitCode -ne 0 -and @($tool.Lines).Count -gt 0) {
        return [pscustomobject]@{ State = 'Fail'; StatusCode = $null }
    }
    if ($tool.ExitCode -ne 0 -or -not @($tool.Lines | Where-Object { $_ -match '/curl\s*$' }).Count) {
        return [pscustomobject]@{ State = 'NotTested'; StatusCode = $null }
    }
    $result = Invoke-AicosAdb -Adb $Adb -Arguments @('-s', $DeviceId, 'shell', '-T', 'curl',
        '--silent', '--output', '/dev/null', '--write-out', '%{http_code}', '--noproxy', '127.0.0.1',
        '--max-time', '5', "http://127.0.0.1:$DevicePort/health/live")
    $status = (@($result.Lines) -join '').Trim()
    [pscustomobject]@{ State = $(if ($result.ExitCode -eq 0 -and $status -eq '200') { 'Pass' } else { 'Fail' });
        StatusCode = $(if ($status -match '^\d{3}$') { [int]$status } else { $null }) }
}

Export-ModuleMember -Function Get-AicosLocalTools, Get-AicosDevices, Test-AicosReverseMapping, Ensure-AicosReverse, Test-AicosGateway, Test-AicosAndroidHttp
