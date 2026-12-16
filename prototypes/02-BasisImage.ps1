#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prototype stap 7: maakt een VM om een basisimage (parent-VHDX) te installeren, en rondt het af na sysprep.

.DESCRIPTION
    Wegwerpscript om te leren (hoort niet in Public/ of Private/). Werkt in twee fasen:

    Fase 1 (zonder -Finalize):
      - controleert of de ISO een echte installatie-ISO is (sources\install.wim)
      - maakt een Gen2-VM met een nieuwe VHDX in de basismap, op de Private switch
      - zet automatische checkpoints uit (anders wordt de basis-VHDX een ketting van .avhdx-bestanden)
      - met -Tpm: zet een virtuele TPM aan (nodig voor Windows 11)
      - start de VM en opent het consolevenster
      Daarna installeer je Windows met de hand en voer je sysprep uit in de VM.

    Fase 2 (met -Finalize):
      - controleert dat de VM uit staat (sysprep sluit hem af)
      - verwijdert de VM uit Hyper-V (de VHDX blijft staan)
      - zet de VHDX op alleen-lezen, zodat niemand de parent per ongeluk wijzigt

    Valt fase 1 halverwege, dan ruimt het script de halve VM en VHDX weer op.

.PARAMETER Name
    Naam van de tijdelijke installatie-VM.

.PARAMETER IsoPath
    Pad naar de installatie-ISO.

.PARAMETER VhdPath
    Pad van de nieuwe basis-VHDX (mag nog niet bestaan).

.PARAMETER VmPath
    Map voor de configuratiebestanden van de VM.

.PARAMETER SizeGB
    Maximale grootte van de VHDX in GB (dynamisch groeiend). Windows 11 vraagt minstens 64 GB.

.PARAMETER MemoryGB
    Werkgeheugen van de VM tijdens de installatie. Windows 11 vraagt minstens 4 GB.

.PARAMETER SwitchName
    Naam van de Private switch.

.PARAMETER Tpm
    Zet een virtuele TPM aan (nodig voor Windows 11).

.PARAMETER Finalize
    Fase 2: verwijdert de VM en zet de VHDX op alleen-lezen.

.EXAMPLE
    .\02-BasisImage.ps1 -Name 'FixLab-ServerBase' -IsoPath 'C:\ISOs\server.iso' -VhdPath 'D:\FixLab\Base\server-base.vhdx' -WhatIf
    Toont wat fase 1 voor de Server-image zou doen.

.EXAMPLE
    .\02-BasisImage.ps1 -Name 'FixLab-ClientBase' -IsoPath 'C:\ISOs\client.iso' -VhdPath 'D:\FixLab\Base\client-base.vhdx' -SizeGB 64 -MemoryGB 4 -Tpm
    Fase 1 voor de Windows 11-client.

.EXAMPLE
    .\02-BasisImage.ps1 -Name 'FixLab-ServerBase' -Finalize
    Fase 2, na sysprep.
#>
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Create')]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Name,

    [Parameter(Mandatory, ParameterSetName = 'Create')]
    [ValidateScript({ (Test-Path -Path $_ -PathType Leaf) -and ($_ -like '*.iso') })]
    [string]$IsoPath,

    [Parameter(Mandatory, ParameterSetName = 'Create')]
    [ValidateScript({ ($_ -like '*.vhdx') -and (Test-Path -Path (Split-Path -Path $_ -Parent) -PathType Container) })]
    [string]$VhdPath,

    [Parameter(ParameterSetName = 'Create')]
    [ValidateScript({ Test-Path -Path $_ -PathType Container })]
    [string]$VmPath = 'D:\FixLab\VMs',

    [Parameter(ParameterSetName = 'Create')]
    [ValidateRange(20, 200)]
    [int]$SizeGB = 40,

    [Parameter(ParameterSetName = 'Create')]
    [ValidateRange(1, 16)]
    [int]$MemoryGB = 2,

    [Parameter(ParameterSetName = 'Create')]
    [ValidateNotNullOrEmpty()]
    [string]$SwitchName = 'FixLab-Private',

    [Parameter(ParameterSetName = 'Create')]
    [switch]$Tpm,

    [Parameter(Mandatory, ParameterSetName = 'Finalize')]
    [switch]$Finalize
)

