# FitLog voor iPhone (echte iOS-app)

Een native iPhone-app (Swift/SwiftUI): **minimalistisch, donkergrijs met rode accenten en witte symbolen**.
Je installeert hem **zonder betaald Apple Developer-account** via sideloading (SideStore of AltStore),
of rechtstreeks vanuit Xcode op je Mac.

## Wat zit erin

- **Vandaag**: calorie-ring, eiwit/koolhydraten/vet, training van deze week, gewicht en water in één oogopslag
- **Training**: schema's (Full body A/B, Push, Pull, Legs), sets afvinken, kolom *Vorige*,
  suggesties om zwaarder te gaan (progressive overload), rusttimer met melding, warming-up-sets,
  automatische persoonlijke records
- **Voeding**: dagboek per maaltijd, ~60 basisproducten, zoeken in Open Food Facts,
  **barcodescanner met de camera**, eigen producten, snel toevoegen, favorieten, water
- **Voortgang**: gewicht met trendlijn, calorieën, trainingen per week, krachtprogressie per oefening
  (geschatte 1RM), lichaamsmaten. Grafieken met Apple Swift Charts.
- **Profiel**: doelen automatisch berekend, back-up exporteren/importeren
  (je kunt ook een back-up van de FitLog-webapp importeren)

Alles wordt **alleen op je iPhone** opgeslagen. Geen account, geen server.

## Boodschappenlijst

Bij **Voeding** (winkelwagen-icoon) staat je boodschappenlijst, per afdeling en af te vinken in de winkel.
- **Snel vullen** met een weekpakket; de hoeveelheden kip, kwark, eieren enz. worden berekend uit je eiwitdoel:
  *Eiwitrijke week* (zelf koken), *Blok- of examenweek* (snel en makkelijk) of *Budgetweek*.
- **Wat ik vaak eet**: zet je meest gelogde producten van de afgelopen 2 weken erop.
- Bij elk product kun je kiezen voor **Op boodschappenlijst**.
- **Deel** de lijst als tekst, bijvoorbeeld via WhatsApp of Notities.

### Slimme weeklijst met Claude

Bovenaan de boodschappenlijst: **Slimme weeklijst met Claude**. Eén tik op **Maak mijn weekmenu** en Claude zoekt de
folders/promoties van déze week bij jouw winkels (Aldi, Lidl, Colruyt, Delhaize, …) en maakt in één keer:
- een lijst binnen je budget (standaard max. €50, Claude mikt op €45 of minder), met de actie per product;
- een **weekplanning: wanneer eet je wat**. Per dag 4 à 5 eetmomenten met een vast tijdstip en kcal/eiwit/koolhydraten/vet:
  eiwit verdeeld over de dag, op gymdagen een maaltijd vóór en ná de training (rond je gymtijd), minder koolhydraten op
  rustdagen, en meal prep-momenten (bv. "kook rijst en kip voor ma–wo");
- elke week iets anders: een wisselend keukenthema en de hoofdproducten/avondmaaltijden van de vorige weken worden vermeden.

**Je hoeft niet te wachten.** De aanvraag loopt op de achtergrond: verlaat de app gerust (niet wegvegen).
Is het klaar, dan krijg je een melding; tik erop en je zit meteen in je **Weekplanning**. Staat de app open,
dan gaat de weekplanning vanzelf open. Alles staat dan al op je boodschappenlijst (met prijs, winkel en actie;
de producten van je vorige Claude-lijst die je nog niet kocht worden vervangen).

In de app:
- op **Vandaag** zie je "Eten vandaag" met je volgende maaltijd in het rood (en een balkje zolang Claude bezig is);
- bij **Voeding** staan de geplande maaltijden klaar onder ontbijt/lunch/avond/tussendoor; het kalender-icoon opent de week;
- tik op het **rondje** als je het gegeten hebt: het komt met kcal en macro's in je voedingsdagboek;
- zet **Melding bij elke maaltijd** aan en je iPhone laat je weten wanneer je wat moet eten.

**Snel en zuinig:**
- standaard **Claude Haiku 5.5** (snelst en goedkoopst) met weinig denkwerk, max. 4 zoekopdrachten;
- de gevonden **folderacties worden per week onthouden**: een nieuw weekmenu in dezelfde week zoekt niet opnieuw
  (sneller en bijna gratis). Wil je toch opnieuw zoeken: zet *Folders opnieuw zoeken* aan;
- na elk weekmenu zie je wat het **echt kostte** ("Claude kostte $0,04").

**Sleutel instellen (eenmalig):**
1. Ga naar **platform.claude.com** → maak een account → **API keys** → *Create key* en kopieer hem.
2. Bij **Billing** zet je er tegoed op (minimum $5). Dat is los van een eventueel Claude-abonnement.
3. In de app: Slimme weeklijst → helemaal onderaan plakken → **Sleutel bewaren**. Hij staat in de iPhone-sleutelhanger.

