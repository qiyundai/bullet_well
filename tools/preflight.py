"""Run before every store build. Lists anything still set to a placeholder or test value."""
import re, sys
from pathlib import Path
R = Path(__file__).resolve().parent.parent
cfg = (R / "src/core/release_config.gd").read_text(encoding="utf8")
proj = (R / "project.godot").read_text(encoding="utf8")
pre = (R / "export_presets.cfg").read_text(encoding="utf8")
bad = []
for k in ["ANDROID_REWARDED", "ANDROID_INTERSTITIAL", "IOS_REWARDED", "IOS_INTERSTITIAL"]:
    v = re.search(rf'const {k} := "(.*?)"', cfg)[1]
    if not re.fullmatch(r"ca-app-pub-\d{16}/\d{10}", v):
        bad.append(f"release_config.gd: {k} is not an AdMob ad unit ID (that ad will never show)")
    elif "3940256099942544" in v:
        bad.append(f"release_config.gd: {k} is Google's TEST unit")
for k in ["PRIVACY_URL", "SUPPORT_EMAIL"]:
    if not re.search(rf'const {k} := "(.+?)"', cfg):
        bad.append(f"release_config.gd: {k} is blank")
for os in ["android", "ios"]:
    m = re.search(rf'general/{os}/app_id="(ca-app-pub-\d+~\d+)"', proj)
    if not m or "3940256099942544" in m[1]:
        bad.append(f"Project Settings > Admob > General > {os} app_id is missing or Google's test ID")
if 'app_store_team_id="0000000000"' in pre:
    bad.append("export_presets.cfg: Apple team ID is a placeholder")
if len(set(re.findall(r'(?:unique_name|bundle_identifier)="(.*?)"', pre))) != 1:
    bad.append("export_presets.cfg: Android and iOS IDs differ")
print("\n".join("NOT READY  " + b for b in bad) or "All release settings are filled in.")
sys.exit(1 if bad else 0)
