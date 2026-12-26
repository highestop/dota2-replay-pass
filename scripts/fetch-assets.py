#!/usr/bin/env python3
"""Fetch offline Dota 2 hero portraits, hero renders, item icons, and catalog.json."""

import concurrent.futures
import json
import os
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from pathlib import Path

PROJECT_DIR = Path(__file__).resolve().parent.parent
RES_DIR = PROJECT_DIR / "Sources" / "Dota2ReplayPass" / "Resources"
HEROES_DIR = RES_DIR / "HeroesVert"
ITEMS_DIR = RES_DIR / "Items"
RENDERS_DIR = RES_DIR / "HeroRenders"

CDN_BASES = [
    "https://cdn.cloudflare.steamstatic.com",
    "https://cdn.steamstatic.com",
]

HEADERS = {"User-Agent": "Dota2ReplayPassAssetFetcher/1.0"}

def load_zh_names(feed, key):
    """Official Simplified Chinese names by ID, or an empty map when the feed is unavailable."""
    url = f"https://www.dota2.com/datafeed/{feed}?language=schinese"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=15) as resp:
            entries = json.loads(resp.read().decode("utf-8"))["result"]["data"][key]
        names = {int(e["id"]): e["name_loc"] for e in entries if e.get("name_loc")}
        print(f"Loaded {len(names)} Chinese names from {feed}.")
        return names
    except Exception as e:
        print(f"Note: could not load Chinese names from {feed} ({e}); falling back to English.")
        return {}

def fetch_json(url):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=25) as resp:
        return json.loads(resp.read().decode("utf-8"))

def download_bytes(path_suffix):
    for base in CDN_BASES:
        url = base + path_suffix
        try:
            req = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=15) as resp:
                if resp.status == 200:
                    return resp.read()
        except Exception:
            continue
    return None

def convert_with_sips(src_bytes, src_ext, dst_path, crop_center_vertical=False, max_h=168):
    with tempfile.NamedTemporaryFile(suffix=src_ext, delete=False) as tf:
        tf.write(src_bytes)
        tmp_in = tf.name
    try:
        if crop_center_vertical:
            # Landscape 256x144 -> center crop to 124x144 portrait (aspect ~0.86 like Dota 2 vert)
            subprocess.run(
                ["sips", "-c", "144", "124", tmp_in, "--out", tmp_in],
                check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
            )
        subprocess.run(
            ["sips", "-s", "format", "jpeg", "-s", "formatOptions", "86",
             "--resampleHeight", str(max_h), tmp_in, "--out", str(dst_path)],
            check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
        )
    finally:
        if os.path.exists(tmp_in):
            os.unlink(tmp_in)

def fetch_hero(hero):
    slug = hero["slug"]
    dst = HEROES_DIR / f"{slug}.jpg"
    if dst.exists() and dst.stat().st_size > 500:
        return (slug, "cached")
    # 1. Try classic vertical portrait (exact Dota 2 replay list style!)
    data = download_bytes(f"/apps/dota2/images/heroes/{slug}_vert.jpg")
    if data and len(data) > 500:
        convert_with_sips(data, ".jpg", dst, crop_center_vertical=False, max_h=168)
        return (slug, "vert")
    # 2. Fallback for newest heroes: center-crop dota_react landscape portrait
    data = download_bytes(f"/apps/dota2/images/dota_react/heroes/{slug}.png")
    if data and len(data) > 500:
        convert_with_sips(data, ".png", dst, crop_center_vertical=True, max_h=168)
        return (slug, "react-crop")
    return (slug, "missing")

def fetch_render(hero):
    """Transparent full-body render for the poster, stored as 800 px HEIC (about 35 KB each)."""
    slug = hero["slug"]
    dst = RENDERS_DIR / f"{slug}.heic"
    if dst.exists() and dst.stat().st_size > 500:
        return (slug, "cached")
    data = download_bytes(f"/apps/dota2/videos/dota_react/heroes/renders/{slug}.png")
    if not data:
        return (slug, "missing")
    with tempfile.NamedTemporaryFile(suffix=".png") as tf:
        tf.write(data)
        tf.flush()
        subprocess.run(
            ["sips", "-s", "format", "heic", "-s", "formatOptions", "40", "-Z", "800",
             tf.name, "--out", str(dst)],
            check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
        )
    return (slug, "ok")

