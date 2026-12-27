#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prototype stap 7: bouwt een volledig lab (DC + client in een domein) vanuit het basisimage, zonder handwerk.

.DESCRIPTION
    Wegwerpscript om te leren (hoort niet in Public/ of Private/). Fasen:
      1. VMs      : per VM een child-disk (differencing) op het basisimage + een Gen2-VM
      2. unattend : een unattend.xml op elke child-disk, VOOR de eerste start (naam, wachtwoord, geen welkomstvragen)
      3. Start    : VM's starten en wachten tot ze via PowerShell Direct antwoorden
      4. Netwerk  : vaste IP-adressen (de Private switch heeft geen DHCP), DNS naar de DC
      5. Dc       : AD DS installeren, nieuw forest, herstarten, wachten tot AD antwoordt
      6. Join     : client in het domein, herstarten, controleren op de DC
      7. Klaar    : checkpoint 'Clean' op elke VM, totale tijd
    Met -Tot stop je na een fase, met -Vanaf begin je bij een latere fase op een lab dat al draait
    (handig om stap voor stap te testen zonder telkens opnieuw te bouwen).
    Met -Remove verwijder je een lab volledig.

.PARAMETER LabName
    Naam van het lab (1 tot 8 letters of cijfers). Begin van elke VM- en computernaam, bv. Lab01-DC01.

.PARAMETER AdminCredential
    Gebruiker 'Administrator' en het wachtwoord voor de VM's. Wordt ook het domeinadmin-wachtwoord
    en het DSRM-wachtwoord. Moet complex zijn (hoofdletter, kleine letter, cijfer, minstens 8 tekens).

.PARAMETER BaseImage
    Pad naar het basisimage (parent-VHDX).

.PARAMETER LabPath
    Map waarin elk lab een eigen submap krijgt.

.PARAMETER SwitchName
    Naam van de Private virtuele switch.

.PARAMETER MemoryGB
    Maximaal werkgeheugen per VM in GB. Elke VM start met 1 GB en groeit dynamisch tot dit maximum.

.PARAMETER DomainName
    Naam van het nieuwe domein, bv. lab.local.

.PARAMETER SubnetPrefix
    Eerste drie getallen van het labnetwerk. De DC krijgt .10, de client .20.

.PARAMETER TimeoutMinutes
    Hoe lang het script maximaal wacht tot een VM of AD klaar is.

.PARAMETER Tot
    Stop na deze fase: Vms, Start, Netwerk, Dc, Join of Alles (standaard).

