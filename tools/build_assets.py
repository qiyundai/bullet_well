"""Slices the generated art sheets into game sprites.

Usage: python tools/build_assets.py <folder with chars/ world/ bg/ brand/>
Sheets use a flat magenta background, which is keyed out here.
"""
import sys
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = Path(sys.argv[1])
OUT = Path(__file__).resolve().parent.parent / "assets"

SHEETS = {
    "characters": ("chars/characters.png", 4, 4, 200, "pip ribbert mope scorch wraps bolt tango lottie boulder shade boo crumbs midas stitch nova rattles"),
    "hats": ("chars/hats.png", 4, 4, 160, "tophat cowboy party hardhat crown wizard pirate chef viking propeller halo army cone headphones mushroom bucket"),
    "enemies": ("chars/enemies.png", 4, 4, 200, "crawler_a crawler_b bat_a bat_b spitter hedgehog bomb turret saw slug ghost eye spider jelly thwomp frog"),
    "bosses": ("chars/bosses.png", 3, 2, 420, "king fungus yeti clockeye skull squid"),
    "guns": ("world/guns.png", 4, 4, 200, "blaster revolver shotgun ball rail bubble rocket zapper boomerang freeze minigun party golden crossbow flame cosmic"),
    "pickups": ("world/pickups.png", 4, 4, 144, "coin gem shield magnet hourglass ghostbullet jetpack heart star chest chest_open potion key bullet gift feather"),
    "perks": ("world/perks.png", 4, 4, 200, "boots vest spring phase blast clover fangs snail parachute twin eye snow bounty anvil adrenaline ricochet"),
    "ui": ("world/ui_icons.png", 4, 4, 128, "play pause home gear bag trophy list calendar lock video music sound vibrate retry back skull"),
}
PLATFORMS = "brick plank moss ice metal basalt crystal spring".split()
BIOMES = "brick nest fungus ice clock lava void".split()


def key(im: Image.Image) -> Image.Image:
    """Magenta to alpha, with the spill removed from the edges."""
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = np.clip((np.minimum(r, b) - g) / 235.0, 0, 1)
    balanced = np.abs(r - b) < 60          # true magenta has equal red and blue
    m = np.where(balanced, m, 0)
    alpha = np.clip((0.62 - m) / 0.45, 0, 1)
    spill = (alpha < 1) & balanced
    out = a.copy()
    for ch in (0, 2):
        out[..., ch] = np.where(spill, np.minimum(a[..., ch], g + 8), a[..., ch])
    return Image.fromarray(np.dstack([out, alpha * 255]).astype(np.uint8), "RGBA")


def largest_parts(im: Image.Image, keep: float = 0.02) -> Image.Image:
    """Drops specks and slivers that leaked in from a neighbouring cell."""
    al = np.asarray(im)[..., 3] > 40
    lab = np.zeros(al.shape, np.int32)
    sizes, border = [0], [False]
    h, w = al.shape
    for y0, x0 in zip(*np.nonzero(al)):
        if lab[y0, x0]:
            continue
        n = len(sizes); q = deque([(y0, x0)]); lab[y0, x0] = n; c = 0; edge = False
        while q:
            y, x = q.popleft(); c += 1
            edge |= y in (0, h - 1) or x in (0, w - 1)
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < h and 0 <= xx < w and al[yy, xx] and not lab[yy, xx]:
                    lab[yy, xx] = n; q.append((yy, xx))
        sizes.append(c); border.append(edge)
    big = max(sizes)
    ok = np.array([s >= big * keep and not (e and s < big * 0.5) for s, e in zip(sizes, border)]); ok[0] = False
    arr = np.asarray(im).copy()
    grown = np.asarray(Image.fromarray((ok[lab] * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    arr[..., 3] = np.where(grown, arr[..., 3], 0)
    return Image.fromarray(arr, "RGBA")


def trim(im: Image.Image, pad: int = 3) -> Image.Image:
    box = im.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    im = im.crop(box)
    out = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2))
    out.paste(im, (pad, pad))
    return out


def fit(im: Image.Image, size: int) -> Image.Image:
    s = size / max(im.size)
    return im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)


def save(im: Image.Image, path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, optimize=True)


for name, (f, cols, rows, size, names) in SHEETS.items():
    im = Image.open(SRC / f)
    for i, n in enumerate(names.split()):
        c, r = i % cols, i // cols
        cell = im.crop((round(im.width * c / cols), round(im.height * r / rows), round(im.width * (c + 1) / cols), round(im.height * (r + 1) / rows)))
        save(fit(trim(largest_parts(key(cell))), size), OUT / "sprites" / name / f"{n}.png")

im = key(Image.open(SRC / "world/platforms.png"))
rows_on = (np.asarray(im)[..., 3] > 128).sum(axis=1) > im.width * 0.12
bands, start = [], None
for y, on in enumerate(list(rows_on) + [False]):
    if on and start is None: start = y
    if not on and start is not None:
        if y - start > 14: bands.append((start, y))
        start = None
assert len(bands) == 8, bands
for n, (a, b) in zip(PLATFORMS, bands):
    p = trim(im.crop((0, max(0, a - 6), im.width, b + 6)), 0)
    save(p.resize((round(p.width * 56 / p.height), 56), Image.LANCZOS), OUT / "sprites/platforms" / f"{n}.png")

for n in BIOMES:
    b = Image.open(SRC / f"bg/bg_{n}.png").convert("RGB").resize((720, 1080), Image.LANCZOS)
    (OUT / "bg").mkdir(parents=True, exist_ok=True)
    b.save(OUT / "bg" / f"{n}.webp", quality=88)
w = Image.open(SRC / "bg/walls.png").convert("RGB")
for i, n in enumerate(BIOMES + ["stone"]):
    c, r = i % 4, i // 4
    cw, ch = w.width / 4, w.height / 2
    # Cells in this sheet are tall, so use their real proportions.
    t = w.crop((round(c * cw) + 7, round(r * ch) + 7, round((c + 1) * cw) - 7, round((r + 1) * ch) - 7))
    t.resize((128, 256), Image.LANCZOS).save(OUT / "bg" / f"wall_{n}.png")

B = OUT / "brand"; B.mkdir(parents=True, exist_ok=True)
save(fit(trim(largest_parts(key(Image.open(SRC / "brand/logo.png")), 0.0005)), 900), B / "logo.png")
Image.open(SRC / "brand/key_art.png").convert("RGB").resize((900, 1600), Image.LANCZOS).save(B / "key_art.webp", quality=90)
icon = Image.open(SRC / "brand/icon.png").convert("RGB").resize((1024, 1024), Image.LANCZOS)
icon.save(B / "icon_1024.png", optimize=True)
icon.resize((512, 512), Image.LANCZOS).save(B / "icon_512.png", optimize=True)
icon.resize((192, 192), Image.LANCZOS).save(B / "icon_192.png", optimize=True)
f = Image.open(SRC / "brand/feature.png").convert("RGB")
h = round(f.width * 500 / 1024); y = (f.height - h) // 2
f.crop((0, y, f.width, y + h)).resize((1024, 500), Image.LANCZOS).save(B / "feature_1024x500.png", optimize=True)
print("ok")
