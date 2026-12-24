"""Draws the inked nine-patch panels and buttons used by the UI theme (needs Pillow, numpy)."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "ui"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(3)
S, SS = 96, 4


def blob(inset, wob, r):
    """Rounded square with a hand-drawn wobble, as an antialiased mask."""
    n = S * SS; im = Image.new("L", (n, n), 0); a, b = inset * SS, n - inset * SS; r *= SS
    pts = []
    for cx, cy, a0 in ((b - r, a + r, -90), (b - r, b - r, 0), (a + r, b - r, 90), (a + r, a + r, 180)):
        for t in range(0, 91, 6):
            th = np.radians(a0 + t); pts.append((cx + r * np.cos(th), cy + r * np.sin(th)))
    pts = [(x + rng.normal(0, wob * SS), y + rng.normal(0, wob * SS)) for x, y in pts]
    ImageDraw.Draw(im).polygon(pts, fill=255)
    return im.filter(ImageFilter.GaussianBlur(SS * 0.8)).resize((S, S), Image.LANCZOS)


def patch(name, fill, ring=(255, 255, 255), grain=9, lip=None):
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.paste((0, 0, 0, 255), (0, 0), blob(2, 0.35, 22))
    out.paste(ring + (255,), (0, 0), blob(7, 0.25, 18))
    g = np.clip(np.array(fill)[None, None] + rng.normal(0, grain, (S, S, 1)), 0, 255).astype(np.uint8)
    if lip: g[S - 24:] = np.clip(np.array(lip)[None, None] + rng.normal(0, grain, (24, S, 1)), 0, 255)
    face = Image.fromarray(np.dstack([np.broadcast_to(g, (S, S, 3)), np.full((S, S), 255, np.uint8)]), "RGBA")
    out.paste(face, (0, 0), blob(10, 0.25, 15))
    out.save(OUT / f"{name}.png", optimize=True)


patch("yellow", (255, 190, 20), lip=(222, 140, 10))
patch("red", (232, 58, 62), lip=(178, 30, 38))
patch("green", (62, 190, 96), lip=(34, 142, 66))
patch("blue", (64, 142, 238), lip=(38, 98, 190))
patch("purple", (140, 100, 240), lip=(98, 62, 190))
patch("grey", (112, 104, 108), lip=(82, 74, 78))
patch("dark", (52, 28, 32), ring=(236, 224, 214), grain=4)
patch("card", (86, 42, 46), ring=(236, 224, 214), grain=5)
patch("paper", (250, 240, 222), grain=4)
print("ok")