.PARAMETER Vanaf
    Begin bij deze fase op een bestaand lab: Start (VM's staan nog uit), Netwerk, Dc, Join of Klaar (checkpoint).

.PARAMETER Remove
    Verwijdert het lab: VM's uitzetten en verwijderen, labmap met child-disks wissen.

.EXAMPLE
    .\03-NieuwLab.ps1 -WhatIf
    Toont wat er zou gebeuren, zonder iets aan te maken.

.EXAMPLE
    .\03-NieuwLab.ps1 -Tot Start
    Maakt de VM's, start ze en controleert of de unattend.xml werkte. Stopt daar.

.EXAMPLE
    .\03-NieuwLab.ps1 -Vanaf Netwerk
    Gaat verder op het draaiende Lab01: netwerk, domeincontroller, domain join en checkpoint.

.EXAMPLE
    .\03-NieuwLab.ps1 -LabName Lab01 -Remove
    Verwijdert Lab01 volledig.
#>
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Create')]
param(
    [ValidatePattern('^[A-Za-z0-9]{1,8}$')]
    [string]$LabName = 'Lab01',

    [Parameter(Mandatory, ParameterSetName = 'Create')]
    [pscredential]$AdminCredential,

    [Parameter(ParameterSetName = 'Create')]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$BaseImage = 'D:\FixLab\Base\server-base.vhdx',

    [string]$LabPath = 'D:\FixLab\Labs',

    [Parameter(ParameterSetName = 'Create')]
    [ValidateNotNullOrEmpty()]
    [string]$SwitchName = 'FixLab-Private',

    [Parameter(ParameterSetName = 'Create')]
    [ValidateRange(1, 8)]
    [int]$MemoryGB = 2,

    [Parameter(ParameterSetName = 'Create')]
    [ValidatePattern('^[a-z0-9-]{1,15}\.[a-z]{2,}$')]
    [string]$DomainName = 'lab.local',

    [Parameter(ParameterSetName = 'Create')]
    [ValidatePattern('^\d{1,3}\.\d{1,3}\.\d{1,3}$')]
    [string]$SubnetPrefix = '10.10.10',

    [Parameter(ParameterSetName = 'Create')]
    [ValidateRange(5, 90)]
    [int]$TimeoutMinutes = 30,

    [Parameter(ParameterSetName = 'Create')]
    [ValidateSet('Vms', 'Start', 'Netwerk', 'Dc', 'Join', 'Alles')]
    [string]$Tot = 'Alles',

    [Parameter(ParameterSetName = 'Create')]
    [ValidateSet('Start', 'Netwerk', 'Dc', 'Join', 'Klaar')]
    [string]$Vanaf,

    [Parameter(Mandatory, ParameterSetName = 'Remove')]
    [switch]$Remove
)

# Elke fout wordt een "echte" fout die try/catch kan opvangen, ook bij cmdlets die anders gewoon doorgaan.
$ErrorActionPreference = 'Stop'

$labFolder = Join-Path -Path $LabPath -ChildPath $LabName

# ======================================================================
# Verwijderen
# ======================================================================
if ($Remove) {
    $labVms = @(Get-VM -Name "$LabName-*" -ErrorAction SilentlyContinue)
    if ($labVms.Count -eq 0 -and -not (Test-Path -Path $labFolder)) {
        Write-Host "[OK]   Er is geen lab '$LabName'. Niets te verwijderen." -ForegroundColor Green
        return
    }
    if ($PSCmdlet.ShouldProcess($LabName, "Lab verwijderen ($($labVms.Count) VM's en $labFolder)")) {
        foreach ($labVm in $labVms) {
            if ($labVm.State -ne 'Off') { Stop-VM -Name $labVm.Name -TurnOff -Force }
            Remove-VM -Name $labVm.Name -Force
            Write-Host "[WEG]  VM '$($labVm.Name)' verwijderd." -ForegroundColor Yellow
        }
        if (Test-Path -Path $labFolder) {
            Remove-Item -Path $labFolder -Recurse -Force
            Write-Host "[WEG]  $labFolder verwijderd (child-disks en checkpoints)." -ForegroundColor Yellow
        }
    }
    return
}

# ======================================================================
# Hulpfunctie: wachten tot een VM antwoordt via PowerShell Direct
# ======================================================================
function Wait-LabVm {
    <#
    .SYNOPSIS
        Probeert elke 10 seconden een scriptblock in de VM uit te voeren tot het $true teruggeeft,
        of tot de timeout verstreken is.
    #>
    param(
        [Parameter(Mandatory)] [string]$VMName,
        [Parameter(Mandatory)] [pscredential]$Credential,
        [Parameter(Mandatory)] [string]$Wat,
        [scriptblock]$Test = { $true },
        [int]$TimeoutMinutes = 20
    )
    $deadline  = (Get-Date).AddMinutes($TimeoutMinutes)
    $start     = Get-Date
    $lastError = 'nog geen antwoord'
    while ((Get-Date) -lt $deadline) {
        try {
            # PowerShell Direct (-VMName): via Hyper-V zelf, zonder netwerk. Werkt alleen op deze host.
            $result = Invoke-Command -VMName $VMName -Credential $Credential -ScriptBlock $Test -ErrorAction Stop
            if (-not $result) { $lastError = 'de VM antwoordt, maar de test gaf $false' }
            if ($result) {
                $sec = [math]::Round(((Get-Date) - $start).TotalSeconds)
                Write-Host "[OK]   $VMName : $Wat ($sec s gewacht)." -ForegroundColor Green
                return
            }
        }
        catch {
            # Nog niet klaar (VM start op, herstart, of service draait nog niet): onthouden en opnieuw proberen.
            $lastError = $_.Exception.Message
        }
        $elapsed = ((Get-Date) - $start).TotalSeconds
        Write-Progress -Activity "Wachten op $VMName" -Status $Wat -PercentComplete ([math]::Min(99, $elapsed / ($TimeoutMinutes * 60) * 100))
        Start-Sleep -Seconds 10
    }
    Write-Progress -Activity "Wachten op $VMName" -Completed
    if ($lastError -match 'credential') {
        $lastError += ' (Tijdens de eerste opstart is dat normaal: het wachtwoord uit unattend.xml wordt pas op het einde van de welkomstfase ingesteld. Duurt het te lang, verhoog dan -TimeoutMinutes, of kijk of het wachtwoord klopt)'
    }
    throw "$VMName : '$Wat' niet gelukt binnen $TimeoutMinutes minuten. Laatste fout: $lastError. Open de VM met vmconnect om te kijken wat er gebeurt."
}

# ======================================================================
# Afgeleide waarden
# ======================================================================
$netbios      = ($DomainName.Split('.')[0]).ToUpper()
$dcIp         = "$SubnetPrefix.10"
$templatePath = Join-Path -Path $PSScriptRoot -ChildPath 'unattend-template.xml'

$vms = @(
    @{ Name = "$LabName-DC01"; Role = 'DC';     IP = "$SubnetPrefix.10" }
    @{ Name = "$LabName-CL01"; Role = 'Client'; IP = "$SubnetPrefix.20" }
)
$dc     = $vms | Where-Object { $_.Role -eq 'DC' }
$client = $vms | Where-Object { $_.Role -eq 'Client' }

# Twee credentials: voor de domeinpromotie de lokale Administrator, daarna de domein-Administrator.
# Beide met het wachtwoord uit $AdminCredential; de gebruikersnaam zetten we zelf, zodat een typfout geen rol speelt.
$localCred  = New-Object System.Management.Automation.PSCredential ('Administrator', $AdminCredential.Password)
$domainCred = New-Object System.Management.Automation.PSCredential ("$netbios\Administrator", $AdminCredential.Password)
$plainPassword = $AdminCredential.GetNetworkCredential().Password

# Welke fasen draaien we? Van -Vanaf (standaard de eerste) tot en met -Tot (standaard de laatste).
$fasen  = @('Vms', 'Start', 'Netwerk', 'Dc', 'Join', 'Klaar')
$vanIdx = if ($Vanaf) { $fasen.IndexOf($Vanaf) } else { 0 }
$totIdx = if ($Tot -eq 'Alles') { $fasen.Count - 1 } else { $fasen.IndexOf($Tot) }
if ($vanIdx -gt $totIdx) {
    throw "-Vanaf $Vanaf komt na -Tot $Tot. Kies een -Tot die later of gelijk is."
}
function Test-Fase {
    param([string]$Naam)
    $i = $fasen.IndexOf($Naam)
    ($i -ge $vanIdx) -and ($i -le $totIdx)
}

# ======================================================================
# Controles vooraf: nog niets aanmaken
# ======================================================================
if (-not (Get-VMSwitch -Name $SwitchName -ErrorAction SilentlyContinue)) {
    throw "Switch '$SwitchName' bestaat niet. Draai eerst 01-Voorbereiding.ps1."
}
if (Test-Fase 'Vms') {
    # Nieuw lab: er mag nog niets bestaan.
    foreach ($vm in $vms) {
        if (Get-VM -Name $vm.Name -ErrorAction SilentlyContinue) {
            throw "Er bestaat al een VM '$($vm.Name)'. Verwijder het lab eerst met: .\03-NieuwLab.ps1 -LabName $LabName -Remove"
        }
    }
    if (Test-Path -Path $labFolder) {
        throw "De map $labFolder bestaat al. Verwijder het lab eerst met: .\03-NieuwLab.ps1 -LabName $LabName -Remove"
    }
    if (-not (Test-Path -Path $templatePath -PathType Leaf)) {
        throw "Het antwoordbestand $templatePath ontbreekt."
    }
}
else {
    # Verder op een bestaand lab: alle VM's moeten bestaan, en draaien als de start-fase overgeslagen wordt.
    foreach ($vm in $vms) {
        $bestaand = Get-VM -Name $vm.Name -ErrorAction SilentlyContinue
        if (-not $bestaand) {
            throw "VM '$($vm.Name)' bestaat niet. Bouw het lab eerst zonder -Vanaf."
        }
        if (-not (Test-Fase 'Start') -and $bestaand.State -ne 'Running') {
            throw "VM '$($vm.Name)' draait niet (status: $($bestaand.State)). Start ze eerst met Start-VM."
        }
    }
}
if ($plainPassword -match '\{\{|\}\}' -or $plainPassword.Length -lt 8) {
    throw 'Het wachtwoord moet minstens 8 tekens hebben en mag geen {{ of }} bevatten.'
}

if (-not $PSCmdlet.ShouldProcess($LabName, "Lab bouwen (fasen $($fasen[$vanIdx]) tot en met $($fasen[$totIdx])): $($vms.Count) VM's, domein $DomainName")) {
    return
}

$totaal = [System.Diagnostics.Stopwatch]::StartNew()
$tijden = [ordered]@{}

# ======================================================================
# Fase 1 + 2: VM's met child-disk en unattend.xml
# ======================================================================
if (Test-Fase 'Vms') {
    $fase    = [System.Diagnostics.Stopwatch]::StartNew()
    $created = @()
    $template = Get-Content -Path $templatePath -Raw

    try {
        New-Item -Path $labFolder -ItemType Directory | Out-Null

        foreach ($vm in $vms) {
            $childPath = Join-Path -Path $labFolder -ChildPath "$($vm.Name).vhdx"
            New-VHD -Path $childPath -ParentPath $BaseImage -Differencing | Out-Null

            # unattend.xml invullen voor deze VM. Het resultaat in een NIEUWE variabele, zodat $template intact blijft.
            # Escape: tekens zoals & < > in het wachtwoord zouden de XML anders kapotmaken.
            $xmlPassword = [System.Security.SecurityElement]::Escape($plainPassword)
            $unattend = $template.Replace('{{ComputerName}}', $vm.Name).Replace('{{AdminPassword}}', $xmlPassword)

            # Child-disk koppelen, het bestand schrijven, en ALTIJD weer loskoppelen (finally).
            $mounted = $false
            try {
                $disk    = Mount-VHD -Path $childPath -Passthru | Get-Disk
                $mounted = $true
                $letter  = ($disk | Get-Partition | Get-Volume |
                            Where-Object FileSystemType -eq 'NTFS' |
                            Sort-Object Size -Descending | Select-Object -First 1).DriveLetter
                if (-not $letter) {
                    throw "Geen Windows-partitie met schijfletter gevonden op $childPath."
                }
                $panther = "${letter}:\Windows\Panther"
                New-Item -Path $panther -ItemType Directory -Force | Out-Null
                Set-Content -Path (Join-Path -Path $panther -ChildPath 'unattend.xml') -Value $unattend -Encoding UTF8
            }
            finally {
                if ($mounted) { Dismount-VHD -Path $childPath }
            }

            New-VM -Name $vm.Name -Generation 2 -VHDPath $childPath -Path $labFolder `
                -SwitchName $SwitchName -MemoryStartupBytes 1GB | Out-Null
            $created += $vm.Name

            # Dynamisch geheugen: starten met 1 GB (genoeg voor Server Core), groeien tot $MemoryGB GB als de VM
            # meer nodig heeft en de host het heeft. Zo kan een lab ook starten op een pc met weinig vrij RAM.
            Set-VMMemory    -VMName $vm.Name -DynamicMemoryEnabled $true -MinimumBytes 512MB `
                -StartupBytes 1GB -MaximumBytes ($MemoryGB * 1GB)
            Set-VMProcessor -VMName $vm.Name -Count 2
            Set-VM          -Name   $vm.Name -AutomaticCheckpointsEnabled $false

            Write-Host "[NIEUW] VM '$($vm.Name)' ($($vm.Role)) met child-disk en unattend.xml." -ForegroundColor Cyan
        }
    }
    catch {
        Write-Host "[FOUT] Lab aanmaken mislukt: $_" -ForegroundColor Red
        foreach ($name in $created) { Remove-VM -Name $name -Force -ErrorAction SilentlyContinue }
        if (Test-Path -Path $labFolder) { Remove-Item -Path $labFolder -Recurse -Force }
        Write-Host '[OPGERUIMD] Halve VM''s en child-disks verwijderd.' -ForegroundColor Yellow
        throw
    }
    $tijden['1-2 VM''s + unattend'] = $fase.Elapsed
}

# Vanaf hier ruimen we bij een fout NIET automatisch op: de VM's blijven staan om te onderzoeken.
# Opruimen kan met -Remove.
try {
    # ==================================================================
    # Fase 3: starten en wachten tot de unattend.xml gewerkt heeft
    # ==================================================================
    if (Test-Fase 'Start') {
        $fase = [System.Diagnostics.Stopwatch]::StartNew()
        # 'Beschikbaar' geheugen (zoals Taakbeheer het toont) = echt vrij + cache die Windows meteen kan vrijgeven.
        # FreePhysicalMemory telt alleen het echt vrije deel en is dus te streng.
        $vrijGB  = [math]::Round((Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes / 1024, 1)
        $nodigGB = 1 * $vms.Count + 0.5    # 1 GB opstartgeheugen per VM + 0,5 GB marge
        if ($vrijGB -lt $nodigGB) {
            throw "Maar $vrijGB GB RAM vrij, $nodigGB GB nodig om te starten. Sluit apps (en 'wsl --shutdown') en probeer opnieuw na: .\03-NieuwLab.ps1 -LabName $LabName -Remove"
        }
        # Een voor een starten: twee eerste opstarts tegelijk belasten de schijf (een trage USB-schijf) en het RAM dubbel.
        foreach ($vm in $vms) {
            Start-VM -Name $vm.Name
            Write-Host "[START] $($vm.Name)" -ForegroundColor Cyan
            # De test controleert meteen of de unattend.xml werkte: klopt de computernaam?
            $naam = $vm.Name
            Wait-LabVm -VMName $vm.Name -Credential $localCred -TimeoutMinutes $TimeoutMinutes `
                -Wat "opgestart met naam $naam" -Test ([scriptblock]::Create("`$env:COMPUTERNAME -eq '$naam'"))
        }
        $tijden['3 Starten'] = $fase.Elapsed
    }

    # ==================================================================
    # Fase 4: vaste IP-adressen
    # ==================================================================
    if (Test-Fase 'Netwerk') {
        $fase = [System.Diagnostics.Stopwatch]::StartNew()
        foreach ($vm in $vms) {
            $ip  = $vm.IP
            # De DC verwijst voor DNS naar zichzelf, de client naar de DC.
            Invoke-Command -VMName $vm.Name -Credential $localCred -ScriptBlock {
                $nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
                if (-not $nic) { throw 'Geen actieve netwerkkaart gevonden.' }
                Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                    Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
                New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $using:ip -PrefixLength 24 | Out-Null
                Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $using:dcIp
            }
            Write-Host "[OK]   $($vm.Name) : IP $ip, DNS $dcIp." -ForegroundColor Green
        }
        $tijden['4 Netwerk'] = $fase.Elapsed
    }

    # ==================================================================
    # Fase 5: domeincontroller
    # ==================================================================
    if (Test-Fase 'Dc') {
        $fase = [System.Diagnostics.Stopwatch]::StartNew()
        Write-Host "[BEZIG] $($dc.Name) : AD DS installeren en forest $DomainName aanmaken (enkele minuten)..." -ForegroundColor Cyan
        Invoke-Command -VMName $dc.Name -Credential $localCred -ScriptBlock {
            Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools | Out-Null
            # Het wachtwoord gaat als tekst mee en wordt IN de VM weer een SecureString (betrouwbaarder dan
            # een SecureString doorgeven via PowerShell Direct).
            $safeModePw = ConvertTo-SecureString -String $using:plainPassword -AsPlainText -Force
            # -NoRebootOnCompletion: wij herstarten zelf, zodat de verbinding niet halverwege wegvalt.
            Install-ADDSForest -DomainName $using:DomainName -DomainNetbiosName $using:netbios `
                -SafeModeAdministratorPassword $safeModePw -InstallDns `
                -NoRebootOnCompletion -Force -WarningAction SilentlyContinue | Out-Null
            # Netjes herstarten vanuit Windows zelf (Restart-VM zou een harde reset geven).
            shutdown.exe /r /t 5 /f | Out-Null
        }
        # Even wachten, zodat we niet nog de oude sessie van voor de herstart te pakken krijgen.
        Start-Sleep -Seconds 30
        # Na de herstart is de lokale Administrator een domeinaccount. AD is pas klaar als Get-ADDomain antwoordt.
        Wait-LabVm -VMName $dc.Name -Credential $domainCred -TimeoutMinutes $TimeoutMinutes `
            -Wat "domein $DomainName antwoordt" -Test { [bool](Get-ADDomain -ErrorAction Stop) }
        $tijden['5 Domeincontroller'] = $fase.Elapsed
    }

    # ==================================================================
    # Fase 6: client in het domein
    # ==================================================================
    if (Test-Fase 'Join') {
        $fase = [System.Diagnostics.Stopwatch]::StartNew()
        Invoke-Command -VMName $client.Name -Credential $localCred -ScriptBlock {
            $pw   = ConvertTo-SecureString -String $using:plainPassword -AsPlainText -Force
            $nb   = $using:netbios
            $cred = New-Object System.Management.Automation.PSCredential ("$nb\Administrator", $pw)
            Add-Computer -DomainName $using:DomainName -Credential $cred -Force -WarningAction SilentlyContinue
            shutdown.exe /r /t 5 /f | Out-Null
        }
        Start-Sleep -Seconds 30
        Wait-LabVm -VMName $client.Name -Credential $domainCred -TimeoutMinutes $TimeoutMinutes `
            -Wat "lid van $DomainName" -Test { (Get-CimInstance -ClassName Win32_ComputerSystem).PartOfDomain }
        # Dubbele controle vanaf de DC: bestaat het computeraccount in AD?
        $clientName = $client.Name
        $inAd = Invoke-Command -VMName $dc.Name -Credential $domainCred -ScriptBlock {
            # Get-ADComputer -Identity gooit een fout als het account niet bestaat, ook met SilentlyContinue.
            try   { [bool](Get-ADComputer -Identity $using:clientName) }
            catch { $false }
        }
        if (-not $inAd) { throw "$clientName staat niet in Active Directory." }
        Write-Host "[OK]   $clientName staat in Active Directory." -ForegroundColor Green
        $tijden['6 Domain join'] = $fase.Elapsed
    }

    # ==================================================================
    # Fase 7: checkpoint 'Clean'
    # ==================================================================
    if (Test-Fase 'Klaar') {
        $fase = [System.Diagnostics.Stopwatch]::StartNew()
        foreach ($vm in $vms) {
            Checkpoint-VM -Name $vm.Name -SnapshotName 'Clean'
            Write-Host "[OK]   $($vm.Name) : checkpoint 'Clean'." -ForegroundColor Green
        }
        $tijden['7 Checkpoint'] = $fase.Elapsed
    }
}
catch {
    Write-Host "[FOUT] $_" -ForegroundColor Red
    Write-Host "       De VM's blijven staan om te onderzoeken. Opruimen: .\03-NieuwLab.ps1 -LabName $LabName -Remove" -ForegroundColor Yellow
    throw
}

# ======================================================================
# Samenvatting
# ======================================================================
$totaal.Stop()
if (Test-Fase 'Klaar') {
    Write-Host "`n[KLAAR] Lab '$LabName' staat klaar: domein $DomainName, DC $dcIp, client $($client.IP)." -ForegroundColor Green
}
else {
    Write-Host "`n[STOP] Gestopt na fase $($fasen[$totIdx]) (-Tot $Tot). Verder met: .\03-NieuwLab.ps1 -LabName $LabName -Vanaf $($fasen[$totIdx + 1])" -ForegroundColor Yellow
}
$tijden.GetEnumerator() | ForEach-Object {
    [pscustomobject]@{ Fase = $_.Key; Duur = '{0:mm\:ss}' -f $_.Value }
} | Format-Table -AutoSize
Write-Host ("Totaal: {0:mm\:ss}" -f $totaal.Elapsed) -ForegroundColor Green
