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


ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build/l10n/itch"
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
    original.read(ROOT / "export_presets.cfg", encoding="utf-8")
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


def stage(project):
    project.mkdir()
    sources = {
        "src": ("*.gd", "*.gd.uid", "*.tscn", "i18n/messages.csv", "i18n/messages.csv.import"),
        "assets": ("*.png", "*.webp", "*.wav", "*.ogg", "*.ttf", "*.tres", "*.import"),
        "addons/godot-iap": ("*.gd", "*.gd.uid", "plugin.cfg"),
    }
    for folder, patterns in sources.items():
        for pattern in patterns:
            for source in (ROOT / folder).rglob(pattern):
                relative = source.relative_to(ROOT)
                if any(part.startswith(".") for part in relative.parts):
                    continue
                if source.resolve() != source:
                    raise ValueError(f"Unexpected link in game resources: {relative}")
                dest = project / relative
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, dest)
    for name in ("icon.svg", "icon.svg.import", *GAME_NOTICES.values()):
        dest = project / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, dest)
    demo_presets(project)


def godot(executable, project, action, *args):
    log = BUILD / (action + ".log")
    env = os.environ.copy()
    env.pop("BULLET_WELL_PREVIEW_KEY", None)
    print(action, flush=True)
    with log.open("wb") as stream:
        process = subprocess.run(
            [executable, "--headless", "--path", project, *args],
            stdout=stream, stderr=subprocess.STDOUT, env=env, cwd=project, timeout=600,
        )
    messages = log.read_text(encoding="utf-8", errors="replace")
    if process.returncode or "ERROR:" in messages or "Godot Engine v4.7.2.stable" not in messages:
        raise RuntimeError(f"{action} failed. Check {log}")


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


def verify_pack(pack, translations):
    data = pack.read_bytes()
    marker = data.rfind(b"_custom_features")
    if marker < 0 or b"demo" not in data[marker:marker + 40]:
        raise ValueError(f"Missing demo feature in {pack.name}")
    for path in [*translations, "src/ui/app.gdc", "src/core/languages.gdc", "src/ui/licences_screen.gdc", *GAME_NOTICES.values()]:
        if path.encode() not in data:
            raise ValueError(f"Missing {path} in {pack.name}")
    for marker in (b".claude/", b"addons/admob/", b"addons/godot-iap/bin/", b"export_credentials.cfg"):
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
    parser = argparse.ArgumentParser(description="Export all three itch.io demos to build/l10n/itch/files using Godot 4.7.2 and its release templates.")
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
        stage(project)
        translations = import_game(editor, project)
        archives = []
        for target, name in TARGETS.items():
            folder = Path(temp) / target.lower()
            folder.mkdir()
            godot(editor, project, target, "--export-release", target + " Demo", folder / name)
            verify_pack(folder / ("index.pck" if target == "Web" else name), translations)
            archives.append(package(target, folder, notices))
        for archive in archives:
            output = archive.replace(files / archive.name)
            print(output, output.stat().st_size, hashlib.sha256(output.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
