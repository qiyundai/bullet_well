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
	var active := app._overlay if app._overlay != null else app._screen
	if active == null:
		return false
	for n: Node in active.find_children("*", "Button", true, false):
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

## The studio logo covers the app, swallows presses and leaves by itself.
func intro() -> void:
	app.set_overlay(null)
	app.set_screen(null)
	app.play_intro()
	var logo: StudioIntro = app.get_child(-1)
	await wait(0.9)
	ok(app._screen == null and logo._logo.modulate.a == 1.0 and logo._paper.modulate.a == 1.0, "the studio logo comes before the menu")
	var got := [0]
	var spy := Spy.new()
	spy.got = got
	add_child(spy)
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	touch(0, Vector2(200, 400), true)
	touch(0, Vector2(200, 400), false)
	await wait(0.1)
	ok(got[0] == 0 and app.game == null, "presses do not get past it")
	spy.free()
	await wait(1.4)
	ok(not is_instance_valid(logo) and app._screen is MenuScreen and app._overlay is ControlsScreen, "then it opens the menu by itself")


class Spy extends Node:
	var got: Array
	func _unhandled_input(_e: InputEvent) -> void:
		got[0] += 1


func _ready() -> void:
	Device.pc = false      # these cover the phone edition
	Save.save_path = "user://test_flow.json"
	Save.data = Save.defaults()
	Save._sanitize()
	app = App.new()
	app._live = true      # as when launched for real; _ready sets it again from the scene file
	app.scene_file_path = "res://src/main.tscn"
	add_child(app)
	await wait(0.2)
	ok(app._screen is MenuScreen, "opens on menu")
	await intro()
	# First launch asks for a control scheme
	ok(app._overlay is ControlsScreen, "first launch asks for controls")
	app._go_back()
	ok(app._overlay is ControlsScreen, "and back does not skip it")
	(app._overlay.find_child("Flip", true, false) as Button).pressed.emit()
	ok(Save.setting("flip_controls") and ControlsScreen.run_side() == "Right", "the running hand can be swapped there")
	(app._overlay.find_child("Stick", true, false) as Button).pressed.emit()
	ok(TouchControls.fixed() and ControlsScreen.stick_name() == "Stays put", "and the stick can be fixed")
	(app._overlay.find_child("Stick", true, false) as Button).pressed.emit()
	(app._overlay.find_child("Choose_one", true, false) as Button).pressed.emit()
	await wait(0.05)
	ok(app._overlay is ShareScreen and TouchControls.scheme() == "one", "choosing asks about play counts")
	app._go_back()
	await wait(0.05)
	ok(app._overlay == null and Save.setting("share_asked") and not Save.setting("share_counts"), "and going back means no")
	app.show_menu()
	ok(app._overlay == null, "and it does not come back")
	app._live = false
	Save.data.settings.flip_controls = false
	ok(press("PLAY"), "play button")
	await wait(0.2)
	ok(app.game != null and app.hud != null and app._screen == null, "run starts")
	var v := get_viewport().get_visible_rect().size
	var c: Array = app.hud._touch._centers()
	# Touch events arrive in window pixels.
	var k := Vector2(get_window().size) / v
	app.game.player.invuln = 60.0      # a stray shot of its own must not end the run early
	# One thumb, anywhere on the screen
	var spot := Vector2(v.x * 0.7, 1000) * k
	var ox := app.game.player.position.x
	touch(0, spot, true)
	await slide(0, spot, spot + Vector2(-70, 10) * k, 0.15)
	await wait(0.4)
	ok(absf(app.game.player.position.x - ox + 119.0) < 12.0 and app.game.player.floor_plat != null, "one thumb slides the blob along")
	await slide(0, spot + Vector2(-70, 10) * k, spot + Vector2(-70, 130) * k, 0.07)
	await wait(0.1)
	ok(app.game.jump_held and app.game.player.position.y < Game.START_Y - 10.0, "and flicks down to jump")
	app.pause()
	await slide(0, spot, spot + Vector2(120, 0) * k, 0.1)
	ok(app.game.thumb.travel == 0.0, "sliding over the pause screen does not steer")
	app.resume()
	ox = app.game.player.position.x
	await slide(0, spot + Vector2(120, 0) * k, spot + Vector2(30, 0) * k, 0.15)
	await wait(0.3)
	ok(app.game.player.position.x < ox - 60.0, "the same thumb carries on afterwards")
	touch(0, spot, false)
	await wait(1.1)
	ok(absf(app.game.input_x) < 0.05 and not app.game.jump_held, "lifting comes to rest")
	app.game.player.floor_plat = null      # it may have landed on a ledge: back to the ground
	app.game.player.position = Vector2(Game.MID, Game.START_Y - 2.0)
	await wait(0.3)
	# One thumb holding a stick that stays put
	Save.data.settings.fixed_stick = true
	await wait(0.05)
	var base: Vector2 = app.hud._touch.stick() * k
	touch(0, base, true)
	await slide(0, base, base + Vector2(0, -90) * k, 0.3)
	var left := 0
	var rising := false
	for i in 200:
		await wait(0.02)
		var on := app.game.player.vel.y < -400.0
		left += 1 if on and not rising else 0
		rising = on
	ok(left >= 3, "holding the fixed stick up keeps jumping (%d in 4 s)" % left)
	touch(0, base, false)
	await wait(1.5)
	ok(app.game.player.floor_plat != null, "and lifting ends it")
	Save.data.settings.fixed_stick = false
	Save.data.settings.controls = "two"
	app.start_run()      # the climb moved the view, so going back down would be a fall
	app.game.player.invuln = 60.0
	await wait(0.5)
	# Two thumbs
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
	ok(Save.setting("thumb_response") == 1.0 and Save.setting("one_response") == 0.5 and app.game.thumb.tune(Thumb.DELAY) == 0.0, "the pause screen sets the response mid-run")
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
	# Swapped: right thumb runs, left thumb jumps
	Save.data.settings.flip_controls = true
	touch(0, side, true)
	await slide(0, side, side + lean, 0.04)
	touch(1, rest, true)
	await wait(0.12)
	ok(app.game.input_x == 1.0 and app.game.jump_held, "swapped hands: right runs, left jumps")
	touch(0, side, false)
	touch(1, rest, false)
	Save.data.settings.flip_controls = false
	await wait(0.6)
	# The stick that stays put, with either scheme
	Save.data.settings.fixed_stick = true
	for id: String in ["two", "one"]:
		Save.data.settings.controls = id
		Save.data.settings.stick_left = id == "one"
		app.game.player.floor_plat = null
		app.game.player.position = Vector2(Game.MID, Game.START_Y - 2.0)
		app.game.player.vel = Vector2.ZERO
		await wait(0.3)
		var mid: Vector2 = app.hud._touch.stick()
		var fx := app.game.player.position.x
		ok(mid.x < v.x * 0.5, "%s: the fixed stick is on the chosen side" % id)
		touch(0, mid * k, true)
		await wait(0.1)
		ok(app.game.thumb.fixed and app.game.input_x == 0.0, "%s: a thumb on the fixed stick does nothing" % id)
		await slide(0, mid * k, (mid + Vector2(130, 0)) * k, 0.06)
		await wait(0.05)
		await slide(0, (mid + Vector2(130, 0)) * k, (mid + Vector2(70, 0)) * k, 0.06)
		await wait(0.05)
		ok(app.game.input_x == 1.0 and app.game.player.position.x > fx + 10.0, "%s: right of the middle runs right, also on the way back" % id)
		await slide(0, (mid + Vector2(70, 0)) * k, (mid + Vector2(-70, 0)) * k, 0.06)
		await wait(0.05)
		ok(app.game.input_x == -1.0 and app.hud._touch.stick() == mid, "%s: left of it runs left, and it has not moved" % id)
		if id == "two":
			touch(1, side, true)
		else:
			await slide(0, (mid + Vector2(-70, 0)) * k, (mid + Vector2(-70, -120)) * k, 0.07)
		await wait(0.1)
		ok(app.game.jump_held and app.game.input_x < -0.9 and app.game.player.position.y < Game.START_Y - 10.0, "%s: and jumps on the run" % id)
		touch(1, side, false)
		touch(0, mid * k, false)
		await wait(0.1)
		ok(app.game.input_x == 0.0, "%s: lifting stops" % id)
		await wait(0.9)
	Save.data.settings.fixed_stick = false
	app.game.player.floor_plat = null
	app.game.player.position = Vector2(Game.MID, Game.START_Y - 2.0)
	app.game.player.vel = Vector2.ZERO
	await wait(0.3)
	Save.data.settings.controls = "buttons"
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
	Save.data.coins = 500
	app.game.offer_perks()
	ok(app._overlay is PerkScreen and not app.game.ticking, "perk offer stops the run")
	await wait(0.45)
	ok(press("Reroll  40") and Save.data.coins == 460, "reroll spends earned coins")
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
	var cost := app.game.revive_cost()
	ok(press("Revive  %d" % cost) and Save.data.coins == 460 - cost, "revive costs coins")
	await wait(0.2)
	ok(app.game.player.alive and app.game.ticking and app._overlay == null, "revived")
	await wait(0.2)
	app.game.run.coins = 25
	kill_player()
	await wait(1.5)
	ok(app._overlay is ResultScreen, "only one revive")
	ok(not press("Double coins"), "no video reward on results")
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
	Iap.store_required = true
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-26T23:59:59")
	Iap.refresh_day()
	app.start_run(Save.daily_challenge())
	ok(app.game == null and app._screen is ChallengeScreen and not press("PLAY"), "locked daily previews rules")
	ok(press("Retry store") and not Iap.daily_available(), "no store never grants ownership")
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-27T00:00:00")
	Iap.refresh_day()
	ok(Iap.daily_available() and Leaderboard.endpoint() == Leaderboard.SUNDAY_URL, "Sunday opens the public board without a key")
	ok(press("PLAY") and app.game != null and not Save.data.daily_well_owned, "free Sunday play without a store")
	var sunday := app.game.challenge
	app.show_daily()
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-27T23:59:59")
	ok(Save.daily_challenge() == sunday and Leaderboard.enabled(), "Sunday seed remains stable until midnight UTC")
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-28T00:00:00")
	Iap.refresh_day()
	ok(not press("PLAY") and not Leaderboard.enabled(), "Monday relocks active Sunday screen")
	app.start_run(sunday)
	ok(app.game == null and not Save.data.daily_well_owned, "Sunday retry cannot carry over to Monday")
	var store := preload("res://tests/store.gd").new()
	add_child(store)
	Iap._store = store
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-27T12:00:00")
	Iap.refresh_day()
	await Iap.start()
	ok(press("Unlock every day  $2.99") and store.requests.size() == 1 and not press("Unlock every day  $2.99"), "free Sunday also sells the unlock, one checkout at a time")
	store.purchase_error.emit({"code": "user-cancelled"})
	store.requests.clear()
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-28T00:00:00")
	Iap.refresh_day()
	ok(press("Unlock  $2.99") and store.requests.size() == 1, "localized price opens checkout")
	store.purchase_updated.emit({"productId": Iap.PRODUCT, "purchaseState": "purchased"})
	Save.data.owned.character.append("stitch")
	Save.data.equipped.character = "stitch"
	ok(press("PLAY") and not app.game.challenge.is_empty(), "unlock enables Daily Well")
	ok(app.game.player.self_revives == 0, "Daily Well disables Stitch’s extra life")
	app.game._next_perk = 9999
	app.game.bonus_score = 200
	await wait(0.05)
	if app._overlay is PerkScreen:
		await wait(0.4)
		(app._overlay as PerkScreen)._pick("boots")
	kill_player()
	await wait(1.6)
	ok(app._overlay is ResultScreen, "daily skips revive")
	ok(int(Save.data.daily.challenge_won) == Save.well_day(), "daily win paid")
	ok(press("Again"), "retry Daily Well")
	await wait(0.2)
	ok(not app.game.challenge.is_empty() and not get_tree().paused, "immediate daily restart")
	print("flow done, fails=", fails)
	get_tree().quit(fails)
