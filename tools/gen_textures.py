#!/usr/bin/env python3
"""Procedurally paint foliage/bark textures that Poly Haven doesn't provide as cards:
spruce needle branch (RGBA + normal), birch leaf cluster, birch bark, log end grain."""
import math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = "assets/textures"
rng = random.Random(7)

def to_normal(height, strength=3.0):
    h = np.asarray(height).astype(np.float32) / 255.0
    gx = ndimage.sobel(h, axis=1); gy = ndimage.sobel(h, axis=0)
    n = np.dstack((-gx * strength, gy * strength, np.ones_like(h)))
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB")

def bleed(rgba):
    a = np.asarray(rgba).astype(np.float32)
    mask = a[..., 3] > 20
    idx = ndimage.distance_transform_edt(~mask, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][idx[0], idx[1]]
    return Image.fromarray(a.astype(np.uint8), "RGBA")

def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))

# ---------------------------------------------------------------- spruce branch
def spruce_branch(W=1024, H=512, ss=2):
    w, h = W * ss, H * ss
    col = Image.new("RGBA", (w, h), (0, 0, 0, 0)); dc = ImageDraw.Draw(col)
    hei = Image.new("L", (w, h), 0); dh = ImageDraw.Draw(hei)
    dark = (28, 48, 30); mid = (44, 72, 40); light = (78, 108, 52); fresh = (118, 150, 64)
    def twig(x0, y0, ang, length, width, depth):
        pts = []
        x, y = x0, y0
        seg = 14 * ss
        n = max(int(length / seg), 2)
        a = ang
        for i in range(n + 1):
            pts.append((x, y))
            a += rng.uniform(-0.04, 0.04)
            x += math.cos(a) * seg; y += math.sin(a) * seg
        # needles along the twig (drawn first so the twig sits on top)
        for i in range(len(pts) - 1):
            t = i / (len(pts) - 1)
            px, py = pts[i]
            ta = math.atan2(pts[i + 1][1] - py, pts[i + 1][0] - px)
            for k in range(7):
                side = rng.choice((-1, 1))
                na = ta + side * rng.uniform(0.5, 1.25) + rng.uniform(-0.15, 0.15)
                nl = rng.uniform(22, 34) * ss * (1.0 - t * 0.35) * (0.75 if depth > 0 else 1.0)
                sx = px + rng.uniform(-4, 4) * ss; sy = py + rng.uniform(-4, 4) * ss
                ex = sx + math.cos(na) * nl; ey = sy + math.sin(na) * nl
                tip_t = t ** 1.5
                c = lerp(lerp(dark, mid, rng.random()), lerp(light, fresh, tip_t), tip_t * 0.9)
                c = lerp(c, (c[0] * 0.8, c[1] * 0.85, c[2] * 0.8), rng.random() * 0.5)
                dc.line([(sx, sy), (ex, ey)], fill=c + (255,), width=int(2.6 * ss))
                dh.line([(sx, sy), (ex, ey)], fill=int(120 + 80 * rng.random()), width=int(2.6 * ss))
        bark = (72, 52, 36, 255)
        for i in range(len(pts) - 1):
            wdt = max(int(width * (1.0 - i / len(pts)) * ss), ss)
            dc.line([pts[i], pts[i + 1]], fill=bark, width=wdt)
            dh.line([pts[i], pts[i + 1]], fill=255, width=wdt)
        # side twigs
        if depth == 0:
            for i in range(3, len(pts) - 3, 3):
                t = i / len(pts)
                for side in (-1, 1):
                    if rng.random() < 0.85:
                        ta2 = math.atan2(pts[i + 1][1] - pts[i][1], pts[i + 1][0] - pts[i][0])
                        twig(pts[i][0], pts[i][1], ta2 + side * rng.uniform(0.55, 0.85), length * (0.42 - t * 0.3) * rng.uniform(0.8, 1.15), width * 0.45, 1)
    twig(10 * ss, h / 2, 0.0, (W - 40) * ss, 9, 0)
    col = col.resize((W, H), Image.LANCZOS); hei = hei.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8))
    bleed(col).save(f"{OUT}/spruce_branch_albedo.png")
    to_normal(hei, 2.5).save(f"{OUT}/spruce_branch_normal.png")
    print("spruce branch")

