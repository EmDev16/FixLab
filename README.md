# FixLab

FixLab is een PowerShell-module die in Hyper-V een klein Windows-lab bouwt (een domeincontroller en een client), er realistische fouten in steekt en daarna automatisch nakijkt of ze opgelost zijn. Elke student krijgt via een seed een eigen set fouten. In groepsmodus kijkt de docent alle labs centraal na.

Werkstuk System Automation & Scripting (Erasmushogeschool Brussel) – Emmanuel Sabu.

> **Status: in ontwikkeling, nog geen MVP.** Het lab bouwen en het eerste foutscenario werken als prototype (`prototypes/`). De omzetting naar de module is bezig. Zie [Stand van zaken](#stand-van-zaken).

---

## Vereisten

| Wat | Waarom |
|---|---|
| Windows 10/11 **Pro, Education of Enterprise** | Hyper-V bestaat niet op Windows Home |
| **Hyper-V** aan (Windows-onderdelen) | De labs draaien als Hyper-V-VM's |
| PowerShell **5.1** of **7.x**, als **administrator** | Hyper-V-cmdlets vragen adminrechten |
| **Pester 5 of hoger** (alleen voor de tests) | `Install-Module Pester -Scope CurrentUser -Force -SkipPublisherCheck` |
| Minstens **2,5 GB vrij RAM** per lab | Elke VM start met 1 GB en groeit dynamisch tot 2 GB |
| Ongeveer **30 GB** vrije schijfruimte op een **NTFS**-schijf | Basisimages (ongeveer 9 GB voor de server) plus de differencing disks van de labs |
| ISO van **Windows Server 2025** (Evaluation) | Voor het basisimage, gratis via het Microsoft Evaluation Center |

Controleer je pc met de preflight (zie [Snel starten](#snel-starten)).

## Mappenstructuur

```
FixLab/
├── FixLab.psd1              modulemanifest
├── FixLab.psm1              laadt alle functies uit Private/ en Public/
├── FixLab.config.psd1       standaardinstellingen (paden, switch, domein, RAM)
├── Public/                  functies voor de gebruiker (nog leeg: New-FixLab, Test-FixLab, ...)
├── Private/                 interne functies
│   ├── Write-FixLabLog.ps1          logging met faillog en rotatie
│   ├── Get-FixLabConfig.ps1         instellingen inlezen en controleren
│   └── Test-FixLabPrerequisite.ps1  preflight: admin, Hyper-V, basisimage, schijf, RAM, switch
├── Scenarios/               een map per foutscenario (plug-ins, in opbouw)
├── Tests/                   Pester unit tests
├── prototypes/              werkende scripts die naar de module omgezet worden
└── docs/
    ├── onderzoek.md         onderzoekslogboek met versienummers
    ├── design.md            ontwerpkeuzes en architectuur
    ├── analyse.md           SWOT
    └── studiegids.md        mijn eigen studiegids
```

## Snel starten

Alle commando's in een PowerShell-venster **als administrator**, vanuit de map `FixLab`.

> **De paden hieronder zijn voorbeelden.** `C:\ISOs` en `D:\FixLab` zijn de mappen van mijn eigen setup. Vervang ze door je eigen mappen, en zet dezelfde paden in je configuratie (zie [Configuratie](#configuratie)).

**1. Controleer je pc**
```powershell
. .\Private\Get-FixLabConfig.ps1
. .\Private\Test-FixLabPrerequisite.ps1
Test-FixLabPrerequisite | Format-Table -AutoSize
```
Elke controle die faalt, zegt wat je moet doen.

**2. Voorbereiding en basisimage** (eenmalig, prototypes)

Zet eerst je eigen paden in variabelen:
```powershell
$iso  = 'C:\ISOs\<naam-van-je-Windows-Server-ISO>.iso'   # aanpassen
$base = 'D:\FixLab\Base'                                  # aanpassen
```

a. Controleer je pc en maak de basismap en de Private switch:
```powershell
.\prototypes\01-Voorbereiding.ps1 -IsoFolder (Split-Path $iso) -BasePath $base
```

b. Maak de VM voor het basisimage:
```powershell
.\prototypes\02-BasisImage.ps1 -Name 'FixLab-ServerBase' -IsoPath $iso -VhdPath "$base\server-base.vhdx"
```

c. **Met de hand, in de VM:** installeer Windows Server (Core), en voer daarna uit:
```
sysprep /generalize /oobe /shutdown
```
Dit duurt ongeveer 30 minuten. Wacht tot de VM vanzelf uitgaat.

d. Rond pas daarna het basisimage af:
```powershell
.\prototypes\02-BasisImage.ps1 -Name 'FixLab-ServerBase' -Finalize
```

> **Plak b en d niet in één keer.** Tussen de twee zit de installatie van Windows.

**3. Een lab bouwen** (DC + client, ongeveer 25 tot 45 minuten)
```powershell
.\prototypes\03-NieuwLab.ps1 -LabName Lab01 -AdminCredential (Get-Credential Administrator)
```
Stopt het script halverwege (bv. een timeout bij de eerste opstart), dan kan je verdergaan met `-Vanaf Netwerk` (of `Dc`, `Join`, `Klaar`).

**4. Een fout oefenen** (DNS-scenario)
```powershell
$cred = Get-Credential Administrator
.\prototypes\04-Scenario-DNS.ps1 -Actie Inject -Seed 42 -AdminCredential $cred   # fout insteken
.\prototypes\04-Scenario-DNS.ps1 -Actie Check  -Seed 42 -AdminCredential $cred   # MISLUKT
# ... de fout oplossen in het lab ...
.\prototypes\04-Scenario-DNS.ps1 -Actie Check  -Seed 42 -AdminCredential $cred   # GESLAAGD
.\prototypes\04-Scenario-DNS.ps1 -Actie Reset  -AdminCredential $cred            # terug naar checkpoint Clean
```

**5. Een lab verwijderen**
```powershell
.\prototypes\03-NieuwLab.ps1 -LabName Lab01 -Remove
```

Wil je eerst zien wat een script zou doen, zonder iets te wijzigen? Voeg `-WhatIf` toe.

## Configuratie

De standaardwaarden staan in `FixLab.config.psd1`. Pas dat bestand niet aan: zet je eigen waarden in `%LOCALAPPDATA%\FixLab\config.psd1`, met alleen de sleutels die je wilt wijzigen:

```powershell
@{
    BasePath        = 'E:\FixLab'
    ServerBaseImage = 'E:\FixLab\Base\server-base.vhdx'
    LabPath         = 'E:\FixLab\Labs'
}
```

Een onbekende sleutel (een tikfout) of een ongeldige waarde geeft meteen een duidelijke fout. Wachtwoorden staan nooit in de configuratie: die vraagt FixLab altijd met `Get-Credential`.

## Tests

```powershell
Invoke-Pester -Path .\Tests -Output Detailed
```
Op dit moment: 27 unit tests voor de logging, de configuratie en de preflight. Systeemcalls (Hyper-V, RAM, schijf) zijn gemockt, zodat de tests ook zonder Hyper-V of adminrechten draaien.

## Groepsmodus: wat de docent nodig heeft

*In opbouw: wordt bevestigd zodra het nakijken via WinRM getest is.*

De labs draaien op de pc van elke student. De docent kijkt centraal na via **WinRM** naar de pc van elke student, en van daaruit via **PowerShell Direct** naar de lab-VM's.

Daarvoor is nodig:
- **Op de pc van de student:** WinRM aan (`Enable-PSRemoting -Force`, als administrator), en TCP-poort 5985 open in de firewall voor het netwerk waarop de docent zit.
- **Account van de docent:** lid van de groep **Administrators** op de pc van de student. Dat is nodig omdat PowerShell Direct naar de VM's adminrechten op die host vraagt.
- **Authenticatie:**
  - Zitten beide pc's in hetzelfde domein, dan gebeurt dat via Kerberos, zonder extra instellingen.
  - Anders vraagt het NTLM met de pc's van de studenten in `TrustedHosts` op de docent-pc (`Set-Item WSMan:\localhost\Client\TrustedHosts`), of beter HTTPS (poort 5986).
- **Credentials van het lab:** de docent heeft ook het admin-wachtwoord van de lab-VM's nodig om erin te kunnen nakijken. FixLab vraagt dat met `Get-Credential` en bewaart het nergens in platte tekst.

## Beperkingen

- **Evaluatieversies:** Windows Server 2025 Evaluation werkt 180 dagen (het basisimage verloopt rond juni 2027) en vraagt online activatie binnen ongeveer 10 dagen. De labs zitten op een Private switch zonder internet, dus ze worden niet geactiveerd. Na die periode kan Windows meldingen geven of zichzelf afsluiten (na te kijken). Een lab is bedoeld voor kort gebruik en wordt in minuten opnieuw gemaakt uit het basisimage.
- **Alleen Hyper-V:** geen Windows Home, geen macOS of Linux, en geen VirtualBox of VMware.
- **De eerste opstart van een VM is traag** (10 tot 20 minuten of meer, vooral op een externe USB-schijf). Een volledig lab bouwen duurt daarom ongeveer 25 tot 45 minuten.
- **Bekend probleem:** de client weigerde één keer het wachtwoord uit `unattend.xml`. De oorzaak wordt onderzocht (`docs/onderzoek.md`, 0.6.8).
- **Externe USB-schijf:** kan wegvallen door energiebesparing. Zet de USB-energiebesparing uit, en zet de VM's af vóór je de schijf loskoppelt.

## Stand van zaken

| MVP-onderdeel | Status |
|---|---|
| Lab bouwen (DC + client, domein, checkpoint) | Werkt als prototype, omzetting naar `New-FixLab` bezig |
| Foutscenario's (8 in de pool) | 1 werkt als prototype (ontbrekend DNS-record) |
| Scenario's als plug-in | In opbouw |
| Groepsmodus (CSV, seed per student, centraal nakijken) | Nog niet |
| `Test-FixLab` met Pester, rapport als CSV | Check werkt in het prototype, Pester en rapport nog niet |
| Unit tests | 27 tests, slagen |
| Logging, configuratie, preflight | Klaar (`Private/`) |
| `-WhatIf`, `Remove-FixLab` | In het prototype |

## Documentatie

- [`docs/onderzoek.md`](docs/onderzoek.md): wat ik onderzocht, probeerde, wat werkte en wat niet, met versienummers.
- [`docs/design.md`](docs/design.md): ontwerpkeuzes en waarom.
- [`docs/analyse.md`](docs/analyse.md): SWOT.

## AI-gebruik

Ik gebruik Claude (Anthropic) als coach: om te brainstormen, voor mijn planning, om mijn eigen code na te kijken, om fouten te zoeken, en om code te helpen schrijven. Alles is door mij getest. Per versie staat in `docs/onderzoek.md` waar en hoe ik AI gebruikte.
