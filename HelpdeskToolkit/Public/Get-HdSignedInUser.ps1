function Get-HdSignedInUser {
    <#
    .SYNOPSIS
    Shows who is signed in to this PC right now, before you restart it or take a remote session.

    .DESCRIPTION
    Every signed-in user runs their own copy of the Windows desktop (explorer.exe), so the owners of
    those processes are the people signed in. That works on every edition of Windows, including Home,
    which doesn't include 'quser'. The process start time is roughly when they signed in, and the
    user at the physical screen (the console) is marked.
    Returns nothing when nobody is signed in.

    .EXAMPLE
    Get-HdSignedInUser

    .EXAMPLE
    if (Get-HdSignedInUser) { 'Someone is signed in: ask before restarting.' }
    #>
    [CmdletBinding()]
    param()

    $console = (Get-CimInstance -ClassName Win32_ComputerSystem).UserName
    $shells = @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'explorer.exe'")

    $seen = @{}
    foreach ($p in ($shells | Sort-Object CreationDate)) {
        $owner = Get-HdProcessOwner -Process $p
        if (-not $owner.User) { continue }   # process ended or access denied
        $account = "$($owner.Domain)\$($owner.User)"
        if ($seen.ContainsKey($account)) { continue }   # one user can have several explorer windows
        $seen[$account] = $true
        [pscustomobject]@{
            Username      = $owner.User
            Domain        = $owner.Domain
            SignedInSince = $p.CreationDate
            AtConsole     = ($account -eq $console)
        }
    }
}
