"""Tests the Android add-on against Google's own fake store, then builds android/AgeCheck.aar.

  JAVA_HOME=<jdk 17 or later> ANDROID_HOME=<sdk> python addons/age-check/native/android/build.py
Needs the Godot Android build template and one earlier Android export, which fills Gradle's cache.
"""
import hashlib, io, os, subprocess, sys, tempfile, urllib.request, zipfile
from pathlib import Path
HERE = Path(__file__).resolve().parent
R = HERE.parents[3]
CACHE = Path(os.environ.get("GRADLE_USER_HOME", Path.home() / ".gradle")) / "caches/modules-2/files-2.1"
SDK = Path(os.environ.get("ANDROID_HOME", Path(os.environ.get("LOCALAPPDATA", "")) / "Android/Sdk"))
BIN = Path(os.environ["JAVA_HOME"]) / "bin"
AGE = "0.0.6"
AGE_SHA256 = "d4cd5e5db6b53f3c51b784bd9ae648b1a2b4eb51b5d9b5dee276809bf0a8e36d"


def jar(aar, name, work):
    out = work / (name + ".jar")
    out.write_bytes(zipfile.ZipFile(io.BytesIO(aar)).read("classes.jar"))
    return out


def cached(group, name):
    found = sorted((CACHE / group / name).glob("*/*/*.aar"))
    if not found:
        sys.exit(f"{name} is not in Gradle's cache. Export for Android once first.")
    return found[-1].read_bytes()


def run(tool, *args):
    if subprocess.run([str(BIN / tool), *map(str, args)]).returncode:
        sys.exit(1)


def package(files):
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w", zipfile.ZIP_DEFLATED) as z:
        for name, content in sorted(files.items()):
            z.writestr(zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0)), content, zipfile.ZIP_DEFLATED)     # same bytes every time
    return data.getvalue()


with tempfile.TemporaryDirectory() as folder:
    work = Path(folder)
    age = urllib.request.urlopen(f"https://dl.google.com/android/maven2/com/google/android/play/age-signals/{AGE}/age-signals-{AGE}.aar").read()
    if hashlib.sha256(age).hexdigest() != AGE_SHA256:
        sys.exit("Google's library is not the expected file")
    path = [jar(age, "age-signals", work), jar((R / "android/build/libs/release/godot-lib.template_release.aar").read_bytes(), "godot", work),
        jar(cached("com.google.android.gms", "play-services-tasks"), "tasks", work),
        jar(cached("com.google.android.gms", "play-services-basement"), "basement", work),
        max((SDK / "platforms").glob("android-*/android.jar"), key=lambda p: p.stat().st_mtime)]
    out, tests = work / "classes", work / "tests"
    run("javac", "-Xlint:-options", "-source", "17", "-target", "17", "-g:none", "-cp", os.pathsep.join(map(str, path)), "-d", out, *HERE.glob("src/**/*.java"))
    run("javac", "-nowarn", "-cp", os.pathsep.join(map(str, [out, *path])), "-d", tests, *HERE.glob("test/**/*.java"))
    run("java", "-cp", os.pathsep.join(map(str, [tests, out, *path])), "com.quietatlas.agecheck.QuestionTest")
    classes = package({f.relative_to(out).as_posix(): f.read_bytes() for f in out.rglob("*.class")})
    aar = package({"AndroidManifest.xml": (HERE / "AndroidManifest.xml").read_text(encoding="utf8"), "classes.jar": classes, "R.txt": "",
        "META-INF/com/android/build/gradle/aar-metadata.properties": "aarFormatVersion=1.0\naarMetadataVersion=1.0\nminCompileSdk=24\n"})
    target = R / "addons/age-check/android/AgeCheck.aar"
    target.write_bytes(aar)
    print(f"{target.relative_to(R).as_posix()}, {len(aar)} bytes")
