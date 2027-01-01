#!/usr/bin/env python3
"""
Rendert raster PNG-tegels van Nederland vanaf een lokale TileServer GL instantie
(op basis van Geofabrik OpenStreetMap data) en verpakt deze direct in een
spec-compliant PMTiles v3 archief + maps_manifest.json voor GitHub Releases.
"""
import argparse
import concurrent.futures
import datetime
import gzip
import json
import math
import os
import struct
import urllib.request

# Bounding box voor geheel Nederland (incl. Waddeneilanden en Zuid-Limburg)
NL_MIN_LON = 3.25
NL_MAX_LON = 7.30
NL_MIN_LAT = 50.70
NL_MAX_LAT = 53.60


def lonlat_to_tile(lon: float, lat: float, z: int):
    n = 1 << z
    x = int((lon + 180.0) / 360.0 * n)
    lat_rad = math.radians(lat)
    y = int((1.0 - math.log(math.tan(lat_rad) + 1.0 / math.cos(lat_rad)) / math.pi) / 2.0 * n)
    return max(0, min(n - 1, x)), max(0, min(n - 1, y))


def _rot(n: int, x: int, y: int, rx: int, ry: int):
    if ry == 0:
        if rx == 1:
            x = n - 1 - x
            y = n - 1 - y
        x, y = y, x
    return x, y


def zxy_to_tile_id(z: int, x: int, y: int) -> int:
    if z == 0:
        return 0
    base_id = ((1 << (2 * z)) - 1) // 3
    n = 1 << z
    tx, ty = x, y
    d = 0
    s = n // 2
    while s > 0:
        rx = 1 if (tx & s) > 0 else 0
        ry = 1 if (ty & s) > 0 else 0
        d += s * s * ((3 * rx) ^ ry)
        tx, ty = _rot(s, tx, ty, rx, ry)
        s //= 2
    return base_id + d


def write_varint(out: bytearray, val: int):
    while val >= 0x80:
        out.append((val & 0x7F) | 0x80)
        val >>= 7
    out.append(val)


def serialize_directory(entries) -> bytes:
    buf = bytearray()
    write_varint(buf, len(entries))
    last_id = 0
    for tile_id, _, _, _ in entries:
        write_varint(buf, tile_id - last_id)
        last_id = tile_id
    for _, _, _, run_length in entries:
        write_varint(buf, run_length)
    for _, _, length, _ in entries:
        write_varint(buf, length)
    for idx, (_, offset, length, _) in enumerate(entries):
        if idx > 0 and offset == entries[idx - 1][1] + entries[idx - 1][2]:
            write_varint(buf, 0)
        else:
            write_varint(buf, offset + 1)
    return gzip.compress(bytes(buf))


