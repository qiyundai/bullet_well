# Release compliance audit

Checked 28 December 2026 against the code, the Android APK built from `main` that day, and an iOS project exported from this branch. Covers the free phone game with its one $2.99 purchase, Sunday rankings and optional play counts. This is a developer's checklist, not legal advice.

**Verdict: not ready to submit.** The builds meet the technical store rules that could be checked here. The gaps are testing the age check with the real stores, a published privacy policy, support contact, accounts and signing, and proof of rights to the theme music.

## Must be done before release

| # | Gap | Why it matters | What closes it |
|---|---|---|---|
| 1 | **Age check built, not yet tried with the real stores.** Where Google Play or Apple says a law applies, the game asks for the player's age range at launch. Global scores and play counts need an answer of 13 or over. See [AGE_CHECKS.md](AGE_CHECKS.md). | Texas enforces its app store age law, with penalties reported up to $10,000 per violation. California's starts 1 January 2027. No exemption for small developers or general-audience games turned up. | Compile the iPhone part on a Mac, run the store tests in AGE_CHECKS.md, and have a lawyer answer the questions there. |
| 2 | **No published privacy policy.** `PRIVACY_URL` is blank, so the Settings button is hidden. | Both stores require the policy in the listing and inside the app. Google wants a public web page, not a PDF. | Fill in [PRIVACY.md](PRIVACY.md), have it reviewed, host it (quietatlas.io would do) and set the URL. |
| 3 | **No support contact.** `SUPPORT_EMAIL` is blank. | Apple 1.5 requires an easy way to reach you in the app and on the support page. Google requires a privacy contact. | Choose a studio address and set it. Add a support page for Apple. |
| 4 | **Licence texts complete.** Settings > Licences shows the full texts for Godot and the code inside it, Frijole, the Noto fonts, godot-iap, and on Android every open-source library in the build. Kenney Future is CC0 and only needs its credit line. | Godot's MIT licence, Frijole's Open Font License and the Apache libraries all require it. | Run `tools/build_licences.py` after updating godot-iap, age-check or the Android template. `tests/licences.tscn` fails if either add-on changes without it. |
| 5 | **Rights to the theme music are unconfirmed.** `music_brick.ogg` comes from the prototype's `bullet_well_bgm.wav`, and the repository doesn't say who made it. | Both stores ask you to confirm you own or licensed everything. | Record who made it and the licence in `assets/CREDITS.md`, or replace it. |
| 6 | **Accounts and signing.** Apple team ID is a placeholder and there is no Android upload key. | Nothing can be uploaded. | Follow [RELEASE.md](RELEASE.md) sections 2, 5 and 6. Back up the upload key. |
| 7 | **Google's test period**, if your Play account is personal and was created after 13 November 2023. | You need 12 testers opted in for 14 days in a row before you can apply for production. | Check the account type now. This can set the launch date. |
| 8 | **Purchases and phones are untested for real.** | Apple reviews the purchase itself and rejects one that doesn't work. | Finish the phone and store sandbox list in [RELEASE.md](RELEASE.md) section 7. |

## Should be done

- **Privacy policy content for Europe and the UK.** The draft lacks the legal reason for each use, players' rights, and who the data controller is. Rankings use a random ID, which counts as personal data there.
- **Audience.** Declare 13 and over. Bright cartoon art can still make a regulator or Google treat a game as appealing to children, which would bring in US children's privacy rules (COPPA) and Google's Families policy. Avoid child-focused wording and ads.
- **EU trader status.** Apple won't sell in the EU until you declare it. A trader's address, phone and email appear on the listing. A P.O. box is allowed.
- **Apple age questionnaire.** New questions on location sharing and dating must be answered by 12 January 2027. Both are "no" here.
- **Rankings address.** Move it from `workers.dev`, whose name contains your account name, to a studio address before release. Installed copies keep the old address forever.
- **Rankings can be faked.** Fine for a free guest board. Don't award anything of value from it.
- **Empty camera, photo and microphone text in the iOS project.** Godot writes these although the game uses none. Watch for error ITMS-90683 after the first upload.
- **iOS build check.** Uploads need Xcode 26 or later. The GitHub workflow picks the newest one installed, but it has never been run.
- **Name.** A web search found one browser-game entry called "Bullet Well" on itch.io and no store listing. Check whether that is yours, and search trademarks before spending on marketing.

