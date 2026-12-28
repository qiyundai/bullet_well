extends Node
## Headless playtest. Args after --: mode=play|cover runs=N max=SCORE skill=0..1 gun=id char=id
var opt := {"mode": "play", "runs": "20", "max": "700", "skill": "0.5", "gun": "", "char": "", "limit": "45", "from": "0"}
var game: Game
var results := []
var peak := {}
var biomes := {}
var events := {}
var kinds := {}
var worst_us := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		opt[kv[0]] = kv[1]
	Device.pc = opt.get("edition", "phone") == "pc"
	Device.demo = opt.get("demo", "") == "1"
	if Device.pc:
		get_window().size = Vector2i(1728, 972)
		get_window().content_scale_size = Vector2i(1728, 972)
	Save.save_path = "user://test_sim_%s%s%s%s.json" % [opt.gun, opt.char, opt.from, opt.get("thumb", "") + opt.get("fixed", "")]
	Save.data = Save.defaults()
	Save._sanitize()
	if opt.has("response"):
		Save.data.settings.thumb_response = float(opt.response)
		Save.data.settings.one_response = float(opt.response)
	Sfx.set_process(false)
	await get_tree().process_frame
	await run_all()
	get_tree().quit()

func run_all() -> void:
	var t0 := Time.get_ticks_msec()
	var n := int(opt.runs)
	for r in range(int(opt.from), int(opt.from) + n):
		if opt.mode == "cover":
			Save.data.equipped.gun = opt.gun if opt.gun != "" else DB.GUNS[r % DB.GUNS.size()].id
			Save.data.equipped.character = opt.char if opt.char != "" else DB.CHARACTERS[r % DB.CHARACTERS.size()].id
		elif opt.gun != "":
			Save.data.equipped.gun = opt.gun
		await one()
		if Time.get_ticks_msec() - t0 > int(opt.limit) * 1000:
			break
	var s := results.map(func(d: Dictionary) -> int: return d.score)
	s.sort()
	var causes := {}
	for d: Dictionary in results:
		causes[d.cause] = causes.get(d.cause, 0) + 1
	var avg := func(k: String) -> float:
		var t := 0.0
		for d: Dictionary in results: t += float(d[k])
		return snappedf(t / results.size(), 0.1)
	print("SIM %s gun=%s runs=%d score min/med/p90/max %d/%d/%d/%d time=%s kills=%s close=%s coins=%s perks=%s bosses=%s" % [opt.mode, opt.gun, s.size(), s[0], s[s.size() / 2], s[int(s.size() * 0.9)], s[-1],
		avg.call("time"), avg.call("kills"), avg.call("close"), avg.call("coins"), avg.call("perks"), avg.call("bosses")])
	print("  view ", get_viewport().get_visible_rect().size, " well ", Game.RIGHT - Game.LEFT)
	print("  causes ", causes)
	print("  biomes ", biomes, " events ", events, " enemies ", kinds)
	print("  peak ", peak, " worst step ms ", worst_us / 1000.0)

func one() -> void:
	game = Game.new()
	game.set_process(false)
	add_child(game)
	var bot: TestBot = ThumbBot.new(opt.thumb == "one", opt.get("fixed", "") == "1") if opt.get("thumb", "") != "" else TestBot.new()
	bot.god = opt.mode == "cover"
	bot.skill = float(opt.skill)
	game.bot = bot
	game.perk_offered.connect(func(c: Array) -> void: game.take_perk(c.pick_random().id))
	var ended := [""]
	game.died.connect(func(c: String, _r: bool) -> void: ended[0] = c)
	game.begin({})
	var steps := 0
	var top := 0
	var still := 0
	while ended[0] == "" and game.score < int(opt.max) and steps < 60 * 60 * 25:
		for i in 240:
			var t := Time.get_ticks_usec()
			game.step(1.0 / 60.0)
			worst_us = maxi(worst_us, Time.get_ticks_usec() - t)
			steps += 1
			if game.event != "": events[game.event] = true
			biomes[game.biome.name] = true
			if ended[0] != "" or game.score >= int(opt.max):
				break
		still = still + 1 if game.height <= top else 0
		top = maxi(top, game.height)
		if still == 10:
			print("  STUCK 40s gun=%s char=%s biome=%s event=%s feet=%d x=%d floor=%s boss=%s" % [Save.data.equipped.gun, Save.data.equipped.character, game.biome.name, game.event, game.player.position.y + 35, game.player.position.x, game.player.floor_plat.kind if game.player.floor_plat else "-", game.boss != null])
			print("     cam=%d view=%d next=%d jet=%.2f until=%s vel=%s ys=%s" % [game.cam_y, game.view_h, game._next_row_y, game.player.jet, game.player.jet_until, game.player.vel, game.platforms.map(func(q: Platform) -> int: return int(q.position.y))])
			for p in game.platforms:
				var up := game.player.position.y + 35.0 - p.position.y
				if absf(up) < 420.0: print("     %s up=%d x=%d w=%d solid=%s" % [p.kind, up, p.position.x, p.half * 2, p.solid])
			for e in game.enemies: print("     enemy %s up=%d x=%d" % [e.kind, game.player.position.y - e.position.y, e.position.x])
		for e in game.enemies: kinds[e.kind] = true
		for k: String in ["platforms", "bullets", "enemies", "shots", "pickups"]:
			peak[k] = maxi(peak.get(k, 0), game.get(k).size())
		await get_tree().process_frame
	var out := game.summary()
	out.cause = ended[0] if ended[0] != "" else "max" if game.score >= int(opt.max) else "timeout"
	results.append(out)
	game.queue_free()
	await get_tree().process_frame
