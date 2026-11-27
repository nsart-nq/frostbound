#!/usr/bin/env python3
"""Download CC0 textures from Poly Haven and build the game's texture assets.
All Poly Haven assets are CC0 (public domain). Run from the project root."""
import json, os, subprocess, sys
import numpy as np
from PIL import Image
from scipy import ndimage

OUT = "assets/textures"
CACHE = "/tmp/ph/cache"
os.makedirs(OUT, exist_ok=True); os.makedirs(CACHE, exist_ok=True)

def files(asset):
    p = f"{CACHE}/{asset}.json"
    if not os.path.exists(p):
        subprocess.run(["curl", "-s", "--max-time", "60", "-o", p, f"https://api.polyhaven.com/files/{asset}"], check=True)
    return json.load(open(p))

def fetch(asset, mapname, res="1k"):
    d = files(asset)
    key = next((k for k in d if k.lower() == mapname.lower()), None)
    if key is None:
        raise SystemExit(f"{asset}: no map {mapname} in {list(d)}")
    e = d[key][res]
    fmt = "png" if mapname.lower() == "alpha" else ("jpg" if "jpg" in e else "png")
    out = f"{CACHE}/{asset}_{mapname}_{res}.{fmt}"
    if not os.path.exists(out):
        subprocess.run(["curl", "-s", "--max-time", "180", "-o", out, e[fmt]["url"]], check=True)
    return Image.open(out)

TERRAIN = ["rocky_terrain_02", "forest_leaves_02", "mud_forest", "mossy_rock", "gray_rocks", "snow_02", "coast_sand_01", "rock_ground"]

def build_terrain():
    alb = Image.new("RGB", (1024, 1024 * len(TERRAIN)))
    nor = Image.new("RGB", (1024, 1024 * len(TERRAIN)))
    for i, a in enumerate(TERRAIN):
        alb.paste(fetch(a, "Diffuse").convert("RGB").resize((1024, 1024), Image.LANCZOS), (0, i * 1024))
        nor.paste(fetch(a, "nor_gl").convert("RGB").resize((1024, 1024), Image.LANCZOS), (0, i * 1024))
        print("terrain layer", i, a)
    alb.save(f"{OUT}/terrain_albedo.jpg", quality=92)
    nor.save(f"{OUT}/terrain_normal.jpg", quality=95)

SINGLE = {  # out name: (asset, res)
    "bark_spruce": "knotted_pine_bark",
    "bark_pine": "pine_bark",
    "concrete": "concrete_wall_008",
    "concrete_floor": "hangar_concrete_floor",
    "metal_plate": "metal_plate",
    "rust": "green_metal_rust",
    "planks": "old_planks_02",
    "stone_wall": "mossy_stone_wall",
}

def build_single():
    for name, asset in SINGLE.items():
        fetch(asset, "Diffuse").convert("RGB").save(f"{OUT}/{name}_albedo.jpg", quality=92)
        fetch(asset, "nor_gl").convert("RGB").save(f"{OUT}/{name}_normal.jpg", quality=95)
        print("material", name, asset)

def bleed(rgba):
    """Fill RGB of transparent pixels with nearby opaque colours (avoids dark mip fringes)."""
    a = np.asarray(rgba).astype(np.float32)
    mask = a[..., 3] > 20
    rgb = a[..., :3]
    idx = ndimage.distance_transform_edt(~mask, return_distances=False, return_indices=True)
    rgb = rgb[idx[0], idx[1]]
    a[..., :3] = rgb
    return Image.fromarray(a.astype(np.uint8), "RGBA")

def components(alpha, min_px):
    lab, n = ndimage.label(np.asarray(alpha) > 100)
    out = []
    for s in ndimage.find_objects(lab):
        h = s[0].stop - s[0].start; w = s[1].stop - s[1].start
        if h * w >= min_px: out.append((s[1].start, s[0].start, w, h))
    return out

def build_plants():
    # ferns: 5-6 fronds with alpha -> RGBA atlas + rects
    d = fetch("fern_02", "Diffuse").convert("RGB"); a = fetch("fern_02", "Alpha").convert("L")
    n = fetch("fern_02", "nor_gl").convert("RGB")
    rgba = Image.merge("RGBA", (*d.split(), a))
    bleed(rgba).save(f"{OUT}/fern_albedo.png")
    n.save(f"{OUT}/fern_normal.jpg", quality=95)
    rects = [r for r in components(a, 4000)]
    json.dump({"size": list(a.size), "rects": rects}, open(f"{OUT}/fern_rects.json", "w"))
    print("fern fronds", rects)
    # grass tufts live in the lower part of the grass atlas
    d = fetch("grass_medium_01", "Diffuse").convert("RGB"); a = fetch("grass_medium_01", "Alpha").convert("L")
    n = fetch("grass_medium_01", "nor_gl").convert("RGB")
    W, H = a.size
    top = int(H * 0.72)
    crop = (0, top, W, H)
    dd, aa, nn = d.crop(crop), a.crop(crop), n.crop(crop)
    rgba = Image.merge("RGBA", (*dd.split(), aa))
    bleed(rgba).save(f"{OUT}/grass_albedo.png")
    nn.save(f"{OUT}/grass_normal.jpg", quality=95)
    rects = components(aa, 3000)
    json.dump({"size": list(aa.size), "rects": rects}, open(f"{OUT}/grass_rects.json", "w"))
    print("grass tufts", rects)

if __name__ == "__main__":
    build_terrain(); build_single(); build_plants()
