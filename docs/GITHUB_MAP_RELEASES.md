# GitHub Releases inrichten voor PARAAT Nederland Kaartupdates

Met deze handleiding zet je in 5 minuten je eigen gratis OpenStreetMap Nederland-kaartrelease op GitHub op (zonder maandelijkse cloudkosten).

## Waar komt de kaartdata vandaan?
De GitHub Action downloadt automatisch het officiële gratis OpenStreetMap-bestand voor Nederland van **Geofabrik**:
- `https://download.geofabrik.de/europe/netherlands-latest.osm.pbf`

Je hoeft dit dus **niet** op je eigen computer te downloaden — GitHub’s gratis servers halen het bestand op, bouwen `nederland.pmtiles` + `maps_manifest.json` en zetten die direct in jouw GitHub Release!

## Stap-voor-stap inrichten op GitHub
1. **Maak een openbare GitHub repository** (of gebruik je bestaande PARAAT-repository op GitHub; *openbaar* is vereist zodat gebruikers zonder inloggen kunnen downloaden).
2. **Push dit project** (inclusief `.github/workflows/release-nl-map.yml` en `scripts/pack_raster_pmtiles.py`) naar GitHub.
3. **Geef Actions schrijfrechten voor Releases** (eenmalig):
   - Ga in je repository naar **Settings → Actions → General → Workflow permissions**.
   - Kies **Read and write permissions** en klik op **Save**.
4. **Draai je eerste kaart-release met 1 klik**:
   - Ga naar het tabblad **Actions** → klik links op **Build & Release Nederland Offline Kaart (OSM -> PMTiles)**.
   - Klik rechts op **Run workflow**, kies `max_zoom = 12` (aanrader voor eerste test, ~5–10 min, ~60 MB) of `13` (extra detail, ~200 MB) en klik op **Run workflow**.
5. **Koppel je vaste URL aan PARAAT**:
   - Zodra de workflow groen is, zie je onder **Releases** twee bestanden staan: `nederland.pmtiles` en `maps_manifest.json`.
   - Jouw vaste update-URL is altijd:
     ```text
     https://github.com/<JOUW-GEBRUIKERSNAAM>/<JOUW-REPO>/releases/latest/download/maps_manifest.json
     ```
   - Plak deze URL in de app onder **Kaarten → Kaartupdate** (of zet hem als `defaultMapManifestUrl` in `lib/app/app_state.dart` voordat je de app naar de Play Store / App Store stuurt).

## Later updaten
- De workflow draait automatisch **1× per kwartaal** (1 jan / 1 apr / 1 jul / 1 okt) en werkt de `latest` release bij.
- Je kunt op elk moment tussendoor op **Run workflow** klikken voor een handmatige update.
- Gebruikers tikken in PARAAT op **Kaarten → Kaartupdate → Controleer op kaartupdate** om op verzoek de nieuwe kaart binnen te halen.
