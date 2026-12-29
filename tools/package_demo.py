import argparse
import configparser
import csv
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
from urllib.request import urlopen
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

if __package__:
    from .demo_catalog import write_catalog
else:
    from demo_catalog import write_catalog


ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build/demo-release"
TARGETS = {"Web": "index.html", "Windows": "BulletWellDemo.exe", "Linux": "BulletWellDemo.x86_64"}
GODOT = "https://raw.githubusercontent.com/godotengine/godot/4.7.2-stable/"
NOTICES = {
    "Godot.txt": (GODOT + "LICENSE.txt", "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80"),
    "Godot-Third-Party.txt": (GODOT + "COPYRIGHT.txt", "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d"),
}
GAME_NOTICES = {
    "Frijole-OFL.txt": "assets/fonts/Frijole-OFL.txt",
    "IAP.txt": "addons/godot-iap/LICENSE",
    "IAP-Third-Party.txt": "addons/godot-iap/THIRD_PARTY_NOTICES.md",
    **{f"NotoSans{script}-OFL.txt": f"assets/fonts/noto/NotoSans{script}-OFL.txt"
       for script in ("", "Arabic", "CJK", "Devanagari", "Thai")},
}
README = b"""BULLET WELL   /   Quiet Atlas
Free desktop demo

Extract the ZIP first. On 64-bit Windows, open BulletWellDemo.exe.
On 64-bit Linux, open BulletWellDemo.x86_64. If your archive utility
did not preserve the executable flag, enable it in file properties.

Run          A and D or arrow keys     Left stick or D-pad
Jump         Space, W or Up            A or right bumper
Pause        Esc                       Menu
Fullscreen   F11

Hold jump for height. Move to swing the gun. It fires automatically.
Grey shots are safe. Watch for colour when they bounce.

The demo includes three worlds, remixed stages, four characters,
four guns, two bosses and twelve trophies. Progress saves locally.
Change the language in Settings. See the licenses folder for credits.

https://quietatlas.itch.io/bullet-well
"""


def licenses():
    files = {}
    cache = BUILD / "licenses"
    cache.mkdir(exist_ok=True)
    for name, (url, digest) in NOTICES.items():
        source = next((p for p in (cache / name, ROOT / "build/itch/licenses" / name) if p.is_file()), None)
        if source:
            data = source.read_bytes()
        else:
            with urlopen(url, timeout=30) as response:
                data = response.read()
        if hashlib.sha256(data).hexdigest() != digest:
            raise ValueError(f"Review the changed license text for {name} at {url}")
        (cache / name).write_bytes(data)
        files[name] = data
    for name, path in GAME_NOTICES.items():
        files[name] = (ROOT / path).read_bytes()
    credits = (ROOT / "assets/CREDITS.md").read_text(encoding="utf-8").splitlines()
    credits = "\n".join(line for line in credits if not line.startswith("Android libraries:"))
    credits = credits.replace("fonts/Frijole-OFL.txt", "Frijole-OFL.txt").replace("its LICENSE file", "IAP.txt")
    files["Credits.txt"] = (credits.replace("assets/fonts/noto", "this folder") + "\n").encode()
    return {"licenses/" + name: data for name, data in files.items()}


def demo_presets(project):
    original = configparser.ConfigParser(interpolation=None, delimiters=("=",))
    original.read(ROOT / "tools/demo_presets.cfg", encoding="utf-8")
    selected = configparser.ConfigParser(interpolation=None)
    for index, target in enumerate(TARGETS):
        key = next(section for section in original if original[section].get("name") == f'"{target} Demo"')
        filters = set(original[key]["include_filter"].strip('"').split(","))
        if original[key]["custom_features"] != '"demo"' or filters != {
            "assets/fonts/*.txt", "assets/fonts/noto/*.txt", "addons/godot-iap/LICENSE", "addons/godot-iap/*.md"
        }:
            raise ValueError(f"Check {target} Demo feature flags and file filters")
        for suffix in ("", ".options"):
            selected[f"preset.{index}{suffix}"] = original[key + suffix]
    with (project / "export_presets.cfg").open("w", encoding="utf-8", newline="\n") as stream:
        selected.write(stream, space_around_delimiters=False)