def fetch_tile(args):
    url_tpl, z, x, y = args
    url = url_tpl.format(z=z, x=x, y=y)
    req = urllib.request.Request(url, headers={"User-Agent": "IkRedMe-MapBuilder/1.0"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        data = resp.read()
    return zxy_to_tile_id(z, x, y), data


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--tile-url-template", required=True)
    parser.add_argument("--min-zoom", type=int, default=6)
    parser.add_argument("--max-zoom", type=int, default=12)
    parser.add_argument("--version", required=True)
    parser.add_argument("--repo", required=True)
    parser.add_argument("--output-dir", required=True)
    parser.add_argument("--workers", type=int, default=8)
    args = parser.parse_args()

    coords = []
    for z in range(args.min_zoom, args.max_zoom + 1):
        x0, y1 = lonlat_to_tile(NL_MIN_LON, NL_MIN_LAT, z)
        x1, y0 = lonlat_to_tile(NL_MAX_LON, NL_MAX_LAT, z)
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                coords.append((args.tile_url_template, z, x, y))

    print(f"Rendering {len(coords)} PNG tiles for Nederland (z{args.min_zoom}..z{args.max_zoom})...")

    tiles = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        for idx, res in enumerate(pool.map(fetch_tile, coords), start=1):
            tiles.append(res)
            if idx % 250 == 0 or idx == len(coords):
                print(f"Progress: {idx}/{len(coords)} tiles")

    tiles.sort(key=lambda item: item[0])

    os.makedirs(args.output_dir, exist_ok=True)
    pmtiles_path = os.path.join(args.output_dir, "nederland.pmtiles")

    # Dedupliceer identieke tegels (bijv. egale zee-tegels) om bestandsgrootte te halveren!
    tile_data = bytearray()
    dedup_offsets = {}
    entries = []
    for tid, png in tiles:
        existing = dedup_offsets.get(png)
        if existing is not None:
            off, length = existing
        else:
            off = len(tile_data)
            length = len(png)
            tile_data.extend(png)
            dedup_offsets[png] = (off, length)
        entries.append((tid, off, length, 1))

    root_dir = serialize_directory(entries)
    metadata = gzip.compress(
        json.dumps(
            {
                "name": f"IkRedMe Nederland Offline Kaart ({args.version})",
                "description": "OpenStreetMap offline kaart van Nederland",
                "attribution": "© OpenStreetMap-bijdragers (ODbL)",
                "format": "png",
            }
        ).encode("utf-8")
    )

    root_dir_offset = 127
    root_dir_length = len(root_dir)
    metadata_offset = root_dir_offset + root_dir_length
    metadata_length = len(metadata)
    leaf_dirs_offset = metadata_offset + metadata_length
    leaf_dirs_length = 0
    tile_data_offset = leaf_dirs_offset + leaf_dirs_length
    tile_data_length = len(tile_data)

    header = bytearray(127)
    header[0:7] = b"PMTiles"
    header[7] = 3
    struct.pack_into(
        "<QQQQQQQQQQQ",
        header,
        8,
        root_dir_offset, root_dir_length,
        metadata_offset, metadata_length,
        leaf_dirs_offset, leaf_dirs_length,
        tile_data_offset, tile_data_length,
        len(entries), len(entries), len(dedup_offsets),
    )
    header[96] = 1
    header[97] = 2  # internal_compression = GZIP
    header[98] = 1  # tile_compression = NONE (PNG)
    header[99] = 2  # tile_type = PNG
    header[100] = args.min_zoom
    header[101] = args.max_zoom
    struct.pack_into(
        "<iiii",
        header,
        102,
        int(NL_MIN_LON * 1e7), int(NL_MIN_LAT * 1e7),
        int(NL_MAX_LON * 1e7), int(NL_MAX_LAT * 1e7),
    )
    header[118] = 7
    struct.pack_into("<ii", header, 119, int(5.29 * 1e7), int(52.13 * 1e7))

    with open(pmtiles_path, "wb") as f:
        f.write(header)
        f.write(root_dir)
        f.write(metadata)
        f.write(tile_data)

    size_bytes = os.path.getsize(pmtiles_path)
    print(f"Created {pmtiles_path} ({size_bytes / (1024 * 1024):.1f} MB, {len(dedup_offsets)} unique tiles)")

    places_path = os.path.join(args.output_dir, "plaatsen_nederland.json")
    places_size = os.path.getsize(places_path) if os.path.exists(places_path) else 0
    places_count = 0
    if os.path.exists(places_path):
        with open(places_path, "r", encoding="utf-8") as pf:
            places_count = len(json.load(pf))

    radio_path = os.path.join(args.output_dir, "radio_streams.json")
    radio_count = 0
    if os.path.exists(radio_path):
        with open(radio_path, "r", encoding="utf-8") as rf:
            radio_data = json.load(rf)
            radio_count = len(radio_data.get("streams", {}))

    manifest = {
        "version": args.version,
        "releasedAt": datetime.datetime.utcnow().strftime("%Y-%m-%d"),
        "pmtilesUrl": f"https://github.com/{args.repo}/releases/latest/download/nederland.pmtiles",
        "sizeBytes": size_bytes,
        "minZoom": args.min_zoom,
        "maxZoom": args.max_zoom,
        "placesUrl": f"https://github.com/{args.repo}/releases/latest/download/plaatsen_nederland.json" if places_size > 0 else "",
        "placesSizeBytes": places_size,
        "placesCount": places_count,
        "radioStreamsUrl": f"https://github.com/{args.repo}/releases/latest/download/radio_streams.json" if radio_count > 0 else "",
        "radioStreamsCount": radio_count,
        "notes": f"OpenStreetMap Nederland (Geofabrik) • zoom {args.min_zoom}–{args.max_zoom} • {places_count} actuele noodlocaties • {radio_count} rampenzenders • © OpenStreetMap-bijdragers",
    }
    manifest_path = os.path.join(args.output_dir, "maps_manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
    print(f"Created {manifest_path}")


if __name__ == "__main__":
    main()
