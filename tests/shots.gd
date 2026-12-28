extends Node
## Renders every screen to PNG. Args after --: out=DIR part=menus|play|over
var opt := {"out": "user://shots", "part": "menus"}
var app: App

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(opt.out)
	Device.pc = opt.get("edition", "phone") == "pc"
	Device.demo = opt.get("demo", "") == "1"
	Save.save_path = "user://test_shots_%s%s.json" % [opt.part, opt.get("demo", "")]
	Save.data = Save.defaults()
	Save._sanitize()
	if opt.has("price"):
		Iap.store_required = true
		var store := preload("res://tests/store.gd").new()
		store.display_price = opt.price
		add_child(store)
		Iap._store = store
	Save.data.settings.music = 0.0
	Save.data.settings.sfx = 0.0
	Sfx.apply_volumes()
	Device.nav = Device.pc
	Kit.refresh_focus()
	Save.data.settings.controls = opt.get("controls", "two")
	app = App.new()
	add_child(app)
	await wait(1.2)
	await call("part_" + opt.part)
	get_tree().quit()

func wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [opt.out, n])

func rich() -> void:
	Save.data.coins = 2340
	Save.data.level = 8
	Save.data.xp = 150
	Save.data.stats.merge({"best": 143, "biome": 2, "kills": 131, "close": 96, "trick": 34, "bosses": 2, "coins": 3100, "runs": 41, "combo": 7, "height": 2210, "missions": 5, "powerups": 40}, true)
	Save.data.owned.character = ["pip", "ribbert", "mope", "scorch"]
	Save.data.owned.gun = ["blaster", "revolver", "shotgun", "crossbow"]
	Save.data.owned.hat = ["none", "party", "propeller", "cowboy"]
	Save.data.owned.trail = ["none", "ember"]
	Save.data.equipped = {"character": "ribbert", "gun": "shotgun", "hat": "cowboy", "trail": "ember"}
	Save.data.upgrades.merge({"magnet": 2, "coin": 1, "start": 5}, true)
	Save.data.missions[0].progress = Save.data.missions[0].goal
	Save.data.tutorial_done = true
	Save.data.achievements = []
	for a: Dictionary in DB.ACHIEVEMENTS:
		if float(Save.data.stats[a.stat]) >= float(a.goal):
			Save.data.achievements.append(a.id)

func part_menus() -> void:
	Save.data.settings.fixed_stick = opt.get("fixed", "") == "1"
	Save.data.settings.controls = ""
	app.set_overlay(ControlsScreen.new(app))
	await wait(0.9)
	await snap("00_controls")
	await wait(1.1)
	await snap("00_controls_b")
	Save.data.settings.controls = opt.get("controls", "two")
	app.set_overlay(null)
	await wait(0.1)
	await snap("01_menu_new")
	rich()
	app.show_menu()
	await wait(0.8)
	await snap("02_menu")
	for p: Array in [["03_blobs", func() -> Screen: return CollectionScreen.new(app, "character")], ["04_guns", func() -> Screen: return CollectionScreen.new(app, "gun")],
			["05_upgrades", func() -> Screen: return UpgradeScreen.new(app)], ["06_missions", func() -> Screen: return MissionScreen.new(app)],
			["07_trophies", func() -> Screen: return TrophyScreen.new(app)], ["08_gifts", func() -> Screen: return GiftScreen.new(app)],
			["09_daily", func() -> Screen: return ChallengeScreen.new(app)], ["10_settings", func() -> Screen: return SettingsScreen.new(app)]]:
		app.set_screen(p[1].call())
		await wait(0.35)
		await snap(p[0])
	app.set_screen(CollectionScreen.new(app, "character"))
	(app._screen as CollectionScreen)._show_kind("trail")
	await wait(0.3)
	await snap("11_trails")
	(app._screen as CollectionScreen)._show_kind("hat")
	await wait(0.3)
	await snap("12_hats")

func autopilot() -> void:
	var bot := TestBot.new()
	bot.god = true
	app.game.bot = bot

func part_play() -> void:
	Save.data.settings.fixed_stick = opt.get("fixed", "") == "1"
	app.start_run()
	await wait(0.6)
	await snap("20_tutorial")
	await wait(1.5)
	await snap("21_tutorial_tap")
	app.game.thumb.down(0, Vector2(190, 1060), 0.0, false)
	app.game.thumb.drag(0, Vector2(230, 1060), 0.1)
	if app.game.thumb.one:
		app.game.thumb.drag(0, Vector2(230, 960), 0.15)
		app.game.thumb.travel = 120.0
		app.game.thumb.flicked_at = Time.get_ticks_usec() / 1e6
	else:
		app.game.thumb.down(1, Vector2(570, 1080), 0.1, true)
	await wait(0.1)
	await snap("22_thumbs_down")
	app.game.thumb.clear()
	rich()
	for i in DB.stages():
		app.start_run()
		var g := app.game
		g.height = DB.biome_start(i) + 6
		g.player.position.y = -g.height * 100.0 - 35.0
		g._next_row_y = g.player.position.y + 120.0
		g._last_main = Vector2(360, 0)
		g._best_y = g.player.position.y
		g.cam_y = g.player.position.y
		g._next_perk = 9999
		g._next_event = 9999
		autopilot()
		g.player.jet = 0.4
		await wait(4.0)
		await snap("3%d_%s" % [i, DB.BIOMES[i].id])

func part_over() -> void:
	rich()
	app.start_run()
	var g := app.game
	autopilot()
	g.powers = {"magnet": 6.0, "star": 9.0}
	g.take_perk("boots")
	g.take_perk("twin")
	g.bonus_score = 60
	g.combo = 9
	g.combo_left = 3.0
	g._next_perk = 9999
	g._next_event = 9999
	g._start_boss("king")
	await wait(2.6)
	await snap("40_boss")
	g._start_event()
	g.event = "blackout"
	g.event_left = 6.0
	await wait(0.6)
	await snap("41_blackout")
	g.event = ""
	app.pause()
	await wait(0.5)
	await snap("42_pause")
	app.resume()
	g.offer_perks()
	await wait(0.6)
	await snap("43_perks")
	(app._overlay as PerkScreen)._pick(DB.PERKS[4].id)
	g.bot.god = false
	g.player.shields = 0
	g.player.invuln = 0.0
	g.player.jet = 0.0
	g.player.jet_until = INF
	g.over = false
	g.player.self_revives = 0
	print("hurt ", g.player.hurt(Vector2.LEFT, "bullet"), g.player.alive, g.bot.god)
	await wait(1.9)
	await snap("44_revive")
	g.run.coins = 48
	app.finish_run()
	await wait(2.4)
	await snap("45_results")
	Save.data.stats.best = 900
	app.set_overlay(ConfirmScreen.new(app, "Erase everything?", "Coins, unlocks and records will be gone for good.", "Erase", func() -> void: pass))
	await wait(0.5)
	await snap("46_confirm")
