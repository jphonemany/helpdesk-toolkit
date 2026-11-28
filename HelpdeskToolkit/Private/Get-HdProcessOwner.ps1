function Get-HdProcessOwner {
    <#
    .SYNOPSIS
    Returns the Domain and User that own a Win32_Process. Kept separate so tests can fake it.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Process)
    Invoke-CimMethod -InputObject $Process -MethodName GetOwner
}
