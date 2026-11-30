# The "temp folder" is a folder inside Pester's TestDrive, so these tests never touch real files.
BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\HelpdeskToolkit\HelpdeskToolkit.psd1') -Force
    $env:HD_LOG_PATH = Join-Path $TestDrive 'audit-log.csv'
}
AfterAll { Remove-Item Env:\HD_LOG_PATH -ErrorAction SilentlyContinue }

Describe 'Clear-HdTempFile' {
    BeforeEach {
        $temp = Join-Path $TestDrive 'Temp'
        Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Path (Join-Path $temp 'installer') | Out-Null

        $oldFile = Join-Path $temp 'old.tmp'
        $nestedOld = Join-Path $temp 'installer\setup.log'
        $newFile = Join-Path $temp 'new.tmp'
        ('x' * 1024) | Set-Content $oldFile
        ('x' * 1024) | Set-Content $nestedOld
        'x' | Set-Content $newFile
        (Get-Item $oldFile).LastWriteTime = (Get-Date).AddDays(-30)
        (Get-Item $nestedOld).LastWriteTime = (Get-Date).AddDays(-30)
    }

    It 'deletes old files, including in subfolders, and keeps recent ones' {
        $out = Clear-HdTempFile -Path $temp -OlderThanDays 7
        $out.FilesDeleted | Should -Be 2
        $out.FilesSkipped | Should -Be 0
        Test-Path $oldFile | Should -BeFalse
        Test-Path $nestedOld | Should -BeFalse
        Test-Path $newFile | Should -BeTrue
    }

    It 'changes nothing with -WhatIf' {
        Clear-HdTempFile -Path $temp -WhatIf
        Test-Path $oldFile | Should -BeTrue
        Test-Path $nestedOld | Should -BeTrue
    }

    It 'counts a locked file as skipped instead of failing' {
        Mock -ModuleName HelpdeskToolkit Remove-Item { Microsoft.PowerShell.Management\Remove-Item -LiteralPath $LiteralPath -Force }
        Mock -ModuleName HelpdeskToolkit Remove-Item { throw 'The process cannot access the file because it is being used by another process.' } -ParameterFilter { $LiteralPath -like '*setup.log' }
        $out = Clear-HdTempFile -Path $temp
        $out.FilesDeleted | Should -Be 1
        $out.FilesSkipped | Should -Be 1
        Test-Path $nestedOld | Should -BeTrue
    }

    It 'skips a folder that does not exist' {
        $out = Clear-HdTempFile -Path (Join-Path $TestDrive 'missing'), $temp
        $out.FilesDeleted | Should -Be 2
    }
}
