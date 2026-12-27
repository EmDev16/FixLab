# Analyse – FixLab

Eerste versie. De SWOT komt uit mijn goedgekeurde voorstel (v2) en is aangevuld met wat ik tijdens het bouwen leerde. Bewijs staat in `docs/onderzoek.md` (versienummers tussen haakjes).

## Huidige situatie
In de Server OS-labs bouwt een student een omgeving één keer op, en daarna is het lab voorbij. Fouten zoeken in een omgeving die je niet zelf bouwde, oefenen studenten bijna nooit. Wil een docent dat toch, dan moet hij per student VM's klaarzetten, fouten inbouwen en alles met de hand nakijken. Dat kost veel tijd en is niet herhaalbaar.

Bestaande tools zoals AutomatedLab en Lability bouwen labs, maar doen niets met fouten, beoordeling of groepen.

## SWOT

| | Positief | Negatief |
|---|---|---|
| **Intern** | **Sterktes**<br>- Gratis en herhaalbaar<br>- Sluit aan bij de Server OS-lessen<br>- Werkt voor groepen: elke student een eigen set fouten via een seed<br>- Checks testen het resultaat, niet één vaste oplossing (0.8.0)<br>- Snel: VM's in ongeveer 10 s dankzij differencing disks (0.6.4)<br>- Licht: een lab start met 2,5 GB vrij RAM (0.6.6) | **Zwaktes**<br>- Vereist Windows Pro/Education/Enterprise met Hyper-V<br>- Windows Server Evaluation verloopt na 180 dagen<br>- Een domein opzetten duurt ongeveer 23 minuten (0.7.0)<br>- Basisimages vragen ongeveer 10 tot 17 GB schijfruimte (0.6.0)<br>- Traag op een externe USB-schijf (0.4.3, 0.5.4) |
| **Extern** | **Kansen (Opportunities)**<br>- Herbruikbaar in andere vakken (Linux, netwerken)<br>- Docenten en studenten kunnen zelf scenario's toevoegen (plug-ins)<br>- Bruikbaar als examenomgeving<br>- De analyse toont de docent welke lesstof extra uitleg nodig heeft<br>- Basisimages centraal aanbieden via de schoolserver (0.6.3) | **Bedreigingen**<br>- Studenten met Windows Home of macOS kunnen niet meedoen<br>- Valsspelen als de checks bij de student draaien: daarom kijkt de docent centraal na<br>- Laptops met weinig RAM of schijfruimte (0.5.1)<br>- Evaluatieversies moeten binnen 10 dagen online geactiveerd worden, labs hebben geen internet (na te kijken) |

## Doelgroep
- **Studenten:** oefenen troubleshooting op hun eigen laptop, met een eigen set fouten.
- **Docenten:** zetten in één keer fouten voor een hele groep klaar en kijken centraal na.

## Wat dit betekent voor het ontwerp
De zwaktes en bedreigingen sturen de keuzes in `docs/design.md`: een lichte Server-client in plaats van Windows 11, dynamisch geheugen, paden uit de configuratie (werkt met of zonder externe schijf), centraal nakijken via WinRM, en een preflight die Hyper-V, RAM, schijfruimte en bestandssysteem controleert.