**Kosten** (indicatie): met Haiku ± €0,05 voor het eerste weekmenu van de week (zoekopdrachten à $0,01) en ± €0,01
voor een nieuw weekmenu in dezelfde week. Sonnet ± €0,30, Opus ± €0,50 (en trager). Met $5 tegoed kom je met Haiku
ruim een jaar toe. Tip: zet in de Claude Console bij *Limits* een maandlimiet, dan kan het nooit meer kosten dan je wilt.

## Niveau-systeem (wanneer gaat het gewicht omhoog?)

FitLog gebruikt **dubbele progressie**:

| Oefening | Herhalingen per set | Stap omhoog |
|---|---|---|
| Zware basisoefeningen (squat, deadlift, bankdrukken, overhead press, roeien, leg press, hip thrust) | 6–10 | +5 kg (benen/deadlift) of +2,5 kg |
| De meeste oefeningen | 8–12 | +2,5 kg (dumbbells +2 kg) |
| Kleine spieren (curls, triceps, lateral raise, leg curl/extension, kuiten, flyes) | 10–15 | +2,5 kg (dumbbells +2 kg) |
| Lichaamsgewicht (pull-ups, dips) | tot 12 (push-ups/crunches tot 20) | +2,5 kg extra (dipriem/gewichtsvest) |
| Tijd (plank) | 60 sec | +10 sec |
| Oefening uit een schema (bijv. 3 × 8) | precies het doel | zoals hierboven |

- Haal je bij **elke** werkset de bovenkant van het bereik, dan meldt de app meteen
  **"Niveau gehaald! Volgende keer … kg"**. De volgende training staat het nieuwe gewicht al ingevuld.
- Lukt dat nog niet: zelfde gewicht en 1 herhaling meer proberen.
- Zit je **3 trainingen vast** op hetzelfde gewicht zonder meer herhalingen, dan stelt de app voor
  om ±10 % lichter te gaan en opnieuw op te bouwen.

---

## Stap 1 – Het app-bestand (`FitLog.ipa`) maken

Voor SideStore en AltStore heb je een `.ipa`-bestand nodig. Je hebt twee mogelijkheden.

**A. Automatisch via GitHub (geen Xcode nodig)**
Bij elke wijziging in de map `ios/` bouwt GitHub de app op een gratis Mac-server
(zie `.github/workflows/ios-ipa.yml`). Staat de code op `master`, dan komt het bestand hier:

`https://github.com/garszawski/Scratch-to-Phonegap/releases/download/ios-latest/FitLog.ipa`

Open die link in Safari op je iPhone. Het bestand komt dan in *Bestanden → Downloads*.
(Bij andere branches staat het bestand onder *Actions → de laatste run → Artifacts*.)

**B. Zelf bouwen op je Mac**

1. Installeer **Xcode** uit de Mac App Store (gratis) en open het één keer.
2. Open de app **Terminal** en typ:
   ```bash
   cd pad/naar/Scratch-to-Phonegap/ios
   ./build-ipa.sh
   ```
3. Na 1 à 3 minuten staat het bestand in `ios/build/FitLog.ipa`. Zet het met **AirDrop** of
   **iCloud Drive** op je iPhone.

---

## Stap 2 – Installeren op je iPhone

Kies **één** van de drie routes.

### Route 1: SideStore (aanbevolen: verlengt de app vanaf je iPhone zelf)

SideStore gebruikt je eigen (gratis) Apple ID en verlengt de app via een VPN-app op je iPhone.
De computer heb je alleen nodig voor de eerste installatie.

