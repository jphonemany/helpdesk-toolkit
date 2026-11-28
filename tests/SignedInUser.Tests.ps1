# Windows process and system queries are mocked, so these tests describe fake sign-ins
# and run the same on any machine (and in CI).
BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\HelpdeskToolkit\HelpdeskToolkit.psd1') -Force
}

Describe 'Get-HdSignedInUser' {
    BeforeEach {
        Mock -ModuleName HelpdeskToolkit Get-CimInstance { [pscustomobject]@{ UserName = 'CORP\jdoe' } } -ParameterFilter { $ClassName -eq 'Win32_ComputerSystem' }
        Mock -ModuleName HelpdeskToolkit Get-CimInstance {
            @(
                [pscustomobject]@{ ProcessId = 10; CreationDate = [datetime]'2026-11-27 08:00' }
                [pscustomobject]@{ ProcessId = 11; CreationDate = [datetime]'2026-11-27 09:30' }
                [pscustomobject]@{ ProcessId = 12; CreationDate = [datetime]'2026-11-27 10:00' }
            )
        } -ParameterFilter { $ClassName -eq 'Win32_Process' }
        Mock -ModuleName HelpdeskToolkit Get-HdProcessOwner {
            switch ($Process.ProcessId) {
                10 { [pscustomobject]@{ Domain = 'CORP'; User = 'jdoe' } }
                11 { [pscustomobject]@{ Domain = 'CORP'; User = 'asmith' } }
                12 { [pscustomobject]@{ Domain = 'CORP'; User = 'jdoe' } }   # second window, same user
            }
        }
    }

    It 'lists each signed-in user once, with the earliest sign-in time' {
        $out = @(Get-HdSignedInUser)
        $out.Count | Should -Be 2
        $out[0].Username | Should -Be 'jdoe'
        $out[0].SignedInSince | Should -Be ([datetime]'2026-11-27 08:00')
        $out[1].Username | Should -Be 'asmith'
    }

    It 'marks only the user at the physical screen as AtConsole' {
        $out = @(Get-HdSignedInUser)
        ($out | Where-Object Username -eq 'jdoe').AtConsole | Should -BeTrue
        ($out | Where-Object Username -eq 'asmith').AtConsole | Should -BeFalse
    }

    It 'returns nothing when nobody is signed in' {
        Mock -ModuleName HelpdeskToolkit Get-CimInstance { @() } -ParameterFilter { $ClassName -eq 'Win32_Process' }
        Mock -ModuleName HelpdeskToolkit Get-CimInstance { [pscustomobject]@{ UserName = $null } } -ParameterFilter { $ClassName -eq 'Win32_ComputerSystem' }
        @(Get-HdSignedInUser).Count | Should -Be 0
    }

    It 'skips a process whose owner cannot be read' {
        Mock -ModuleName HelpdeskToolkit Get-HdProcessOwner { [pscustomobject]@{ Domain = $null; User = $null } } -ParameterFilter { $Process.ProcessId -eq 11 }
        @(Get-HdSignedInUser).Username | Should -Be @('jdoe')
    }
}
