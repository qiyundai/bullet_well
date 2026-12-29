extends Node
## Every answer the stores can give, and what each one does to Global scores and play counts. Exit code = failures.

var fails := 0
var app: App
var store := FakeStore.new()


class FakeStore:
	var next := ""
	var asked := 0
	var waits := 0

	func ask() -> void:
		asked += 1
		waits = 3

	func take() -> String:
		waits -= 1
		return next if waits < 0 else ""


func ok(c: bool, what: String) -> void:
	print("ok   " if c else "FAIL ", what)
	fails += 0 if c else 1


func frames(n := 6) -> void:
	for i in n:
		await get_tree().process_frame


func fresh(online := "") -> void:
	Save.data = Save.defaults()
	Save._sanitize()
	Save.data.online = online
	Save.data.settings.sfx = 0.0
	Save.data.settings.music = 0.0
	Save.data.settings.controls = "two"


func answer(text: String) -> void:
	store.next = text
	await Ages.check()


func has_text(text: String) -> bool:
	return app.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == text and l.is_visible_in_tree() and not l.is_queued_for_deletion())


func restart() -> void:
	if app != null:
		app.queue_free()
		await frames(2)
	app = App.new()
	add_child(app)
	app._live = true
	app._open()


func _ready() -> void:
	Save.save_path = "user://test_ages.json"
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-27T12:00:00")
	Iap.refresh_day()
	Languages.apply("en")
	Device.pc = false
	Counts.url = "https://no-such-host.invalid/v1/bullet-well"
	Leaderboard.set_script(preload("res://tests/flaky_board.gd"))

	fresh()
	ok(not Ages.needed and Ages.online(), "computers never need the check")
	await answer("from:0")
	ok(store.asked == 0 and Ages.online(), "and never ask")
	Ages.needed = true
	Ages._store = store
	ok(not Ages.online() and not Leaderboard.enabled(), "a phone starts with both off until there is an answer")

	for c: Array in [["from:0", "", "no"], ["from:12", "", "no"], ["from:13", "", "yes"], ["from:18", "", "yes"], ["free", "", "yes"], ["unable", "", "yes"], ["unknown", "", ""], ["later", "", ""],
			["from:0", "yes", "no"], ["unknown", "yes", ""], ["later", "yes", "yes"], ["unable", "yes", "yes"],
			["from:13", "no", "yes"], ["free", "no", "no"], ["unable", "no", "no"], ["unknown", "no", "no"], ["later", "no", "no"], ["nonsense", "yes", ""]]:
		fresh(c[1])
		await answer(c[0])
		ok(Save.data.online == c[2], "'%s' after '%s' gives '%s'" % [c[0], c[1], c[2]])

	fresh("yes")
	Counts.share(true)
	while Counts._sending:
		await frames(1)
	Save.data.preview_guest = "a".repeat(64)
	Save.data.unsent = [{"run_id": "x", "score": 4}]
	Save.data.coins = 77
	ok(not Save.data.counts.is_empty() and Counts.enabled(), "a player with play counts waiting and a guest ID")
	await answer("from:0")
	ok(Save.data.preview_guest == "" and Save.data.unsent.is_empty() and Save.data.counts.is_empty() and not Save.setting("share_counts") and not Save.setting("share_asked"), "under 13 removes all of it")
	ok(Save.data.coins == 77, "and keeps the progress")
	Save.data.settings.share_counts = true
	Counts.add("shop:view")
	ok(Save.data.counts.is_empty() and not Counts.enabled(), "nothing is counted even if the setting were on")
	Save.data = {}
	Save.load_profile()
	ok(Save.data.online == "no", "the answer survives a restart")
	Save.reset_all()
	ok(Save.data.online == "no", "and erasing progress")
	var file := FileAccess.get_file_as_string(Save.save_path)
	ok(not "from:" in file and not "age" in JSON.parse_string(file).keys(), "no age is written down")

	# First launch, with the store slow to answer
	fresh()
	store.next = "free"
	store.asked = 0
	await restart()
	ok(app._overlay == null and Ages.busy, "the play-count question waits for the store")
	Ages.check()
	ok(store.asked == 1, "one question at a time")
	await frames(8)
	ok(app._overlay is ShareScreen, "and comes once both are allowed")
	fresh()
	store.next = "from:0"
	await restart()
	await frames(8)
	ok(app._overlay == null, "under 13 is never asked about play counts")
	app.show_daily()
	await frames()
	ok(has_text("PLAY") and not has_text("Global scores"), "Daily Well works without Global scores")
	app.show_leaderboard()
	await frames()
	ok(app._screen is ChallengeScreen, "and nothing else opens them")
	app.set_screen(SettingsScreen.new(app))
	await frames()
	ok(has_text("Vibration") and not has_text("Share play counts"), "Settings hides the play-count switch")
	await answer("from:13")
	await frames()
	ok(has_text("Share play counts"), "turning 13 brings it back")
	app.show_daily()
	await frames()
	ok(has_text("Global scores"), "with Global scores")
	Leaderboard.problem = ""
	app.show_leaderboard()
	await frames(12)
	ok(app._screen is LeaderboardScreen, "which open")
	await answer("unknown")
	await frames()
	ok(app._screen is ChallengeScreen and not has_text("Global scores"), "losing the answer closes them")

	# A ranked run in progress when the answer changes
	await answer("from:13")
	var c := Save.daily_challenge()
	c.run_id = "z"
	app.start_run(c)
	await answer("from:0")
	app.game.score = 20
	app.finish_run()
	await frames(8)
	ok(app._overlay is ResultScreen and not Leaderboard.scores.has("z") and Save.data.unsent.is_empty(), "a ranked run already going isn't sent")
	app.show_menu()

	var timer: Timer = app.find_children("*", "Timer", false, false)[0]
	fresh()
	await answer("later")
	store.asked = 0
	store.next = "free"
	timer.timeout.emit()
	await frames(8)
	ok(store.asked == 1 and Ages.online(), "a lost connection is tried again")
	timer.timeout.emit()
	await frames(8)
	ok(store.asked == 1, "an answer isn't")
	print("ages done, fails=", fails)
	get_tree().quit(fails)