1. **iPhone**: installeer **LocalDevVPN** uit de App Store.
2. **Mac**: download **iloader** via de officiële site [docs.sidestore.io](https://docs.sidestore.io/docs/installation/install) en open het.
3. Verbind je iPhone **met een kabel** met de Mac en tik op de iPhone op **Vertrouw**.
4. **iloader**: log in met je Apple ID en kies **Install SideStore (Stable)**.
   iloader zet meteen het koppelbestand (*pairing file*) op je iPhone.
5. **iPhone**: zet **Ontwikkelaarsmodus** aan: *Instellingen → Privacy en beveiliging →
   Ontwikkelaarsmodus*. De iPhone herstart; bevestig daarna met **Zet aan**.
6. **iPhone**: vertrouw je Apple ID: *Instellingen → Algemeen → VPN en apparaatbeheer* →
   tik op je e-mailadres → **Vertrouw**.
7. Open **LocalDevVPN** en tik op **Verbind**. Open daarna **SideStore** en tik op de teller
   **7 DAYS** naast SideStore om hem de eerste keer te verversen.
8. Installeer FitLog: tik in SideStore op **My Apps** en daarna op **+** (linksboven).
   Kies `FitLog.ipa` in Bestanden. Klaar: FitLog staat op je beginscherm.

**Verlengen:** de app werkt 7 dagen en moet daarna opnieuw ondertekend worden.
Zet **LocalDevVPN** aan, open **SideStore** en tik op **Refresh All**. Doe dit om de paar dagen.
Biedt SideStore in de Opdrachten-app een actie om alles te verversen, dan kun je dat automatiseren
(*Opdrachten → Automatisering → bijv. elke dag om 08:00*). Wifi en LocalDevVPN moeten dan aan staan.

### Route 2: AltStore Classic (verlengt automatisch via je Mac op hetzelfde wifi)

1. **Mac**: download **AltServer** via [altstore.io](https://faq.altstore.io/altstore-classic/how-to-install-altstore-macos),
   zet het in *Programma's* en open het. Het verschijnt als ruitje in de menubalk.
2. Verbind je iPhone met een kabel en tik op **Vertrouw**. Klik in Finder op je iPhone en zet
   de optie aan om hem ook via wifi te tonen (*Show this iPhone when on Wi-Fi*).
3. Klik in de menubalk op **AltServer → Install AltStore → je iPhone** en log in met je Apple ID.
4. Doe op de iPhone stap 5 en 6 van Route 1 (Ontwikkelaarsmodus en vertrouwen).
5. Installeer FitLog: open **AltStore → My Apps → +** en kies `FitLog.ipa`.
   Je kunt ook op de Mac **Option ⌥ ingedrukt houden** en op het AltServer-icoon klikken
   → **Sideload .ipa…**.

**Verlengen:** dit gebeurt automatisch op de achtergrond als je Mac aan staat met AltServer
en je iPhone op hetzelfde wifi zit. Open AltStore af en toe om te controleren of de teller
weer op 7 dagen staat.

### Route 3: Direct vanuit Xcode (geen extra tools)

1. Open `ios/FitLog.xcodeproj` in Xcode.
2. *Xcode → Settings → Accounts → +* en voeg je Apple ID toe.
3. Klik links op **FitLog** en kies het target **FitLog** → tab **Signing & Capabilities** →
   kies bij *Team* je naam met **(Personal Team)**.
   Krijg je een fout over de *Bundle Identifier*? Verander `com.garszawski.fitlog` in iets
   unieks, bijvoorbeeld `com.jouwnaam.fitlog`.
4. Verbind je iPhone, kies hem bovenin Xcode en klik op ▶ (Run).
5. Doe op de iPhone stap 5 en 6 van Route 1 (Ontwikkelaarsmodus en vertrouwen).

**Verlengen:** na 7 dagen opent de app niet meer. Sluit je iPhone aan en klik opnieuw op ▶.
Je gegevens blijven bewaard.

---

## Goed om te weten

- **Gratis Apple ID-limieten**: maximaal **3 gesideloade apps tegelijk** (SideStore of AltStore
  tellen zelf ook mee) en maximaal 10 nieuwe app-ID's per week.
- **Je gegevens blijven bewaard** bij het verlengen. Verwijder je de app, dan ben je ze kwijt.
  Maak daarom af en toe een back-up: *Profiel → Back-up exporteren*.
- **Overstappen van de webapp**: exporteer in de webapp (*Profiel → Exporteer*) en importeer
  het bestand in de iOS-app (*Profiel → Back-up importeren*).
- **Veiligheid**: SideStore, AltStore en iloader zijn open-source tools van derden. Download ze
  alleen via de officiële sites. Sommige mensen gebruiken er een apart gratis Apple ID voor.
- Werkt sideloaden niet meer, bijvoorbeeld na een iOS-update? Dan werkt de **webapp** (map `fitness/`)
  altijd nog via Safari → *Zet op beginscherm*.

## Projectstructuur

```
ios/
├── FitLog.xcodeproj        Xcode-project (opent in Xcode 16 of nieuwer)
├── build-ipa.sh            maakt een ongetekende FitLog.ipa
└── FitLog/
    ├── FitLogApp.swift     start van de app, tabbladen
    ├── Theme.swift         kleuren (donkergrijs/rood/wit), opmaak, bouwstenen
    ├── Models.swift        datamodel (zelfde JSON als de webapp)
    ├── Store.swift         opslag, records, berekeningen
    ├── Library.swift       oefeningen, schema's, basisproducten
    ├── Nutrition.swift     calorie- en macrodoelen
    ├── OpenFoodFacts.swift productdatabase (zoeken + barcode)
    ├── RestTimer.swift     rusttimer met melding
    ├── TodayScreen.swift, TrainingScreen.swift, ActiveWorkoutView.swift,
    ├── FoodScreen.swift, ScannerView.swift, ProgressScreen.swift, ProfileScreen.swift
    └── Assets.xcassets     app-icoon en accentkleur
```

Minimaal iOS 17. Productdata: © Open Food Facts-bijdragers, Open Database License.
FitLog geeft algemene richtlijnen en is geen medisch advies.
