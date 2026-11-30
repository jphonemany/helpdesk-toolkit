# The network commands are mocked, so these tests describe fake adapters and never send real traffic.
BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\HelpdeskToolkit\HelpdeskToolkit.psd1') -Force
}

Describe 'Get-HdNetworkInfo' {
    BeforeEach {
        Mock -ModuleName HelpdeskToolkit Get-NetIPConfiguration {
            @(
                [pscustomobject]@{
                    InterfaceAlias     = 'Wi-Fi'
                    NetAdapter         = [pscustomobject]@{ Status = 'Up' }
                    IPv4Address        = @([pscustomobject]@{ IPAddress = '192.168.1.20' })
                    IPv4DefaultGateway = @([pscustomobject]@{ NextHop = '192.168.1.1' })
                    DNSServer          = @(
                        [pscustomobject]@{ AddressFamily = 2; ServerAddresses = @('192.168.1.1', '8.8.8.8') }
                        [pscustomobject]@{ AddressFamily = 23; ServerAddresses = @('fe80::1') }
                    )
                }
                [pscustomobject]@{
                    InterfaceAlias = 'Ethernet'
                    NetAdapter     = [pscustomobject]@{ Status = 'Disconnected' }
                }
            )
        }
        Mock -ModuleName HelpdeskToolkit Test-Connection { $true }
        Mock -ModuleName HelpdeskToolkit Resolve-DnsName { [pscustomobject]@{ Name = 'www.microsoft.com' } }
    }

    It 'reports the address, gateway and IPv4 DNS servers of connected adapters only' {
        $out = @(Get-HdNetworkInfo)
        $out.Count | Should -Be 1
        $out[0].Adapter | Should -Be 'Wi-Fi'
        $out[0].IPv4Address | Should -Be '192.168.1.20'
        $out[0].Gateway | Should -Be '192.168.1.1'
        $out[0].DnsServers | Should -Be '192.168.1.1, 8.8.8.8'
        $out[0].Diagnosis | Should -Be 'OK'
    }

    It 'points at the router when the gateway does not answer, and stops testing there' {
        Mock -ModuleName HelpdeskToolkit Test-Connection { $false }
        $out = Get-HdNetworkInfo
        $out.GatewayReachable | Should -BeFalse
        $out.InternetReachable | Should -BeFalse
        $out.Diagnosis | Should -BeLike '*gateway*'
        Should -Invoke -ModuleName HelpdeskToolkit Test-Connection -Times 1 -Exactly
        Should -Invoke -ModuleName HelpdeskToolkit Resolve-DnsName -Times 0 -Exactly
    }

    It 'separates an internet outage from a working local network' {
        Mock -ModuleName HelpdeskToolkit Test-Connection { $false } -ParameterFilter { $ComputerName -eq '1.1.1.1' }
        $out = Get-HdNetworkInfo
        $out.GatewayReachable | Should -BeTrue
        $out.Diagnosis | Should -BeLike 'Local network works*'
    }

    It 'calls out DNS when the internet works but name lookups fail' {
        Mock -ModuleName HelpdeskToolkit Resolve-DnsName { throw 'DNS name does not exist' }
        $out = Get-HdNetworkInfo
        $out.InternetReachable | Should -BeTrue
        $out.DnsWorking | Should -BeFalse
        $out.Diagnosis | Should -BeLike '*DNS*'
    }

    It 'flags a self-assigned 169.254 address' {
        Mock -ModuleName HelpdeskToolkit Get-NetIPConfiguration {
            [pscustomobject]@{
                InterfaceAlias = 'Ethernet'
                NetAdapter     = [pscustomobject]@{ Status = 'Up' }
                IPv4Address    = @([pscustomobject]@{ IPAddress = '169.254.10.5' })
            }
        }
        (Get-HdNetworkInfo).Diagnosis | Should -BeLike 'No valid IP address*'
    }
}
