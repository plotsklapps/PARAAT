# PARAAT Nederland

**Alles wat je moet weten, wanneer je er alleen voor staat.**

PARAAT is een open-source Flutter-app (Android, iOS, macOS, Windows, Linux & Web) voor noodvoorbereiding in **Nederland**: online actueel met live KNMI-weerwaarschuwingen, binnenlands nieuws en OpenStreetMap A→B routeberekening, en **100% offline bruikbaar** zodra stroom, mobiel netwerk of internet uitvallen.

## Belangrijkste functies
- **Live KNMI-weerwaarschuwingen & online/offline detectie**: Code Groen/Geel/Oranje/Rood via de openbare Meteoalarm NL Atom-feed + actueel NOS Binnenland nieuws, automatisch lokaal gecachet.
- **Volledige Nederlandse *Denk vooruit*-noodbibliotheek (21 gidsen)**: Stroomuitval, cyberaanval & digitale uitval, uitval drinkwater, overstroming, extreem weer, gevaarlijke stoffen/gaslek/straling, brand, desinformatie, EHBO, survival, regionale rampenzenders (alle 12 provincies), PDF-handboeken en offline instructievideo.
- **Interactief *Mijn Noodplan***: Kies je provincie (automatische koppeling met je regionale FM-rampenzender), bereken het officiële 72-uurs water- en contant-geldadvies voor jouw huishouden, vink de 72-uurs checklist af en bewaar verzamelpunten, noodcontacten en afsluitkranen lokaal op je toestel.
- **OpenStreetMap & Offline Kaart van Nederland**:
  - Online straatniveau OpenStreetMap + Nederlandse adreszoeker (Nominatim) + **A→B routeplanner** voor **Auto, Fiets en Lopen** (OSRM) met afstand en reistijd.
  - Sla noodroutes lokaal op zodat ze zonder internet direct op de offline kaart zichtbaar blijven (inclusief live GPS-positie en offline directe koers-/tijdschatting).
  - Op verzoek bij te werken offline **PMTiles v3**-kaart van Nederland via GitHub Releases (zie [docs/GITHUB_MAP_RELEASES.md](docs/GITHUB_MAP_RELEASES.md)).

## Zelf bouwen & testen
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Offline Nederland-kaart genereren (GitHub Releases)
Deze repository bevat een kant-en-klare GitHub Action (`.github/workflows/release-nl-map.yml`) die automatisch de nieuwste Nederland OpenStreetMap-data van Geofabrik verwerkt tot `nederland.pmtiles` + `maps_manifest.json` en publiceert onder **Releases**. Zie [docs/GITHUB_MAP_RELEASES.md](docs/GITHUB_MAP_RELEASES.md) voor de 5 stappen.

## Bronvermelding & Disclaimer
> **Onafhankelijke app:** PARAAT is een onafhankelijk open-source project en **geen** officiële applicatie van de Nederlandse overheid, het KNMI of een veiligheidsregio.
>
> - Noodplannen en voorbereidingsadviezen zijn gebaseerd op openbare teksten van **Rijksoverheid.nl** / **Denk vooruit** (`denkvooruit.nl`, **CC0 1.0 Publiek Domein**).
> - Kaart- en routingdata: **© OpenStreetMap-bijdragers** (**ODbL 1.0**) via OpenStreetMap, Geofabrik, Nominatim en OSRM.
> - Live weerwaarschuwingen: **KNMI** via Meteoalarm NL.
