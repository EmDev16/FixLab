function Write-FixLabLog {
    <#
    .SYNOPSIS
        Schrijft een logregel naar het FixLab-logbestand, en bij ERROR ook naar het faillog.

    .DESCRIPTION
        Interne hulpfunctie van FixLab (Private). Elke regel heeft dezelfde vorm, gescheiden door ' | ':
            timestamp | niveau | bron | bericht | data
        bv. 2026-12-27T23:31:05.123+01:00 | ERROR | Lab01-DC01 | Domein antwoordt niet | timeout=30
        Zo kun je filteren met Select-String, of inlezen met
            Import-Csv -Path fixlab.log -Delimiter '|' -Header Tijd, Niveau, Bron, Bericht, Data

        - ERROR-regels gaan ook naar een apart faillog (fixlab-fail.log): bij 30 labs en 2 fouten zie je
          meteen welke host faalde, zonder door het gewone log te zoeken.
        - Rotatie: wordt een logbestand groter dan MaxSizeKB, dan wordt het hernoemd naar .1.log
          (een oudere .1.log wordt overschreven) en begint er een nieuw bestand.

    .PARAMETER Message
        De boodschap.

    .PARAMETER Level
        INFO, WARN, ERROR of DEBUG.

    .PARAMETER Source
        Waar het over gaat: een host, VM of lab. Standaard de naam van deze computer.

    .PARAMETER Data
        Extra gegevens als hashtable, geschreven als sleutel=waarde; gesorteerd op sleutel.

    .PARAMETER LogDirectory
        Map voor de logbestanden. Wordt aangemaakt als ze niet bestaat.

    .PARAMETER MaxSizeKB
        Grootte in KB waarboven een logbestand roteert.

    .EXAMPLE
        Write-FixLabLog -Message 'Lab gebouwd' -Source 'Lab01' -Data @{ Duur = '22:51' }

    .EXAMPLE
        Write-FixLabLog -Message 'Host onbereikbaar' -Level ERROR -Source 'PC-STUDENT07'
        Komt in fixlab.log en in fixlab-fail.log.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        [ValidateSet('INFO', 'WARN', 'ERROR', 'DEBUG')]
        [string]$Level = 'INFO',

        [ValidateNotNullOrEmpty()]
        [string]$Source = $env:COMPUTERNAME,

        [hashtable]$Data,

        [ValidateNotNullOrEmpty()]
        [string]$LogDirectory = (Join-Path -Path $env:LOCALAPPDATA -ChildPath 'FixLab\logs'),

        [ValidateRange(1, 1048576)]
        [int]$MaxSizeKB = 1024
    )

    if (-not (Test-Path -Path $LogDirectory -PathType Container)) {
        New-Item -Path $LogDirectory -ItemType Directory -Force | Out-Null
    }

    # Data als 'sleutel=waarde; sleutel=waarde', gesorteerd zodat de volgorde altijd dezelfde is.
    $dataText = ''
    if ($Data) {
        $dataText = ($Data.Keys | Sort-Object | ForEach-Object { "$_=$($Data[$_])" }) -join '; '
    }

    # Een ' | ' in het bericht zou de kolommen verschuiven: vervangen door ' / '.
    $cleanMessage = $Message -replace '\s*\|\s*', ' / '
    $timestamp    = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss.fffzzz')
    $line         = '{0} | {1} | {2} | {3} | {4}' -f $timestamp, $Level, $Source, $cleanMessage, $dataText

    $targets = @(Join-Path -Path $LogDirectory -ChildPath 'fixlab.log')
    if ($Level -eq 'ERROR') {
        $targets += Join-Path -Path $LogDirectory -ChildPath 'fixlab-fail.log'
    }

    foreach ($file in $targets) {
        # Rotatie: te groot geworden? Dan wordt het de .1-versie en begint er een nieuw bestand.
        if ((Test-Path -Path $file) -and ((Get-Item -Path $file).Length -gt ($MaxSizeKB * 1KB))) {
            $archive = [System.IO.Path]::ChangeExtension($file, '.1.log')
            Move-Item -Path $file -Destination $archive -Force
        }
        Add-Content -Path $file -Value $line -Encoding UTF8
    }

    Write-Verbose $line
}
