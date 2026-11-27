# The Print Spooler commands are mocked and the "spool folder" is a temp folder,
# so these tests never touch a real printer or service and run without admin rights.
BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\HelpdeskToolkit\HelpdeskToolkit.psd1') -Force
    $env:HD_LOG_PATH = Join-Path $TestDrive 'audit-log.csv'
}
AfterAll { Remove-Item Env:\HD_LOG_PATH -ErrorAction SilentlyContinue }

Describe 'Clear-HdPrintQueue' {
    BeforeEach {
        Remove-Item $env:HD_LOG_PATH -ErrorAction SilentlyContinue
        $spool = Join-Path $TestDrive 'PRINTERS'
        Remove-Item $spool -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Path $spool | Out-Null
        'job' | Set-Content (Join-Path $spool '00001.SPL')
        'job' | Set-Content (Join-Path $spool '00001.SHD')
        Mock -ModuleName HelpdeskToolkit Stop-Service { }
        Mock -ModuleName HelpdeskToolkit Start-Service { }
        Mock -ModuleName HelpdeskToolkit Get-Service { [pscustomobject]@{ Status = 'Running' } }
    }

    It 'stops the spooler, deletes the stuck jobs and starts it again' {
        $out = Clear-HdPrintQueue -SpoolPath $spool
        $out.JobsCleared | Should -Be 2
        $out.JobsFailed | Should -Be 0
        $out.SpoolerRunning | Should -BeTrue
        @(Get-ChildItem $spool).Count | Should -Be 0
        Should -Invoke -ModuleName HelpdeskToolkit Stop-Service -Times 1 -Exactly
        Should -Invoke -ModuleName HelpdeskToolkit Start-Service -Times 1 -Exactly
    }

    It 'changes nothing with -WhatIf' {
        Clear-HdPrintQueue -SpoolPath $spool -WhatIf
        @(Get-ChildItem $spool).Count | Should -Be 2
        Should -Invoke -ModuleName HelpdeskToolkit Stop-Service -Times 0 -Exactly
        (Import-Csv $env:HD_LOG_PATH).Result | Should -Be 'WhatIf'
    }

    It 'does not delete anything if the spooler cannot be stopped' {
        Mock -ModuleName HelpdeskToolkit Stop-Service { throw 'Access is denied.' }
        { Clear-HdPrintQueue -SpoolPath $spool } | Should -Throw '*administrator*'
        @(Get-ChildItem $spool).Count | Should -Be 2
        (Import-Csv $env:HD_LOG_PATH).Result | Should -Be 'Failed'
    }

    It 'still starts the spooler again when a job file cannot be deleted' {
        # One file is "in use" by the printer; the other deletes normally.
        Mock -ModuleName HelpdeskToolkit Remove-Item { Microsoft.PowerShell.Management\Remove-Item -LiteralPath $LiteralPath -Force }
        Mock -ModuleName HelpdeskToolkit Remove-Item { throw 'File in use.' } -ParameterFilter { $LiteralPath -like '*.SPL' }
        $out = Clear-HdPrintQueue -SpoolPath $spool
        $out.JobsCleared | Should -Be 1
        $out.JobsFailed | Should -Be 1
        Should -Invoke -ModuleName HelpdeskToolkit Start-Service -Times 1 -Exactly
        (Import-Csv $env:HD_LOG_PATH).Result | Should -Be 'Failed'
    }

    It 'handles an empty queue' {
        Get-ChildItem $spool | Remove-Item
        (Clear-HdPrintQueue -SpoolPath $spool).JobsCleared | Should -Be 0
    }
}
