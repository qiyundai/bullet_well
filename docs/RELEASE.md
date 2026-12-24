# Releasing Bullet Well

Run `python tools/preflight.py` at any time. It lists what is still a placeholder.

## 1. Decide once
- **App ID**: `com.quietatlas.bulletwell` is a suggestion. It can never change after the first upload. Set it in `export_presets.cfg` (two Android presets and iOS).
- **Audience**: pick **13 and over** in both stores. The game has guns and personalised ads. Choosing children brings much stricter ad rules and needs code changes.

## 2. Accounts you need
Google Play Console, Apple Developer Program, AdMob. New personal Play accounts may have to run a closed test before production: check the console.

## 3. AdMob
1. Create an Android app and an iOS app. Put the two **app IDs** in Project Settings > Admob > General.
2. In each, create one **Rewarded** and one **Interstitial** unit. Put the four IDs in `src/core/release_config.gd`.
3. In Privacy & messaging, publish the **European regulations** message, the **US states** message, and for iOS the **IDFA explainer**. The game shows whatever you publish there.
4. Host `app-ads.txt` on your developer website.

Debug builds always use Google's test ads. Never tap live ads yourself.

| Ad | When |
|---|---|
| Rewarded | Player's choice: revive (once a run), double coins, perk reroll, 3 bonus gifts a day |
| Interstitial | Leaving results: never before run 4, then at most every 3 runs and 150 s. Watching a rewarded ad resets the timer |

## 4. Remove Ads
Create a one-time, non-consumable product with the ID `remove_ads` in both stores. The button appears only when the store returns the product. It removes interstitials; rewarded ads stay because they are optional. Ownership is read from the store on the device; there is no server check.

## 5. Privacy policy and support
Host a page based on [PRIVACY.md](PRIVACY.md) and set `PRIVACY_URL` and `SUPPORT_EMAIL` in `release_config.gd`.

Store forms: the game itself collects nothing. The ad SDK collects device identifiers, approximate location, ad interactions and diagnostics, shared for advertising. Follow Google's current AdMob disclosure pages for both the Play Data safety form and Apple's privacy labels, and declare that the app uses an advertising ID.

## 6. Android build
Create your upload key once, and back it up somewhere safe:
```
keytool -genkeypair -v -keystore upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000
```
Set `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`, then:
```
godot --headless --path . --install-android-build-template --export-release "Android Play" build/android/bullet-well.aab
```
Raise `version/code` for every upload. For a phone on USB, export the `Android APK` preset with `--export-debug` and `adb install -r` it.

## 7. iOS build (needs a Mac)
Set your team ID in `export_presets.cfg`, then:
```
godot --headless --path . --export-release iOS build/ios/BulletWell.ipa
open build/ios/BulletWell.xcodeproj
```
In Xcode: let packages resolve, choose your team, add the **In-App Purchase** capability, run on a phone, then Product > Archive. The `iOS compile check` GitHub workflow builds the same project unsigned.

## 8. Test on real phones before submitting
- [ ] 60 fps in late biomes on a cheap Android phone
- [ ] Controls feel right; adjust the default `button_scale` in `save.gd` if not
- [ ] Notch and home bar don't cover buttons
- [ ] Consent form shows with a test EEA device; Settings > Ad privacy choices reopens it
- [ ] All four rewarded placements, and closing one early gives nothing
- [ ] Interstitial pauses sound, and play resumes after
- [ ] Buy, restore after reinstall, and cancel `remove_ads` with sandbox accounts
- [ ] Phone call or app switch mid-run pauses the game
- [ ] Progress survives force-quit and update

- [ ] Listen to all music and effects on phone speakers

Rights: confirm you own or licensed the original theme (`legacy/Audio/bullet_well_bgm.wav`), and add Frijole's `OFL.txt` next to the font (its licence asks for that).

## 9. Listing
Text is in [STORE.md](STORE.md). Icon: `assets/brand/icon_1024.png` (Apple) and `icon_512.png` (Play). Feature graphic: `assets/brand/feature_1024x500.png`. Take screenshots with `tests/shots.tscn` at `--resolution 1290x2796` (or whatever size the store asks for). Answer the age rating forms as cartoon violence, no gambling: rewards are never bought or randomised for money.
