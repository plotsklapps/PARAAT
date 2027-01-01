#!/usr/bin/env python3
"""
Haalt alle actuele Nederlandse noodlocaties op uit OpenStreetMap (Overpass API):
- Ziekenhuizen, huisartsenposten, politiebureaus, brandweerkazernes
- Openbare AED's, apotheken, drinkwatertappunten en gemeentehuizen
Wordt zowel lokaal als automatisch elk kwartaal door GitHub Actions gedraaid.
"""
import argparse
import json
import os
import time
import urllib.parse
import urllib.request

OVERPASS_URLS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
]

NL_CITIES = [
    {"name": "Amsterdam", "region": "Noord-Holland", "country": "Nederland", "kind": "stad", "lat": 52.3676, "lng": 4.9041},
    {"name": "Rotterdam", "region": "Zuid-Holland", "country": "Nederland", "kind": "stad", "lat": 51.9244, "lng": 4.4777},
    {"name": "Den Haag", "region": "Zuid-Holland", "country": "Nederland", "kind": "stad", "lat": 52.0705, "lng": 4.3007},
    {"name": "Utrecht", "region": "Utrecht", "country": "Nederland", "kind": "stad", "lat": 52.0907, "lng": 5.1214},
    {"name": "Eindhoven", "region": "Noord-Brabant", "country": "Nederland", "kind": "stad", "lat": 51.4416, "lng": 5.4697},
    {"name": "Groningen", "region": "Groningen", "country": "Nederland", "kind": "stad", "lat": 53.2194, "lng": 6.5665},
    {"name": "Tilburg", "region": "Noord-Brabant", "country": "Nederland", "kind": "stad", "lat": 51.5555, "lng": 5.0913},
    {"name": "Almere", "region": "Flevoland", "country": "Nederland", "kind": "stad", "lat": 52.3508, "lng": 5.2647},
    {"name": "Breda", "region": "Noord-Brabant", "country": "Nederland", "kind": "stad", "lat": 51.5719, "lng": 4.7683},
    {"name": "Nijmegen", "region": "Gelderland", "country": "Nederland", "kind": "stad", "lat": 51.8426, "lng": 5.8546},
    {"name": "Enschede", "region": "Overijssel", "country": "Nederland", "kind": "stad", "lat": 52.2215, "lng": 6.8937},
    {"name": "Arnhem", "region": "Gelderland", "country": "Nederland", "kind": "stad", "lat": 51.9851, "lng": 5.8987},
    {"name": "Haarlem", "region": "Noord-Holland", "country": "Nederland", "kind": "stad", "lat": 52.3874, "lng": 4.6462},
    {"name": "Zwolle", "region": "Overijssel", "country": "Nederland", "kind": "stad", "lat": 52.5168, "lng": 6.0830},
    {"name": "Maastricht", "region": "Limburg", "country": "Nederland", "kind": "stad", "lat": 50.8514, "lng": 5.6910},
    {"name": "Leeuwarden", "region": "Friesland", "country": "Nederland", "kind": "stad", "lat": 53.2012, "lng": 5.7999},
    {"name": "Middelburg", "region": "Zeeland", "country": "Nederland", "kind": "stad", "lat": 51.4988, "lng": 3.6109},
    {"name": "'s-Hertogenbosch", "region": "Noord-Brabant", "country": "Nederland", "kind": "stad", "lat": 51.6978, "lng": 5.3037},
    {"name": "Assen", "region": "Drenthe", "country": "Nederland", "kind": "stad", "lat": 52.9925, "lng": 6.5649},
    {"name": "Lelystad", "region": "Flevoland", "country": "Nederland", "kind": "stad", "lat": 52.5185, "lng": 5.4714},
    {"name": "Alkmaar", "region": "Noord-Holland", "country": "Nederland", "kind": "stad", "lat": 52.6324, "lng": 4.7534},
    {"name": "Apeldoorn", "region": "Gelderland", "country": "Nederland", "kind": "stad", "lat": 52.2112, "lng": 5.9699},
    {"name": "Amersfoort", "region": "Utrecht", "country": "Nederland", "kind": "stad", "lat": 52.1561, "lng": 5.3878},
    {"name": "Venlo", "region": "Limburg", "country": "Nederland", "kind": "stad", "lat": 51.3704, "lng": 6.1724},
    {"name": "Leiden", "region": "Zuid-Holland", "country": "Nederland", "kind": "stad", "lat": 52.1601, "lng": 4.4970},
    {"name": "Dordrecht", "region": "Zuid-Holland", "country": "Nederland", "kind": "stad", "lat": 51.8133, "lng": 4.6901},
    {"name": "Den Helder", "region": "Noord-Holland", "country": "Nederland", "kind": "stad", "lat": 52.9563, "lng": 4.7608},
    {"name": "Emmen", "region": "Drenthe", "country": "Nederland", "kind": "stad", "lat": 52.7858, "lng": 6.8976},
]

