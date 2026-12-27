extends Node
## Drives the real app with real input events: menu, touch controls, death, revive, results, menus, back button.
var app: App
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	fails += 0 if c else 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func press(text: String) -> bool:
	for n: Node in app.find_children("*", "Button", true, false):
		var l := n.get_node_or_null("Row/Text")
		if l != null and l.text == text and not n.is_queued_for_deletion() and not n.disabled:
			n.pressed.emit()
			return true
	return false

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	Input.parse_input_event(e)

func slide(i: int, from: Vector2, to: Vector2, secs: float) -> void:
	var t0 := Time.get_ticks_msec()
	var was := from
	while was != to:
		await get_tree().process_frame
		var e := InputEventScreenDrag.new()
		e.index = i
		e.position = from.lerp(to, minf(1.0, (Time.get_ticks_msec() - t0) / 1000.0 / secs))
		e.relative = e.position - was
		was = e.position
		Input.parse_input_event(e)

func kill_player() -> void:
	var p := app.game.player
	p.shields = 0
	p.invuln = 0.0
	p.jet = 0.0
	p.jet_until = INF
	p.self_revives = 0
	p.hurt(Vector2.LEFT, "bullet")

func _ready() -> void:
	Device.pc = false      # these cover the phone edition
	Save.save_path = "user://test_flow.json"
	Save.data = Save.defaults()
	Save._sanitize()
	Ads.auto_close_simulated = true
	app = App.new()
	add_child(app)
	await wait(0.2)
	ok(app._screen is MenuScreen, "opens on menu")
	ok(press("PLAY"), "play button")
	await wait(0.2)
	ok(app.game != null and app.hud != null and app._screen == null, "run starts")
	var v := get_viewport().get_visible_rect().size
	var c: Array = app.hud._touch._centers()
	# Touch events arrive in window pixels.
	var k := Vector2(get_window().size) / v
	app.game.player.invuln = 60.0      # a stray shot of its own must not end the run early
	# Lean and tap
	var rest := Vector2(180, 1000) * k
	var side := Vector2(v.x - 160.0, 1000) * k
	var lean := Vector2(40, 0) * k
	var px := app.game.player.position.x
	touch(0, rest, true)
	await wait(0.1)
	ok(app.game.input_x == 0.0, "a resting thumb does nothing")
	await slide(0, rest, rest + lean, 0.04)
	await wait(0.15)
	ok(app.game.input_x == 1.0 and app.game.player.position.x > px + 25.0 and app.game.player.floor_plat != null, "leaning runs")
	touch(1, side, true)
	await wait(0.12)
	ok(app.game.jump_held and app.game.input_x == 1.0 and app.game.player.position.y < Game.START_Y - 10.0, "the other thumb jumps on the run")
	touch(1, side, false)
	await slide(0, rest + lean, rest, 0.04)
	await wait(0.05)
	ok(app.game.input_x == -1.0 and not app.game.jump_held, "leaning back turns")
	app.pause()
	var hy := app.game.player.position
	await slide(0, rest, rest + lean, 0.04)
	touch(1, side, true)
	await wait(0.1)
	touch(1, side, false)
	ok(app.game.player.position == hy and app.game.thumb.taps.is_empty(), "nothing moves while paused")
	var dial: ResponseDial = app._overlay.find_children("*", "VBoxContainer", true, false).filter(func(n: Node) -> bool: return n is ResponseDial)[0]
	(dial.get_child(1) as HSlider).value = 1.0
	ok(Save.setting("thumb_response") == 1.0 and Thumb.tune(Thumb.DELAY) == 0.0, "the pause screen sets the response mid-run")
	app.resume()
	await wait(0.05)
	ok(app.game.input_x == 1.0, "a thumb that stayed down carries on after a pause")
	app.pause()
	touch(0, rest + lean, false)
	await wait(0.05)
	app.resume()
	await wait(0.05)
	ok(app.game.input_x == 0.0, "one that let go during it does not")
	touch(1, Vector2(v.x - 60.0, 60) * k, true)
	await wait(0.05)
	ok(not app.game.jump_held, "reaching for the pause button is not a jump")
	touch(1, Vector2(v.x - 60.0, 60) * k, false)
	await wait(0.6)
	# The older buttons
	Save.data.settings.thumb = false
	await wait(0.05)
	var x0 := app.game.player.position.x
	touch(0, c[1] * k, true)
	await wait(0.25)
	ok(app.game.input_x > 0.0 and app.game.player.position.x > x0 + 20.0, "right thumb runs right")
	touch(1, c[2] * k, true)
	await wait(0.12)
	ok(app.game.jump_held and app.game.player.position.y < Game.START_Y - 10.0, "second thumb jumps while running")
	touch(1, c[2] * k, false)
	touch(0, c[1] * k, false)
	await wait(0.1)
	ok(app.game.input_x == 0.0 and not app.game.jump_held, "release stops")
	# Back button pauses, then resumes
	app._go_back()
	ok(app._overlay is PauseScreen and not app.game.ticking, "back pauses")
	app._go_back()
	await wait(0.05)
	ok(app._overlay == null and app.game.ticking, "back resumes")
	# Perk offer
	app.game.offer_perks()
	ok(app._overlay is PerkScreen and not app.game.ticking, "perk offer stops the run")
	await wait(0.45)
	(app._overlay as PerkScreen)._pick("boots")
	ok(app.game.perk("boots") == 1 and app.game.ticking, "perk applies")
	# Death with revive
	app.game._next_perk = 9999
	app.game.bonus_score = 40
	await wait(0.05)
	kill_player()
	await wait(1.5)
	ok(app._overlay is ReviveScreen, "revive offered")
	ok(press("Revive"), "revive button")
	await wait(0.2)
	ok(app.game.player.alive and app.game.ticking and app._overlay == null, "revived")
	await wait(0.2)
	app.game.run.coins = 25
	kill_player()
	await wait(1.5)
	ok(app._overlay is ResultScreen, "only one revive")
	var coins: int = Save.data.coins
	ok(press("Double coins"), "double button")
	await wait(0.1)
	ok(Save.data.coins == coins + 25 and not press("Double coins"), "doubles once")
	ok(Save.data.stats.runs == 1 and Save.data.stats.best >= 40, "run saved")
	ok(press("Again"), "again button")
	await wait(0.2)
	ok(app.game != null and app.game.score < 5 and app._overlay == null, "restarts clean")
	# Quit through pause
	app.pause()
	press("Quit")
	await wait(0.1)
	ok(app.game == null and app.hud == null and app._screen is MenuScreen, "quits to menu")
	for s: Array in [["character"], ["gun"]]:
		app.set_screen(CollectionScreen.new(app, s[0]))
		await get_tree().process_frame
		app._go_back()
		ok(app._screen is MenuScreen, "back from %s" % s[0])
	# Daily challenge has no revive
	app.start_run(Save.daily_challenge())
	app.game._next_perk = 9999
	app.game.bonus_score = 200
	await wait(0.05)
	if app._overlay is PerkScreen:
		await wait(0.4)
		(app._overlay as PerkScreen)._pick("boots")
	kill_player()
	await wait(1.6)
	ok(app._overlay is ResultScreen, "daily skips revive")
	ok(int(Save.data.daily.challenge_won) == Save.today(), "daily win paid")
	# Interstitial when due
	Save.data.stats.runs = 20
	Ads._runs_since_ad = 9
	Ads._last_ad = -10000.0
	press("Again")
	await wait(0.2)
	ok(Ads._runs_since_ad == 0 and app.game != null and not get_tree().paused, "ad shows between runs, then play resumes")
	print("flow done, fails=", fails)
	get_tree().quit(fails)
