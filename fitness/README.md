# FitLog – training, voeding & voortgang

FitLog is een fitness-app die als **Progressive Web App (PWA)** werkt. Je opent hem één keer in
Safari, zet hem op je beginscherm en daarna werkt hij als een gewone app: schermvullend, met een eigen
icoon en ook **offline**. Je hebt **geen Apple Developer-account, geen Mac en geen App Store** nodig.

## Functies

**Training**
- Schema's (Full body A/B, Push, Pull, Legs meegeleverd), zelf schema's maken en aanpassen
- Actieve training: sets met kg × herhalingen, afvinken met één tik
- Kolom **"Vorige"**: zie meteen wat je de vorige keer deed (tik erop om het over te nemen)
- **Progressive overload**: haalde je vorige keer al je herhalingen, dan stelt de app +2,5 kg voor (+5 kg bij benen/deadlift)
- Rusttimer met geluid na elke set (−15 / +15 sec), warming-up-sets markeren
- 50+ oefeningen (kracht, lichaamsgewicht, tijd, cardio) en eigen oefeningen toevoegen
- Persoonlijke records (PR's) worden automatisch herkend
- De training blijft bewaard als je de app tussendoor sluit

**Voeding**
- Dagboek per maaltijd (ontbijt, lunch, avondeten, tussendoor) met calorieën, eiwit, koolhydraten en vet
- Zoeken in ~60 basisproducten én in de gratis database van [Open Food Facts](https://world.openfoodfacts.org) (miljoenen producten, ook Nederlandse/Belgische merken)
- **Barcodescanner** via de camera (of via een foto), werkt ook op iPhone
- Eigen producten, "snel toevoegen" (alleen kcal), favorieten, recente producten, "zelfde als gisteren"
- Waterteller

**Voortgang**
- Gewicht met **trendlijn** (gemiddelde dat dagelijkse schommelingen wegfiltert) en streefgewicht
- Calorie-inname per dag/week t.o.v. je doel, gemiddelde eiwitinname
- Trainingen per week, totaal volume
- Krachtprogressie per oefening (geschatte 1RM), records en geschiedenis
- Lichaamsmaten (taille, borst, heupen, armen, benen, vetpercentage)

**Doelen**
- Calorie- en macrodoel automatisch berekend (Mifflin-St Jeor × activiteit, ± per doel)
- Eiwit 1,6 g/kg (2,0 g/kg bij afvallen) – boven ~1,6 g/kg levert gemiddeld weinig extra spiergroei op ([Morton e.a., 2018](https://pubmed.ncbi.nlm.nih.gov/28698222/))
- Of zelf handmatig instellen

Alle gegevens blijven **op je telefoon** (geen account, geen server). Via *Profiel → Back-up* exporteer
je een bestand dat je in iCloud Drive/Bestanden kunt bewaren.

## Boodschappenlijst

Bij **Voeding** (winkelwagen-icoon) staat je boodschappenlijst, per afdeling en af te vinken in de winkel.
- **Snel vullen** met een weekpakket; de hoeveelheden kip, kwark, eieren enz. worden berekend uit je eiwitdoel:
  *Eiwitrijke week* (zelf koken), *Blok- of examenweek* (snel en makkelijk) of *Budgetweek*.
- **Wat ik vaak eet**: zet je meest gelogde producten van de afgelopen 2 weken erop.
- Bij elk product kun je kiezen voor **Op boodschappenlijst**.
- **Deel** de lijst als tekst, bijvoorbeeld via WhatsApp of Notities.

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

## Op je iPhone zetten (zonder Apple Developer-account)

### Stap 1 – Zet de app online met GitHub Pages (gratis)

De app bestaat alleen uit statische bestanden (HTML/CSS/JS), dus GitHub Pages kan hem gratis hosten.

1. Zorg dat de map `fitness/` op de `master`-branch staat (merge de pull request / branch).
2. Ga op GitHub naar je repository → **Settings** → **Pages**.
3. Kies bij *Build and deployment* → *Source*: **Deploy from a branch**, branch **master**, map **/ (root)** → **Save**.
4. Na een minuut staat de app op:
   **`https://garszawski.github.io/Scratch-to-Phonegap/fitness/`**

> Een HTTPS-adres is nodig: zonder HTTPS werken de camera (barcodescanner) en offline-modus niet.
> GitHub Pages geeft automatisch HTTPS.

### Stap 2 – Installeren op de iPhone

1. Open de link hierboven in **Safari**.
2. Tik op de **Deel**-knop (vierkantje met pijl omhoog).
3. Kies **Zet op beginscherm** (zie je het niet? Scroll in het menu omlaag of tik op "Meer").
4. Laat **"Open als webapp"** aan staan en tik op **Voeg toe**.

FitLog staat nu als app op je beginscherm. Updates komen vanzelf: na een wijziging op GitHub zie je
de nieuwe versie de volgende keer dat je de app opent.

### Alternatieven om te hosten

| Optie | Hoe | Opmerking |
|---|---|---|
| **GitHub Pages** (aanbevolen) | zie hierboven | gratis, automatische updates bij elke push |
| Netlify Drop | sleep de map `fitness/` naar [app.netlify.com/drop](https://app.netlify.com/drop) | gratis, klaar in 30 seconden |
| Cloudflare Pages | koppel de repo, output-map `fitness` | gratis |
| Lokaal testen | `cd fitness && python3 -m http.server 8000` → `http://localhost:8000` | op je computer; via wifi op je telefoon werkt alles behalve camera/offline (geen HTTPS) |

### Waarom een PWA en geen "echte" App Store-app?

| Manier | Kosten | Nodig | Nadeel |
|---|---|---|---|
| **PWA (deze app)** | gratis | alleen Safari | geen koppeling met Apple Health |
| Xcode + gratis Apple ID | gratis | een Mac | app stopt na **7 dagen**, max. 3 apps, opnieuw installeren |
| AltStore / SideStore | gratis | computer voor installatie | elke 7 dagen verversen |
| TestFlight / App Store | € 99 per jaar | Apple Developer-account + Mac | kosten en review |
| Android | gratis | – | PWA werkt daar ook (Chrome → "App installeren") |

PhoneGap Build (waar deze repo oorspronkelijk voor was) is in 2020 gestopt. Wil je later toch een
App Store-app, dan kun je deze code verpakken met [Capacitor](https://capacitorjs.com) – maar daarvoor
heb je dan wel een Apple Developer-account nodig.

### Beperkingen op iPhone

- Geen toegang tot Apple Health (stappen, hartslag) – dat kan alleen in native apps.
- De rusttimer piept alleen als de app open is; houd het scherm aan tijdens je training.
- iOS bewaart gegevens van beginscherm-apps goed, maar maak toch af en toe een back-up
  (verwijder je de app van je beginscherm, dan zijn de gegevens weg).

---

## Projectstructuur

```
fitness/
├── index.html              app-pagina
├── manifest.webmanifest    naam, icoon, kleuren voor installatie
├── sw.js                   service worker (offline)
├── css/app.css             stijlen (licht + donker thema)
├── icons/                  app-iconen
├── vendor/                 barcodescanner (ZXing, MIT/Apache-2.0)
└── js/
    ├── app.js              start, navigatie
    ├── store.js            opslag (localStorage), records, statistieken
    ├── nutrition.js        calorie- en macroberekening
    ├── off.js              Open Food Facts (zoeken, barcode)
    ├── scanner.js          camera + barcode herkennen
    ├── charts.js           grafieken (SVG, geen externe bibliotheek)
    ├── ui.js               panelen, meldingen, iconen
    ├── data/exercises.js   oefeningen en standaardschema's
    ├── data/foods.js       basisproducten met voedingswaarden
    └── views/              schermen: vandaag, training, voeding, voortgang, profiel
```

Geen build-stap of `npm install` nodig: bestanden aanpassen, pushen, klaar.
Pas je iets aan? Verhoog dan `VERSION` in `sw.js` (bijv. `fitlog-v2`), zodat telefoons de nieuwe
bestanden zeker ophalen.

## Bronnen

- Productdata: © Open Food Facts-bijdragers, [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/)
- Barcode: [barcode-detector](https://github.com/Sec-ant/barcode-detector) / [zxing-wasm](https://github.com/Sec-ant/zxing-wasm) (MIT), [zxing-cpp](https://github.com/zxing-cpp/zxing-cpp) (Apache-2.0)
- FitLog geeft algemene richtlijnen en is geen medisch advies.
