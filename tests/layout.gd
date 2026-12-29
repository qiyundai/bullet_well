extends Node
## Measures every piece of text on every screen, at many window shapes and with worst-case content.
## Fails when text leaves its button or card, is cut off, runs off screen, or covers other text.
## Args after --: edition=pc|phone  shape=WxH (default: all)  part=new|rich|run (default: all)  out=DIR (saves a picture of each failure)
const SHAPES := {"pc": [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1200, 800), Vector2i(1120, 840), Vector2i(1680, 720), Vector2i(600, 900)],
	"phone": [Vector2i(450, 800), Vector2i(360, 800), Vector2i(600, 800)]}
var opt := {"edition": "pc", "shape": "", "out": "", "part": ""}
var app: App
var fails := 0
var checked := 0
var seen := {}
var shape := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1]
	Device.pc = opt.edition == "pc"
	Iap.store_required = not Device.pc
	if Iap.store_required:
		var store := preload("res://tests/store.gd").new()
		store.display_price = "CA$3.99"
		add_child(store)
		Iap._store = store
	Device.demo = opt.get("demo", "") == "1"
	Save.save_path = "user://test_layout_%s_%s_%s_%s.json" % [opt.get("demo", "0"), opt.edition, opt.shape, opt.part]
	Engine.time_scale = 6.0
	for s: Vector2i in SHAPES[opt.edition]:
		shape = "%dx%d" % [s.x, s.y]
		if opt.shape != "" and opt.shape != shape:
			continue
		fill(false)
		get_window().size = s
		app = App.new()
		add_child(app)
		await wait(0.3)
		get_window().size = s
		await wait(0.3)
		Device.nav = Device.pc
		if opt.part in ["", "new"]:
			await tour("new")
		fill(true)
		if opt.part in ["", "rich"]:
			await tour("rich")
		if opt.part in ["", "run"]:
			await in_run()
		app.free()
	print("LAYOUT %s %s %s: %d texts checked, %d problems" % [opt.edition, opt.shape, opt.part, checked, fails])
	get_tree().quit(mini(fails, 100))


func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func fill(rich: bool) -> void:
	Save.data = Save.defaults()
	Save._sanitize()
	if Iap.store_required:
		Iap._store.purchases = [{"product_id": Iap.PRODUCT, "purchase_state": Iap.Types.PurchaseState.PURCHASED}] if rich else []
		Save.data.daily_well_owned = rich
	Save.data.settings.music = 0.0
	Save.data.settings.sfx = 0.0
	Save.data.settings.fullscreen = false
	Save.data.settings.controls = "two"
	Sfx.apply_volumes()
	if not rich:
		return
	Save.data.tutorial_done = true
	Save.data.coins = 1234567
	Save.data.level = 99
	for k: String in Save.data.stats:
		Save.data.stats[k] = 88888
	for k: String in Save.KINDS:
		for i: Dictionary in Save.items(k):
			if not i.id in Save.data.owned[k] and hash(i.id) % 2 == 0:
				Save.data.owned[k].append(i.id)
	for m: Dictionary in Save.data.missions:
		m.progress = m.goal
	Save.data.achievements = DB.ACHIEVEMENTS.slice(0, 12).map(func(a: Dictionary) -> String: return a.id)


