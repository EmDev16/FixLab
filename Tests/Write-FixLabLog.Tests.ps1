# Unit tests voor Write-FixLabLog (Pester 5).
# Uitvoeren vanuit de map FixLab:  Invoke-Pester -Path .\Tests\Write-FixLabLog.Tests.ps1 -Output Detailed

BeforeAll {
    # Private functies worden niet geexporteerd: daarom laden we het bestand rechtstreeks.
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Write-FixLabLog.ps1')
}

Describe 'Write-FixLabLog' {

    BeforeEach {
        # $TestDrive is een tijdelijke map van Pester die na de test verdwijnt: we schrijven nooit in de echte logs.
        $dir     = Join-Path -Path $TestDrive -ChildPath ([guid]::NewGuid().ToString())
        $logFile = Join-Path -Path $dir -ChildPath 'fixlab.log'
        $fail    = Join-Path -Path $dir -ChildPath 'fixlab-fail.log'
    }

    It 'maakt de logmap aan als die nog niet bestaat' {
        Write-FixLabLog -Message 'Start' -LogDirectory $dir
        $dir | Should -Exist
    }

    It 'schrijft een regel met timestamp, niveau, bron en bericht' {
        Write-FixLabLog -Message 'Lab gebouwd' -Level INFO -Source 'Lab01' -LogDirectory $dir
        $line = Get-Content -Path $logFile -Tail 1
        $line | Should -Match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}[+-]\d{2}:\d{2} \| INFO \| Lab01 \| Lab gebouwd \| $'
    }

    It 'schrijft data als gesorteerde sleutel=waarde-paren' {
        Write-FixLabLog -Message 'Klaar' -Data @{ Zeta = 1; Alfa = 'x' } -LogDirectory $dir
        Get-Content -Path $logFile -Tail 1 | Should -Match '\| Alfa=x; Zeta=1$'
    }

    It 'zet ERROR ook in het faillog' {
        Write-FixLabLog -Message 'Host onbereikbaar' -Level ERROR -Source 'PC07' -LogDirectory $dir
        $fail | Should -Exist
        Get-Content -Path $fail -Tail 1 | Should -Match '\| ERROR \| PC07 \| Host onbereikbaar'
    }

    It 'zet INFO en WARN niet in het faillog' {
        Write-FixLabLog -Message 'Alles goed' -Level INFO -LogDirectory $dir
        Write-FixLabLog -Message 'Let op' -Level WARN -LogDirectory $dir
        $fail | Should -Not -Exist
    }

    It 'vervangt een | in het bericht zodat de kolommen kloppen' {
        Write-FixLabLog -Message 'a | b' -LogDirectory $dir
        (Get-Content -Path $logFile -Tail 1).Split('|').Count | Should -Be 5
    }

    It 'roteert het logbestand boven de maximale grootte' {
        $lang = 'x' * 2048
        Write-FixLabLog -Message $lang -LogDirectory $dir -MaxSizeKB 1
        Write-FixLabLog -Message 'na rotatie' -LogDirectory $dir -MaxSizeKB 1
        Join-Path -Path $dir -ChildPath 'fixlab.1.log' | Should -Exist
        @(Get-Content -Path $logFile).Count | Should -Be 1
        Get-Content -Path $logFile | Should -Match 'na rotatie'
    }

    It 'weigert een onbekend niveau' {
        { Write-FixLabLog -Message 'x' -Level 'FOUT' -LogDirectory $dir } | Should -Throw
    }

    It 'weigert een leeg bericht' {
        { Write-FixLabLog -Message '' -LogDirectory $dir } | Should -Throw
    }
}
