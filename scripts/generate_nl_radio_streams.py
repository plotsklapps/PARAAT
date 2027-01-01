#!/usr/bin/env python3
"""
Verifieert elk kwartaal de 18 officiële Nederlandse publieke & regionale
rampenzender-streams en schrijft `radio_streams.json` voor de IkRedMe Release.
"""

import argparse
import datetime
import json
import os
import urllib.request

DEFAULT_STREAMS = {
    "npo_radio_1": "https://icecast.omroep.nl/radio1-bb-mp3",
    "npo_radio_2": "https://icecast.omroep.nl/radio2-bb-mp3",
    "npo_3fm": "https://icecast.omroep.nl/3fm-bb-mp3",
    "npo_klassiek": "https://icecast.omroep.nl/radio4-bb-mp3",
    "npo_radio_5": "https://icecast.omroep.nl/radio5-bb-mp3",
    "rtv_noord": "https://media.rtvnoord.nl/icecast/rtvnoord/radio",
    "omrop_fryslan": "https://d3pvma9xb2775h.cloudfront.net/icecast/omropfryslan/radio.mp3",
    "rtv_drenthe": "https://cdn.rtvdrenthe.nl/icecast/rtvdrenthe/rtvradio",
    "rtv_oost": "https://d34cg2bnc08ruf.cloudfront.net/icecast/rtvoost/radio-oost-mp3",
    "omroep_gelderland": "https://d2od87akyl46nm.cloudfront.net/icecast/omroepgelderland/radiogelderland",
    "omroep_flevoland": "https://stream.omroepflevoland.nl/icecast/omroepflevoland/stream1",
    "rtv_utrecht": "https://d18rwjdhpr8dcw.cloudfront.net/icecast/rtvutrecht/radiomutrecht-bb-mp3",
    "nh_radio": "https://ice.cr1.streamzilla.xlcdn.com:8000/sz=nhnieuws=NHRadio_mp3",
    "omroep_west": "https://d3jhv0ayn0z3fg.cloudfront.net/icecast/omroepwest/radio",
    "rijnmond": "https://d2e9xgjjdd9cr5.cloudfront.net/icecast/rijnmond/radio-mp3",
    "omroep_zeeland": "https://d3isaxd2t6q8zm.cloudfront.net/icecast/omroepzeeland/omroepzeeland_radio",
    "omroep_brabant": "https://av.omroepbrabant.nl/icecast/omroepbrabant/mp3hq",
    "l1_radio": "https://d34pj260kw1xmk.cloudfront.net/icecast/l1/radio-bb-mp3",
}


def verify_url(url: str) -> bool:
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "IkRedMe-Nederland/1.2", "Icy-MetaData": "0"},
    )
    try:
        with urllib.request.urlopen(req, timeout=8) as resp:
            return 200 <= resp.status < 400
    except Exception:
        return False


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()

    verified_count = 0
    for station_id, url in DEFAULT_STREAMS.items():
        ok = verify_url(url)
        status = "OK" if ok else "WARN"
        if ok:
            verified_count += 1
        print(f"[{status}] {station_id}: {url}")

    payload = {
        "version": args.version,
        "releasedAt": datetime.datetime.utcnow().strftime("%Y-%m-%d"),
        "verifiedCount": verified_count,
        "totalCount": len(DEFAULT_STREAMS),
        "streams": DEFAULT_STREAMS,
    }
    os.makedirs(os.path.dirname(os.path.abspath(args.output)), exist_ok=True)
    with open(args.output, "w", encoding="utf-8") as fh:
        json.dump(payload, fh, indent=2, ensure_ascii=False)
    print(f"Wrote {args.output} ({verified_count}/{len(DEFAULT_STREAMS)} verified)")


if __name__ == "__main__":
    main()
