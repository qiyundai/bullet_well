"""Collects the licence texts of every library in the Android build into assets/licences/android.json.

Run again after changing godot-iap, age-check or the Godot Android template:
  JAVA_HOME=<jdk> ANDROID_HOME=<sdk> python tools/build_licences.py
Reads the libraries Gradle already downloaded for an Android export, so export once first. Uses no network.
"""
import json, os, re, subprocess, sys, zipfile
from pathlib import Path
R = Path(__file__).resolve().parent.parent
CACHE = Path(os.environ.get("GRADLE_USER_HOME", Path.home() / ".gradle")) / "caches/modules-2/files-2.1"
SDK = Path(os.environ.get("ANDROID_HOME", Path(os.environ.get("LOCALAPPDATA", "")) / "Android/Sdk"))
# Google's own terms cover these; the open-source parts inside them are listed in their packages.
GOOGLE = ("com.google.android.gms", "com.google.android.play", "com.android.billingclient")
OURS = "io.github.hyochan.openiap"     # same MIT licence and owner as addons/godot-iap/LICENSE
# Gradle doesn't always keep the details file that names the licence. These projects publish under Apache 2.0.
APACHE = ("androidx.", "com.google.android.datatransport", "com.google.firebase", "com.google.guava", "javax.inject", "org.jetbrains", "org.jspecify")

gdap = (R / "addons/godot-iap/android/GodotIap.gdap").read_text(encoding="utf8")
remote = json.loads(re.search(r"^remote=(\[.*\])", gdap, re.M)[1])
remote += json.loads(re.search(r"ANDROID_LIBRARIES := (\[.*\])", (R / "addons/age-check/plugin.gd").read_text(encoding="utf8"))[1])
# The wrapper is started through Java, because the Windows batch file splits arguments at "|".
tree = subprocess.run([str(Path(os.environ["JAVA_HOME"]) / "bin/java"), "-cp", "gradle/wrapper/gradle-wrapper.jar", "org.gradle.wrapper.GradleWrapperMain",
    "--offline", "-q", "dependencies", "--configuration", "standardReleaseRuntimeClasspath", "-Pplugins_remote_binaries=" + "|".join(remote)],
    cwd=R / "android/build", capture_output=True, text=True, stdin=subprocess.DEVNULL)
if tree.returncode:
    sys.exit(tree.stderr)
found = set()
for line in tree.stdout.splitlines():
    m = re.search(r"--- ([\w.-]+):([\w.-]+):?([^ ]*)(?: -> ([^ ]+))?", line)
    if m:
        found.add((m[1], m[2], m[4] or m[3]))

texts = {}      # same words, ignoring line breaks -> [text, names]


def add(name, text):
    entry = texts.setdefault(re.sub(r"\W+", " ", text).strip().lower(), [text.strip("\r\n").replace("\r\n", "\n"), set()])
    entry[1].add(name)


def files(group, name, version, *ends):
    return [f for f in (CACHE / group / name / version).glob("*/*") if f.name.endswith(ends) and "sources" not in f.name]


apache, unknown = set(), []
for group, name, version in sorted(found):
    for f in files(group, name, version, ".aar", ".jar"):
        z = zipfile.ZipFile(f)
        if "third_party_licenses.json" in z.namelist():
            raw = z.read("third_party_licenses.txt")
            for part, at in json.loads(z.read("third_party_licenses.json")).items():
                add(part, raw[at["start"]:at["start"] + at["length"]].decode("utf8"))
    if group in GOOGLE or group == OURS or name.endswith("-bom"):
        continue
    pom = "".join(p.read_text(encoding="utf8") for p in files(group, name, version, ".pom"))
    if re.search(r"<license>.*?apache", pom, re.S | re.I) or "<license>" not in pom and group.startswith(APACHE):
        apache.add(f"{group}:{name}")
    else:
        unknown.append(f"{group}:{name}:{version}")
if unknown:
    sys.exit("Look up the licence of these: " + ", ".join(unknown))

standard = next(k for k, v in texts.items() if "Dagger" in v[1])
texts[standard][1] |= apache

ndk = re.search(r"ndkVersion\s*:\s*'([^']+)'", (R / "android/build/config.gradle").read_text(encoding="utf8"))[1]
rule = "=" * 78 + "\nThe LLVM Project is under the Apache License v2.0 with LLVM Exceptions:\n"
blocks = (SDK / "ndk" / ndk / "NOTICE.toolchain").read_text(encoding="utf8", errors="replace").split(rule)
add("libc++ (LLVM)", rule + next(b for b in blocks if "The libc++ library is dual licensed" in b).split("=" * 78 + "\n\n\n")[0])

entries = [{"names": sorted(names, key=str.lower), "text": text} for text, names in texts.values()]
next(e for e in entries if "Dagger" in e["names"])["title"] = "Apache 2.0 libraries"
entries.sort(key=lambda e: (-len(e["names"]), e["names"][0].lower()))
out = R / "assets/licences/android.json"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps({"made_for": remote, "entries": entries}, ensure_ascii=False, indent=1) + "\n", encoding="utf8", newline="\n")
print(f"{len(found)} libraries, {len(entries)} texts, {out.stat().st_size // 1024} KB")
for e in entries:
    print(len(e["names"]), len(e["text"]), ", ".join(e["names"])[:110])
