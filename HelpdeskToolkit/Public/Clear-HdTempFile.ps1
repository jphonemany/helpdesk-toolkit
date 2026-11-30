function Clear-HdTempFile {
    <#
    .SYNOPSIS
    Frees disk space by deleting old temporary files, and reports how much was freed.

    .DESCRIPTION
    Temp folders fill up with leftovers from installers, updates and apps that never clean up
    after themselves. Only files older than -OlderThanDays are removed, so anything an open app is
    using right now is left alone. Files that are locked or need admin rights are skipped and
    counted, never treated as an error. Run with -WhatIf first to see how much would be freed.

    .EXAMPLE
    Clear-HdTempFile -WhatIf

    .EXAMPLE
    Clear-HdTempFile -Path $env:TEMP, 'C:\Windows\Temp' -OlderThanDays 14
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        # Folders to clean. C:\Windows\Temp needs an admin prompt.
        [string[]]$Path = @($env:TEMP),

        # Only delete files that have not changed in this many days.
        [ValidateRange(0, 3650)]
        [int]$OlderThanDays = 7
    )

    $cutoff = (Get-Date).AddDays(-$OlderThanDays)
    $old = @(foreach ($folder in $Path) {
        Get-ChildItem -LiteralPath $folder -File -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object LastWriteTime -lt $cutoff
    })
    $totalBytes = [long]($old | Measure-Object -Property Length -Sum).Sum

    if (-not $PSCmdlet.ShouldProcess(($Path -join ', '), "Delete $($old.Count) file(s) older than $OlderThanDays days ($([math]::Round($totalBytes / 1MB, 1)) MB)")) {
        Write-HdLog -Action 'ClearTempFiles' -Target $env:COMPUTERNAME -Result WhatIf -Detail "$($old.Count) file(s) would be deleted"
        return
    }

    $deleted = 0
    $skipped = 0
    $freedBytes = [long]0
    foreach ($file in $old) {
        try {
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
            $deleted++
            $freedBytes += $file.Length
        }
        catch { $skipped++ }   # in use or needs admin rights
    }

    $freedMB = [math]::Round($freedBytes / 1MB, 1)
    Write-HdLog -Action 'ClearTempFiles' -Target $env:COMPUTERNAME -Result Success -Detail "Deleted $deleted, skipped $skipped, freed $freedMB MB"
    [pscustomobject]@{
        Computer     = $env:COMPUTERNAME
        FilesDeleted = $deleted
        FilesSkipped = $skipped
        FreedMB      = $freedMB
    }
}