QUERY_CORE = """
[out:json][timeout:60];
area["ISO3166-1"="NL"]->.nl;
(
  nwr["amenity"="hospital"](area.nl);
  nwr["amenity"="police"](area.nl);
  nwr["amenity"="fire_station"](area.nl);
  nwr["amenity"="townhall"](area.nl);
  nwr["amenity"="pharmacy"](area.nl);
  nwr["amenity"="clinic"]["name"~"Huisartsenpost|HAP|Spoedpost",i](area.nl);
  nwr["healthcare"="clinic"]["name"~"Huisartsenpost|HAP|Spoedpost",i](area.nl);
  nwr["amenity"="doctors"]["name"~"Huisartsenpost|HAP|Spoedpost",i](area.nl);
);
out center tags;
"""

QUERY_EXTRA = """
[out:json][timeout:90];
area["ISO3166-1"="NL"]->.nl;
(
  nwr["emergency"="defibrillator"](area.nl);
  nwr["amenity"="drinking_water"](area.nl);
);
out center tags;
"""


def fetch_overpass(query: str):
    data = urllib.parse.urlencode({"data": query}).encode("utf-8")
    last_err = None
    for url in OVERPASS_URLS:
        for attempt in range(2):
            try:
                print(f"Querying {url} (attempt {attempt + 1}) ...")
                req = urllib.request.Request(
                    url,
                    data=data,
                    headers={"User-Agent": "IkRedMe-Nederland/1.3 (GitHub Actions)"},
                )
                with urllib.request.urlopen(req, timeout=100) as resp:
                    return json.loads(resp.read().decode("utf-8"))
            except Exception as e:
                print(f"Failed {url}: {e}")
                last_err = e
                time.sleep(3)
    raise RuntimeError(f"Overpass fetch failed: {last_err}")


def classify(tags: dict):
    name = (tags.get("name") or "").strip()
    amenity = (tags.get("amenity") or "").strip().lower()
    emergency = (tags.get("emergency") or "").strip().lower()
    lower_name = name.lower()

    if emergency == "defibrillator":
        return "aed"
    if "huisartsenpost" in lower_name or "spoedpost" in lower_name or lower_name.startswith("hap "):
        return "huisartsenpost"
    if amenity == "hospital":
        return "ziekenhuis"
    if amenity == "police":
        return "politie"
    if amenity == "fire_station":
        return "brandweer"
    if amenity == "pharmacy":
        return "apotheek"
    if amenity == "drinking_water":
        return "drinkwater"
    if amenity == "townhall":
        return "gemeentehuis"
    return None


def build_address(tags: dict) -> str:
    street = (tags.get("addr:street") or "").strip()
    housenr = (tags.get("addr:housenumber") or "").strip()
    postcode = (tags.get("addr:postcode") or "").strip()
    city = (tags.get("addr:city") or tags.get("addr:town") or tags.get("addr:village") or "").strip()

    line1 = " ".join(p for p in (street, housenr) if p)
    line2 = " ".join(p for p in (postcode, city) if p)
    return ", ".join(p for p in (line1, line2) if p)


