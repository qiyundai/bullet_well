# Age checks

Some laws make apps ask the store for a player's age range. The game asks only where Google Play or Apple says one applies, so new regions need no update.

| Store's answer | Global scores and play counts |
|---|---|
| No law applies, or this phone can't check | On |
| 13 or over | On |
| Under 13 | Off. The guest ID, unsent scores and waiting tallies are deleted from the phone. |
| A law applies but no age was given | Off, and asked again at the next launch |
| No connection | As at the last launch, or off if there never was an answer. Tried again every 30 seconds outside runs. |

Everything else in the game works for everyone. The stores handle parental approval for purchases, and stop the game from opening if a parent withdraws consent. After an answer of under 13, only an age of 13 or over turns the two features back on.

## Where it lives

- `src/core/ages.gd` holds the rules. It saves only `online` in the profile: `yes`, `no` or blank.
- `addons/age-check` holds the phone parts. Both offer `ask()` and `take()`.
- Android: `native/android/build.py` tests the source against Google's fake store and rebuilds `android/AgeCheck.aar`.
- iPhone: `native/ios/build.sh` builds `ios/AgeCheck.xcframework` on a Mac. It isn't in the repository, so run it before each iOS export on a fresh checkout. iPhones before iOS 26.2 can't check.

## Store tests

**Google Play.** Upload a build with the same app ID, and add your account as a license tester. Without that, Google answers “app not owned” and the game treats the phone as unable to check. Install the test build and confirm that Sunday's Global scores still open. Google's test page explains how to try other ages.

**Apple.** Sign the app with the Declared Age Range capability. On the phone, use Settings > Developer > Sandbox Apple Account > Manage > Age Assurance.

- [ ] Under 13: no play-count question, no switch in Settings, no Global scores
- [ ] 13 to 15 and adult: both features work
- [ ] Sharing refused: same as under 13, but nothing is deleted
- [ ] No connection at first launch, then connected: the features appear within a minute
- [ ] Revoke App Consent: the game no longer opens
- [ ] The game opens on an iPhone with iOS 17 to 25

## When you change the game

Texas counts these as significant changes that parents must approve again. Other states use shorter lists.

- collecting, storing or sharing a new kind of personal data
- a new age rating, or content that affects it
- new purchases or ads
- a material change to how the game works

Before shipping one, declare it in Play Console under **Age signals**. Then the game must keep the new part away from a child until a parent approves. That isn't built: Google reports it as `significantChangeStatus`, and Apple needs PermissionKit's `SignificantAppUpdateTopic`.

## Questions for a lawyer

1. Is turning off Global scores and play counts enough for players under 13?
2. Texas says to delete age data once the check is complete. Is keeping only “online extras allowed: yes or no” on the phone acceptable?
3. Apple sends withdrawn consent to a server, and the game has none. Apple also stops the game from opening. Is that enough?
4. What about phones that can't report an age?

## Sources

Checked 28 December 2026. [Apple](https://developer.apple.com/support/age-assurance/), [Google regions](https://developer.android.com/distribute/age-appropriate-experiences/regional-protections), [Google library](https://developer.android.com/google/play/age-signals/release-notes), [Google testing](https://developer.android.com/google/play/age-signals/test-age-signals-api), [Texas law](https://capitol.texas.gov/tlodocs/89R/billtext/html/SB02420F.htm), [law firm's state summary](https://www.privacyworld.blog/2026/11/app-store-age-verification-laws-your-questions-answered-updated/)
