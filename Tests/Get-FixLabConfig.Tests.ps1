# Unit tests voor Get-FixLabConfig (Pester 5+).
# Uitvoeren vanuit de map FixLab:  Invoke-Pester -Path .\Tests\Get-FixLabConfig.Tests.ps1 -Output Detailed

BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Get-FixLabConfig.ps1')
    $defaults = Join-Path -Path $PSScriptRoot -ChildPath '..\FixLab.config.psd1'

    # Hulpje: schrijft een gebruikersconfig naar de tijdelijke testmap en geeft het pad terug.
    function New-TestConfig([string]$Content) {
        $file = Join-Path -Path $TestDrive -ChildPath ("{0}.psd1" -f [guid]::NewGuid())
        Set-Content -Path $file -Value $Content
        return $file
    }
}

Describe 'Get-FixLabConfig' {

    It 'leest de standaardwaarden' {
        $c = Get-FixLabConfig -Path (New-TestConfig '@{}') -DefaultPath $defaults
        $c.SwitchName | Should -Be 'FixLab-Private'
        $c.DomainName | Should -Be 'lab.local'
        $c.MemoryGB   | Should -Be 2
    }

    It 'vult een lege LogDirectory aan met de standaardmap' {
        $c = Get-FixLabConfig -Path (New-TestConfig '@{}') -DefaultPath $defaults
        $c.LogDirectory | Should -Be (Join-Path -Path $env:LOCALAPPDATA -ChildPath 'FixLab\logs')
    }

    It 'laat een eigen waarde de standaardwaarde overschrijven en houdt de rest' {
        $c = Get-FixLabConfig -Path (New-TestConfig "@{ LabPath = 'E:\Labs'; MemoryGB = 4 }") -DefaultPath $defaults
        $c.LabPath    | Should -Be 'E:\Labs'
        $c.MemoryGB   | Should -Be 4
        $c.SwitchName | Should -Be 'FixLab-Private'
    }

    It 'weigert een onbekende sleutel (tikfout)' {
        $file = New-TestConfig "@{ Memorygbb = 4 }"
        { Get-FixLabConfig -Path $file -DefaultPath $defaults } | Should -Throw '*Onbekende instelling*'
    }

    It 'geeft een fout als het opgegeven bestand niet bestaat' {
        { Get-FixLabConfig -Path (Join-Path $TestDrive 'bestaat-niet.psd1') -DefaultPath $defaults } |
            Should -Throw '*niet gevonden*'
    }

    It 'weigert MemoryGB buiten 1-16' {
        { Get-FixLabConfig -Path (New-TestConfig '@{ MemoryGB = 64 }') -DefaultPath $defaults } |
            Should -Throw '*MemoryGB*'
    }

    It 'weigert een ongeldig subnet' {
        { Get-FixLabConfig -Path (New-TestConfig "@{ SubnetPrefix = '10.300.1' }") -DefaultPath $defaults } |
            Should -Throw '*SubnetPrefix*'
    }

    It 'weigert een ongeldige domeinnaam' {
        { Get-FixLabConfig -Path (New-TestConfig "@{ DomainName = 'lab' }") -DefaultPath $defaults } |
            Should -Throw '*DomainName*'
    }

    It 'weigert een leeg pad' {
        { Get-FixLabConfig -Path (New-TestConfig "@{ LabPath = '' }") -DefaultPath $defaults } |
            Should -Throw '*LabPath*'
    }
}
