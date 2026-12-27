# Unit tests voor Test-FixLabPrerequisite (Pester 5+).
# Alle systeemcalls zijn gemockt: de tests hebben geen admin, Hyper-V of VM's nodig.
# Uitvoeren vanuit de map FixLab:  Invoke-Pester -Path .\Tests\Test-FixLabPrerequisite.Tests.ps1 -Output Detailed

BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Test-FixLabPrerequisite.ps1')
}

Describe 'Test-FixLabPrerequisite' {

    BeforeEach {
        $image = Join-Path -Path $TestDrive -ChildPath 'server-base.vhdx'
        Set-Content -Path $image -Value 'nep'

        $config = @{
            ServerBaseImage = $image
            LabPath         = 'D:\FixLab\Labs'
            SwitchName      = 'FixLab-Private'
        }

        # Standaard: alles in orde. Elke test zet daarna precies een ding fout.
        Mock Test-FixLabIsAdmin { $true }
        Mock Test-FixLabHyperV  { $true }
        Mock Get-VMSwitch       { [pscustomobject]@{ Name = 'FixLab-Private' } }
        Mock Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_LogicalDisk' } {
            [pscustomobject]@{ DeviceID = 'D:'; FileSystem = 'NTFS'; FreeSpace = 100GB }
        }
        Mock Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_PerfFormattedData_PerfOS_Memory' } {
            [pscustomobject]@{ AvailableMBytes = 6144 }
        }
    }

    It 'geeft zes controles terug die allemaal slagen als alles in orde is' {
        $r = Test-FixLabPrerequisite -Config $config
        $r.Count | Should -Be 6
        $r.Geslaagd | Should -Not -Contain $false
        Test-FixLabPrerequisite -Config $config -Quiet | Should -BeTrue
    }

    It 'faalt zonder administratorrechten' {
        Mock Test-FixLabIsAdmin { $false }
        (Test-FixLabPrerequisite -Config $config | Where-Object Check -eq 'Admin').Geslaagd | Should -BeFalse
        Test-FixLabPrerequisite -Config $config -Quiet | Should -BeFalse
    }

    It 'faalt zonder Hyper-V en slaat dan de switchcontrole over' {
        Mock Test-FixLabHyperV { $false }
        $r = Test-FixLabPrerequisite -Config $config
        ($r | Where-Object Check -eq 'Hyper-V').Geslaagd | Should -BeFalse
        ($r | Where-Object Check -eq 'Switch').Geslaagd  | Should -BeFalse
        Should -Invoke Get-VMSwitch -Times 0
    }

    It 'faalt als het basisimage ontbreekt' {
        Remove-Item -Path $image
        (Test-FixLabPrerequisite -Config $config | Where-Object Check -eq 'Basisimage').Geslaagd | Should -BeFalse
    }

    It 'faalt op een schijf die geen NTFS is' {
        Mock Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_LogicalDisk' } {
            [pscustomobject]@{ DeviceID = 'D:'; FileSystem = 'exFAT'; FreeSpace = 100GB }
        }
        $c = Test-FixLabPrerequisite -Config $config | Where-Object Check -eq 'Schijf'
        $c.Geslaagd | Should -BeFalse
        $c.Detail   | Should -Match 'NTFS'
    }

    It 'faalt met te weinig vrije schijfruimte' {
        Mock Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_LogicalDisk' } {
            [pscustomobject]@{ DeviceID = 'D:'; FileSystem = 'NTFS'; FreeSpace = 3GB }
        }
        (Test-FixLabPrerequisite -Config $config | Where-Object Check -eq 'Schijf').Geslaagd | Should -BeFalse
    }

    It 'faalt als de schijf niet aangesloten is' {
        Mock Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_LogicalDisk' } { $null }
        $c = Test-FixLabPrerequisite -Config $config | Where-Object Check -eq 'Schijf'
        $c.Geslaagd | Should -BeFalse
        $c.Detail   | Should -Match 'niet gevonden'
    }

    It 'faalt met te weinig beschikbaar RAM' {
        Mock Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_PerfFormattedData_PerfOS_Memory' } {
            [pscustomobject]@{ AvailableMBytes = 1500 }
        }
        (Test-FixLabPrerequisite -Config $config | Where-Object Check -eq 'RAM').Geslaagd | Should -BeFalse
    }

    It 'faalt als de switch ontbreekt' {
        Mock Get-VMSwitch { $null }
        (Test-FixLabPrerequisite -Config $config | Where-Object Check -eq 'Switch').Geslaagd | Should -BeFalse
    }
}
