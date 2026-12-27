#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prototype eerste foutscenario: ontbrekend DNS-record. Fout injecteren, nakijken, (demo-)oplossen, resetten.

.DESCRIPTION
    Wegwerpscript om het principe van FixLab te tonen op een draaiend lab van 03-NieuwLab.ps1.
    Scenario: een server "hoort" bereikbaar te zijn onder een naam in het domein (bv. web.lab.local -> 10.10.10.50),
    maar het DNS-record ontbreekt. De student moet dat oplossen.

    Variatie via een seed: welk record ontbreekt (web, intranet of files) hangt af van -Seed.
    Dezelfde seed geeft altijd hetzelfde record (reproduceerbaar), een andere seed meestal een ander.

    De check test het RESULTAAT vanaf de client (lost de naam op naar het juiste IP?), niet hoe de student
    het oploste. Een A-record of een CNAME naar een naam met hetzelfde IP keurt hij dus allebei goed.

    Acties:
      Inject : zorgt dat het record ontbreekt (de fout)
      Check  : kijkt vanaf de client of de naam juist oplost
      Fix    : lost de fout op zoals een student zou doen (alleen voor de demo)
      Reset  : zet beide VM's terug naar de checkpoint 'Clean'

.PARAMETER Actie
    Inject, Check, Fix of Reset.

.PARAMETER AdminCredential
    Gebruiker 'Administrator' en het labwachtwoord (hetzelfde als bij 03-NieuwLab.ps1).

.PARAMETER Seed
    Getal dat bepaalt welke variant (welk record) gekozen wordt.

.PARAMETER LabName
    Naam van het lab.

.PARAMETER DomainName
    Domeinnaam van het lab.

.EXAMPLE
    .\04-Scenario-DNS.ps1 -Actie Inject -Seed 42
    .\04-Scenario-DNS.ps1 -Actie Check  -Seed 42     # MISLUKT: de fout zit erin
    .\04-Scenario-DNS.ps1 -Actie Fix    -Seed 42
    .\04-Scenario-DNS.ps1 -Actie Check  -Seed 42     # GESLAAGD
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Inject', 'Check', 'Fix', 'Reset')]
    [string]$Actie,

    [Parameter(Mandatory)]
    [pscredential]$AdminCredential,

    [ValidateRange(0, 2147483647)]
    [int]$Seed = 1,

    [ValidatePattern('^[A-Za-z0-9]{1,8}$')]
    [string]$LabName = 'Lab01',

    [ValidatePattern('^[a-z0-9-]{1,15}\.[a-z]{2,}$')]
    [string]$DomainName = 'lab.local'
)

$ErrorActionPreference = 'Stop'

$dcName     = "$LabName-DC01"
$clientName = "$LabName-CL01"
$dcIp       = '10.10.10.10'
$netbios    = ($DomainName.Split('.')[0]).ToUpper()
$domainCred = New-Object System.Management.Automation.PSCredential ("$netbios\Administrator", $AdminCredential.Password)

# ---------- Variant kiezen met de seed ----------
$varianten = @(
    @{ Naam = 'web';      IP = '10.10.10.50' }
    @{ Naam = 'intranet'; IP = '10.10.10.51' }
    @{ Naam = 'files';    IP = '10.10.10.52' }
)
# Get-Random met -SetSeed: dezelfde seed geeft altijd dezelfde keuze.
$variant = Get-Random -InputObject $varianten -SetSeed $Seed
$recordNaam = $variant.Naam
$recordIp   = $variant.IP
$fqdn       = "$recordNaam.$DomainName"
Write-Host "[SCENARIO] Ontbrekend DNS-record - seed $Seed -> variant '$fqdn' hoort naar $($variant.IP) te wijzen." -ForegroundColor Cyan

