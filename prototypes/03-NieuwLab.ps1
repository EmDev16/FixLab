#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prototype stap 7, deel 2, stap 1: maakt de VM's van een lab aan vanuit het basisimage, met differencing disks.

.DESCRIPTION
    Wegwerpscript om te leren (hoort niet in Public/ of Private/).
    Voor elke VM in de lijst $vms:
      - maakt het een kleine child-disk (differencing disk) bovenop het basisimage
      - maakt het een Gen2-VM met die disk, op de Private switch
      - zet het dynamisch geheugen aan en automatische checkpoints uit
    De VM's blijven UIT. In stap 2 komt er eerst een unattend.xml op elke disk,
    en die moet er staan voor de eerste keer opstarten.
    Mislukt iets halverwege, dan ruimt het script alles van dit lab weer op.

.PARAMETER LabName
    Naam van het lab (1 tot 8 letters of cijfers). Wordt het begin van elke VM-naam,
    bv. Lab01-DC01. Kort, omdat een Windows-computernaam maximaal 15 tekens mag zijn.

.PARAMETER BaseImage
    Pad naar het basisimage (parent-VHDX) waarop de child-disks gebouwd worden.

.PARAMETER LabPath
    Map waarin elk lab een eigen submap krijgt.

.PARAMETER SwitchName
    Naam van de Private virtuele switch.

.PARAMETER MemoryGB
    Maximaal werkgeheugen per VM in GB (dynamisch geheugen, minimum 512 MB).

.EXAMPLE
    .\03-NieuwLab.ps1 -WhatIf
    Toont wat er zou gebeuren, zonder iets aan te maken.

.EXAMPLE
    .\03-NieuwLab.ps1 -LabName 'Lab02' -MemoryGB 3
    Maakt een tweede lab met 3 GB per VM.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9]{1,8}$')]
    [string]$LabName = 'Lab01',

    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$BaseImage = 'D:\FixLab\Base\server-base.vhdx',

    [string]$LabPath = 'D:\FixLab\Labs',

    [ValidateNotNullOrEmpty()]
    [string]$SwitchName = 'FixLab-Private',

    [ValidateRange(1, 8)]
    [int]$MemoryGB = 2
)

# ---------- Afgeleide waarden ----------
$labFolder = Join-Path -Path $LabPath -ChildPath $LabName

# De VM's van dit lab. Een extra VM toevoegen = een extra regel hier.
$vms = @(
    @{ Name = "$LabName-DC01"; Role = 'DC' }
    @{ Name = "$LabName-CL01"; Role = 'Client' }
)

# ---------- Controles vooraf: nog niets aanmaken ----------
if (-not (Get-VMSwitch -Name $SwitchName -ErrorAction SilentlyContinue)) {
    throw "Switch '$SwitchName' bestaat niet. Draai eerst 01-Voorbereiding.ps1."
}
foreach ($vm in $vms) {
    if (Get-VM -Name $vm.Name -ErrorAction SilentlyContinue) {
        throw "Er bestaat al een VM '$($vm.Name)'. Verwijder het oude lab eerst of kies een andere -LabName."
    }
}
if (Test-Path -Path $labFolder) {
    throw "De map $labFolder bestaat al: er is al een lab '$LabName'. Kies een andere -LabName."
}

$vrijGB  = [math]::Round((Get-CimInstance -ClassName Win32_OperatingSystem).FreePhysicalMemory / 1MB, 1)
$nodigGB = $MemoryGB * $vms.Count + 1    # +1 GB marge voor Hyper-V en de host
if ($vrijGB -lt $nodigGB) {
    Write-Host "[LET OP] Maar $vrijGB GB RAM vrij; om dit lab te starten is ongeveer $nodigGB GB nodig." -ForegroundColor Yellow
}

if (-not $PSCmdlet.ShouldProcess($labFolder, "Lab met $($vms.Count) VM's aanmaken vanuit $BaseImage")) {
    return
}

# ---------- Aanmaken ----------
$timer   = [System.Diagnostics.Stopwatch]::StartNew()
$created = @()    # welke VM's al gemaakt zijn, om bij een fout op te ruimen

try {
    New-Item -Path $labFolder -ItemType Directory | Out-Null

    foreach ($vm in $vms) {
        $childPath = Join-Path -Path $labFolder -ChildPath "$($vm.Name).vhdx"

        New-VHD -Path $childPath -ParentPath $BaseImage -Differencing | Out-Null

        New-VM -Name $vm.Name -Generation 2 -VHDPath $childPath -Path $labFolder `
            -SwitchName $SwitchName -MemoryStartupBytes ($MemoryGB * 1GB) | Out-Null
        $created += $vm.Name

        Set-VMMemory    -VMName $vm.Name -DynamicMemoryEnabled $true -MinimumBytes 512MB `
            -StartupBytes ($MemoryGB * 1GB) -MaximumBytes ($MemoryGB * 1GB)
        Set-VMProcessor -VMName $vm.Name -Count 2
        Set-VM          -Name   $vm.Name -AutomaticCheckpointsEnabled $false

        Write-Host "[NIEUW] VM '$($vm.Name)' ($($vm.Role)) aangemaakt met child-disk $childPath" -ForegroundColor Cyan
    }
}
catch {
    Write-Host "[FOUT] Lab aanmaken mislukt: $_" -ForegroundColor Red
    foreach ($name in $created) {
        Remove-VM -Name $name -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path -Path $labFolder) {
        Remove-Item -Path $labFolder -Recurse -Force
    }
    Write-Host '[OPGERUIMD] Halve VM''s en child-disks verwijderd.' -ForegroundColor Yellow
    throw
}

$timer.Stop()
Write-Host ("[OK]   Lab '{0}' aangemaakt in {1:N1} seconden. De VM's staan uit (stap 2: unattend.xml)." -f $LabName, $timer.Elapsed.TotalSeconds) -ForegroundColor Green
