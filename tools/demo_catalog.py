import csv
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory


def write_catalog(project: Path, editor: Path) -> dict[str, list[str]]:
    database = project / "src/data/db.gd"
    messages = project / "src/i18n/messages.csv"
    source = Path(__file__).resolve().parents[1]
    if database.samefile(source / "src/data/db.gd") or messages.samefile(source / "src/i18n/messages.csv"):
        raise ValueError("Generate the demo catalogue in a staging directory only")
    declarations, separator, methods = database.read_text(encoding="utf-8").partition("\nstatic func ")
    if not separator or not declarations.startswith("class_name DB\n") or "\nconst " in methods:
        raise ValueError("Expected game data followed by static DB methods")
    with TemporaryDirectory(dir=project.parent) as temp:
        work = Path(temp)
        (work / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        (work / "source.gd").write_text(declarations, encoding="utf-8")
        shutil.copyfile(Path(__file__).with_suffix(".gd.in"), work / "demo_catalog.gd")
        result = subprocess.run(
            [editor, "--headless", "--path", work, "--log-file", work / "catalog.log",
             "--script", "res://demo_catalog.gd", "--quit-after", "1"],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=45,
        )
        if result.returncode or "ERROR:" in result.stdout + result.stderr:
            raise RuntimeError(f"Demo catalogue generation failed\n{result.stdout}{result.stderr}")
        demo = json.loads((work / "demo.json").read_text(encoding="utf-8"))
    database.write_text("class_name DB\n\n" + demo["constants"] + "\n\n" + separator + methods, encoding="utf-8", newline="\n")
    removed = set(demo["removed"]) | {"CATCH", "STITCHED UP!"}
    with messages.open(encoding="utf-8", newline="") as stream:
        rows = [row for row in csv.reader(stream) if row[0] not in removed]
    with messages.open("w", encoding="utf-8", newline="") as stream:
        csv.writer(stream, lineterminator="\n").writerows(rows)
    return demo["ids"]