# ---------------------------------------------------------------- birch leaves
def leaf_poly(cx, cy, ang, L, Wd):
    pts = []
    for i in range(16):
        t = i / 15
        r = math.sin(math.pi * t) ** 0.8 * Wd * (1 + 0.08 * math.sin(t * 40))
        pts.append((t * L, r))
    for i in range(15, -1, -1):
        t = i / 15
        r = math.sin(math.pi * t) ** 0.8 * Wd * (1 + 0.08 * math.sin(t * 40 + 1))
        pts.append((t * L, -r))
    ca, sa = math.cos(ang), math.sin(ang)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]

def birch_leaves(S=1024, ss=2):
    s = S * ss
    col = Image.new("RGBA", (s, s), (0, 0, 0, 0)); dc = ImageDraw.Draw(col)
    hei = Image.new("L", (s, s), 0); dh = ImageDraw.Draw(hei)
    greens = [(88, 120, 40), (104, 132, 44), (120, 140, 52), (70, 104, 36), (140, 146, 58)]
    # twigs radiating from bottom centre
    for b in range(13):
        a = -math.pi / 2 + rng.uniform(-1.2, 1.2)
        x, y = s / 2 + rng.uniform(-60, 60) * ss, s * 0.98
        L = rng.uniform(0.55, 0.85) * s
        pts = [(x, y)]
        for i in range(10):
            a += rng.uniform(-0.12, 0.12)
            x += math.cos(a) * L / 10; y += math.sin(a) * L / 10
            pts.append((x, y))
        dc.line(pts, fill=(60, 45, 35, 255), width=3 * ss)
        dh.line(pts, fill=200, width=3 * ss)
        for i in range(2, len(pts)):
            for k in range(3):
                px, py = pts[i]
                la = a + rng.choice((-1, 1)) * rng.uniform(0.4, 1.3)
                Ll = rng.uniform(40, 66) * ss; Lw = Ll * rng.uniform(0.32, 0.4)
                ox, oy = px + math.cos(la) * 8 * ss, py + math.sin(la) * 8 * ss
                g = rng.choice(greens)
                g = lerp(g, (175, 160, 60), rng.random() * 0.25)
                poly = leaf_poly(ox, oy, la, Ll, Lw)
                dc.polygon(poly, fill=g + (255,))
                dh.polygon(poly, fill=int(150 + 60 * rng.random()))
                # mid vein
                dc.line([(ox, oy), (ox + math.cos(la) * Ll * 0.9, oy + math.sin(la) * Ll * 0.9)], fill=lerp(g, (190, 200, 120), 0.35) + (255,), width=ss)
    col = col.resize((S, S), Image.LANCZOS); hei = hei.resize((S, S), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.0))
    bleed(col).save(f"{OUT}/birch_leaves_albedo.png")
    to_normal(hei, 2.0).save(f"{OUT}/birch_leaves_normal.png")
    print("birch leaves")

