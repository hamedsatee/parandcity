#!/usr/bin/env python3
"""Convert a small Overpass JSON extract into compact local game coordinates."""
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "osm_raw.json"
OUT = ROOT / "data" / "parand_phases_1_6.json"
ORIGIN_LAT = 35.49
ORIGIN_LON = 50.95
METERS_PER_DEG_LAT = 111_320.0
METERS_PER_DEG_LON = 111_320.0 * math.cos(math.radians(ORIGIN_LAT))


def local_xy(lat: float, lon: float) -> list[float]:
    x = (lon - ORIGIN_LON) * METERS_PER_DEG_LON
    z = -(lat - ORIGIN_LAT) * METERS_PER_DEG_LAT
    return [round(x, 2), round(z, 2)]


def numeric_tag(value, default: float) -> float:
    """Read the first numeric value from OSM tags such as '12 m' or '3;4'."""
    match = re.search(r"[-+]?(?:\d+(?:\.\d*)?|\.\d+)", str(value))
    if not match:
        return default
    try:
        number = float(match.group(0))
        return number if math.isfinite(number) else default
    except ValueError:
        return default


def road_width(tags: dict) -> float:
    highway = tags.get("highway", "")
    widths = {
        "motorway": 18, "trunk": 16, "primary": 14, "secondary": 11,
        "tertiary": 9, "residential": 7, "unclassified": 6,
        "service": 4.5, "living_street": 5, "footway": 2.5,
        "pedestrian": 4, "path": 2.5, "track": 3.5,
    }
    return float(widths.get(highway, 6))


def main() -> None:
    raw = json.loads(RAW.read_text(encoding="utf-8"))
    features = []
    for element in raw.get("elements", []):
        if element.get("type") != "way":
            continue
        tags = element.get("tags") or {}
        geometry = element.get("geometry") or []
        if len(geometry) < 2:
            continue
        try:
            points = [
                local_xy(float(point["lat"]), float(point["lon"]))
                for point in geometry
            ]
        except (KeyError, TypeError, ValueError):
            continue

        if "highway" in tags:
            features.append({
                "kind": "road",
                "width": road_width(tags),
                "points": points,
            })

        if "building" in tags and len(points) >= 3:
            levels = numeric_tag(tags.get("building:levels", 2), 2.0)
            height = numeric_tag(tags.get("height"), levels * 3.0)
            features.append({
                "kind": "building",
                "height": max(3.0, min(height, 60.0)),
                "points": points,
            })

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(
        json.dumps({
            "source": "OpenStreetMap",
            "license": "ODbL-1.0",
            "origin": {"lat": ORIGIN_LAT, "lon": ORIGIN_LON},
            "features": features,
        }, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    print(f"Wrote {len(features)} map features to {OUT}")


if __name__ == "__main__":
    main()
