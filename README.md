# IkRedMe (ikredme.nl)

**Alles wat je moet weten, wanneer je er alleen voor staat.**

IkRedMe is een Flutter-app (`dev.plotsklapps.ikredme`) voor Android, iOS, macOS, Windows, Linux & Web voor noodvoorbereiding in **Nederland**: online actueel met live KNMI-weerwaarschuwingen, NL-Alerts, binnenlands nieuws en de officiële Kadaster-kaart (PDOK), en **100% offline bruikbaar** zodra stroom, mobiel netwerk of internet uitvallen.

## Belangrijkste functies
- **Live KNMI-weerwaarschuwingen & online/offline detectie**: Code Groen/Geel/Oranje/Rood via de openbare Meteoalarm NL Atom-feed + actueel NOS Binnenland nieuws, automatisch lokaal gecachet.
- **Volledige Nederlandse *Denk vooruit*-noodbibliotheek (21 gidsen)**: Stroomuitval, cyberaanval & digitale uitval, uitval drinkwater, overstroming, extreem weer, gevaarlijke stoffen/gaslek/straling, brand, desinformatie, EHBO, survival, regionale rampenzenders (alle 12 provincies), PDF-handboeken en offline instructievideo.
- **Interactief *Mijn Noodplan***: Kies je provincie (automatische koppeling met je regionale FM-rampenzender), bereken het officiële 72-uurs water- en contant-geldadvies voor jouw huishouden, vink de 72-uurs checklist af en bewaar verzamelpunten, noodcontacten en afsluitkranen lokaal op je toestel.
- **Kadaster (PDOK) & Offline Kaart van Nederland**:
  - Online straatniveau via de gratis officiële **Kadaster BRT-Achtergrondkaart** (PDOK) + Nederlandse adres- en postcodezoeker via de **PDOK Locatieserver**.
  - **10.959+ Nederlandse noodlocaties** direct offline doorzoekbaar en filterbaar (ziekenhuizen, huisartsenposten, politie, brandweer, AED's, apotheken, drinkwatertappunten en gemeentehuizen).
  - Live **GPS-locatiebepaler** ("Waar ben ik nu?") + **100% offline afstands-, windrichting- en reistijdberekening** (Auto, Fiets, Lopen) en afstandsmeting op de kaart.
  - Op verzoek bij te werken offline **PMTiles v3**-kaart van Nederland via GitHub Releases (zie [docs/GITHUB_MAP_RELEASES.md](docs/GITHUB_MAP_RELEASES.md)).

## Zelf bouwen & testen
Kopieer `secrets.example.json` naar `secrets.json` (staat in `.gitignore`) en vul je eigen gratis OpenRouteService API-key in:
```bash
cp secrets.example.json secrets.json
flutter pub get
flutter analyze
flutter test
flutter run --dart-define-from-file=secrets.json
```

## Offline Nederland-kaart genereren (GitHub Releases)
Deze repository bevat een kant-en-klare GitHub Action (`.github/workflows/release-nl-map.yml`) die automatisch de nieuwste Nederland OpenStreetMap-data van Geofabrik verwerkt tot `nederland.pmtiles` + `plaatsen_nederland.json` + `maps_manifest.json` en publiceert onder **Releases**. Zie [docs/GITHUB_MAP_RELEASES.md](docs/GITHUB_MAP_RELEASES.md) voor de 5 stappen.

## Bronvermelding & Disclaimer
> **Onafhankelijke app:** IkRedMe (`ikredme.nl`) is een onafhankelijk project en **geen** officiële applicatie van de Nederlandse overheid, het KNMI, het Kadaster of een veiligheidsregio.
>
> - Noodplannen en voorbereidingsadviezen zijn gebaseerd op openbare teksten van **Rijksoverheid.nl** / **Denk vooruit** (`denkvooruit.nl`, **CC0 1.0 Publiek Domein**).
> - Online kaart en adreszoeker: **© Kadaster / PDOK** (BRT-Achtergrondkaart & Locatieserver, **CC-BY 4.0**).
> - Offline basiskaart & noodlocaties: **© OpenStreetMap-bijdragers** (**ODbL 1.0**) via Geofabrik en Overpass.
> - Live weerwaarschuwingen: **KNMI** via Meteoalarm NL.
