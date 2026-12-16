#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prototype stap 7, ronde 1, stap 1a: controleert of je pc klaar is om labs te bouwen.

.DESCRIPTION
    Wegwerpscript om te leren.
    Het controleert vier dingen en maakt twee dingen aan als ze nog niet bestaan:
      1. Staat Hyper-V aan?
      2. Staan er ISO's in de ISO-map?
      3. Is er genoeg vrije schijfruimte op de schijf van de basismap?
      4. Bestaat de basismap? (wordt aangemaakt)
      5. Bestaat de Private switch? (wordt aangemaakt)
    Met -WhatIf zie je wat het zou aanmaken, zonder iets te wijzigen.

.PARAMETER IsoFolder
    Map met de Windows Server- en client-ISO's.

.PARAMETER BasePath
    Map waar de basisimages (parent-VHDX'en) komen.

.PARAMETER SwitchName
    Naam van de Private virtuele switch voor de labs.

.PARAMETER MinFreeGB
    Minimale vrije ruimte in GB op de schijf van BasePath.

.EXAMPLE
    .\01-Voorbereiding.ps1 -WhatIf
    Toont wat er zou gebeuren, zonder iets aan te maken.

.EXAMPLE
    .\01-Voorbereiding.ps1 -BasePath 'D:\FixLab\Base'
    Gebruikt een andere schijf voor de basisimages.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateScript({ Test-Path -Path $_ -PathType Container })]
    [string]$IsoFolder = 'C:\ISOs',

    [string]$BasePath = 'C:\FixLab\Base',

    [ValidateNotNullOrEmpty()]
    [string]$SwitchName = 'FixLab-Private',

    [ValidateRange(10, 1000)]
    [int]$MinFreeGB = 60
)

$problemen = 0

# 1. Hyper-V: 'Enabled' betekent dat de feature aan staat.
$hyperV = Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All
if ($hyperV.State -eq 'Enabled') {
    Write-Host '[OK]   Hyper-V staat aan.' -ForegroundColor Green
}
else {
    Write-Host "[FOUT] Hyper-V staat niet aan (status: $($hyperV.State)). Zet het aan via 'Windows-onderdelen in- of uitschakelen' en herstart." -ForegroundColor Red
    $problemen++
}

# 2. ISO's: lijst alle .iso-bestanden met hun grootte.
$isos = Get-ChildItem -Path $IsoFolder -Filter '*.iso' -File
if ($isos.Count -ge 2) {
    Write-Host "[OK]   $($isos.Count) ISO's gevonden in ${IsoFolder}:" -ForegroundColor Green
}
elseif ($isos.Count -eq 1) {
    Write-Host "[LET OP] Maar 1 ISO gevonden in $IsoFolder. Je hebt er 2 nodig (Server + client)." -ForegroundColor Yellow
}
else {
    Write-Host "[FOUT] Geen ISO's gevonden in $IsoFolder." -ForegroundColor Red
    $problemen++
}
foreach ($iso in $isos) {
    Write-Host ("         - {0} ({1:N1} GB)" -f $iso.Name, ($iso.Length / 1GB))
}

# 3. Vrije ruimte op de schijf waar de basisimages komen (bv. 'C' uit 'C:\FixLab\Base').
$schijfLetter = (Split-Path -Path $BasePath -Qualifier).TrimEnd(':')
$schijf = Get-PSDrive -Name $schijfLetter -PSProvider FileSystem
$vrijGB = [math]::Round($schijf.Free / 1GB, 1)
if ($vrijGB -ge $MinFreeGB) {
    Write-Host "[OK]   $vrijGB GB vrij op ${schijfLetter}: (minimum $MinFreeGB GB)." -ForegroundColor Green
}
else {
    Write-Host "[FOUT] Maar $vrijGB GB vrij op ${schijfLetter}:. Je hebt minstens $MinFreeGB GB nodig. Maak ruimte vrij of kies met -BasePath een andere schijf." -ForegroundColor Red
    $problemen++
}

# 4. Basismap aanmaken als ze nog niet bestaat. ShouldProcess zorgt dat -WhatIf werkt.
if (Test-Path -Path $BasePath) {
    Write-Host "[OK]   Basismap $BasePath bestaat al." -ForegroundColor Green
}
elseif ($PSCmdlet.ShouldProcess($BasePath, 'Map aanmaken')) {
    New-Item -Path $BasePath -ItemType Directory | Out-Null
    Write-Host "[NIEUW] Basismap $BasePath aangemaakt." -ForegroundColor Cyan
}

# 5. Private switch: VM's op deze switch kunnen alleen met elkaar praten, nooit met je thuis- of schoolnetwerk.
$switch = Get-VMSwitch -Name $SwitchName -ErrorAction SilentlyContinue
if ($switch) {
    if ($switch.SwitchType -eq 'Private') {
        Write-Host "[OK]   Switch '$SwitchName' bestaat al en is Private." -ForegroundColor Green
    }
    else {
        Write-Host "[FOUT] Switch '$SwitchName' bestaat maar is $($switch.SwitchType), niet Private. Gebruik een andere naam of pas hem aan." -ForegroundColor Red
        $problemen++
    }
}
elseif ($PSCmdlet.ShouldProcess($SwitchName, 'Private virtuele switch aanmaken')) {
    New-VMSwitch -Name $SwitchName -SwitchType Private | Out-Null
    Write-Host "[NIEUW] Private switch '$SwitchName' aangemaakt." -ForegroundColor Cyan
}

# Samenvatting
if ($problemen -eq 0) {
    Write-Host "`nKlaar voor stap 1b: het basisimage maken." -ForegroundColor Green
}
else {
    Write-Host "`n$problemen probleem/problemen gevonden. Los ze eerst op en draai het script opnieuw." -ForegroundColor Red
}
