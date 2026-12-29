extends Node
## Desktop edition end to end, driven only by keyboard and simulated controller events.
var app: App
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	fails += 0 if c else 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func tap(k: Key) -> void:
	key(k, true)
	await wait(0.05)
	key(k, false)
	await wait(0.12)

func pad(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)

func tap_pad(b: JoyButton) -> void:
	pad(b, true)
	await wait(0.05)
	pad(b, false)
	await wait(0.12)

func stick(v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_X
	e.axis_value = v
	Input.parse_input_event(e)

func focus_text() -> String:
	var f := get_viewport().gui_get_focus_owner()
	if f == null:
		return "-"
	var l := f.get_node_or_null("Row/Text")
	return l.text if l != null else f.get_class()

func kill_player() -> void:
	var p := app.game.player
	p.shields = 0
	p.invuln = 0.0
	p.jet = 0.0
	p.jet_until = INF
	p.self_revives = 0
	p.hurt(Vector2.LEFT, "bullet")

## Every control on a screen must be reachable with the arrow keys alone.
func reachable(s: Screen) -> Array:
	var all := s.focusables()
	var seen := {s.default_focus(): true}
	var queue := [s.default_focus()]
	while not queue.is_empty():
		var c: Control = queue.pop_back()
		for dir: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
			if c is Slider and dir.x != 0.0:
				continue      # left and right change its value
			var n := s.neighbor(c, dir)
			if n != null and not seen.has(n):
				seen[n] = true
				queue.append(n)
	for c in all:
		if not seen.has(c):
			print("       unreachable ", c, " at ", c.get_global_rect())
	return [all.filter(func(c: Control) -> bool: return seen.has(c)).size(), all.size()]

func _ready() -> void:
	Device.pc = true
	get_window().size = Vector2i(1280, 720)
	Save.save_path = "user://test_pc.json"
	Save.data = Save.defaults()
	Save._sanitize()
	app = App.new()
	add_child(app)
	await wait(0.3)
	ok(app.wide(), "wide layout, view %s" % app.view_size())
	ok(focus_text() == "PLAY", "Play has the focus")
	ok(Iap.daily_available() and not Iap.available(), "desktop daily requires no store")
	# Reach every control on every page
	for m: Array in [["menu", func() -> Screen: return MenuScreen.new(app)], ["blobs", func() -> Screen: return CollectionScreen.new(app, "character")], ["guns", func() -> Screen: return CollectionScreen.new(app, "gun")],
			["upgrades", func() -> Screen: return UpgradeScreen.new(app)], ["missions", func() -> Screen: return MissionScreen.new(app)], ["trophies", func() -> Screen: return TrophyScreen.new(app)],
			["gifts", func() -> Screen: return GiftScreen.new(app)], ["daily", func() -> Screen: return ChallengeScreen.new(app)], ["languages", func() -> Screen: return LanguageScreen.new(app)], ["settings", func() -> Screen: return SettingsScreen.new(app)]]:
		app.set_screen(m[1].call())
		await wait(0.2)
		var r := reachable(app._screen)
		ok(r[0] == r[1] and r[1] > 0, "%s: %d of %d controls reachable" % [m[0], r[0], r[1]])
	# Licences open over Settings, can be read with the arrow keys, and Esc steps back out
	app.set_overlay(LicencesScreen.new(app))
	await wait(0.6)
	var lic: LicencesScreen = app._overlay
	var r2 := reachable(lic)
	ok(r2[0] == r2[1] and r2[1] == 11 and focus_text() == "Godot Engine", "licences: %d of %d controls reachable" % r2)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	await wait(0.8)
	key(KEY_DOWN, true)
	await wait(0.4)
	key(KEY_DOWN, false)
	ok(lic._reader.visible and lic._reader.scroll_vertical > 100, "arrow keys scroll a licence, at %d" % lic._reader.scroll_vertical)
	await tap(KEY_ESCAPE)
	await wait(0.2)
	ok(app._overlay == lic and focus_text() == "Parts inside Godot", "Esc returns to the list")
	await tap(KEY_ESCAPE)
	await wait(0.2)
	ok(app._overlay == null and app._screen is SettingsScreen, "Esc again returns to Settings")
	# Buying keeps the focus in place
	Save.add_coins(5000)
	app.set_screen(UpgradeScreen.new(app))
	await wait(0.2)
	var at := app._focus_at
	await tap(KEY_ENTER)
	await wait(0.2)
	ok(Save.data.upgrades.values().max() == 1 and app._focus_at.distance_to(at) < 5.0 and get_viewport().gui_get_focus_owner() != null, "buy with Enter, focus stays")
	await tap(KEY_ESCAPE)
	ok(app._screen is MenuScreen, "Esc goes back")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	ok(app._overlay is ConfirmScreen and focus_text() == "Cancel", "Esc on the menu asks before quitting")
	await tap(KEY_ENTER)
	ok(app._overlay == null, "Cancel")
	await wait(0.2)
	# Play with the keyboard
	app.show_menu()
	await wait(0.2)
	await tap(KEY_ENTER)
	await wait(0.2)
	var g := app.game
	ok(g != null and g.wide and Game.RIGHT - Game.LEFT == 900.0, "Enter starts a wide run")
	g._next_perk = 9999
	var x0 := g.player.position.x
	key(KEY_D, true)
	key(KEY_SPACE, true)
	await wait(0.2)
	ok(g.player.position.x > x0 + 20.0 and g.player.position.y < Game.START_Y - 10.0, "D runs, Space jumps")
	key(KEY_D, false)
	key(KEY_SPACE, false)
	await wait(0.1)
	ok(g.input_x == 0.0 and not g.jump_held, "keys release")
	await tap(KEY_ESCAPE)
	ok(app._overlay is PauseScreen, "Esc pauses")
	await wait(0.2)
	await tap(KEY_ESCAPE)
	ok(app._overlay == null and g.ticking, "Esc resumes")
	# Play with a controller
	g.player.rescue(true)
	x0 = g.player.position.x
	stick(-1.0)
	await wait(0.25)
	ok(g.input_x < -0.9 and g.player.position.x < x0 - 20.0 and Device.using_pad, "stick runs")
	stick(0.0)
	pad(JOY_BUTTON_A, true)
	await wait(0.05)
	ok(g.jump_held, "A jumps")
	pad(JOY_BUTTON_A, false)
	await tap_pad(JOY_BUTTON_B)
	ok(app._overlay == null, "B does not pause mid-run")
	await tap_pad(JOY_BUTTON_START)
	ok(app._overlay is PauseScreen, "Menu button pauses")
	await tap_pad(JOY_BUTTON_B)
	ok(app._overlay == null and g.ticking, "B resumes")
	# Perks: mashing can't pick, rerolls cost coins
	Save.data.coins = 100
	g.offer_perks()
	await wait(0.1)
	await tap_pad(JOY_BUTTON_A)
	ok(app._overlay is PerkScreen, "a mashed jump doesn't pick a perk")
	await wait(0.4)
	(app._overlay as PerkScreen)._pay_reroll()
	ok(Save.data.coins == 60 and g.reroll_cost() == 80, "reroll costs 40, then 80")
	await wait(0.3)
	await tap_pad(JOY_BUTTON_DPAD_RIGHT)
	await tap_pad(JOY_BUTTON_A)
	ok(app._overlay == null and g.run.perks == 1, "pad picks a perk")
	# Revive costs coins
	g._next_perk = 9999
	g.bonus_score = 40
	Save.data.coins = 500
	await wait(0.05)
	var cost := g.revive_cost()
	kill_player()
	await wait(2.3)
	ok(app._overlay is ReviveScreen, "revive offered")
	await tap(KEY_ENTER)
	await wait(0.1)
	ok(g.player.alive and Save.data.coins == 500 - cost, "revive paid with coins")
	await wait(0.2)
	kill_player()
	await wait(2.3)
	ok(app._overlay is ResultScreen and focus_text() == "Again", "results focus Again")
	ok(app._overlay.find_children("*", "Button", true, false).all(func(b: Node) -> bool: var l := b.get_node_or_null("Row/Text"); return l == null or not "Double" in l.text), "no ad offers")
	await tap(KEY_ENTER)
	await wait(0.2)
	ok(app.game != null and app.game != g and app._overlay == null, "Enter restarts")
	app.game.bonus_score = 40
	app.game._next_perk = 9999
	Save.data.coins = 0
	await wait(0.05)
	kill_player()
	await wait(2.3)
	ok(app._overlay is ResultScreen, "no revive offer when broke")
	# Gifts for playing
	ok(Save.runs_today() == 2 and Save.play_gift_ready() and Save.claim_play_gift() > 0 and Save.claim_play_gift() == 0, "gift after two runs, next one waits")
	# Resize mid-run
	app.start_run()
	await wait(0.1)
	get_window().size = Vector2i(1024, 768)
	await wait(0.2)
	ok(is_instance_valid(app.hud) and app.game.view_w >= 960.0 and app.game.ticking, "resize keeps the well in view")
	print("pc done, fails=", fails)
	get_tree().quit(fails)
