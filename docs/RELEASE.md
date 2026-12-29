# Releasing Bullet Well

Start with the open items in [COMPLIANCE.md](COMPLIANCE.md). Run `python tools/preflight.py` at any time. It lists what is still a placeholder.

## 1. Decide once
- **App ID**: `com.quietatlas.bulletwell` is a suggestion. It can never change after the first upload. Set it in `export_presets.cfg` (two Android presets and iOS).
- Review age ratings and audience settings for the cartoon combat.

## 2. Accounts
Use Google Play Console and the Apple Developer Program. Check each console for testing requirements.

## 3. Daily Well
Keep the base app free. Create the permanent, non-consumable product `daily_well_lifetime` in both stores and set the US base price to $2.99. Activate the product for testers. The game displays each store’s localized price. Existing `remove_ads` purchases also grant access. Retire the old product from sale.

Daily Well uses a shared UTC date. Sundays are free with optional guest rankings across all editions. Weekday mobile play requires the lifetime entitlement. The [Sunday Worker](../leaderboard/README.md) has its own D1 database and rejects weekday requests. Keep preview keys out of builds. Verify platform identity, purchase status and score evidence server-side before enabling paid weekday rankings.

## 4. Privacy and support
Host a reviewed version of [PRIVACY.md](PRIVACY.md) and set `PRIVACY_URL` and `SUPPORT_EMAIL` in `release_config.gd`. Check the final packages for tracking permissions and advertising libraries. Answers for both stores’ privacy forms are in [COMPLIANCE.md](COMPLIANCE.md). Recheck them if features or SDKs change.

Publish the [play-count Worker](../leaderboard/README.md#play-counts) before the first release build. Only release builds send counts.

## 5. Android build
Create your upload key once, and back it up somewhere safe:
```
keytool -genkeypair -v -keystore upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000
```
Set `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`, then:
```
godot --headless --path . --install-android-build-template --export-release "Android Play" build/android/bullet-well.aab
```
In Play Console, open **Age signals** and leave the age bands at their defaults. They include 13.

Raise `version/code` for every upload. For a phone on USB, export the `Android APK` preset with `--export-debug` and `adb install -r` it.

## 6. iOS build (needs a Mac)
Set your team ID in `export_presets.cfg`. On developer.apple.com, turn on **Declared Age Range** for the app ID. Then:
```
GODOT=$(which godot) addons/age-check/native/ios/build.sh
godot --headless --path . --export-release iOS build/ios/BulletWell.ipa
open build/ios/BulletWell.xcodeproj
```
In Xcode: let packages resolve, choose your team, add the **In-App Purchase** capability, run on a phone, then Product > Archive. The `iOS compile check` GitHub workflow builds the same project unsigned.

## 7. Test on real phones before submitting
- [ ] 60 fps in late biomes on a cheap Android phone
- [ ] Controls feel right; adjust the default `button_scale` in `save.gd` if not
- [ ] Notch and home bar don't cover buttons
- [ ] Play endless mode offline, spend earned coins on a revive and reroll, and claim all three run gifts.
- [ ] Check the localized price, cancellation, pending payment, approval, rejection and refund in both store sandboxes.
- [ ] Restore Daily Well after reinstall, verify offline access and confirm that erasing progress preserves the purchase.
- [ ] Check Sunday guest rankings and both midnight UTC transitions on real devices, including no store connection, an offline run, and a ranked submission after the cutoff.
- [ ] Confirm store outages leave endless play available and allow retrying the store.
- [ ] Phone call or app switch mid-run pauses the game
- [ ] Progress survives force-quit and update
- [ ] Store tests in [AGE_CHECKS.md](AGE_CHECKS.md)

- [ ] Listen to all music and effects on phone speakers

Rights: confirm you own or licensed the original theme (`legacy/Audio/bullet_well_bgm.wav`).

Before any later update, read “When you change the game” in [AGE_CHECKS.md](AGE_CHECKS.md).

Licences: after updating godot-iap, age-check or the Android template, export once, then run `python tools/build_licences.py` with `JAVA_HOME` set.

## 8. Listing
Text is in [STORE.md](STORE.md). Icon: `assets/brand/icon_1024.png` (Apple) and `icon_512.png` (Play). Feature graphic: `assets/brand/feature_1024x500.png`. Take screenshots with `tests/shots.tscn` at `--resolution 1290x2796` (or whatever size the store asks for). Answer the age rating forms as cartoon violence, no gambling: rewards are never bought or randomised for money.