## Answers for the store forms

These match the code on this branch. Update them if the game changes.

| | Sunday rankings | Play counts | Purchase |
|---|---|---|---|
| When | Only after opening Global scores | Only after choosing Share | Only when buying or restoring |
| Google Data safety | User IDs; App activity, other actions (score) | App activity, app interactions | Handled by Google Play |
| Apple privacy label | User ID; Gameplay Content | Product Interaction | Handled by Apple |
| Purpose | App functionality | Analytics | |
| Linked to the player | Yes (random ID) | No | |
| Used for tracking | No | No | |
| Optional | Yes | Yes | |
| Encrypted on the way | Yes | Yes | |
| Kept | Until 00:15 UTC the next day | Totals, 400 days | |

- **Google "is data shared?"** No. Cloudflare only processes it for you.
- **Google "can users ask for deletion?"** Rankings delete themselves daily. Play counts can't be traced to a player, so there is nothing to look up. Say so in the policy.
- **Ads:** no. **Account creation:** no.
- **Age range:** not collected. The store's answer stays on the phone, and only whether online extras are allowed is saved.
- **Age rating of the purchase:** Texas requires one for each purchase as well as the app. Give Daily Well the same rating.
- **Age rating:** frequent cartoon or fantasy violence. Expect 13+ from Apple, or 9+ if you judge it infrequent. No gambling, user chat or paid random items.
- **Apple review notes:** explain Sunday rankings, play counts, and that Daily Well is free only on Sundays, so the reviewer sees the purchase on other days.

## Checked and fine

| Item | Found | Rule |
|---|---|---|
| Android target | API 36 | 36 since 31 August 2026 |
| Google billing library | 9.1.0 | 8 or later |
| 16 KB memory pages | All three 64-bit libraries aligned | Required for API 35 and up |
| Android permissions | Internet, network state, vibrate, billing | Nothing sensitive |
| Ads and trackers | None in the build | |
| iOS minimum version | 17.0. The purchase add-on doesn't support anything older. | 13 or later |
| Apple privacy file | Lists the data above and the system functions Godot uses | Required. This branch added the data list. |
| Encryption declaration | Present, exempt | |
| Purchase | Store's local price shown, restore in Settings and Daily Well, purchases confirmed to the store | Apple 3.1.1 |
| Store text | 7 worlds, 14 enemies, 6 bosses, 16 guns, blobs and perks, 38 trophies all match. Lengths fit. | |
| Store images | Icons have no transparency, feature graphic is 1024 × 500 | |
| Art and sounds | Kenney items are CC0. Effects and other music come from `tools/build_audio.py`. | |

## Not checked

- Steam, Epic and console rules. Steam asks about AI-made art, which this game has.
- The text of the state laws, apart from Texas's. Their status comes from Apple, Google and law-firm pages.
- Flashing lights with a photosensitivity tool. The game has small muzzle flashes and a screen shake switch.
- Trademark registers, tax setup, and the live Cloudflare account settings.
- The final signed Android and iOS store builds, which don't exist yet.

## Sources

- Apple: [age assurance](https://developer.apple.com/support/age-assurance/), [upcoming requirements](https://developer.apple.com/news/upcoming-requirements/), [new age questions](https://developer.apple.com/news/?id=yxkh08us), [review guidelines](https://developer.apple.com/app-store/review/guidelines/), [privacy labels](https://developer.apple.com/app-store/app-privacy-details/), [EU trader status](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/), [age ratings](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/)
- Google: [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469), [User Data policy](https://support.google.com/googleplay/android-developer/answer/10144311), [target API](https://support.google.com/googleplay/android-developer/answer/11926878), [billing versions](https://developer.android.com/google/play/billing/deprecation-faq), [16 KB pages](https://developer.android.com/guide/practices/page-sizes), [audience](https://support.google.com/googleplay/android-developer/answer/9867159), [testing rule](https://support.google.com/googleplay/android-developer/answer/14151465), [Age Signals](https://developer.android.com/google/play/age-signals/overview)
- Laws: [state age laws, November 2026](https://www.privacyworld.blog/2026/11/app-store-age-verification-laws-your-questions-answered-updated/), [Texas penalties](https://www.macrumors.com/2026/06/03/apple-app-store-texas-sb-2420/)
- Licences: [Godot](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html), [Open Font License FAQ](https://openfontlicense.org/ofl-faq/)
