# Onderzoekslogboek – FixLab

Hier houd ik bij wat ik onderzoek, wat ik doe, wat werkte, wat niet werkte en wat ik ervan leerde.

## Hoe ik versies nummer
Elke stap en elke opmerking in dit logboek krijgt een versienummer `X.Y.Z` in plaats van een datum, omdat ik op één dag vaak meerdere dingen doe:
- **Z (0.0.1) – kleine verandering:** een kleine vondst, een fix, een aanpassing.
- **Y (0.1.0) – middelgrote verandering:** een nieuw onderdeel, een afgewerkte stap, een belangrijke keuze.
- **X (1.0.0) – grote verandering:** een mijlpaal. **1.0.0 = het MVP werkt.**

Bij bronnen noteer ik de versie waarin ik ze raadpleegde. De datum geraadpleegd houd ik daar ook bij, omdat mijn bronstijl (en correct refereren) die vraagt.
Bronstijl: titel – link – versie – datum geraadpleegd – wat ik leerde.


## 0.0.1 – Opdracht en rubric
- **Bron:** opdrachttekst en rubric "Werkstuk – voorstel eindproduct" (Canvas).
- **Wat ik leerde:**
  - Het MVP moet echt werken, anders is een voldoende onmogelijk.
  - Elk van de 8 rubriccriteria moet ik in het voorstel argumenteren.
  - Strafpunten: fout refereren (-50), ondermaatse documentatie (-50), MVP niet af (-50), vibecoding (-50).
  - Pester hoort bij Testing, en het voorstel moet kort zijn (twee pagina's).

## 0.0.2 – Voorbeeldprojecten van vorige jaren
- **Bron:** "Inspiratie voor werkstukken" (Canvas): NSTS, dblite, AutoSecure-VPN, Pi-DNStack, Network Health Monitoring, Hyper-V Manager Dashboard, Backup Tool.
- **Wat ik leerde:**
  - Mijn idee mag niet lijken op een bestaand project.
  - Het Hyper-V Manager Dashboard (Kevin B Jones) beheert VM's (aanmaken, bewerken, verwijderen, metrics). FixLab gebruikt VM's alleen als decor en draait om fouten injecteren en beoordelen, dus het overlapt niet.
  - Sterke projecten hebben een modulaire opbouw, een duidelijke doelgroep en documentatie.

## 0.0.3 – Lesnotities System Automation & Scripting
- **Bron:** lesnotities "System Automation & Scripting" (bestand uit de les).
- **Wat ik leerde en toepas:**
  - `-WhatIf` (dry run) hoort in het MVP.
  - Een eigen logfunctie met timestamp, niveau, data en bericht, plus een apart faillog (zit in het MVP).
  - Logbestanden splitsen boven een bepaalde grootte, en geen transcript-logging (te veel).
  - Remoting: verschil tussen WinRM en SSH, `New-PSSession` altijd opruimen, `Invoke-Command` voor scriptblocks.
  - Uitvoer onderdrukken met `Out-Null`, comment-based help, strikte types en validatie.
  - CSV met `;` voor een Belgische Excel, en `#Requires` bovenaan.

## 0.1.0 – Voorstel v1 en feedback
- **Feedback docent:** "Incompleet", maar origineel, met meerwaarde tegenover AutomatedLab. Gevraagd: groepsmodus en Pester in het MVP, meer dan 4 scenario's met een modulaire opbouw, en Opportunities in de SWOT.

## 0.2.0 – Voorstel v2 goedgekeurd
- **Feedback docent:** goedgekeurd. Nog na te denken over: waar de labs in groepsmodus draaien (één host of de pc van elke student), want PowerShell Direct werkt alleen op dezelfde host. En de labs parallel nakijken.
- **Keuze die hieruit volgt:** de labs draaien op de pc van elke student. PowerShell Direct gebruik ik alleen om het lab op te zetten, het centraal nakijken gebeurt via WinRM naar elke studenthost. (Reden en afweging komen in `docs/design.md`.)

## 0.2.1 – Eigen hardware gemeten
- **Gemeten:** 16 GB RAM (15,4 GB bruikbaar), opslag 477 GB waarvan ongeveer 10 GB vrij.
- **Conclusie:** RAM volstaat voor één lab, schijfruimte niet. Ik moet minstens 60–70 GB vrijmaken of een externe schijf gebruiken.

## 0.2.2 – Externe schijf gekozen
- **Wat:** na opruimen was er 30 GB vrij op C:, nog altijd te weinig. Daarom gebruik ik een externe schijf **D:** (TOSHIBA EXTERNAL_USB, NTFS, 435 GB vrij, geleend van mijn moeder) voor alle grote bestanden: `D:\FixLab\Base` (basisimages), `D:\FixLab\VHD` en `D:\FixLab\VMs`. De ISO's blijven op C: in `C:\ISOs`.
- **Waarom NTFS belangrijk is:** Hyper-V bewaart VHDX-bestanden alleen op NTFS of ReFS, niet op exFAT of FAT32. Deze controle zat tijdelijk in mijn voorbereidingsscript, maar staat niet meer in de huidige versie (een oudere versie van het bestand werd opgeslagen). Ze komt terug in de preflight van FixLab (stap 12).
- **Gevolg voor FixLab:** het pad naar de labbestanden mag nergens vast in de code staan. Het komt uit de configuratie (`.psd1`) of een parameter, zodat FixLab ook werkt op een pc zonder externe schijf.

## 0.3.0 – Voorbereidingsscript en Private switch
- **Script:** `prototypes/01-Voorbereiding.ps1` (prototype). Controleert Hyper-V, de ISO's en de vrije ruimte, en maakt de basismap en de Private switch aan.
- **Resultaat:** Hyper-V staat aan, 2 ISO's gevonden in `C:\ISOs`, 435,1 GB vrij op D:, basismap `D:\FixLab\Base` aangemaakt, switch `FixLab-Private` bestond al en is Private. `-WhatIf` toonde eerst correct wat er aangemaakt zou worden, zonder iets te wijzigen.

## 0.3.1 – Foute Server-ISO ontdekt
- **Probleem:** `20348.1.210507-1500.fe_release_amd64fre_SERVER_LOF_PACKAGES_OEM.iso` is geen installatie-ISO maar een "Languages and Optional Features"-ISO (taalpakketten en extra onderdelen) van Windows Server 2022.
- **Hoe ik het ontdekte:** de ISO gemount en `Test-Path <letter>:\sources\install.wim` uitgevoerd: `False`, dus er staat geen Windows-installatie op.
- **Wat ik leerde:** een ISO-bestandsnaam kan misleiden. Een controle op `sources\install.wim` is een goede preflight-check voor FixLab (stap 12).

## 0.3.2 – Juiste Server-ISO gedownload en gecontroleerd
- **Waar:** Microsoft Evaluation Center (zie bronnen). Let op: die pagina heeft twee downloadlinks. "Download the ISO" onder *Get started for free* is de juiste; "Download this ISO" in de inleiding is opnieuw de taal-ISO.
- **Nieuwe Server-ISO:** `26100.32230.260111-0550.lt_release_svc_refresh_SERVER_EVAL_x64FRE_en-us.iso` (8,15 GB), Windows Server 2025 Evaluation. Dezelfde test gaf `True`. De foute ISO heb ik verwijderd.
- **Client-ISO:** `26300.9457.260913-1737.26h2_ge_release_svc_refresh_CLIENTENTERPRISEEVAL_OEMRET_x64FRE_en-us.iso`, Windows 11 Enterprise Evaluation. Bruikbaar.

## 0.3.3 – Standaardmappen van Hyper-V
- **Wat ik deed:** met de hand `Set-VMHost -VirtualHardDiskPath 'D:\FixLab\VHD' -VirtualMachinePath 'D:\FixLab\VMs'`, gecontroleerd met `Get-VMHost`.
- **Waarom met de hand en niet in het script:** dit is een globale instelling van Hyper-V op de hele pc. Een tool zoals FixLab hoort de instellingen van iemands Hyper-V niet te wijzigen, maar geeft zelf expliciete paden mee aan `New-VM` en `New-VHD`.

## 0.4.0 – Moduleskelet
- **Wat:** `FixLab.psd1` (modulemanifest) en `FixLab.psm1` (laadt alle functies uit `Private/` en `Public/`).
- **Keuzes:**
  - `FunctionsToExport` is een expliciete lijst, geen `'*'` (best practice: sneller laden en duidelijk wat publiek is). Elke nieuwe publieke functie moet ik daar toevoegen.
  - De Hyper-V-module staat niet in `RequiredModules`: anders faalt `Import-Module` zonder duidelijke uitleg. De preflight controleert dat en geeft een duidelijke melding.
- **Resultaat:** `Import-Module .\FixLab.psd1 -Force -Verbose` laadt zonder fouten (exporteert nog niets, dat klopt).

## 0.4.1 – Tikfout in `.gitignore` hersteld
- **Wat:** er stond `*.vdhdx` in plaats van `*.vhdx`, en `*.avhd` toegevoegd.
- **Let op:** het patroon `*credential*` in `.gitignore` negeert elk bestand met "credential" in de naam. Als ik ooit `Get-FixLabCredential.ps1` maak, moet ik die regel aanpassen.

## 0.4.2 – Basisimage-script
- **Script:** `prototypes/02-BasisImage.ps1`, in twee fasen:
  - **Fase 1:** controleert of de ISO een installatie-ISO is, maakt een Gen2-VM met een nieuwe VHDX op de Private switch, zet automatische checkpoints uit, zet met `-Tpm` een virtuele TPM aan (nodig voor Windows 11), start de VM. Mislukt iets halverwege, dan ruimt het de halve VM en VHDX weer op.
  - **Fase 2 (`-Finalize`):** controleert dat de VM uit staat, verwijdert de VM (de VHDX blijft) en zet de VHDX op alleen-lezen.
- **Waarom automatische checkpoints uit:** anders maakt Hyper-V bij het starten een `.avhdx` naast de VHDX, en wordt het basisimage een ketting van bestanden in plaats van één bestand.

## 0.4.3 – Poging 1: de externe schijf viel weg tijdens de installatie
- **Wat er gebeurde:** tijdens de installatie viel alles uit. In het System-eventlog: `Ntfs 50` ("Delayed Write Failed" voor `D:\$Mft` en `D:\$BitMap`), `Ntfs 140` ("failed to flush data to the transaction log … A device which does not exist was specified", bustype USB) en veel `disk 51` ("error … during a paging operation").
- **Betekenis:** de USB-verbinding met de externe schijf viel weg terwijl Windows naar de schijf schreef.
- **Wat goed werkte:** toen ik het script opnieuw startte, weigerde het een tweede VM aan te maken ("Er bestaat al een VM 'FixLab-ServerBase'"). De controle vooraf in het script beschermde tegen een dubbele VM.
- **Oplossing:** halve VM en VHDX verwijderd (`Stop-VM -TurnOff`, `Remove-VM`, `Remove-Item`) en opnieuw begonnen.

## 0.4.4 – Poging 2: crash bij het aanmeldscherm
- **Tijden:** Windows-installatie ongeveer 19 minuten, tot het aanmeldscherm ongeveer 32 minuten.
- **Wat er gebeurde:** bij het aanmeldscherm viel de VM uit en stond hij op *Off*.
- **Diagnose (Hyper-V-Worker-Admin-log):**
  - `18590` Critical: het gastbesturingssysteem crashte met bug check **0x7A** (KERNEL_DATA_INPAGE_ERROR) en code **0xC000000E** (het opslagapparaat bestaat niet meer): Windows in de VM kon zijn eigen schijf niet meer lezen.
  - `12152` Error en `12044` Warning: Hyper-V kon `server-base.vhdx` niet opnieuw koppelen ("A virtual disk support provider for the specified file was not found").
  - In het System-log opnieuw `disk 51`. De apparaatnaam veranderde van `DR1` naar `DR6`: de schijf werd meerdere keren losgekoppeld en opnieuw gevonden.
- **Belangrijk:** de installatie zelf was niet verloren. De VHDX was al 9,8 GB, dus Windows stond erop. Opnieuw installeren was niet nodig.

## 0.4.5 – Externe schijf gecontroleerd en USB-energiebesparing uitgezet
- **Controles:** `Get-Disk`: TOSHIBA EXTERNAL_USB, *Healthy*, *Online*. `Test-VHD`: `True` (VHDX intact). `chkdsk D: /scan`: geen problemen, 0 KB in slechte sectoren.
- **Oplossing:** schijf rechtstreeks in een USB 3-poort, USB-energiebesparing uitgezet (USB selective suspend uit, harde schijf nooit uitschakelen, "computer mag dit apparaat uitschakelen" uit bij de USB Root Hubs).

## 0.4.6 – Switchfout na de crash omzeild
- **Wat er gebeurde:** `Start-VM` mislukte met "Failed to allocate resources while connecting to a virtual network … The Ethernet switch may not exist" (0x80070037). Waarschijnlijk een gevolg van de crash.
- **Oplossing:** `Disconnect-VMNetworkAdapter`. Een basisimage heeft geen netwerk nodig voor sysprep.
- **Nog na te kijken:** of `FixLab-Private` nog correct werkt (`Get-VMSwitch`), want de labs hebben hem later nodig.

## 0.4.7 – Vastgelopen VM geforceerd uitgezet
- **Wat er gebeurde:** de VM bleef hangen op 0% en liet zich niet gewoon stoppen.
- **Oplossing:** `Stop-VM -TurnOff -Force` werkte. `Test-VHD` daarna: `True`.

## 0.4.8 – Fout: afgerond zonder sysprep, ontdekt en teruggedraaid
- **Fout van mij:** ik voerde `-Finalize` uit **voordat sysprep had gedraaid**. Het script controleerde alleen of de VM uit stond, niet of sysprep gelukt was.
- **Hoe ik het ontdekte:** de VHDX alleen-lezen gemount (`Mount-VHD -ReadOnly`) en `Test-Path <letter>:\Windows\System32\Sysprep\Sysprep_succeeded.tag` uitgevoerd: `False`.
- **Oplossing:** alleen-lezen eraf, de bestaande VHDX aan een nieuwe VM gekoppeld (`New-VM -VHDPath`), checkpoints uit, opgestart.

## 0.4.9 – Sysprep uitgevoerd in Server Core
- **Stappen in de VM die ik niet kende:**
  - Aanmelden in de VM met **Ctrl+Alt+End** (Ctrl+Alt+Del gaat naar mijn eigen pc).
  - Eerste aanmelding: "The user's password must be changed before signing in" → OK → nieuw wachtwoord twee keer (Tab tussen de velden).
  - Vraag over diagnostische gegevens: **1 (Required)** gekozen, het minimum. De VM heeft toch geen internet en sysprep zet het terug.
  - Server Core opent het menu **SConfig**: optie **15** voor PowerShell.
  - `C:\Windows\System32\Sysprep\sysprep.exe /generalize /oobe /shutdown`: de VM sluit zichzelf af.
- Daarna opnieuw `-Finalize`.

## 0.5.0 – Server-basisimage klaar
**Resultaat:** `D:\FixLab\Base\server-base.vhdx`, 9,1 GB, Windows Server 2025 Standard Evaluation (Server Core), gesysprept, alleen-lezen. Gecontroleerd door de VHDX alleen-lezen te mounten: `Sysprep_succeeded.tag` bestaat (`True`). Evaluatie verloopt 180 dagen na installatie: **14 juni 2027**. Het kostte drie pogingen (0.4.3 tot 0.4.9).

## 0.5.1 – Client-VM aangemaakt, start mislukt: te weinig vrij RAM
- **Commando:** `02-BasisImage.ps1 -Name 'FixLab-ClientBase' -IsoPath <client-ISO> -VhdPath 'D:\FixLab\Base\client-base.vhdx' -SizeGB 64 -MemoryGB 4 -Tpm`. Windows 11 vraagt minstens 4 GB RAM, 64 GB schijf en een TPM.
- **Wat werkte:** ISO-controle, virtuele TPM aangezet, VM aangemaakt (4 GB RAM, 2 vCPU, VHDX 64 GB).
- **Wat misliep:** `Start-VM` faalde: "Kan niet 4096 MB RAM toewijzen: Insufficient system resources" (0x800705AA). Mijn pc had niet genoeg vrij werkgeheugen.
- **Fout in mijn script:** na de mislukte `Start-VM` ging het script gewoon verder en toonde het de "volgende stappen" alsof alles gelukt was. Dat is misleidend.

## 0.5.2 – RAM vrijgemaakt
- **Gemeten:** vrij RAM met `[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB, 1)`: 4,8 GB. Te krap voor een VM van 4 GB plus overhead.
- **Wat het RAM gebruikte:** `Get-Process | Sort-Object WorkingSet64 -Descending` met een berekende kolom in MB. Bovenaan *Memory Compression* (1,8 GB): een teken dat het RAM vol zit. Daarna Chrome, Claude, VS Code, Spotify, Edge.
- **Oplossing:** Chrome, Spotify, VS Code en Edge gesloten, `wsl --shutdown` (de Linux-VM van WSL neemt ongemerkt RAM in).
- **Ook gezien:** C: heeft nog maar 10,3 GB vrij. De twee ISO's (ongeveer 16 GB) staan op C:. Na de basisimages kunnen ze naar D: of weg.
- **Wat ik leerde:** 16 GB RAM volstaat voor één VM tegelijk, niet met veel apps open. Een volledig lab (DC + client) vraagt ongeveer 6 GB. De preflight van FixLab moet het vrije RAM controleren.

## 0.5.3 – Opstartprompt gemist
- **Wat er gebeurde:** de VM toonde "Virtual Machine Boot Summary": dvd, netwerk en schijf mislukt. Ik had *"Press any key to boot from CD or DVD"* gemist: die verschijnt maar enkele seconden, en het consolevenster opende pas na `Start-VM`.
- **Oplossing:** in het venster klikken, *Restart now*, meteen enkele keren op een toets drukken.
- **Verbetering voor het script:** eerst `vmconnect` openen, dan pas starten.

## 0.5.4 – Windows 11 geïnstalleerd, blue screen in de welkomstfase
- **Tijden:** installatie ongeveer 37 minuten, tot het welkomstscherm (land of regio) ongeveer 1 uur 3 minuten.
- **Wat er gebeurde:** in het welkomstscherm meldde Windows "ran into a problem" en ging de VM uit.
- **Diagnose (Hyper-V-Worker-Admin-log):**
  - `18590` Critical: bug check **0x154** (UNEXPECTED_STORE_EXCEPTION): Windows in de VM kon gecomprimeerd of uitgewisseld geheugen niet terughalen.
  - `12046` Warning (virtuele TPM "Failed to Post Reset") en `12042` Error ("failed to start after a reset"): gevolgen van de crash, niet de oorzaak.
  - Het System-log had **geen** fouten: de USB-schijf viel deze keer niet weg.
- **Vermoedelijke oorzaak (niet bewezen):** de combinatie van een trage externe USB-harde schijf en een pc met weinig vrij RAM, net in de welkomstfase waarin Windows veel schrijft.
- **Belangrijk:** de installatie was niet verloren. `client-base.vhdx` was al 18 GB, dus opnieuw installeren was niet nodig.

## 0.5.5 – Welkomstfase overgeslagen via audit mode
- **Probleem:** de welkomstfase van Windows 11 vraagt netwerk ("install a network driver") en een account. Mijn VM heeft geen internet.
- **Oplossing:** de welkomstfase niet doorlopen maar overslaan:
  - **Ctrl+Shift+F3** in het welkomstscherm: Windows herstart in **audit mode** en meldt zich automatisch aan als Administrator, zonder account of netwerk. Zo maken beheerders normaal een image.
  - Werkt die toetscombinatie niet in het VM-venster: **Shift+F10** voor een opdrachtprompt, dan `C:\Windows\System32\Sysprep\sysprep.exe /audit /reboot`.
  - In audit mode opent het venster **System Preparation Tool**: *Enter System Out-of-Box Experience (OOBE)*, *Generalize* aangevinkt, *Shutdown*. Dat is hetzelfde als `sysprep /generalize /oobe /shutdown`.
- **Waarom snel:** hoe korter de VM in de welkomstfase blijft, hoe kleiner de kans op een nieuwe crash (0.5.4).

## 0.6.0 – Client-basisimage klaar: beide basisimages af
**Resultaat:** `D:\FixLab\Base\client-base.vhdx`, 16,8 GB, Windows 11 Enterprise Evaluation, gesysprept, alleen-lezen. Gecontroleerd: `Sysprep_succeeded.tag` bestaat (`True`).

| Basisimage | Grootte | Inhoud | Installatietijd |
|---|---|---|---|
| `server-base.vhdx` | 9,1 GB | Windows Server 2025 Standard Evaluation (Server Core) | ongeveer 19 min (tot aanmelden 32 min) |
| `client-base.vhdx` | 16,8 GB | Windows 11 Enterprise Evaluation | ongeveer 37 min (tot welkomstscherm 1 u 3 min) |

**Daarmee is het eerste deel van stap 7 klaar.** Volgende: `prototypes/02-NieuwLab.ps1` (differencing disks, DC-promotie, domain join).

### Openstaande verbeteringen aan `02-BasisImage.ps1`
- `-Finalize` moet weigeren als `Sysprep_succeeded.tag` ontbreekt (0.4.8).
- Na een mislukte `Start-VM` moet het script stoppen met een duidelijke melding (0.5.1).
- Eerst `vmconnect` openen, dan de VM starten (0.5.3).
- Vooraf controleren of er genoeg vrij RAM is (0.5.1).

### Ontwerpkeuze om te overwegen
Als de Windows 11-client in de labs blijft crashen, kan de client ook Windows Server zijn (vanuit `server-base.vhdx`): geen TPM, minder RAM, en de scenario's (domain join, DNS, DHCP, GPO) werken evengoed. Dat beslis ik bij `02-NieuwLab.ps1` en noteer ik in `docs/design.md`.

### Wat werkte (0.3.0 – 0.6.0)
- De voorbereidingscontroles: `-WhatIf`, de ISO-controle op `install.wim`, de controle op een bestaande VM.
- `Test-VHD`, `chkdsk /scan` en de Hyper-V-eventlogs om te achterhalen wat er misging.
- Sysprep controleren zonder de VM op te starten, via `Sysprep_succeeded.tag` in een alleen-lezen gemounte VHDX.
- Audit mode (Ctrl+Shift+F3) om de welkomstfase van Windows 11 over te slaan.
- `Get-Process` met een berekende kolom om te zien wat het RAM gebruikt.

### Wat niet werkte of moeilijk was (0.4.3 – 0.5.5)
- De externe USB-schijf viel twee keer weg door energiebesparing of een zwakke USB-verbinding (0.4.3, 0.4.4). Dat kostte twee pogingen en een middag.
- De foutmeldingen waren niet duidelijk ("VM is uit"): pas via de eventlogs werd de oorzaak zichtbaar.
- Na de crash kon de VM niet meer aan de switch koppelen (0.4.6).
- `-Finalize` liet een disk zonder sysprep toe (0.4.8).
- De bediening van Server Core in de VM (Ctrl+Alt+End, SConfig) was nieuw voor mij (0.4.9).
- Te weinig vrij RAM voor de Windows 11-VM (0.5.1).
- De opstartprompt gemist omdat het consolevenster te laat opende (0.5.3).
- Blue screen 0x154 in de welkomstfase van Windows 11 (0.5.4).
- De welkomstfase vraagt netwerk en een account (0.5.5).

### Lessen voor FixLab (preflight en robuustheid, 0.4.3 – 0.5.5)
- **Waarschuwen als het labpad op een USB-schijf staat:** `Get-Partition -DriveLetter D | Get-Disk` toont `BusType`.
- **Controleren of de switch bestaat en bruikbaar is** voor er VM's aan gekoppeld worden.
- **Finalize moet weigeren als `Sysprep_succeeded.tag` ontbreekt.**
- **Controleren op NTFS of ReFS** en op een echte installatie-ISO (`install.wim`).
- **Bij een fout de Hyper-V-eventlogs mee loggen** (of verwijzen naar `Microsoft-Windows-Hyper-V-Worker-Admin`), zodat een gebruiker niet zelf hoeft te zoeken.
- **Eerst `Test-VHD` voor je een VHDX gebruikt.**
- **Vrij RAM controleren** voor een VM gestart wordt (0.5.1).

---

## Bronnen
| Bron | Link | Versie | Datum geraadpleegd | Wat ik leerde |
|---|---|---|---|---|
| Microsoft Evaluation Center – Windows Server 2025 | https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2025 | 0.3.2 | 8 december 2026 | Evaluatie is 180 dagen geldig, moet binnen 10 dagen online geactiveerd worden; de pagina biedt ook een aparte taal-ISO aan |
| AutomatedLab | https://github.com/AutomatedLab/AutomatedLab | [invullen] | [invullen] | [invullen] |
| Lability | https://github.com/VirtualEngine/Lability | [invullen] | [invullen] | [invullen] |
| Hyper-V module | https://learn.microsoft.com/en-us/powershell/module/hyper-v/ | [invullen] | [invullen] | [invullen] |
| PowerShell Direct | https://learn.microsoft.com/en-us/virtualization/hyper-v-on-windows/user-guide/powershell-direct | [invullen] | [invullen] | [invullen] |
| Pester | https://pester.dev | [invullen] | [invullen] | [invullen] |

