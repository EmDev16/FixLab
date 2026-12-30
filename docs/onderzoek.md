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

## 0.6.1 – Keuze: de lab-client draait Windows Server
- **Keuze:** in het MVP is de client in elk lab een Windows Server (vanuit `server-base.vhdx`). Windows 11 wordt een extra (bv. een parameter `-ClientOS Windows11`).
- **Waarom, vanuit het doel (studenten en docenten):**
  - De labs draaien op de laptop van elke student. DC + Server-client is ongeveer 4 GB, met een Windows 11-client ongeveer 6 GB. Hoe lichter, hoe meer studenten het kunnen draaien.
  - Alle MVP-scenario's (domain join, DNS, DHCP, GPO, AD-gebruiker, NTFS-share, firewall) werken evengoed op een Server-client. Studenten oefenen serverbeheer; de client is de testmachine.
  - Minder dat kan mislopen: geen TPM, geen welkomstfase die internet vraagt, één unattend.xml voor beide VM's, geen risico op de crash van 0.5.4.
  - Het Windows 11-image blijft bruikbaar voor de extra.
- **Hoort in:** `docs/design.md`.

## 0.6.2 – Eerste eigen poging `03-NieuwLab.ps1`
Ik schreef stap 1 (child-disks en VM's) eerst zelf. De poging staat in `prototypes/03-NieuwLab.eerste-poging.txt`. Daarna samen verbeterd tot `prototypes/03-NieuwLab.ps1`.

**Wat er misliep in mijn denkwijze, en wat ik ervan leerde:**
| In mijn poging | Probleem | Les |
|---|---|---|
| `[ValidateScript({Test-Path -PathType Leaf})]` | Geen `$_`: Test-Path weet niet wat het moet testen | In `ValidateScript` is `$_` de ingevulde waarde |
| `'D:FixLab\Labs'` | Zonder `\` na `D:` is het een relatief pad ("FixLab in de huidige map van D:") | Altijd `D:\` met backslash |
| `[string]$MemoryGB` | `'2' * 1GB` herhaalt de tekst '2' een miljard keer in plaats van te rekenen | Het type bepaalt wat een operator doet: getallen als `[int]` |
| `Join-Path ...` zonder `$labFolder =` | Het resultaat werd alleen getoond en daarna vergeten; `$labFolder` bleef leeg | Een resultaat dat je later nodig hebt, bewaar je in een variabele |
| `Join-Path $labFolder "$($vm.Name).vhdx"` buiten een lus | `$vm` bestaat daar nog niet | Een lusvariabele bestaat alleen binnen de `foreach` |
| `if ($PSCmdlet.ShouldProcess( try { ... } ))` | De code stond tussen de haakjes van de methode: syntaxfout | `ShouldProcess('doel', 'actie')` geeft `$true`/`$false`; de code komt in de `{ }` erna |
| `<child>`, `…` en `NewVM` | Plaatshouders uit de uitleg letterlijk overgenomen, en een tikfout | Een uitleg beschrijft *wat*; in code komen echte waarden en variabelen |
| `New-Item -ItemType Directory`, `Set-VMProcessor -Count 2` | Geen `-Path` of `-VMName`: het commando weet niet waarop het moet werken | Elk commando heeft een doel nodig |
| Lege `catch { }` | Verbergt de fout; het script loopt door alsof alles goed ging | Een `catch` meldt, ruimt op en gooit de fout opnieuw (`throw`) |
| Geen controles vooraf, geen tijdmeting | Er zou half iets aangemaakt worden bij een bestaand lab | Eerst controleren, dan pas aanmaken |

**Wat goed was:** de structuur (help-blok, `CmdletBinding`, parameters met validatie, de lijst `$vms`) en het idee van `try/catch` rond het aanmaken. De vervolgstappen lagen in de juiste volgorde.

**Verbeterde versie, extra keuzes:**
- Vrij RAM wordt hier alleen als waarschuwing gemeld: de VM's starten pas in stap 3, en daar wordt het een harde controle.
- `$created` houdt bij welke VM's al gemaakt zijn, zodat de `catch` precies die kan opruimen.
- `[System.Diagnostics.Stopwatch]` meet de tijd.

## 0.6.3 – Idee voor een extra: basisimages op de schoolserver
- **Idee:** de school heeft een server. De grote basisimages (9 en 17 GB) staan daar centraal, zodat studenten en docenten minder ruimte nodig hebben en niet zelf Windows moeten installeren.
- **Afwegingen (nog te onderzoeken):**
  - **Parent-disk rechtstreeks op een netwerkshare:** elke lab-VM leest dan voortdurend over het netwerk. Traag, en valt het netwerk weg, dan crasht de VM (zoals bij de USB-schijf in 0.4.3).
  - **Centrale opslagplaats om te downloaden:** FixLab kopieert het basisimage één keer van de schoolserver (bv. `Start-BitsTransfer` of `Copy-Item`) en controleert het met `Get-FileHash`. Bespaart de installatie, niet de schijfruimte.
  - **Labs op de schoolserver zelf draaien:** spaart ruimte en RAM bij de student, maar dat is het "één host"-model waar de docent naar vroeg (veel RAM op de server, studenten werken op afstand).
- **Hoort in:** de SWOT (Opportunities) en de extra's.

## 0.6.4 – Stap 1 van `03-NieuwLab.ps1` getest: lab-VM's uit child-disks
- **`-WhatIf`:** toonde "Lab met 2 VM's aanmaken vanuit D:\FixLab\Base\server-base.vhdx", maakte niets aan.
- **Echte uitvoering:** `Lab01-DC01` en `Lab01-CL01` aangemaakt in **9,5 seconden** (tegenover 19 tot 37 minuten voor een volledige installatie).
- **Controle:** `Get-VHD` op de child-disk: `VhdType : Differencing`, `ParentPath : D:\FixLab\Base\server-base.vhdx`, `FileSize` 4 MB. Beide VM's staan uit, 2 GB opstartgeheugen.
- **Tweede keer uitvoeren:** het script weigert ("Er bestaat al een VM 'Lab01-DC01'"). De controle vooraf werkt.
- **RAM-waarschuwing werkte:** maar 2,9 GB vrij, ongeveer 5 GB nodig om het lab te starten. Gemeld als waarschuwing, want de VM's starten pas in stap 3.
- **Wat dit bewijst:** differencing disks maken een nieuw lab in seconden en kosten bijna geen schijfruimte. Dat is het kernargument voor mijn eigen aanpak in `docs/design.md`.

## 0.6.5 – `03-NieuwLab.ps1` uitgebreid tot een volledig lab
- **Uitgebreid** van stap 1 naar zeven fasen: VM's, unattend.xml, starten, netwerk, domeincontroller, domain join, checkpoint. Met `-Tot` stop je na een fase, met `-Remove` verwijder je een lab.
- **Nieuw bestand:** `prototypes/unattend-template.xml` met twee plaatshouders (`{{ComputerName}}`, `{{AdminPassword}}`). Het script vult ze per VM in en schrijft het resultaat naar `\Windows\Panther\unattend.xml` op de child-disk, vóór de eerste start.
- **Wachtwoord:** komt uit een verplichte `[pscredential]`-parameter (veilige prompt), nooit in de code. Het is ook het domeinadmin- en DSRM-wachtwoord.
- **Fase 1 – 2 getest:** beide VM's met child-disk en unattend.xml aangemaakt.

## 0.6.6 – Vrij RAM verkeerd gemeten
- **Wat er gebeurde:** het script meldde 3,3 GB vrij, Taakbeheer toonde 4,8 GB beschikbaar.
- **Oorzaak:** `FreePhysicalMemory` telt alleen geheugen dat helemaal niet gebruikt wordt. Taakbeheer toont *beschikbaar*: vrij plus cache die Windows meteen kan vrijgeven. Voor "kan ik een VM starten?" is beschikbaar de juiste maat.
- **Oplossing:** meten met `Win32_PerfFormattedData_PerfOS_Memory` → `AvailableMBytes`.
- **Daarbij:** elke VM start nu met 1 GB en groeit dynamisch tot 2 GB. Een lab starten vraagt zo 2,5 GB in plaats van 4,5 GB, goed voor lichtere laptops.

## 0.6.7 – Wachten mislukte: "The credential is invalid"
- **Wat er gebeurde:** het script wachtte 20 (en daarna 10) minuten tot de DC antwoordde, en gaf dan op. Op het scherm van de VM stond wél het gewone aanmeldscherm, zonder welkomstvragen: de unattend.xml werkte.
- **Eerste fout van mijn script:** de wachtlus slikte elke fout in, waardoor ik de oorzaak niet zag. Nu toont de foutmelding de laatste fout.
- **De echte fout:** "The credential is invalid". Met de hand (`Invoke-Command -VMName ... -Credential`) werkte hetzelfde wachtwoord wel, iets later.
- **Oorzaak:** timing. Tijdens de eerste opstart stelt Windows het Administrator-wachtwoord pas op het einde van de welkomstfase in. Met twee VM's tegelijk op de externe USB-schijf duurde dat langer dan 10 minuten.
- **Ook onderzocht:** of mijn pc in slaap was gevallen (dan loopt de klok door terwijl alles stilstaat). Tip: `powercfg /change standby-timeout-ac 0` tijdens het bouwen.
- **Oplossingen in het script:**
  - VM's **een voor een** starten: eerst de DC, wachten, dan de client.
  - Standaardtimeout 30 minuten.
  - Een duidelijke uitleg bij "credential is invalid".
  - **`-Vanaf`:** verder werken op een lab dat al draait, zonder telkens opnieuw te bouwen (bespaart de eerste opstart bij elke test).
  - Het wachtwoord wordt voor XML ge-escaped (tekens als `&` `<` `>` zouden de XML breken).

## 0.6.8 – Client weigerde het wachtwoord
- **Wat er gebeurde:** na 77 minuten weigerde `Lab01-CL01` het wachtwoord nog altijd, terwijl de DC het aanvaardde. Eerst ook "An error has occurred which PowerShell cannot handle" (een afgebroken sessie).
- **Onderzocht in de VM** (`C:\Windows\Panther\UnattendGC\setupact.log`): "UserAccounts: Password set for 'Administrator'": de unattend.xml stelde het wachtwoord wél in. De fout `Failed to create the wizard ... hr=0x80040154` staat ook in de log van het basisimage en lijkt onschuldig.
- **Oplossing voor nu:** in de VM het wachtwoord opnieuw ingesteld met `net user Administrator *`. Daarna werkte PowerShell Direct.
- **Nog open:** de echte oorzaak. Bij de volgende volledige opbouw (met de VM's een voor een gestart) controleren of de client het wachtwoord meteen aanvaardt.

## 0.7.0 – Eerste volledig automatisch lab
**Resultaat:** met `.\03-NieuwLab.ps1 -Vanaf Netwerk` bouwde het script zonder handwerk verder tot een werkend domein:
- **Netwerk:** DC `10.10.10.10`, client `10.10.10.20`, DNS naar de DC.
- **Domeincontroller:** AD DS geïnstalleerd, forest `lab.local`, nette herstart vanuit Windows, wachten tot `Get-ADDomain` antwoordt (387 s gewacht).
- **Domain join:** client lid van `lab.local` (343 s gewacht), dubbel gecontroleerd op de DC met `Get-ADComputer`.
- **Checkpoint `Clean`** op beide VM's.

| Fase | Duur |
|---|---|
| VM's + unattend.xml | ongeveer 10 s |
| Eerste opstart (welkomstfase) | meer dan 10 minuten op de USB-schijf |
| Netwerk | 0:39 |
| Domeincontroller | 14:03 |
| Domain join | 6:29 |
| Checkpoint | 1:38 |
| **Netwerk tot checkpoint** | **22:51** |

**Hoe ik wacht tot een VM of AD klaar is:** een eigen functie `Wait-LabVm` probeert elke 10 seconden een scriptblock in de VM via PowerShell Direct (`Invoke-Command -VMName`), tot dat `$true` teruggeeft of de timeout verloopt. Voor AD is de test `Get-ADDomain`, voor de client `PartOfDomain`. Herstarten gebeurt vanuit Windows zelf (`shutdown /r`), niet met `Restart-VM` (dat is een harde reset).

**Daarmee is stap 7 klaar.** Mijn keuze: een **eigen aanpak** met differencing disks en PowerShell Direct, niet AutomatedLab als basis: ik begrijp elke stap, er zijn geen extra afhankelijkheden, en een nieuw lab kost seconden voor de VM's en een kwartier tot een half uur voor het domein.

## 0.7.1 – Eerste versie van `docs/design.md`
- Architectuurschets, tabel met tien ontwerpkeuzes (met reden en logversie), vergelijking van tools, het seed-principe en een remotingtabel.
- Nog in te vullen: wat ik van AutomatedLab en Lability hands-on getest heb.

## 0.8.0 – Eerste foutscenario werkt: ontbrekend DNS-record
- **Script:** `prototypes/04-Scenario-DNS.ps1` met vier acties: `Inject`, `Check`, `Fix` (demo-oplossing) en `Reset` (terug naar checkpoint `Clean`).
- **Seed:** seed 42 koos de variant `intranet.lab.local` → `10.10.10.51` (uit `web`, `intranet`, `files`). `Get-Random -SetSeed` geeft bij dezelfde seed altijd dezelfde keuze.
- **Test op Lab01, in één keer gelukt:**
  1. `Inject`: record verwijderd op de DC.
  2. `Check`: **MISLUKT**, "intranet.lab.local lost niet op vanaf Lab01-CL01".
  3. `Fix`: A-record toegevoegd.
  4. `Check`: **GESLAAGD**, "lost op naar 10.10.10.51".
- **Waarom de check vanaf de client:** hij test wat een gebruiker ervaart (lost de naam op naar het juiste IP?), niet hoe de student het oploste. Een CNAME zou ook goedgekeurd worden.
- **Resultaatobject** (`Scenario`, `Variant`, `Seed`, `Geslaagd`): de basis voor het rapport van `Test-FixLab`.
- **Wat dit bewijst:** de kern van FixLab (fout injecteren, automatisch nakijken, variatie via een seed) werkt. Dat is mijn meerwaarde tegenover AutomatedLab.
- **Nog te doen:** de check als Pester-test, de injectie in de plug-in-structuur (`scenario.psd1`, `Inject.ps1`), en `Reset` testen.

## 0.10.0 – Stand van zaken ingediend en feedback van de docent
- **Ingediend:** stand van zaken (`.md`) met de stand per MVP-punt, wat ik leerde, de volgende stappen en vragen voor het coachingmoment. De link naar de repo staat in een comment.
- **Feedback docent:** eerlijk en concreet, en de aanpak (eerst één scenario dat van begin tot einde werkt) is de juiste. Het oordeel blijft onder voorbehoud tot hij de code gezien heeft. Zijn punten:
  - Er staat nog veel open: zeven van de acht scenario's, de plug-instructuur, de groepsmodus en het rapport.
  - Hij raadt een planning aan met een datum per onderdeel, en een codestop.
  - **Het MVP uit het goedgekeurde voorstel is bindend.** Zonder volledig MVP is een slaagcijfer niet mogelijk.
  - Eerst de prototypes omzetten naar de module, met het DNS-scenario als eerste plug-in. Daarna gaan de andere scenario's sneller. Beginnen met de eenvoudigste.
  - Het nakijken via WinRM testen met een tweede VM als ik geen tweede pc heb.
  - De README niet tot het einde laten liggen: documentatie is een vast onderdeel (dealbreaker, zie de rubric).
  - Het AI-gebruik goed kunnen toelichten op de mondelinge verdediging.
- **Antwoorden op mijn vragen:**
  - Labs op de pc van de student en centraal nakijken via WinRM is een goede keuze. Ik moet wel beschrijven welke rechten en credentials de docent daarvoor nodig heeft.
  - De activatie van de evaluatieversies is geen probleem, maar ik vermeld ze als beperking in de README.
- **Wat ik daarmee doe:**
  - Een eerste README met vereisten, snel starten, configuratie, tests, wat de docent nodig heeft voor de groepsmodus, beperkingen (waaronder de activatie) en de stand van zaken.
  - Een planning met een datum per onderdeel en een codestop.
  - Stap 8 (WinRM) test ik met een tweede VM als host, in plaats van een tweede pc.
  - De volgorde wordt: prototypes naar de module (stap 13 en 14), dan het DNS-scenario als eerste plug-in (stap 15 en 16), dan de eenvoudigste scenario's eerst.

### Wat werkte (0.3.0 – 0.8.0)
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