if ($PSCmdlet.ParameterSetName -eq 'Finalize') {
    # ---------- Fase 2: afronden na sysprep ----------
    $vm = Get-VM -Name $Name -ErrorAction SilentlyContinue
    if (-not $vm) {
        throw "VM '$Name' bestaat niet. Controleer de naam met Get-VM."
    }
    if ($vm.State -ne 'Off') {
        throw "VM '$Name' staat nog aan (status: $($vm.State)). Voer eerst sysprep uit in de VM; die sluit de VM zelf af."
    }

    # Het pad van de schijf ophalen voor we de VM verwijderen.
    $disk = (Get-VMHardDiskDrive -VMName $Name | Select-Object -First 1).Path

    if ($PSCmdlet.ShouldProcess($Name, 'VM verwijderen (de VHDX blijft staan)')) {
        Remove-VM -Name $Name -Force
        Write-Host "[OK]   VM '$Name' verwijderd uit Hyper-V." -ForegroundColor Green
    }
    if ($PSCmdlet.ShouldProcess($disk, 'Op alleen-lezen zetten')) {
        Set-ItemProperty -Path $disk -Name IsReadOnly -Value $true
        $sizeGBOnDisk = [math]::Round((Get-Item -Path $disk).Length / 1GB, 1)
        Write-Host "[OK]   $disk staat op alleen-lezen ($sizeGBOnDisk GB). Dit is je basisimage." -ForegroundColor Green
    }
    return
}

# ---------- Fase 1: VM aanmaken ----------

# Controles vooraf, zodat we niets half aanmaken.
if (Get-VM -Name $Name -ErrorAction SilentlyContinue) {
    throw "Er bestaat al een VM '$Name'. Kies een andere naam of verwijder die VM eerst."
}
if (Test-Path -Path $VhdPath) {
    throw "$VhdPath bestaat al. Een basisimage overschrijven we nooit; kies een andere naam."
}
if (-not (Get-VMSwitch -Name $SwitchName -ErrorAction SilentlyContinue)) {
    throw "Switch '$SwitchName' bestaat niet. Draai eerst 01-Voorbereiding.ps1."
}

# Is dit een echte installatie-ISO? (Zelfde test die het LOF-probleem van 8 december aantoonde.)
$mounted = Mount-DiskImage -ImagePath $IsoPath -PassThru
try {
    $letter = ($mounted | Get-Volume).DriveLetter
    $isInstaller = Test-Path -Path "${letter}:\sources\install.wim"
}
finally {
    Dismount-DiskImage -ImagePath $IsoPath | Out-Null
}
if (-not $isInstaller) {
    throw "$IsoPath bevat geen sources\install.wim. Dit is geen installatie-ISO."
}
Write-Host '[OK]   ISO is een installatie-ISO.' -ForegroundColor Green

if (-not $PSCmdlet.ShouldProcess($Name, "Gen2-VM aanmaken met $SizeGB GB VHDX op $VhdPath")) {
    return
}

try {
    New-VM -Name $Name -Generation 2 -Path $VmPath `
        -MemoryStartupBytes ($MemoryGB * 1GB) `
        -NewVHDPath $VhdPath -NewVHDSizeBytes ($SizeGB * 1GB) `
        -SwitchName $SwitchName | Out-Null

    Set-VMProcessor -VMName $Name -Count 2

    # Geen checkpoints op een basisimage: die zouden .avhdx-bestanden naast de VHDX maken.
    Set-VM -Name $Name -AutomaticCheckpointsEnabled $false -CheckpointType Disabled

    Add-VMDvdDrive -VMName $Name -Path $IsoPath
    Set-VMFirmware -VMName $Name -FirstBootDevice (Get-VMDvdDrive -VMName $Name)

    if ($Tpm) {
        # Windows 11 weigert te installeren zonder TPM 2.0.
        Set-VMKeyProtector -VMName $Name -NewLocalKeyProtector
        Enable-VMTPM -VMName $Name
        Write-Host '[OK]   Virtuele TPM aangezet.' -ForegroundColor Green
    }

    Write-Host "[NIEUW] VM '$Name' aangemaakt ($MemoryGB GB RAM, 2 vCPU, VHDX $SizeGB GB)." -ForegroundColor Cyan
}
catch {
    # Iets misgelopen: ruim de halve VM en VHDX op, zodat je opnieuw kunt beginnen.
    Write-Host "[FOUT] Aanmaken mislukt: $_" -ForegroundColor Red
    if (Get-VM -Name $Name -ErrorAction SilentlyContinue) {
        Remove-VM -Name $Name -Force
    }
    if (Test-Path -Path $VhdPath) {
        Remove-Item -Path $VhdPath -Force
    }
    Write-Host '[OPGERUIMD] Halve VM en VHDX verwijderd.' -ForegroundColor Yellow
    throw
}

Start-VM -Name $Name
vmconnect.exe localhost $Name

Write-Host @"

Volgende stappen (met de hand, in het consolevenster):
  1. Druk snel op een toets bij 'Press any key to boot from CD or DVD' (gemist? VM herstarten).
  2. Installeer Windows. Noteer het administratorwachtwoord.
  3. Open PowerShell in de VM en voer uit:
       C:\Windows\System32\Sysprep\sysprep.exe /generalize /oobe /shutdown
  4. Wacht tot de VM uit staat en draai dan:
       .\02-BasisImage.ps1 -Name '$Name' -Finalize
"@ -ForegroundColor Cyan
