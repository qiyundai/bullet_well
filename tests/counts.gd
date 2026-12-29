extends Node
## Play counts: nothing without a yes, only known names, and offline play is sent later.
## With `-- counts-local` and `node playcounts/preview.js` running in leaderboard/, it also posts for real.

var fails := 0
var day := 20800


func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	fails += 0 if c else 1


func fresh() -> void:
	Save.data = Save.defaults()
	Save._sanitize()
	Save.data.settings.sfx = 0.0
	Save.data.settings.music = 0.0


func settle() -> void:
	while Counts._sending:
		await get_tree().process_frame


## Sends what is waiting and returns the service's answer.
func post() -> int:
	Counts.send()
	var codes := []
	(Counts.get_child(-1) as HTTPRequest).request_completed.connect(func(_r: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void: codes.append(code))
	await settle()
	return codes[0]


func names() -> Array:
	var js := FileAccess.get_file_as_string("res://leaderboard/playcounts/keys.js")
	var out := ["open", "new"]
	var r := RegEx.create_from_string("(?m)^  (\\w+): (\\[.*\\]),?$")
	for m in r.search_all(js):
		for v: Variant in JSON.parse_string(m.get_string(2)):
			out.append("%s:%s" % [m.get_string(1), v if v is String else str(int(v))])
	return out


func _ready() -> void:
	Save.save_path = "user://test_counts.json"
	Save.well_clock = func() -> int: return day * 86400
	Device.pc = false
	Device.setup_actions()
	fresh()
	var live := Counts.url != ""
	ok(live == ("counts-local" in OS.get_cmdline_user_args()), "a test build has no address unless asked for the local one")
	var real := Counts.url
	Counts.url = "https://no-such-host.invalid/v1/bullet-well"

	Counts.opened()
	Counts.add("shop:view")
	ok(Save.data.counts.is_empty() and Save.data.counted.last == 0 and not Counts._sending, "nothing is counted before a yes")
	Counts.share(false)
	Counts.opened()
	ok(Save.data.settings.share_asked and Save.data.counts.is_empty() and not Counts._sending, "nor after a no")

	Counts.share(true)
	ok(Counts._sending, "a yes sends the first day")
	await settle()
	ok(Save.data.counts == {"open": 1, "new": 1}, "and keeps it while there is no connection")
	Counts.opened()
	await settle()
	ok(Save.data.counts == {"open": 1, "new": 1}, "once a day")
	for d: Array in [[1, {"open": 2, "new": 1, "back:1": 1}], [3, {"open": 3, "new": 1, "back:1": 1}], [7, {"open": 4, "new": 1, "back:1": 1, "back:7": 1}]]:
		day = 20800 + int(d[0])
		Counts.opened()
		await settle()
		ok(Save.data.counts == d[1], "%d days later: %s" % [d[0], Save.data.counts])
	Save.load_profile()
	Counts.opened()
	await settle()
	ok(int(Save.data.counts.get("open", 0)) == 4 and int(Save.data.counted.first) == 20800, "waiting tallies survive a restart")
	Save.data.counts.merge({"x": [1], "y": "z"})
	Save.flush()
	Save.load_profile()
	ok(not Save.data.counts.has("x") and not Save.data.counts.has("y") and Save.data.counts.has("open"), "a damaged file loses only the damage")
	var waiting: Dictionary = Save.data.counts.duplicate()
	# The live address is https, so nothing leaves before the service has answered.
	ok(Counts.URL.begins_with("https://"), "the live address is https")
	Counts.url = "https://127.0.0.1:9/v1/bullet-well"     # a connection that never opens
	Counts.send()
	await settle()
	ok(Save.data.counts == waiting, "a refused connection keeps them too")
	var dropping := TCPServer.new()                        # opens and hangs up
	dropping.listen(8798, "127.0.0.1")
	Counts.url = "https://127.0.0.1:8798/v1/bullet-well"
	Counts.send()
	while Counts._sending:
		if dropping.is_connection_available():
			dropping.take_connection().disconnect_from_host()
		await get_tree().process_frame
	ok(Save.data.counts == waiting, "and one that opens then drops")
	dropping.stop()
	var silent := TCPServer.new()                          # takes the request and never answers
	silent.listen(8799, "127.0.0.1")
	Counts.url = "http://127.0.0.1:8799/v1/bullet-well"
	Counts.send()
	await settle()
	ok(Save.data.counts.is_empty(), "a lost reply is not sent twice")
	silent.stop()
	Counts.url = "https://no-such-host.invalid/v1/bullet-well"
	Counts.add("shop:view")
	Counts.share(false)
	ok(Save.data.counts.is_empty() and Save.data.counted.last == 0, "turning it off forgets what was waiting")

	var known := names()
	ok(known.size() == 44 and DB.BIOMES.size() == 7, "the service knows %d names" % known.size())
	for v: Array in [[-5, 0], [0, 0], [9, 0], [10, 10], [24.9, 10], [25, 25], [399, 200], [400, 400], [99999, 400]]:
		ok(Counts.step(v[0], Counts.SCORES) == v[1], "score %s counts as %d and up" % [v[0], v[1]])
	for s: int in Counts.SCORES:
		ok("score:%d" % s in known, "score step %d is known" % s)
	for s: int in Counts.SECONDS:
		ok("time:%d" % s in known, "time step %d is known" % s)
	var causes := ["bullet", "fall", "lava", "explosion", "spore", ""] + DB.BOSSES.keys() + DB.ENEMIES.keys()
	ok(causes.all(func(c: String) -> bool: return "end:" + Counts.ending(c) in known) and Counts.ending("king") == "boss" and Counts.ending("spider") == "enemy", "every way to die is known")
	for scheme: String in ["two", "one", "buttons"]:
		for fixed: bool in [false, true]:
			Save.data.settings.controls = scheme
			Save.data.settings.fixed_stick = fixed
			ok("controls:" + Counts.controls() in known, "controls " + Counts.controls())

	# A run in the real app
	fresh()
	Counts.share(true)
	await settle()
	Save.data.counts = {}
	var app := App.new()
	add_child(app)
	app.start_run()
	app.game.score = 30
	app.game.time = 65.0
	app.game.run.biome = 9
	app.game._cause = "spider"
	app.finish_run()
	await settle()
	ok(Save.data.counts == {"run:endless": 1, "score:25": 1, "time:60": 1, "biome:6": 1, "end:enemy": 1, "controls:two": 1}, "a run adds one of each: %s" % Save.data.counts)
	ok(Save.data.counts.keys().all(func(k: String) -> bool: return k in known), "all known to the service")
	app.start_run(Save.daily_challenge())
	app.finish_run()
	await settle()
	ok(Save.data.counts.get("run:daily") == 1, "a Daily Well run is told apart")
	for i in 80:
		Counts.add("shop:view")
	ok(Save.data.counts["shop:view"] == Counts.MOST, "a long time offline stays bounded")
	app.queue_free()

	if live:
		Counts.url = real
		Save.data.counts = {}
		for k: String in known:
			Save.data.counts[k] = 1
		ok(await post() == 204 and Save.data.counts.is_empty(), "the service takes every name")
		Counts.add("no:such")
		ok(await post() == 400 and Save.data.counts.is_empty(), "a refused tally is dropped, not repeated")
	print("counts done, fails=", fails)
	get_tree().quit(fails)