# ---------------------------------------------------------------- birch bark (tiles horizontally)
def birch_bark(W=512, H=1024):
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    base = np.full((H, W), 222.0)
    noise = ndimage.gaussian_filter(np.random.default_rng(3).normal(0, 1, (H, W)), (2, 6), mode="wrap")
    base += noise * 30
    img = np.dstack((base, base * 0.99, base * 0.95))
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im)
    hm = Image.fromarray(np.clip(128 + noise * 40, 0, 255).astype(np.uint8), "L"); dh = ImageDraw.Draw(hm)
    r = random.Random(5)
    for i in range(260):   # lenticels: short horizontal dark dashes
        x = r.uniform(0, W); y = r.uniform(0, H); L = r.uniform(10, 60); t = r.uniform(2, 5)
        c = int(r.uniform(30, 80))
        for ox in (0, -W, W):
            d.line([(x + ox, y), (x + ox + L, y + r.uniform(-1, 1))], fill=(c, c, c - 5), width=int(t))
            dh.line([(x + ox, y), (x + ox + L, y)], fill=40, width=int(t))
    for i in range(10):    # dark irregular patches (branch scars)
        x = r.uniform(0, W); y = r.uniform(0, H); rx = r.uniform(15, 45); ry = r.uniform(5, 14)
        pts = []
        for k in range(14):
            a = k / 14 * math.tau
            rr = 1.0 + r.uniform(-0.35, 0.35)
            pts.append((math.cos(a) * rx * rr, math.sin(a) * ry * rr * (1.6 if math.sin(a) > 0 else 1.0)))
        for ox in (0, -W, W):
            d.polygon([(x + ox + px, y + py) for px, py in pts], fill=(38, 34, 32))
            dh.polygon([(x + ox + px, y + py) for px, py in pts], fill=60)
    im = im.filter(ImageFilter.GaussianBlur(0.6))
    im.save(f"{OUT}/birch_bark_albedo.jpg", quality=92)
    to_normal(hm.filter(ImageFilter.GaussianBlur(1.2)), 4.0).save(f"{OUT}/birch_bark_normal.jpg", quality=95)
    print("birch bark")

# ---------------------------------------------------------------- log end grain
def end_grain(S=512):
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx = cy = S / 2
    r = np.hypot(xx - cx, yy - cy)
    ang = np.arctan2(yy - cy, xx - cx)
    rings = np.sin((r + np.sin(ang * 5) * 3) / 4.2) * 0.5 + 0.5
    noise = ndimage.gaussian_filter(np.random.default_rng(1).normal(0, 1, (S, S)), 2)
    v = 0.62 + rings * 0.18 + noise * 0.05
    bark = r > S * 0.46
    img = np.dstack((v * 235, v * 185, v * 125))
    img[bark] = (70, 50, 35)
    for k in range(40):  # radial cracks
        a = k / 40 * math.tau + np.random.default_rng(k).uniform(-0.1, 0.1)
        L = np.random.default_rng(k + 100).uniform(0.1, 0.4) * S * 0.45
        for t in np.linspace(0, L, 80):
            x = int(cx + math.cos(a) * (S * 0.45 - t)); y = int(cy + math.sin(a) * (S * 0.45 - t))
            if 0 <= x < S and 0 <= y < S: img[y, x] *= 0.6
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").save(f"{OUT}/end_grain_albedo.jpg", quality=92)
    print("end grain")

if __name__ == "__main__":
    spruce_branch(); birch_leaves(); birch_bark(); end_grain()

def make_far(name, grow=10, out_size=None):
    """Distance version of a foliage card: fattened alpha + averaged colour so
    foliage stays dense instead of thinning out in lower mip levels."""
    im = Image.open(f"{OUT}/{name}_albedo.png").convert("RGBA")
    a = np.asarray(im).astype(np.float32)
    alpha = a[..., 3] / 255.0
    fat = ndimage.grey_dilation(alpha, size=(grow, grow))
    fat = ndimage.gaussian_filter(fat, grow * 0.35)
    fat = np.clip((fat - 0.25) * 2.2, 0, 1)
    rgb = a[..., :3]
    w = alpha[..., None]
    blur_rgb = ndimage.gaussian_filter(rgb * w, (grow * 0.6, grow * 0.6, 0)) / np.maximum(ndimage.gaussian_filter(w, (grow * 0.6, grow * 0.6, 0)), 1e-3)
    out = np.dstack((blur_rgb * 0.92, fat * 255))
    img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")
    if out_size: img = img.resize(out_size, Image.LANCZOS)
    bleed(img).save(f"{OUT}/{name}_far_albedo.png")
    print("far", name)

if __name__ == "__main__" and "far" in __import__("sys").argv:
    make_far("spruce_branch", 12, (512, 256)); make_far("birch_leaves", 10, (512, 512))

