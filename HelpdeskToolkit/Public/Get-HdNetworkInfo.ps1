function Get-HdNetworkInfo {
    <#
    .SYNOPSIS
    Answers "my internet isn't working": shows the IP address, gateway and DNS servers, and tests
    each step between the PC and the internet.

    .DESCRIPTION
    For each connected network adapter it reports the IPv4 address, default gateway and DNS servers,
    then checks in order: can the PC reach its gateway (the router), can it reach the internet by IP
    address, and can it look up a name through DNS. The first step that fails is the place to start,
    and the Diagnosis column says so in plain words.

    .EXAMPLE
    Get-HdNetworkInfo

    .EXAMPLE
    Get-HdNetworkInfo | Format-List
    #>
    [CmdletBinding()]
    param(
        # An address that is always up, used to test the internet without DNS.
        [string]$InternetTestAddress = '1.1.1.1',

        # A name to look up, used to test DNS.
        [string]$DnsTestName = 'www.microsoft.com'
    )

    $adapters = @(Get-NetIPConfiguration | Where-Object { $_.NetAdapter.Status -eq 'Up' })

    foreach ($a in $adapters) {
        $ip = @($a.IPv4Address | ForEach-Object IPAddress) -join ', '
        $gateway = @($a.IPv4DefaultGateway | ForEach-Object NextHop) | Select-Object -First 1
        $dns = @($a.DNSServer | Where-Object AddressFamily -eq 2 | ForEach-Object ServerAddresses)

        $gatewayOk = $false
        $internetOk = $false
        $dnsOk = $false
        if ($gateway) { $gatewayOk = Test-Connection -ComputerName $gateway -Count 1 -Quiet }
        if ($gatewayOk) { $internetOk = Test-Connection -ComputerName $InternetTestAddress -Count 1 -Quiet }
        if ($internetOk) {
            try {
                Resolve-DnsName -Name $DnsTestName -DnsOnly -ErrorAction Stop | Out-Null
                $dnsOk = $true
            }
            catch { $dnsOk = $false }
        }

        $diagnosis =
            if (-not $ip -or $ip -like '169.254.*') { 'No valid IP address: the PC did not get one from the network (check the cable or Wi-Fi, then renew the IP)' }
            elseif (-not $gateway) { 'No default gateway: normal for a VPN or a second adapter, a problem only if this is the main connection' }
            elseif (-not $gatewayOk) { 'Cannot reach the gateway (router): check the cable, Wi-Fi or the router itself' }
            elseif (-not $internetOk) { 'Local network works but the internet does not: likely a router, firewall or ISP problem' }
            elseif (-not $dnsOk) { 'Internet works but name lookups fail: a DNS problem (try flushing DNS or another DNS server)' }
            else { 'OK' }

        [pscustomobject]@{
            Adapter           = $a.InterfaceAlias
            IPv4Address       = $ip
            Gateway           = $gateway
            DnsServers        = $dns -join ', '
            GatewayReachable  = $gatewayOk
            InternetReachable = $internetOk
            DnsWorking        = $dnsOk
            Diagnosis         = $diagnosis
        }
    }
}
