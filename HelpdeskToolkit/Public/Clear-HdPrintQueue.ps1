function Clear-HdPrintQueue {
    <#
    .SYNOPSIS
    Fixes "my print job is stuck and nothing will print" by clearing the Windows print queue.

    .DESCRIPTION
    A single stuck job blocks every job behind it, and deleting it from the printer window often
    does nothing. The standard fix: stop the Print Spooler service, delete the waiting job files
    from the spool folder, then start the service again. Run it from an elevated (admin) prompt.
    Every job in the queue is removed, so check with the user that nothing important is waiting.

    .EXAMPLE
    Clear-HdPrintQueue

    .EXAMPLE
    Clear-HdPrintQueue -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        # Where Windows keeps waiting print jobs. Only changed by the tests.
        [string]$SpoolPath = (Join-Path $env:SystemRoot 'System32\spool\PRINTERS')
    )

    $jobs = @(Get-ChildItem -Path $SpoolPath -File -ErrorAction SilentlyContinue)
    if (-not $PSCmdlet.ShouldProcess('Print Spooler', "Stop, delete $($jobs.Count) job file(s), start")) {
        Write-HdLog -Action 'ClearPrintQueue' -Target $env:COMPUTERNAME -Result WhatIf -Detail "$($jobs.Count) job file(s) waiting"
        return
    }

    try {
        Stop-Service -Name Spooler -Force -ErrorAction Stop
    }
    catch {
        Write-HdLog -Action 'ClearPrintQueue' -Target $env:COMPUTERNAME -Result Failed -Detail 'Could not stop the Print Spooler (run as administrator?)'
        throw "Could not stop the Print Spooler service. Run PowerShell as administrator. $($_.Exception.Message)"
    }

    # Always try to start the spooler again, even if deleting a file fails:
    # leaving it stopped would break printing for everyone on the PC.
    $failed = 0
    try {
        foreach ($job in $jobs) {
            try { Remove-Item -LiteralPath $job.FullName -Force -ErrorAction Stop }
            catch { $failed++ }
        }
    }
    finally {
        Start-Service -Name Spooler -ErrorAction Stop
    }

    $cleared = $jobs.Count - $failed
    $result = 'Success'
    if ($failed) { $result = 'Failed' }
    Write-HdLog -Action 'ClearPrintQueue' -Target $env:COMPUTERNAME -Result $result -Detail "Cleared $cleared, could not delete $failed"
    [pscustomobject]@{
        Computer    = $env:COMPUTERNAME
        JobsCleared = $cleared
        JobsFailed  = $failed
        SpoolerRunning = ((Get-Service -Name Spooler).Status -eq 'Running')
    }
}