def demo_assets(ids):
    assets = set()

    def include(folder, extension, names):
        assets.update(f"assets/{folder}/{name}.{extension}" for name in names)

    include("bg", "webp", ids["stage"])
    include("bg", "png", ("wall_" + name for name in ids["stage"]))
    include("brand", "png", ["logo", "quiet_atlas", "icon_512"])
    include("brand", "webp", ["menu_bg", "menu_wide"])
    include("fonts", "ttf", ["Frijole-Regular", "KenneyFutureNarrow"])
    include("fonts/noto", "ttf", ("NotoSans" + s for s in ("", "Arabic", "Devanagari", "JP", "KR", "SC", "TC", "Thai")))
    include("ui", "png", "blue card dark green grey paper purple red yellow".split())
    include("audio", "ogg", ["music_brick", "music_boss", "music_fungus"])
    include("audio", "wav", (
        "biome boss_down boss_hit boss buy click close coin crack crumble deny event explode gem hurt jump kill "
        "land lunge perk powerup ricochet shield_break shoot spring tick unlock"
    ).split())
    include("audio", "wav", ("shoot_" + name for name in ids["gun"] if name != "blaster"))
    include("sprites/bosses", "png", (name + suffix for name in ids["boss"] for suffix in ("", "_attack", "_beaten", "_hurt")))
    for key in ("character", "gun", "hat", "perk"):
        include("sprites/" + key + "s", "png", (name for name in ids[key] if name != "none"))
    include("sprites/enemies", "png", (name for name in ids["enemy"] if name != "crawler"))
    include("sprites/enemies", "png", ["crawler_a", "crawler_b"])
    include("sprites/platforms", "png", [*ids["platform"], "spring"])
    shots = [*ids["gun"], "homing"]
    include("sprites/shots", "png", [*shots, "enemy_spore", "enemy_crawl"])
    include("sprites/shots/safe", "png", shots)
    include("sprites/fx", "png", ["flash", "jetpack"])
    for effect, frames in (("blast", 6), ("flame", 3), ("smoke", 3)):
        include("sprites/fx", "png", (f"{effect}_{i}" for i in range(frames)))
    include("sprites/pickups", "png", (
        "bullet chest_open chest coin feather gem ghostbullet gift heart hourglass jetpack key magnet potion shield star"
    ).split())
    include("sprites/ui", "png", (
        "back bag calendar gear home list lock music pause play retry skull sound trophy vibrate video"
    ).split())
    return assets


def demo_script(source):
    output = []
    omitted = None
    for line in source.read_text(encoding="utf-8").splitlines(keepends=True):
        indent = len(line) - len(line.lstrip("\t"))
        if omitted is not None:
            if not line.strip() or indent > omitted:
                continue
            if indent == omitted and line.lstrip().startswith(("else:", "elif ")):
                raise ValueError(f"Full-only block with alternate branch in {source}")
            omitted = None
        if line.strip() == "if not Device.demo:" or re.match(r"^(?:static )?func _full_", line):
            omitted = indent
            continue
        if re.match(r"^(?:static )?(?:var _full_|const FULL_)", line):
            continue
        output.append(line)
    result = "".join(output)
    if re.search(r'\b_full_|\bFULL_|LavaSurface|"(nova|yeti|squid|clockeye|minigun|crossbow|lava|ice|void)"', result):
        raise ValueError(f"Unstripped gameplay in {source}")
    return result


def stage(project, editor):
    project.mkdir()

    def copy(name):
        source = ROOT / name
        if source.resolve() != source:
            raise ValueError(f"Unexpected link in game resources: {name}")
        dest = project / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, dest)

    for name in ("icon.svg", "icon.svg.import", "assets/fonts/ui_font.tres", "addons/godot-iap/plugin.cfg",
                 "src/ui/app.tscn", "src/i18n/messages.csv", "src/i18n/messages.csv.import", *GAME_NOTICES.values()):
        copy(name)
    for folder in ("src/core", "src/ui", "src/data", "addons/godot-iap"):
        for source in (ROOT / folder).rglob("*.gd"):
            relative = source.relative_to(ROOT)
            if any(part.startswith(".") for part in relative.parts):
                continue
            copy(relative)
            if source.with_suffix(".gd.uid").is_file():
                copy(relative.with_suffix(".gd.uid"))
    for script in "backdrop boss bullet enemy_shot enemy fx game gun pickup platform player thumb".split():
        name = f"src/game/{script}.gd"
        copy(name + ".uid")
        (project / name).write_text(demo_script(ROOT / name), encoding="utf-8", newline="\n")
    ids = write_catalog(project, editor)
    assets = demo_assets(ids)
    for name in sorted(assets):
        copy(name)
        copy(name + ".import")
    demo_presets(project)
    return {name + ".import" for name in assets}


def godot(executable, project, action, *args):
    log = BUILD / (action + ".log")
    env = os.environ.copy()
    env.pop("BULLET_WELL_PREVIEW_KEY", None)
    if action == "smoke":
        profile = project.parent / "test-profile"
        profile.mkdir()
        env.update(APPDATA=str(profile), XDG_DATA_HOME=str(profile), HOME=str(profile))
    print(action, flush=True)
    with log.open("wb") as stream:
        process = subprocess.run(
            [executable, "--headless", "--path", project, "--log-file", BUILD / (action + "-godot.log"), *args],
            stdout=stream, stderr=subprocess.STDOUT, env=env, cwd=project, timeout=600,
        )
    messages = log.read_text(encoding="utf-8", errors="replace")
    if process.returncode or "ERROR:" in messages or "Godot Engine v4.7.2.stable" not in messages:
        raise RuntimeError(f"{action} failed. Check {log}")
    return messages