def fur(S=512):
    """Tileable fur: many short strands with a dominant direction (+ normal map)."""
    rr = random.Random(11)
    ss = 2; s = S * ss
    col = Image.new("L", (s, s), 128); d = ImageDraw.Draw(col)
    hei = Image.new("L", (s, s), 90); dh = ImageDraw.Draw(hei)
    for i in range(26000):
        x = rr.uniform(0, s); y = rr.uniform(0, s)
        L = rr.uniform(14, 34) * ss; a = math.pi / 2 + rr.uniform(-0.35, 0.35)
        v = int(rr.uniform(70, 200)); hv = int(rr.uniform(120, 255))
        for ox in (0, -s, s):
            for oy in (0, -s, s):
                d.line([(x + ox, y + oy), (x + ox + math.cos(a) * L, y + oy + math.sin(a) * L)], fill=v, width=ss)
                dh.line([(x + ox, y + oy), (x + ox + math.cos(a) * L, y + oy + math.sin(a) * L)], fill=hv, width=ss)
    col = col.resize((S, S), Image.LANCZOS); hei = hei.resize((S, S), Image.LANCZOS)
    Image.merge("RGB", (col, col, col)).save(f"{OUT}/fur_albedo.jpg", quality=92)
    to_normal(hei.filter(ImageFilter.GaussianBlur(0.7)), 3.0).save(f"{OUT}/fur_normal.jpg", quality=95)
    print("fur")

def fabric(S=512):
    """Tileable woven jacket fabric."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    warp = np.sin(xx / S * math.tau * 64) * 0.5 + 0.5
    weft = np.sin(yy / S * math.tau * 64) * 0.5 + 0.5
    check = ((np.floor(xx / S * 64) + np.floor(yy / S * 64)) % 2)
    h = np.where(check > 0, warp, weft)
    noise = ndimage.gaussian_filter(np.random.default_rng(4).normal(0, 1, (S, S)), 1.5, mode="wrap")
    v = 0.72 + h * 0.22 + noise * 0.05
    img = np.dstack((v, v, v)) * 255
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").save(f"{OUT}/fabric_albedo.jpg", quality=92)
    to_normal(Image.fromarray(np.clip(h * 255, 0, 255).astype(np.uint8), "L"), 2.0).save(f"{OUT}/fabric_normal.jpg", quality=95)
    print("fabric")

if __name__ == "__main__" and "fur" in __import__("sys").argv:
    fur(); fabric()

def paper(S=1024):
    """Aged expedition-notebook paper: fibres, blotches, darker edges."""
    rng = np.random.default_rng(21)
    base = np.ones((S, S)) * 0.88
    fib = ndimage.gaussian_filter(rng.normal(0, 1, (S, S)), (0.6, 6), mode="wrap") * 0.03
    blot = ndimage.gaussian_filter(rng.normal(0, 1, (S, S)), 40, mode="wrap") * 0.9
    v = base + fib + blot * 0.06
    yy, xx = np.mgrid[0:S, 0:S] / S
    edge = np.minimum.reduce([xx, yy, 1 - xx, 1 - yy])
    v *= 0.86 + 0.14 * np.clip(edge * 9, 0, 1)
    img = np.dstack((v * 0.96, v * 0.9, v * 0.76)) * 255
    # a few coffee/water stains
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im, "RGBA")
    r = random.Random(3)
    for i in range(3):
        cx, cy, rr = r.uniform(100, S - 100), r.uniform(100, S - 100), r.uniform(50, 110)
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=(120, 90, 50, 40), width=6)
    im.filter(ImageFilter.GaussianBlur(0.6)).save(f"{OUT}/paper_albedo.jpg", quality=92)
    print("paper")

def leather(S=512):
    rng = np.random.default_rng(8)
    n = ndimage.gaussian_filter(rng.normal(0, 1, (S, S)), 1.2, mode="wrap")
    cells = ndimage.gaussian_filter(rng.normal(0, 1, (S, S)), 5, mode="wrap")
    v = 0.36 + n * 0.03 + cells * 0.35
    img = np.dstack((v * 0.75, v * 0.45, v * 0.28)) * 255
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").save(f"{OUT}/leather_albedo.jpg", quality=92)
    print("leather")

if __name__ == "__main__" and "book" in __import__("sys").argv:
    paper(); leather()
