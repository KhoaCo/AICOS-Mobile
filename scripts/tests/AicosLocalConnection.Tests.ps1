Import-Module (Join-Path $PSScriptRoot '../lib/AicosLocalConnection.psm1') -Force -DisableNameChecking

Describe 'Exact AICOS reverse mapping' {
    It 'accepts only the requested source and destination ports' {
        Test-AicosReverseMapping -Lines @('UsbFfs tcp:8080 tcp:8080') | Should Be $true
        Test-AicosReverseMapping -Lines @('UsbFfs tcp:18080 tcp:8080') | Should Be $false
        Test-AicosReverseMapping -Lines @('UsbFfs tcp:8080 tcp:9999') | Should Be $false
        Test-AicosReverseMapping -Lines @() | Should Be $false
    }
}

InModuleScope AicosLocalConnection {
    Describe 'Safe Android connection operations' {
        BeforeEach {
            $script:replies = New-Object System.Collections.Queue
            $script:calls = New-Object 'System.Collections.Generic.List[string]'
            Mock Invoke-AicosAdb {
                param($Adb, $Arguments)
                $script:calls.Add(($Arguments -join ' '))
                if ($script:replies.Count -eq 0) { throw 'Unexpected adb invocation' }
                $script:replies.Dequeue()
            }
        }

        It 'does not rewrite an already correct mapping' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('UsbFfs tcp:8080 tcp:8080') })
            Ensure-AicosReverse -Adb 'adb' -DeviceId 'phone' | Should Be $false
            $script:calls.Count | Should Be 1
        }

        It 'restores and verifies a missing mapping for the selected device' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @() })
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('8080') })
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('UsbFfs tcp:8080 tcp:8080') })
            Ensure-AicosReverse -Adb 'adb' -DeviceId 'phone' | Should Be $true
            $script:calls[1] | Should Be '-s phone reverse tcp:8080 tcp:8080'
            $script:calls.Count | Should Be 3
        }

        It 'does not replace a conflicting mapping' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('UsbFfs tcp:8080 tcp:9999') })
            { Ensure-AicosReverse -Adb 'adb' -DeviceId 'phone' } | Should Throw
            $script:calls.Count | Should Be 1
        }

        It 'stops before writing if mapping inspection fails' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 1; Lines = @() })
            { Ensure-AicosReverse -Adb 'adb' -DeviceId 'phone' } | Should Throw
            $script:calls.Count | Should Be 1
        }

        It 'does not claim success when reverse fails' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @() })
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 1; Lines = @() })
            { Ensure-AicosReverse -Adb 'adb' -DeviceId 'phone' } | Should Throw
        }

        It 'does not claim success if post-write verification differs' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @() })
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @() })
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('UsbFfs tcp:18080 tcp:8080') })
            { Ensure-AicosReverse -Adb 'adb' -DeviceId 'phone' } | Should Throw
        }

        It 'distinguishes authorized, offline and unauthorized devices' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('List of devices attached', 'phone device', 'locked unauthorized', 'unplugged offline') })
            $devices = @(Get-AicosDevices -Adb 'adb')
            $devices.Count | Should Be 3
            @($devices | Where-Object { $_.State -eq 'device' }).Count | Should Be 1
        }

        It 'reports Android HTTP 200 from a real probe result, not just mapping existence' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('/system/bin/curl') })
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('200') })
            $result = Test-AicosAndroidHttp -Adb 'adb' -DeviceId 'phone'
            $result.State | Should Be 'Pass'
            $script:calls[1] | Should Match '/health/live'
            $script:calls[1] | Should Match '--output /dev/null'
        }

        It 'marks the HTTP probe not tested when curl is unavailable' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 127; Lines = @() })
            (Test-AicosAndroidHttp -Adb 'adb' -DeviceId 'phone').State | Should Be 'NotTested'
        }

        It 'does not classify a device disconnect as an unsupported HTTP probe' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 1; Lines = @('adb: device offline') })
            (Test-AicosAndroidHttp -Adb 'adb' -DeviceId 'phone').State | Should Be 'Fail'
        }

        It 'does not accept HTTP 503 as a usable phone connection' {
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('/system/bin/curl') })
            $script:replies.Enqueue([pscustomobject]@{ ExitCode = 0; Lines = @('503') })
            (Test-AicosAndroidHttp -Adb 'adb' -DeviceId 'phone').State | Should Be 'Fail'
        }
    }

    Describe 'Backend readiness diagnostics' {
        It 'identifies the Gateway stage without exposing a raw error' {
            Mock Invoke-WebRequest { throw 'Do not expose raw response details' }
            $result = Test-AicosGateway
            $result.Ready | Should Be $false
            $result.Stage | Should Be 'Gateway'
        }

        It 'distinguishes Identity failure after Gateway is ready' {
            Mock Invoke-WebRequest {
                param($Uri)
                if ($Uri -match '/health/live$') { return [pscustomobject]@{ StatusCode = 200 } }
                throw 'Identity not ready'
            }
            (Test-AicosGateway).Stage | Should Be 'Identity'
        }

        It 'accepts only successful Gateway and Identity checks' {
            Mock Invoke-WebRequest { [pscustomobject]@{ StatusCode = 200 } }
            (Test-AicosGateway).Ready | Should Be $true
        }
    }
}