def build_notes(kind: str, tags: dict) -> str:
    parts = []
    loc = (
        tags.get("defibrillator:location:nl")
        or tags.get("defibrillator:location")
        or tags.get("description:nl")
        or tags.get("description")
        or ""
    ).strip()
    if loc:
        parts.append(loc[:140])
    hours = (tags.get("opening_hours") or "").strip()
    if hours:
        if hours == "24/7":
            parts.append("24/7 toegankelijk")
        elif kind in ("aed", "apotheek", "huisartsenpost"):
            parts.append(f"Open: {hours[:60]}")
    if kind == "aed":
        locked = (tags.get("locked") or "").strip().lower()
        if locked == "yes":
            parts.append("Kast met pincode (via 112)")
        indoor = (tags.get("indoor") or "").strip().lower()
        if indoor == "yes":
            parts.append("Binnenlocatie")
        elif indoor == "no":
            parts.append("Buitenlocatie")
    return " • ".join(parts)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--output",
        default="work/release/plaatsen_nederland.json",
        help="Pad waar plaatsen_nederland.json wordt opgeslagen",
    )
    args = parser.parse_args()

    raw1 = fetch_overpass(QUERY_CORE)
    elements = list(raw1.get("elements", []))
    time.sleep(2)
    raw2 = fetch_overpass(QUERY_EXTRA)
    elements.extend(raw2.get("elements", []))

    defaults = {
        "ziekenhuis": "Ziekenhuis",
        "huisartsenpost": "Huisartsenpost",
        "politie": "Politiebureau",
        "brandweer": "Brandweerkazerne",
        "aed": "AED",
        "apotheek": "Apotheek",
        "drinkwater": "Drinkwatertappunt",
        "gemeentehuis": "Gemeentehuis",
    }

    seen = set()
    pois = []
    counts = {k: 0 for k in defaults}

    for el in elements:
        tags = el.get("tags") or {}
        kind = classify(tags)
        if not kind:
            continue
        access = (tags.get("access") or "").strip().lower()
        if access in ("private", "no"):
            continue

        lat = el.get("lat") or (el.get("center") or {}).get("lat")
        lng = el.get("lon") or (el.get("center") or {}).get("lon")
        if lat is None or lng is None:
            continue
        if not (50.70 <= lat <= 53.60 and 3.25 <= lng <= 7.30):
            continue

        city = (tags.get("addr:city") or tags.get("addr:town") or tags.get("addr:village") or "").strip()
        name = (tags.get("name") or "").strip()
        if not name:
            street = (tags.get("addr:street") or "").strip()
            if kind in ("aed", "drinkwater") and street:
                name = f"{defaults[kind]} {street}".strip()
            elif city:
                name = f"{defaults[kind]} {city}".strip()
            else:
                name = defaults[kind]

        prec = 4 if kind in ("aed", "drinkwater") else 3
        dedup_key = (kind, name.lower(), round(lat, prec), round(lng, prec))
        if dedup_key in seen:
            continue
        seen.add(dedup_key)

        address = build_address(tags)
        phone = (tags.get("phone") or tags.get("contact:phone") or "").strip()
        notes = build_notes(kind, tags)

        entry = {
            "name": name,
            "region": city if city else "Nederland",
            "country": "Nederland",
            "kind": kind,
            "lat": round(float(lat), 5),
            "lng": round(float(lng), 5),
        }
        if address:
            entry["address"] = address
        if phone:
            entry["phone"] = phone
        if notes:
            entry["notes"] = notes

        pois.append(entry)
        counts[kind] += 1

    order = {
        "ziekenhuis": 0,
        "huisartsenpost": 1,
        "politie": 2,
        "brandweer": 3,
        "gemeentehuis": 4,
        "apotheek": 5,
        "aed": 6,
        "drinkwater": 7,
    }
    pois.sort(key=lambda x: (order.get(x["kind"], 9), x["name"]))

    combined = NL_CITIES + pois
    os.makedirs(os.path.dirname(os.path.abspath(args.output)), exist_ok=True)
    with open(args.output, "w", encoding="utf-8") as f:
        json.dump(combined, f, ensure_ascii=False, separators=(",", ":"))

    size_kb = os.path.getsize(args.output) / 1024.0
    print(f"Saved {len(combined)} entries to {args.output} ({size_kb:.1f} KB)")
    print(f"Breakdown: {counts}")


if __name__ == "__main__":
    main()
