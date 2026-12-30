# Design – FixLab

Eerste versie. Hier staan de ontwerpkeuzes met hun reden. Details en bewijs staan in `docs/onderzoek.md`.

## 1. Architectuur in het kort

```
Host (pc van de student, Hyper-V)
├── D:\FixLab\Base\server-base.vhdx     basisimage, gesysprept, alleen-lezen   (0.5.0)
└── D:\FixLab\Labs\<LabName>\
    ├── <Lab>-DC01.vhdx  ─┐ differencing disks op het basisimage            (0.6.4)
    └── <Lab>-CL01.vhdx  ─┘
          │
          ├── unattend.xml vóór de eerste start: naam, wachtwoord, geen welkomstvragen   (0.6.5)
          ├── PowerShell Direct (Invoke-Command -VMName): alle configuratie            (0.7.0)
          └── Private switch FixLab-Private, vaste IP's 10.10.10.0/24, domein lab.local

Docent-pc  ──WinRM──►  host van elke student  ──PowerShell Direct──►  lab-VM's   (centraal nakijken, nog te bouwen)
```

**Flow van een oefening:** `New-FixLab` (lab bouwen) → `Invoke-FixLabFault` (fouten injecteren via de seed) → student lost op → `Test-FixLab` (resultaat nakijken) → rapport. Reset via de checkpoint `Clean`.

## 2. Keuzes en waarom

| Keuze | Alternatieven | Waarom deze keuze | Log |
|---|---|---|---|
| **Eigen aanpak** met differencing disks + PowerShell Direct | AutomatedLab, Lability | Ik begrijp en controleer elke stap; geen extra afhankelijkheden; VM's in ongeveer 10 s, domein in ongeveer 23 min | 0.6.4, 0.7.0 |
| **Labs op de pc van elke student** | Alle labs op één host | Een lab vraagt 2,5 tot 4 GB RAM; twintig labs op één host vraagt een zware server. PowerShell Direct werkt alleen op de eigen host, daarom kijkt de docent na via WinRM | 0.2.0 |
| **Client = Windows Server** (Windows 11 als extra) | Windows 11-client | Lichter (geen TPM, minder RAM), alle MVP-scenario's werken evengoed, minder risico (crash 0x154 bij Windows 11) | 0.6.1, 0.5.4 |
| **Server Core** | Desktop Experience | Kleiner image (9,1 GB), minder RAM; alles gebeurt toch via PowerShell | 0.5.0 |
| **Private switch** | External, Internal | De DHCP-server van een lab mag nooit het echte netwerk bereiken | 0.3.0 |
| **Vaste IP's** | DHCP | De Private switch heeft geen DHCP tot de DC er een levert | 0.7.0 |
| **unattend.xml vóór de eerste start** | Welkomstfase met de hand | Een lab moet zonder handwerk opstarten | 0.6.5 |
| **Dynamisch geheugen**, start 1 GB, max 2 GB | Vast 2 GB | Een lab start ook op een pc met weinig vrij RAM | 0.6.6 |
| **Expliciete paden** in de code | Standaardmappen van Hyper-V wijzigen | Een tool hoort de globale instellingen van iemands Hyper-V niet te veranderen | 0.3.3 |
| **Paden uit configuratie of parameters** | Vaste paden | FixLab moet werken met of zonder externe schijf | 0.2.2 |

## 3. Vergelijking van tools

| Tool | Hands-on getest? | Sterk | Zwak | Behouden? |
|---|---|---|---|---|
| AutomatedLab | [invullen: wat precies getest] | Volwassen, veel rollen | Geen foutinjectie, beoordeling of groepen; grote afhankelijkheid | Nee, wel inspiratie |
| Lability | [invullen] | DSC-gebaseerd | Beperkt onderhouden (laatste release 0.26.0, april 2025, na te kijken) | Nee |
| Eigen aanpak | Ja (0.4.2 – 0.7.0) | Volledige controle, snel, licht | Zelf te onderhouden | **Ja** |

## 4. Het creatieve deel: fouten met een seed

- **Pool van 8 scenario's**, elk een eigen map (plug-in) met definitie, inject-script en check.
- **Seed per student:** bepaalt welke scenario's een student krijgt, en welke variant binnen elk scenario (welk record, welke gebruiker, welke poort). Dezelfde seed geeft altijd hetzelfde resultaat (reproduceerbaar), twee studenten krijgen meestal iets anders (niet kopieerbaar).
- **Checks testen het resultaat**, niet één oplossing. Voorbeeld (prototype `04-Scenario-DNS.ps1`): de check kijkt vanaf de client of `web.lab.local` naar het juiste IP oplost. Een A-record of een CNAME keurt hij allebei goed.

## 5. Remoting

| Methode | Waarvoor | Zwakte |
|---|---|---|
| PowerShell Direct (`-VMName`) | Lab opzetten en configureren | Werkt alleen op de host waar de VM's draaien |
| WinRM | Docent kijkt centraal na op de host van elke student (goedgekeurd door de docent, 0.10.0) | Vraagt instellingen (TrustedHosts of Kerberos, firewall) en adminrechten op de host; nog te testen met een tweede VM als host (stap 8) |
| SSH | Alternatief voor WinRM | Nog te testen (stap 8) |

## 6. Nog open
- WinRM en SSH testen met een tweede VM als host (stap 8), en de nodige rechten en credentials van de docent bevestigen in de README.
- Waarom de client één keer het wachtwoord weigerde (0.6.8).
- Hands-on resultaten van AutomatedLab en Lability invullen.