# ---------- Controles vooraf ----------
foreach ($name in $dcName, $clientName) {
    $vm = Get-VM -Name $name -ErrorAction SilentlyContinue
    if (-not $vm) { throw "VM '$name' bestaat niet. Bouw eerst een lab met 03-NieuwLab.ps1." }
    if ($Actie -ne 'Reset' -and $vm.State -ne 'Running') { throw "VM '$name' draait niet (status: $($vm.State))." }
}

switch ($Actie) {

    'Inject' {
        if ($PSCmdlet.ShouldProcess($dcName, "DNS-record $fqdn verwijderen (fout injecteren)")) {
            Invoke-Command -VMName $dcName -Credential $domainCred -ScriptBlock {
                $zone = $using:DomainName
                $naam = $using:recordNaam
                # Idempotent: als het record al ontbreekt, verandert er niets.
                Get-DnsServerResourceRecord -ZoneName $zone -Name $naam -ErrorAction SilentlyContinue |
                    Remove-DnsServerResourceRecord -ZoneName $zone -Force
            }
            Write-Host "[FOUT INGESTOKEN] $fqdn bestaat niet meer in DNS op $dcName." -ForegroundColor Yellow
        }
    }

    'Check' {
        # Vanaf de CLIENT testen: zo test je wat een gebruiker ervaart, niet de configuratie op de server.
        $result = Invoke-Command -VMName $clientName -Credential $domainCred -ScriptBlock {
            Clear-DnsClientCache
            try {
                $antwoord = Resolve-DnsName -Name $using:fqdn -Server $using:dcIp -DnsOnly -ErrorAction Stop
                $ips = @($antwoord | Where-Object { $_.Type -eq 'A' } | ForEach-Object { $_.IPAddress })
                [pscustomobject]@{ Opgelost = $true; IPs = ($ips -join ', ') }
            }
            catch {
                [pscustomobject]@{ Opgelost = $false; IPs = '' }
            }
        }
        $geslaagd = $result.Opgelost -and (($result.IPs -split ', ') -contains $recordIp)
        if ($geslaagd) {
            Write-Host "[CHECK GESLAAGD] $fqdn lost op naar $($result.IPs) vanaf $clientName." -ForegroundColor Green
        }
        elseif ($result.Opgelost) {
            Write-Host "[CHECK MISLUKT] $fqdn lost op naar $($result.IPs), maar dat moet $($variant.IP) zijn." -ForegroundColor Red
        }
        else {
            Write-Host "[CHECK MISLUKT] $fqdn lost niet op vanaf $clientName." -ForegroundColor Red
        }
        # Ook als object teruggeven, zodat Test-FixLab dit later kan verzamelen in een rapport.
        [pscustomobject]@{ Scenario = 'DNS-record'; Variant = $fqdn; Seed = $Seed; Geslaagd = $geslaagd }
    }

    'Fix' {
        if ($PSCmdlet.ShouldProcess($dcName, "DNS-record $fqdn -> $($variant.IP) toevoegen (demo-oplossing)")) {
            Invoke-Command -VMName $dcName -Credential $domainCred -ScriptBlock {
                $zone = $using:DomainName
                $naam = $using:recordNaam
                if (-not (Get-DnsServerResourceRecord -ZoneName $zone -Name $naam -ErrorAction SilentlyContinue)) {
                    Add-DnsServerResourceRecordA -ZoneName $zone -Name $naam -IPv4Address $using:recordIp
                }
            }
            Write-Host "[OPGELOST] A-record $fqdn -> $($variant.IP) toegevoegd op $dcName." -ForegroundColor Green
        }
    }

    'Reset' {
        if ($PSCmdlet.ShouldProcess("$dcName, $clientName", "Terugzetten naar checkpoint 'Clean'")) {
            foreach ($name in $dcName, $clientName) {
                Restore-VMCheckpoint -VMName $name -Name 'Clean' -Confirm:$false
                if ((Get-VM -Name $name).State -ne 'Running') { Start-VM -Name $name }
                Write-Host "[RESET] $name terug naar 'Clean'." -ForegroundColor Green
            }
        }
    }
}