func tour(state: String) -> void:
	app.show_menu()
	await look("menu " + state)
	for k: String in ["character", "hat", "trail", "gun"]:
		var c := CollectionScreen.new(app, "gun" if k == "gun" else "character")
		app.set_screen(c)
		if k != "gun":
			c._show_kind(k)
		await look("collection %s %s" % [k, state])
		for i: Dictionary in Save.items(k):
			c.picked = i.id
			c._show_detail()
			await look("collection detail %s %s" % [i.id, state], 0.0)
	for s: Array in [["upgrades", func() -> Screen: return UpgradeScreen.new(app)], ["trophies", func() -> Screen: return TrophyScreen.new(app)],
			["gifts", func() -> Screen: return GiftScreen.new(app)], ["daily", func() -> Screen: return daily("2026-12-28T12:00:00")], ["daily sunday", func() -> Screen: return daily("2026-12-27T12:00:00")],
			["settings", func() -> Screen: return SettingsScreen.new(app)]]:
		app.set_screen(s[1].call())
		await look(s[0] + " " + state)
	if not Device.pc:
		for c: String in ["one", "buttons", "two"]:
			Save.data.settings.controls = c
			Save.data.settings.flip_controls = c == "buttons"
			Save.data.settings.fixed_stick = c == "one"
			app.set_screen(SettingsScreen.new(app))
			await look("settings %s %s" % [c, state])
			app.set_overlay(ControlsScreen.new(app))
			await look("controls %s %s" % [c, state])
			app.set_overlay(null)
		Save.data.settings.controls = ""
		app.set_overlay(ControlsScreen.new(app))
		await look("controls first %s" % state)
		app.set_overlay(null)
		Save.data.settings.controls = "two"
	app.set_overlay(ShareScreen.new(app))
	await look("share question %s" % state)
	var l := LicencesScreen.new(app)
	app.set_overlay(l)
	await look("licences %s" % state)
	l.read("Parts inside Godot", LicencesScreen.godot_parts())
	await look("licence text %s" % state)
	app.set_overlay(null)
	# Every mission text, finished and unfinished.
	var keep: Array = Save.data.missions.duplicate(true)
	var m := MissionScreen.new(app)
	app.set_screen(m)
	for d: Dictionary in DB.MISSIONS:
		for done: bool in [false, true]:
			var g: int = int(d.goals[-1]) if d.has("goals") else int(keep[0].goal)
			var one: Dictionary = keep[0].duplicate(true)
			one.id = d.id
			one.goal = g
			one.progress = g if done else 0
			Save.data.missions = [one]
			m._fill()
			await look("mission %s" % d.id, 0.0)
	Save.data.missions = keep
	app.toast("pickups/coin", "+1,234,567 coins", "See you tomorrow")
	await look("toast " + state, 0.1)


func in_run() -> void:
	if not Device.pc:
		for c: String in ["one", "two"]:
			Save.data.settings.controls = c
			Save.data.tutorial_done = false
			for fixed: bool in [true, false]:
				Save.data.settings.fixed_stick = fixed
				app.start_run()
				await look("lesson %s %s" % [c, fixed])
		Save.data.tutorial_done = true
	app.start_run()
	await look("hud banner")
	var g := app.game
	var bot := TestBot.new()
	bot.god = true
	g.bot = bot
	g.run.coins = 12345
	g.bonus_score = 1200
	g.combo = 88
	g.combo_left = 9.0
	for p: String in DB.POWERUPS:
		if DB.POWERUPS[p].has("time"):
			g.powers[p] = 30.0
	# As many different perks as a long run can hold.
	for p: Dictionary in DB.PERKS:
		g.perks[p.id] = int(p.max)
	for id: String in DB.BOSSES:
		g._start_boss(id)
		await look("hud boss " + id, 0.12)
		g.boss.queue_free()
		g.boss = null
	for e: String in DB.EVENTS:
		app.hud.show_banner(String(DB.EVENTS[e].name).to_upper(), DB.EVENTS[e].get("desc", ""), Color.WHITE)
		await look("hud event " + e, 0.1)
	app.pause()
	await look("pause, every perk")
	if opt.out != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/pause_%s_%s.png" % [opt.out, opt.edition, shape])
	app.resume()
	for lv: int in [0, 1]:
		g.perks.clear()
		for p: Dictionary in DB.PERKS:
			if lv == 1:
				g.perks[p.id] = 1
		for i in range(0, DB.PERKS.size(), 4):
			var s := PerkScreen.new(app, DB.PERKS.slice(i, i + 4))
			app.set_overlay(s)
			await look("perks %d level %d" % [i, lv])
	app.set_overlay(ReviveScreen.new(app, "bullet"))
	await look("revive")
	var run := g.run.duplicate(true)
	run.merge({"score": 88888, "kills": 8888, "coins": 88888, "close": 8888}, true)
	for won: int in [0, 400]:
		var rewards: Array = []
		if won > 0:
			for k: String in ["character", "gun", "hat", "trail"]:
				var longest: Dictionary = Save.items(k)[0]
				for i: Dictionary in Save.items(k):
					if String(i.name).length() > String(longest.name).length():
						longest = i
				rewards.append({"type": "item", "kind": k, "data": longest})
		app.set_overlay(ResultScreen.new(app, run, {"record": won > 0, "before": {"level": 98, "xp": 10}, "xp": 88888, "levels": 1, "rewards": rewards}, won))
		await look("results won=%d" % won, 0.7)
	if Device.demo:
		for k: String in Save.KINDS:
			Save.data.owned[k] = DB.DEMO[k].duplicate()
		app.set_overlay(ResultScreen.new(app, run, {"record": false, "before": {"level": 98, "xp": 10}, "xp": 88888, "levels": 0, "rewards": []}, 0))
		await look("demo complete", 1.2)
		if opt.out != "":
			get_viewport().get_texture().get_image().save_png(opt.out + "/demo_complete_%s.png" % shape)
	app.set_overlay(ConfirmScreen.new(app, "Erase everything?", "Coins, unlocks and records will be gone for good. Your Daily Well purchase stays.", "Erase", func() -> void: pass))
	await look("confirm")
	app.set_overlay(null)


