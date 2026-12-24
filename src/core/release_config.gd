class_name ReleaseConfig
## Everything you must fill in before a store release. See docs/RELEASE.md.
## AdMob *app* IDs live in Project Settings > Admob > General.
## Debug builds always use Google's test ads, whatever is set here.

const ANDROID_REWARDED := ""       # ca-app-pub-XXXXXXXX/XXXXXXXX
const ANDROID_INTERSTITIAL := ""
const IOS_REWARDED := ""
const IOS_INTERSTITIAL := ""

## One-time, non-consumable product. Create it with this exact ID in both stores.
const REMOVE_ADS_PRODUCT := "remove_ads"

const PRIVACY_URL := ""            # https://...  (required by both stores)
const SUPPORT_EMAIL := ""

## Interstitial pacing.
const RUNS_BEFORE_FIRST_AD := 4    # new players see none in their first runs
const RUNS_BETWEEN_ADS := 3
const SECONDS_BETWEEN_ADS := 150.0
