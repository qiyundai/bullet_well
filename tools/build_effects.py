"""Slices the shot, effect, boss-face and lava sheets into game sprites.

Usage: python tools/build_effects.py <folder with ammo/ fx/ boss2/ chars/ lava/>
Shares its helpers with build_assets.py, which must be able to see the same folder.
"""
import ast
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
SRC = Path(sys.argv[1])
OUT = HERE.parent / "assets"

# Reuse the helper functions without running the other script's slicing.
tree = ast.parse((HERE / "build_assets.py").read_text(encoding="utf-8"))
tree.body = [n for n in tree.body if isinstance(n, (ast.Import, ast.ImportFrom, ast.FunctionDef))]
exec(compile(tree, "build_assets.py", "exec"))


def cells(path: str, cols: int, rows: int):
    im = Image.open(SRC / path)
    for i in range(cols * rows):
        c, r = i % cols, i // cols
        yield im.crop((round(im.width * c / cols), round(im.height * r / rows), round(im.width * (c + 1) / cols), round(im.height * (r + 1) / rows)))


def gray(im: Image.Image) -> Image.Image:
    """The pale look of a shot that cannot hurt you yet."""
    g = ImageOps.grayscale(im.convert("RGB")).point(lambda v: min(255, int(v * 0.75 + 62)) if v > 40 else v)
    out = Image.merge("RGBA", (g, g, g, im.getchannel("A")))
    return out


def solid(cell: Image.Image) -> Image.Image:
    """For pink things: only the background outside the outline is cut away."""
    k = key(cell)
    seen = k.getchannel("A").point(lambda v: 0 if v < 128 else 255)
    ImageDraw.floodfill(seen, (0, 0), 128)
    inside = seen.point(lambda v: 0 if v == 128 else 255)
    whole = cell.convert("RGBA")
    return Image.composite(whole, k, inside)


def purple(cell: Image.Image) -> Image.Image:
    """Like solid(), but gaps between the tentacles are still cut out."""
    k = np.asarray(solid(cell)).copy()
    bare = np.minimum(k[..., 0], k[..., 2]).astype(int) - k[..., 1] > 185
    k[..., 3] = np.where(bare, 0, k[..., 3])
    return Image.fromarray(k, "RGBA")


PINKISH = ("bubble", "cosmic", "void")
AMMO = "blaster revolver shotgun ball crossbow bubble boomerang rail freeze flame zapper golden rocket minigun cosmic homing".split()
for n, cell in zip(AMMO, cells("ammo/ammo.png", 4, 4)):
    s = fit(trim(largest_parts(solid(cell) if n in PINKISH else key(cell)), 2), 128)
    save(s, OUT / "sprites/shots" / f"{n}.png")
    save(gray(s), OUT / "sprites/shots/safe" / f"{n}.png")
for n, cell in zip("spore pellet void fire ice crawl".split(), cells("ammo/enemy_shots.png", 3, 2)):
    save(fit(trim(largest_parts(solid(cell) if n in PINKISH else key(cell)), 2), 112), OUT / "sprites/shots" / f"enemy_{n}.png")

# Every blast frame keeps the same scale and centre so the animation does not jump.
frames = [largest_parts(key(c), 0.001) for c in cells("fx/explosion.png", 3, 2)]
boxes = [f.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox() for f in frames]
half = max(max(b[2] - b[0], b[3] - b[1]) for b in boxes) // 2 + 4
for i, (f, b) in enumerate(zip(frames, boxes)):
    cx, cy = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2
    save(f.crop((cx - half, cy - half, cx + half, cy + half)).resize((256, 256), Image.LANCZOS), OUT / "sprites/fx" / f"blast_{i}.png")
PARTS = "jetpack flame_0 flame_1 flame_2 smoke_0 smoke_1 smoke_2 flash bubble bubble_pop drop ember".split()
for n, cell in zip(PARTS, cells("fx/parts.png", 4, 3)):
    if n in ("drop", "ember"):
        continue
    save(fit(trim(largest_parts(key(cell), 0.004), 2), 176 if n == "jetpack" else 128), OUT / "sprites/fx" / f"{n}.png")

# Boss faces: four pictures per boss on one shared canvas, lined up on the body.
ROOM = 1.3
BOSSES = "king fungus yeti clockeye skull squid".split()
sheets = [("", "chars/bosses.png"), ("_attack", "boss2/attack.png"), ("_hurt", "boss2/hurt.png"), ("_beaten", "boss2/beaten.png")]
rest = {}
for suffix, path in sheets:
    for n, cell in zip(BOSSES, cells(path, 3, 2)):
        t = trim(largest_parts(purple(cell) if n == "squid" else key(cell)), 0)
        rest.setdefault(n, t.size)
        w, h = rest[n]
        # Same standing width, feet on the same line.
        s = 420 / w * (w / t.width if abs(t.width / w - 1) > 0.12 else 1.0)
        t = t.resize((round(t.width * s), round(t.height * s)), Image.LANCZOS)
        W, H = round(420 * ROOM), round(420 * h / w * ROOM)
        canvas = Image.new("RGBA", (W, H))
        foot = round(H / 2 + 420 * h / w / 2)
        canvas.alpha_composite(t, (max(0, (W - t.width) // 2), max(0, foot - t.height)))
        save(canvas, OUT / "sprites/bosses" / f"{n}{suffix}.png")
        print(n, suffix or "rest", t.size)

# The lava sheet already tiles on all four sides.
Image.open(SRC / "lava/lava.png").convert("RGB").resize((512, 512), Image.LANCZOS).save(OUT / "bg/lava_pool.webp", quality=88)
print("ok")
