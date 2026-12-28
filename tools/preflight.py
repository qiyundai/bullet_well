"""Run before every store build. Lists anything still set to a placeholder or test value."""
import re, sys
from pathlib import Path
R = Path(__file__).resolve().parent.parent
cfg = (R / "src/core/release_config.gd").read_text(encoding="utf8")
proj = (R / "project.godot").read_text(encoding="utf8")
pre = (R / "export_presets.cfg").read_text(encoding="utf8")
bad = []
if (R / "addons/admob").exists() or any(marker in proj + pre for marker in ["admob", "src/core/ads.gd", "NSUserTrackingUsageDescription", "ca-app-pub-"]):
    bad.append("Advertising SDK or tracking configuration found")
if 'const DAILY_WELL_PRODUCT := "daily_well_lifetime"' not in cfg:
    bad.append("Check the Daily Well product ID against both store listings")
for k in ["PRIVACY_URL", "SUPPORT_EMAIL"]:
    if not re.search(rf'const {k} := "(.+?)"', cfg):
        bad.append(f"release_config.gd: {k} is blank")
if 'app_store_team_id="0000000000"' in pre:
    bad.append("export_presets.cfg: Apple team ID is a placeholder")
if len(set(re.findall(r'(?:unique_name|bundle_identifier)="(.*?)"', pre))) != 1:
    bad.append("export_presets.cfg: Android and iOS IDs differ")
print("\n".join("NOT READY  " + b for b in bad) or "All release settings are filled in.")
sys.exit(1 if bad else 0)
