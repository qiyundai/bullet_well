extends Node
## Ads behind a small awaitable API:
##   if await Ads.show_rewarded(): ...give the reward...
##   await Ads.maybe_interstitial()
## Phones use AdMob. The desktop edition has no ads at all: every call says "none available".
## With Device.pc off on a computer, a simulated ad runs so the phone flows stay testable.

signal availability_changed

const TEST := {
	"Android": {"rewarded": "ca-app-pub-3940256099942544/5224354917", "interstitial": "ca-app-pub-3940256099942544/1033173712"},
	"iOS": {"rewarded": "ca-app-pub-3940256099942544/1712485313", "interstitial": "ca-app-pub-3940256099942544/4411468910"},
}

signal _closed

var simulate := false
var auto_close_simulated := false      # set by tests
var _ready_for_ads := false
var _rewarded: RewardedAd
var _interstitial: InterstitialAd
var _loading := {"rewarded": false, "interstitial": false}
var _retry := {"rewarded": 4.0, "interstitial": 4.0}
var _earned := false
var _showing := false
var _runs_since_ad := 0
var _last_ad := -10000.0
# Loaders must outlive their request.
var _rewarded_loader: RewardedAdLoader
var _interstitial_loader: InterstitialAdLoader


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	simulate = not OS.has_feature("mobile")


## Called once the menu is up, so the consent form never covers the splash.
func start() -> void:
	if simulate or _ready_for_ads:
		return
	var info := UserMessagingPlatform.consent_information
	info.update(ConsentRequestParameters.new(),
		func() -> void:
			if info.get_is_consent_form_available() and info.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
				UserMessagingPlatform.load_consent_form(
					func(form: ConsentForm) -> void: form.show(func(_e: FormError) -> void: _after_consent()),
					func(_e: FormError) -> void: _after_consent())
			else:
				_after_consent(),
		func(_e: FormError) -> void: _after_consent())


## Only request ads once consent is settled: obtained, or not needed here.
func _after_consent() -> void:
	var status := UserMessagingPlatform.consent_information.get_consent_status()
	if status in [ConsentInformation.ConsentStatus.REQUIRED, ConsentInformation.ConsentStatus.UNKNOWN]:
		return
	if _ready_for_ads:
		return
	var cfg := RequestConfiguration.new()
	cfg.max_ad_content_rating = RequestConfiguration.MAX_AD_CONTENT_RATING_T
	MobileAds.set_request_configuration(cfg)
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_s: InitializationStatus) -> void:
		_ready_for_ads = true
		_load("rewarded")
		_load("interstitial")
	MobileAds.initialize(listener)


func privacy_options_required() -> bool:
	if simulate:
		return false
	return UserMessagingPlatform.consent_information.get_privacy_options_requirement_status() == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED


func show_privacy_options() -> void:
	UserMessagingPlatform.show_privacy_options_form(func(_e: FormError) -> void: _after_consent())


func _unit(kind: String) -> String:
	var os := OS.get_name()
	if OS.is_debug_build():
		return TEST[os][kind]
	match [os, kind]:
		["Android", "rewarded"]: return ReleaseConfig.ANDROID_REWARDED
		["Android", "interstitial"]: return ReleaseConfig.ANDROID_INTERSTITIAL
		["iOS", "rewarded"]: return ReleaseConfig.IOS_REWARDED
		_: return ReleaseConfig.IOS_INTERSTITIAL


func _load(kind: String) -> void:
	var unit := _unit(kind)
	if unit == "" or _loading[kind] or not _ready_for_ads:
		return
	if kind == "interstitial" and Save.data.no_ads:
		return
	_loading[kind] = true
	if kind == "rewarded":
		var cb := RewardedAdLoadCallback.new()
		cb.on_ad_loaded = func(ad: RewardedAd) -> void:
			_rewarded = ad
			_loaded(kind)
		cb.on_ad_failed_to_load = func(_e: LoadAdError) -> void: _failed(kind)
		_rewarded_loader = RewardedAdLoader.new()
		_rewarded_loader.load(unit, AdRequest.new(), cb)
	else:
		var cb := InterstitialAdLoadCallback.new()
		cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
			_interstitial = ad
			_loaded(kind)
		cb.on_ad_failed_to_load = func(_e: LoadAdError) -> void: _failed(kind)
		_interstitial_loader = InterstitialAdLoader.new()
		_interstitial_loader.load(unit, AdRequest.new(), cb)


func _loaded(kind: String) -> void:
	_loading[kind] = false
	_retry[kind] = 4.0
	availability_changed.emit()


func _failed(kind: String) -> void:
	_loading[kind] = false
	_retry[kind] = minf(_retry[kind] * 2.0, 120.0)
	await get_tree().create_timer(_retry[kind], true).timeout
	_load(kind)


func rewarded_ready() -> bool:
	return not Device.pc and (simulate or _rewarded != null)


## Shows a rewarded ad. Returns true only if the reward was earned.
func show_rewarded() -> bool:
	if _showing or not rewarded_ready():
		return false
	_earned = false
	_begin()
	if simulate:
		await _simulated("REWARDED AD", true)
	else:
		var ad := _rewarded
		_rewarded = null
		_watch(ad)
		var l := OnUserEarnedRewardListener.new()
		l.on_user_earned_reward = func(_r: RewardedItem) -> void: _earned = true
		ad.show(l)
		await _closed
		# The reward callback can land a frame after dismissal.
		await get_tree().create_timer(0.15, true).timeout
		ad.destroy()
		_load("rewarded")
	_end()
	# Watching by choice buys a break from forced ads.
	_last_ad = Time.get_ticks_msec() / 1000.0
	return _earned


func count_run() -> void:
	_runs_since_ad += 1


func interstitial_due() -> bool:
	return not Device.pc and not Save.data.no_ads and Save.data.stats.runs >= ReleaseConfig.RUNS_BEFORE_FIRST_AD \
		and _runs_since_ad >= ReleaseConfig.RUNS_BETWEEN_ADS \
		and Time.get_ticks_msec() / 1000.0 - _last_ad >= ReleaseConfig.SECONDS_BETWEEN_ADS


func maybe_interstitial() -> void:
	if _showing or not interstitial_due() or not (simulate or _interstitial != null):
		return
	_runs_since_ad = 0
	_begin()
	if simulate:
		await _simulated("INTERSTITIAL AD", false)
	else:
		var ad := _interstitial
		_interstitial = null
		_watch(ad)
		ad.show()
		await _closed
		ad.destroy()
		_load("interstitial")
	_end()
	_last_ad = Time.get_ticks_msec() / 1000.0


func _watch(ad: Object) -> void:
	var cb := FullScreenContentCallback.new()
	cb.on_ad_dismissed_full_screen_content = func() -> void: _closed.emit()
	cb.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void: _closed.emit()
	ad.full_screen_content_callback = cb


func _begin() -> void:
	_showing = true
	AudioServer.set_bus_mute(0, true)
	get_tree().paused = true


func _end() -> void:
	get_tree().paused = false
	AudioServer.set_bus_mute(0, false)
	_showing = false


func _simulated(title: String, rewarded: bool) -> void:
	_earned = rewarded
	if auto_close_simulated:
		await get_tree().process_frame
		return
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("101418")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var label := Label.new()
	label.text = "%s\n(simulated)" % title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 40)
	bg.add_child(label)
	await get_tree().create_timer(1.4, true).timeout
	layer.queue_free()
