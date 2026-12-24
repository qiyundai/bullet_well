"""Android adaptive launcher icon layers, composed from the game's own sprites."""
from pathlib import Path
from PIL import Image
R = Path(__file__).resolve().parent.parent / "assets"
S = 432
bg = Image.open(R / "brand/menu_bg.webp").convert("RGB").crop((0, 0, 900, 900)).resize((S, S), Image.LANCZOS)
bg.save(R / "brand/adaptive_bg.png")
fg = Image.new("RGBA", (S, S))
pip = Image.open(R / "sprites/characters/pip.png").convert("RGBA")
pip = pip.resize((round(pip.width * 236 / pip.height), 236), Image.LANCZOS)
gun = Image.open(R / "sprites/guns/blaster.png").convert("RGBA")
gun = gun.resize((132, round(gun.height * 132 / gun.width)), Image.LANCZOS).rotate(-14, expand=True, resample=Image.BICUBIC)
fg.alpha_composite(pip, (S // 2 - pip.width // 2 - 38, S // 2 - 118))
fg.alpha_composite(gun, (S // 2 - 14, S // 2 - 6))
fg.save(R / "brand/adaptive_fg.png")
# Themed icon: silhouette, with light areas (face) knocked out.
lum = fg.convert("L").point(lambda v: 0 if v > 235 else 255)
mono = Image.new("RGBA", (S, S), (255, 255, 255, 0))
a = Image.composite(fg.getchannel("A"), Image.new("L", (S, S)), lum)
mono.putalpha(a)
mono.save(R / "brand/adaptive_mono.png")
print("ok")