def fetch_item(item):
    slug = item["slug"]
    dst = ITEMS_DIR / f"{slug}.jpg"
    if dst.exists() and dst.stat().st_size > 200:
        return (slug, "cached")
    if slug.startswith("recipe"):
        return (slug, "skipped-recipe")
    img_path = item.get("img") or f"/apps/dota2/images/dota_react/items/{slug}.png"
    img_path = img_path.split("?")[0]
    data = download_bytes(img_path)
    if data and len(data) > 200:
        ext = ".png" if img_path.endswith(".png") else ".jpg"
        convert_with_sips(data, ext, dst, crop_center_vertical=False, max_h=48)
        return (slug, "ok")
    return (slug, "missing")

def main():
    HEROES_DIR.mkdir(parents=True, exist_ok=True)
    ITEMS_DIR.mkdir(parents=True, exist_ok=True)
    RENDERS_DIR.mkdir(parents=True, exist_ok=True)

    print("Fetching OpenDota hero & item constants...")
    heroes_raw = fetch_json("https://api.opendota.com/api/constants/heroes")
    items_raw = fetch_json("https://api.opendota.com/api/constants/items")
    zh_heroes = load_zh_names("herolist", "heroes")
    zh_items = load_zh_names("itemlist", "itemabilities")

    heroes = []
    for k, h in sorted(heroes_raw.items(), key=lambda x: int(x[0])):
        npc_name = h.get("name", "")
        slug = npc_name.replace("npc_dota_hero_", "")
        if not slug:
            continue
        heroes.append({
            "id": int(h["id"]),
            "slug": slug,
            "nameEn": h.get("localized_name", slug),
            "nameZh": zh_heroes.get(int(h["id"]), h.get("localized_name", slug)),
            "primaryAttr": h.get("primary_attr", "all"),
        })

    items = []
    seen_item_ids = set()
    for slug, it in sorted(items_raw.items()):
        item_id = it.get("id")
        if not isinstance(item_id, int) or item_id <= 0 or item_id in seen_item_ids:
            continue
        seen_item_ids.add(item_id)
        items.append({
            "id": item_id,
            "slug": slug,
            "nameEn": it.get("dname") or slug,
            "nameZh": zh_items.get(item_id) or it.get("dname") or slug,
            "img": it.get("img"),
        })

    print(f"Downloading {len(heroes)} hero portraits...")
    hero_stats = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
        for slug, status in pool.map(fetch_hero, heroes):
            hero_stats[status] = hero_stats.get(status, 0) + 1
    print("Hero portrait results:", hero_stats)

    print(f"Downloading {len(heroes)} hero renders...")
    render_stats = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        for slug, status in pool.map(fetch_render, heroes):
            render_stats[status] = render_stats.get(status, 0) + 1
    print("Hero render results:", render_stats)

    print(f"Downloading {len(items)} item icons...")
    item_stats = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=16) as pool:
        for slug, status in pool.map(fetch_item, items):
            item_stats[status] = item_stats.get(status, 0) + 1
    print("Item icon results:", item_stats)

    catalog = {
        "heroes": heroes,
        "items": [{"id": i["id"], "slug": i["slug"], "nameEn": i["nameEn"], "nameZh": i["nameZh"]} for i in items],
    }
    catalog_path = RES_DIR / "catalog.json"
    catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {catalog_path} ({len(heroes)} heroes, {len(items)} items).")

    # Print total resource size
    total = sum(p.stat().st_size for p in RES_DIR.rglob("*") if p.is_file())
    print(f"Total bundled Resources size: {total / (1024*1024):.2f} MB")

if __name__ == "__main__":
    main()