func text_box(l: Label) -> Rect2:
	var box := Rect2()
	var none := true
	for i in l.text.length():
		var r := l.get_character_bounds(i)
		if r.size.x <= 0.0:
			continue
		box = r if none else box.merge(r)
		none = false
	return box


func daily(date: String) -> Screen:
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string(date)
	return ChallengeScreen.new(app)


func look(where: String, settle := 0.35) -> void:
	if settle > 0.0:
		await wait(settle)
	for i in 3:
		await get_tree().process_frame
	var view := Rect2(Vector2.ZERO, app.view_size())
	var boxes: Array = []
	var bad := false
	for l: Label in find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.strip_edges() == "" or l.is_queued_for_deletion() or (app.hud != null and l == app.hud._score):
			continue
		var under_overlay: bool = app._overlay != null and not app._overlay.is_ancestor_of(l)
		if under_overlay:
			continue
		checked += 1
		var own := text_box(l)
		# Scale animations are not layout, so compare in the holder's own space.
		var why := ""
		if own.position.x < -1.5 or own.end.x > l.size.x + 1.5 or own.end.y > l.size.y + 3.0 or own.position.y < -3.0:
			why = "cut off: text %s in label %s" % [own, l.size]
		var scrolled := false
		var clip := view
		var n: Node = l.get_parent()
		while n is Control and why == "":
			var c := n as Control
			if c is ScrollContainer:
				scrolled = true
				clip = clip.intersection(c.get_global_rect())
			if c.get_class() == "Panel":
				break          # a badge sits on the corner on purpose
			if not scrolled and (c is Button or c is PanelContainer):
				var t := c.get_global_transform().affine_inverse() * l.get_global_transform()
				var r := t * own
				var side := 11.0 if c is Button else 16.0 if c.get_theme_stylebox("panel") is StyleBoxTexture else 8.0
				if r.position.x < side or r.end.x > c.size.x - side or r.position.y < 6.0 or r.end.y > c.size.y - 6.0:
					why = "leaves its %s: text %s in %s" % [c.get_class(), r, c.size]
			n = n.get_parent()
		var g := l.get_global_transform() * own
		if why == "" and (g.position.x < 2.0 or g.end.x > view.size.x - 2.0 or (not scrolled and (g.position.y < 0.0 or g.end.y > view.size.y))):
			why = "off screen: %s in %s" % [g, view.size]
		g = g.intersection(clip)
		var inner := g.grow(-4.0)
		if why == "" and inner.has_area():
			for o: Array in boxes:
				if o[1].intersects(inner) and l.modulate.a > 0.1 and not is_popup(l) and not is_popup(o[0]):
					why = "covers \"%s\"" % o[0].text
		if inner.has_area():
			boxes.append([l, inner])
		if why != "":
			var sig := "%s|%s|%s" % [shape, where.get_slice(" ", 0), l.text]
			if not seen.has(sig):
				seen[sig] = true
				bad = true
				fails += 1
				print("FAIL %s | %s | \"%s\" %s" % [shape, where, l.text.replace("\n", "/"), why])
	# Buttons, too, must be fully on screen.
	for b: Button in find_children("*", "Button", true, false):
		var r := b.get_global_transform() * Rect2(Vector2.ZERO, b.size)
		var p: Node = b.get_parent()
		while p is Control and not p is ScrollContainer:
			p = p.get_parent()
		if not b.is_visible_in_tree() or b.is_queued_for_deletion() or p is ScrollContainer or (app._overlay != null and not app._overlay.is_ancestor_of(b)):
			continue
		if not view.grow(1.0).encloses(r) and not seen.has("%s|%s|%d" % [shape, where, r.position.x]):
			seen["%s|%s|%d" % [shape, where, r.position.x]] = true
			bad = true
			fails += 1
			print("FAIL %s | %s | button off screen: %s in %s" % [shape, where, r, view.size])
	if bad and opt.out != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [opt.out, opt.edition, shape, where.replace(" ", "_").replace(",", "").replace("=", "")])


## Banners and toasts pass over other things on purpose.
func is_popup(l: Label) -> bool:
	return app._toast_layer.is_ancestor_of(l) or (app.hud != null and app.hud._banner.is_ancestor_of(l))