def import_game(executable, project):
    settings = (ROOT / "project.godot").read_text(encoding="utf-8")
    bootstrap = re.sub(r"^(locale/translations|theme/custom_font)=.*$", "", settings, flags=re.MULTILINE)
    config = project / "project.godot"
    config.write_text(bootstrap, encoding="utf-8", newline="\n")
    godot(executable, project, "import", "--import")
    config.write_text(settings, encoding="utf-8", newline="\n")
    with (project / "src/i18n/messages.csv").open(encoding="utf-8", newline="") as stream:
        locales = next(csv.reader(stream))[1:]
    translations = [f"src/i18n/messages.{locale}.translation" for locale in locales]
    for path in translations:
        if f'"res://{path}"' not in settings or not (project / path).is_file():
            raise ValueError(f"Missing or disabled translation {path}")
    print(f"Imported {len(locales)} translations", flush=True)
    return translations


def smoke_test(editor, project):
    with TemporaryDirectory(dir=project) as workspace:
        folder = Path(workspace)
        shutil.copyfile(ROOT / "tools/demo_smoke.gd.in", folder / "demo_smoke.gd")
        scene = folder / "demo_smoke.tscn"
        scene.write_text(
            '[gd_scene load_steps=2 format=3]\n'
            f'[ext_resource type="Script" path="res://{folder.name}/demo_smoke.gd" id="1"]\n'
            '[node name="DemoSmoke" type="Node"]\nscript = ExtResource("1")\n',
            encoding="utf-8",
        )
        output = godot(editor, project, "smoke", "--max-fps", "60", "--quit-after", "300",
                       f"res://{folder.name}/{scene.name}", "--", "demo")
        if "DEMO_SMOKE_OK" not in output:
            raise RuntimeError(f"Demo test did not complete. Check {BUILD / 'smoke.log'}")


def verify_pack(pack, translations, expected_imports):
    data = pack.read_bytes()
    imports = {name.decode() for name in re.findall(rb"assets/[a-zA-Z0-9_./-]+\.import", data)}
    if imports != expected_imports:
        raise ValueError(f"Unexpected asset list in {pack.name}: {sorted(imports ^ expected_imports)}")
    marker = data.rfind(b"_custom_features")
    if marker < 0 or b"demo" not in data[marker:marker + 40]:
        raise ValueError(f"Missing demo feature in {pack.name}")
    for path in [*translations, "src/ui/app.gdc", "src/core/languages.gdc", "src/ui/licences_screen.gdc", *GAME_NOTICES.values()]:
        if path.encode() not in data:
            raise ValueError(f"Missing {path} in {pack.name}")
    for marker in (b".claude/", b"addons/admob/", b"addons/godot-iap/bin/", b"export_credentials.cfg",
                   b"src/game/lava_surface.gd", b"demo_smoke", b"tests/"):
        if marker in data:
            raise ValueError(f"Unexpected {marker!r} in {pack.name}")


def package(target, folder, notices):
    web = target == "Web"
    prefix = "" if web else "BulletWellDemo/"
    entries = dict(notices)
    if web:
        for path in folder.glob("index.*"):
            if path.suffix in (".html", ".js", ".png", ".wasm", ".pck"):
                entries[path.name] = path.read_bytes()
        if not {"index.html", "index.js", "index.wasm", "index.pck"} <= entries.keys():
            raise ValueError("Incomplete HTML5 export")
    else:
        entries["README.txt"] = README
        entries[TARGETS[target]] = (folder / TARGETS[target]).read_bytes()
    archive = folder / f"Bullet-Well-{target}-Demo.zip"
    with ZipFile(archive, "w") as bundle:
        for name, data in sorted(entries.items()):
            item = ZipInfo(prefix + name)
            item.create_system = 3
            item.external_attr = (0o100755 if name == TARGETS["Linux"] else 0o100644) << 16
            bundle.writestr(item, data, ZIP_DEFLATED, compresslevel=6)
    with ZipFile(archive) as bundle:
        if bundle.testzip() is not None:
            raise ValueError(f"Corrupt ZIP: {archive}")
    return archive


def main():
    parser = argparse.ArgumentParser(description="Export all three itch.io demos to build/demo-release/files using Godot 4.7.2 and its release templates.")
    parser.add_argument("--godot", default="godot", help="Godot editor executable. On Windows, use the console executable.")
    args = parser.parse_args()
    executable = shutil.which(args.godot)
    if not executable:
        parser.error(f"Godot editor not found: {args.godot}")
    editor = Path(executable).resolve()
    files = BUILD / "files"
    files.mkdir(parents=True, exist_ok=True)
    notices = licenses()
    with TemporaryDirectory(dir=BUILD) as temp:
        project = Path(temp) / "project"
        expected_imports = stage(project, editor)
        translations = import_game(editor, project)
        smoke_test(editor, project)
        archives = []
        for target, name in TARGETS.items():
            folder = Path(temp) / target.lower()
            folder.mkdir()
            godot(editor, project, target, "--export-release", target + " Demo", folder / name)
            verify_pack(folder / ("index.pck" if target == "Web" else name), translations, expected_imports)
            archives.append(package(target, folder, notices))
        for archive in archives:
            output = archive.replace(files / archive.name)
            print(output, output.stat().st_size, hashlib.sha256(output.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
