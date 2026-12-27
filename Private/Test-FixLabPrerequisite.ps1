function Test-FixLabIsAdmin {
    # Apart gezet zodat de tests dit kunnen vervangen (mocken).
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-FixLabHyperV {
    # Is de Hyper-V PowerShell-module aanwezig? Apart gezet om te kunnen mocken.
    return [bool](Get-Module -ListAvailable -Name 'Hyper-V')
}

function Test-FixLabPrerequisite {
    <#
    .SYNOPSIS
        Controleert of deze pc klaar is om een FixLab-lab te bouwen (preflight).

    .DESCRIPTION
        Zes controles, elk met een duidelijk resultaat:
          1. Admin       - PowerShell draait als administrator (nodig voor Hyper-V).
          2. Hyper-V     - de Hyper-V PowerShell-module is aanwezig.
          3. Basisimage  - het server-basisimage uit de configuratie bestaat.
          4. Schijf      - de schijf van LabPath is NTFS en heeft genoeg vrije ruimte.
          5. RAM         - genoeg beschikbaar geheugen (AvailableMBytes, niet FreePhysicalMemory:
                           die laatste telt geheugen dat Windows meteen kan vrijgeven niet mee, zie log 0.6.6).
          6. Switch      - de private switch uit de configuratie bestaat.
        Liever vooraf een duidelijke melding dan na tien minuten een fout halverwege de bouw.

    .PARAMETER Config
        Hashtable van Get-FixLabConfig. Standaard wordt die ingelezen.

    .PARAMETER MinFreeDiskGB
        Minimaal vrije schijfruimte in GB op de schijf van LabPath.

    .PARAMETER MinFreeRamGB
        Minimaal beschikbaar geheugen in GB. Een lab (DC + client) start met ongeveer 2,5 GB.

    .PARAMETER Quiet
        Geef alleen $true (alles in orde) of $false terug.

    .EXAMPLE
        Test-FixLabPrerequisite | Format-Table

    .EXAMPLE
        if (-not (Test-FixLabPrerequisite -Quiet)) { throw 'Deze pc is niet klaar voor FixLab.' }
    #>
    [CmdletBinding()]
    param(
        [hashtable]$Config,

        [ValidateRange(1, 1000)]
        [int]$MinFreeDiskGB = 10,

        [ValidateRange(0.5, 64)]
        [double]$MinFreeRamGB = 2.5,

        [switch]$Quiet
    )

    if (-not $Config) { $Config = Get-FixLabConfig }

    $results = [System.Collections.Generic.List[object]]::new()
    function Add-Result([string]$Check, [bool]$Ok, [string]$Detail) {
        $results.Add([pscustomobject]@{ Check = $Check; Geslaagd = $Ok; Detail = $Detail })
    }

    # 1. Admin
    $isAdmin = Test-FixLabIsAdmin
    Add-Result 'Admin' $isAdmin $(if ($isAdmin) { 'Draait als administrator' } else { 'Start PowerShell als administrator' })

    # 2. Hyper-V
    $hasHyperV = Test-FixLabHyperV
    Add-Result 'Hyper-V' $hasHyperV $(if ($hasHyperV) { 'Hyper-V module aanwezig' } else { 'Zet Hyper-V aan (Windows-onderdelen) en herstart' })

    # 3. Basisimage
    $image = $Config.ServerBaseImage
    $hasImage = Test-Path -Path $image -PathType Leaf
    Add-Result 'Basisimage' $hasImage $(if ($hasImage) { $image } else { "Niet gevonden: $image (maak het met 02-BasisImage.ps1)" })

    # 4. Schijf
    $drive = Split-Path -Path $Config.LabPath -Qualifier
    $disk  = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$drive'" -ErrorAction SilentlyContinue
    if (-not $disk) {
        Add-Result 'Schijf' $false "Schijf $drive niet gevonden (aangesloten?)"
    }
    else {
        $freeGB = [math]::Round($disk.FreeSpace / 1GB, 1)
        if ($disk.FileSystem -ne 'NTFS') {
            Add-Result 'Schijf' $false "$drive is $($disk.FileSystem), Hyper-V heeft NTFS nodig"
        }
        elseif ($freeGB -lt $MinFreeDiskGB) {
            Add-Result 'Schijf' $false "$drive heeft $freeGB GB vrij, minstens $MinFreeDiskGB GB nodig"
        }
        else {
            Add-Result 'Schijf' $true "$drive NTFS, $freeGB GB vrij"
        }
    }

    # 5. RAM
    $mem    = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Memory
    $ramGB  = [math]::Round($mem.AvailableMBytes / 1KB, 1)
    $ramOk  = $ramGB -ge $MinFreeRamGB
    Add-Result 'RAM' $ramOk $(if ($ramOk) { "$ramGB GB beschikbaar" } else { "$ramGB GB beschikbaar, minstens $MinFreeRamGB GB nodig (sluit apps, wsl --shutdown)" })

    # 6. Switch (alleen zinvol met Hyper-V)
    if (-not $hasHyperV) {
        Add-Result 'Switch' $false 'Niet te controleren zonder Hyper-V'
    }
    else {
        $switch = Get-VMSwitch -Name $Config.SwitchName -ErrorAction SilentlyContinue
        Add-Result 'Switch' ([bool]$switch) $(if ($switch) { "$($Config.SwitchName) bestaat" } else { "$($Config.SwitchName) ontbreekt (maak hem met 01-Voorbereiding.ps1)" })
    }

    if ($Quiet) {
        return -not ($results.Geslaagd -contains $false)
    }
    return $results
}
