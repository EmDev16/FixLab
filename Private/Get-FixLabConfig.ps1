function Get-FixLabConfig {
    <#
    .SYNOPSIS
        Leest de FixLab-instellingen: standaardwaarden, aangevuld met de eigen waarden van de gebruiker.

    .DESCRIPTION
        1. Leest de standaardwaarden uit FixLab.config.psd1 in de modulemap.
        2. Bestaat er een gebruikersbestand (standaard %LOCALAPPDATA%\FixLab\config.psd1), dan
           overschrijven de sleutels daarin de standaardwaarden. Je zet er alleen wat je wilt wijzigen.
        3. Controleert de waarden en geeft een hashtable terug.

        Een onbekende sleutel in het gebruikersbestand geeft een fout: zo valt een tikfout zoals
        'Memorygb' of 'BasPath' meteen op, in plaats van stil genegeerd te worden.
        Een .psd1 wordt gelezen met Import-PowerShellDataFile: dat voert geen code uit, alleen data.

    .PARAMETER Path
        Pad naar een eigen configuratiebestand. Geef je dit op en bestaat het niet, dan is dat een fout.

    .PARAMETER DefaultPath
        Pad naar de standaardwaarden. Alleen nodig voor tests.

    .EXAMPLE
        $config = Get-FixLabConfig
        $config.LabPath

    .EXAMPLE
        Get-FixLabConfig -Path .\klas-config.psd1
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [ValidateNotNullOrEmpty()]
        [string]$DefaultPath = (Join-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -ChildPath 'FixLab.config.psd1')
    )

    if (-not (Test-Path -Path $DefaultPath -PathType Leaf)) {
        throw "Standaardconfiguratie niet gevonden: $DefaultPath"
    }
    $config = Import-PowerShellDataFile -Path $DefaultPath

    # Welk gebruikersbestand? Opgegeven = moet bestaan. Niet opgegeven = optioneel.
    $userFile = $Path
    if (-not $PSBoundParameters.ContainsKey('Path')) {
        $userFile = Join-Path -Path $env:LOCALAPPDATA -ChildPath 'FixLab\config.psd1'
    }
    elseif (-not (Test-Path -Path $userFile -PathType Leaf)) {
        throw "Configuratiebestand niet gevonden: $userFile"
    }

    if (Test-Path -Path $userFile -PathType Leaf) {
        $user = Import-PowerShellDataFile -Path $userFile
        foreach ($key in $user.Keys) {
            if (-not $config.ContainsKey($key)) {
                $valid = ($config.Keys | Sort-Object) -join ', '
                throw "Onbekende instelling '$key' in $userFile. Geldige instellingen: $valid"
            }
            $config[$key] = $user[$key]
        }
        Write-Verbose "Eigen instellingen gelezen uit $userFile"
    }

    # Lege LogDirectory = standaardmap.
    if ([string]::IsNullOrWhiteSpace($config.LogDirectory)) {
        $config.LogDirectory = Join-Path -Path $env:LOCALAPPDATA -ChildPath 'FixLab\logs'
    }

    # Controles: liever nu een duidelijke fout dan halverwege een labbouw.
    if ($config.MemoryGB -isnot [int] -or $config.MemoryGB -lt 1 -or $config.MemoryGB -gt 16) {
        throw "MemoryGB moet een geheel getal tussen 1 en 16 zijn (nu: '$($config.MemoryGB)')."
    }
    if ($config.TimeoutMinutes -isnot [int] -or $config.TimeoutMinutes -lt 5 -or $config.TimeoutMinutes -gt 240) {
        throw "TimeoutMinutes moet een geheel getal tussen 5 en 240 zijn (nu: '$($config.TimeoutMinutes)')."
    }
    if ($config.SubnetPrefix -notmatch '^(\d{1,3})\.(\d{1,3})\.(\d{1,3})$' -or
        [int]$Matches[1] -gt 255 -or [int]$Matches[2] -gt 255 -or [int]$Matches[3] -gt 255) {
        throw "SubnetPrefix moet drie getallen tot 255 zijn, bv. '10.10.10' (nu: '$($config.SubnetPrefix)')."
    }
    if ($config.DomainName -notmatch '^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$') {
        throw "DomainName moet een domeinnaam zijn zoals 'lab.local' (nu: '$($config.DomainName)')."
    }
    foreach ($key in 'BasePath', 'ServerBaseImage', 'LabPath', 'SwitchName') {
        if ([string]::IsNullOrWhiteSpace($config[$key])) {
            throw "$key mag niet leeg zijn."
        }
    }

    return $config
}
