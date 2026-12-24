extends Node
## Profile, economy and progression checks. Exit code = failures.
var fails := 0

func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("FAIL ", what)

func fresh() -> void:
	Save.data = Save.defaults()
	Save._sanitize()

func run_of(d := {}) -> Dictionary:
	var r := {"score": 0, "kills": 0, "close": 0, "trick": 0, "bosses": 0, "boss_kinds": [], "coins": 0, "runs": 1, "powerups": 0,
		"combo": 0, "perks": 0, "events": 0, "springs": 0, "pacifist": 0, "height": 0, "time": 1.0, "biome": 0}
	r.merge(d, true)
	return r

func _ready() -> void:
	Device.pc = false      # these cover the phone edition
	Save.save_path = "user://test_unit.json"
	for e: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Save.save_path + e)
	fresh()
	# Data integrity: every reference resolves, every art file exists.
	for kind: String in Save.KINDS:
		var seen := {}
		for i: Dictionary in Save.items(kind):
			ok(not seen.has(i.id), "duplicate id %s" % i.id)
			seen[i.id] = true
			ok(i.unlock.is_empty() or i.unlock.has("coins") or i.unlock.has("level") or i.unlock.has("ach"), "no unlock %s" % i.id)
			if i.unlock.has("ach"):
				ok(DB.find(DB.ACHIEVEMENTS, i.unlock.ach).id == i.unlock.ach, "bad achievement on %s" % i.id)
			if kind != "trail" and i.id != "none":
				ok(ResourceLoader.exists("res://assets/sprites/%ss/%s.png" % [kind, i.id]), "art %s/%s" % [kind, i.id])
	for p: Dictionary in DB.PERKS: ok(ResourceLoader.exists("res://assets/sprites/perks/%s.png" % p.id), "perk art " + p.id)
	for p: String in DB.POWERUPS: ok(ResourceLoader.exists("res://assets/sprites/pickups/%s.png" % p), "pickup art " + p)
	for b: String in DB.BOSSES:
		for f: String in ["", "_attack", "_hurt", "_beaten"]:
			ok(ResourceLoader.exists("res://assets/sprites/bosses/%s%s.png" % [b, f]), "boss art " + b + f)
	var shots: Array = Bullet.ART.values() + EnemyShot.COLORS.keys().map(func(k: String) -> String: return "enemy_" + k)
	for g: Dictionary in DB.GUNS:
		if g.id != "party": shots.append(g.id)
	for n: String in shots:
		ok(ResourceLoader.exists("res://assets/sprites/shots/%s.png" % n), "shot art " + n)
		ok(n.begins_with("enemy_") or ResourceLoader.exists("res://assets/sprites/shots/safe/%s.png" % n), "harmless shot art " + n)
	# Labels stay by the thing that earned them, and inside the walls, in both widths of well.
	for wide: bool in [false, true]:
		var old := [Game.LEFT, Game.RIGHT]
		Game.LEFT = -90.0 if wide else old[0]
		Game.RIGHT = 810.0 if wide else old[1]
		for x: float in [Game.LEFT + 20.0, Game.MID, Game.RIGHT - 20.0]:
			var fx := FX.new()
			fx.text(Vector2(x, 0), "+5")
			ok(absf(fx._texts[0].p.x - x) < 60.0, "label near x=%d wide=%s" % [x, wide])
			fx.text(Vector2(x, 0), "STITCHED UP!")
			ok(fx._texts[1].p.x > Game.LEFT + 60.0 and fx._texts[1].p.x < Game.RIGHT - 60.0, "long label inside x=%d wide=%s" % [x, wide])
			fx.free()
		Game.LEFT = old[0]
		Game.RIGHT = old[1]
	for u: Dictionary in DB.UPGRADES: ok(ResourceLoader.exists("res://assets/sprites/%s.png" % u.icon), "upgrade art " + u.id)
	for a: Dictionary in DB.ACHIEVEMENTS: ok(Save.data.stats.has(a.stat), "achievement stat " + a.id)
	for m: Dictionary in DB.MISSIONS: ok(run_of().has(m.stat), "mission stat " + m.id)
	for b: Dictionary in DB.BIOMES:
		ok(ResourceLoader.exists("res://assets/bg/%s.webp" % b.id) and ResourceLoader.exists("res://assets/bg/wall_%s.png" % b.id), "biome art " + b.id)
		for e: Array in b.enemies: ok(DB.ENEMIES.has(e[0]), "biome enemy " + e[0])
	# Buying
	ok(not Save.buy("character", "ribbert"), "can't buy when broke")
	Save.add_coins(400)
	ok(Save.buy("character", "ribbert") and Save.data.coins == 0 and Save.data.equipped.character == "ribbert", "buy and equip")
	Save.add_coins(400)
	ok(not Save.buy("character", "ribbert") and Save.data.coins == 400, "no double charge")
	ok(not Save.buy("character", "mope"), "level items not for sale")
	# Upgrades
	fresh(); Save.add_coins(100000)
	var spent := 0
	for u: Dictionary in DB.UPGRADES:
		while Save.buy_upgrade(u.id): pass
		for c: int in u.costs: spent += c
		ok(Save.upgrade_level(u.id) == u.costs.size(), "max " + u.id)
	ok(Save.data.coins == 100000 - spent, "upgrade spend adds up")
	# Run commit
	fresh()
	var out := Save.commit_run(run_of({"score": 55, "kills": 12, "coins": 40, "biome": 1}))
	ok(out.record and Save.data.stats.best == 55, "record")
	ok("score_50" in Save.data.achievements and "kills_10" in Save.data.achievements, "achievements")
	ok(Save.data.coins >= 40 + 50 + 100 + 50, "coins from run and achievements")
	ok(not Save.commit_run(run_of({"score": 55})).record, "tie is not a record")
	# Achievements unlock items
	Save.data.stats.kills = 100
	Save.check_unlocks()
	ok(Save.owns("character", "scorch"), "achievement grants item")
	# Everything is obtainable
	Save.data.level = 25
	for k: String in Save.data.stats: Save.data.stats[k] = 1000000 if k != "time" else 1.0
	Save.check_unlocks()
	Save.data.coins = 1000000
	for kind: String in Save.KINDS:
		for i: Dictionary in Save.items(kind):
			ok(Save.owns(kind, i.id) or Save.buy(kind, i.id), "obtainable %s" % i.id)
	# Persistence, including damage
	Save.data.settings.music = 0.3
	Save.flush()
	Save.flush()
	var coins: int = Save.data.coins
	Save.load_profile()
	ok(Save.data.coins == coins and is_equal_approx(Save.data.settings.music, 0.3) and Save.owns("gun", "cosmic"), "round trip")
	var f := FileAccess.open(Save.save_path, FileAccess.WRITE); f.store_string("{\"coins\": 12, bro"); f.close()
	Save.load_profile()
	ok(Save.data.coins == coins, "falls back to backup")
	f = FileAccess.open(Save.save_path, FileAccess.WRITE); f.store_string("{\"coins\": -5, \"owned\": {\"gun\": [\"nope\", 4]}, \"equipped\": 3, \"missions\": [1]}"); f.close()
	Save.load_profile()
	ok(Save.data.coins >= 0 and Save.data.owned.gun[0] == "blaster" and Save.data.missions.size() == 3, "sanitises junk")
	# Missions
	fresh()
	Save.data.missions[0].progress = Save.data.missions[0].goal
	var before: int = Save.data.coins
	ok(Save.claim_mission(0) > 0 and Save.data.coins > before and not Save.mission_done(Save.data.missions[0]), "claim mission")
	ok(Save.claim_mission(1) == 0, "unfinished mission pays nothing")
	for i in 200:
		Save.data.missions[0].progress = Save.data.missions[0].goal
		Save.claim_mission(0)
		ok(Save.data.missions.map(func(m: Dictionary) -> String: return m.id).size() == 3 and Save.mission_text(Save.data.missions[0]) != "", "mission text")
	# Daily
	fresh()
	ok(Save.daily_ready() and Save.claim_daily() == 50 and not Save.daily_ready() and Save.claim_daily() == 0, "daily once")
	Save.data.daily.day -= 5
	ok(Save.claim_daily() == 75, "streak survives a gap")
	ok(Save.claim_ad_gift() > 0 and Save.claim_ad_gift() > 0 and Save.claim_ad_gift() > 0 and Save.claim_ad_gift() == 0, "three ad gifts")
	var c := Save.daily_challenge()
	ok(c == Save.daily_challenge(), "challenge is stable")
	ok(Save.finish_challenge(0) == 0 and Save.finish_challenge(500) == 250 and Save.finish_challenge(500) == 0, "challenge pays once")
	# Ads pacing
	fresh()
	Ads.auto_close_simulated = true
	Save.data.stats.runs = 2
	for i in 5: Ads.count_run()
	ok(not Ads.interstitial_due(), "no ads for new players")
	Save.data.stats.runs = 10
	ok(Ads.interstitial_due(), "due")
	await Ads.maybe_interstitial()
	for i in 5: Ads.count_run()
	ok(not Ads.interstitial_due(), "time gap respected")
	Ads._last_ad = -10000.0
	Save.data.no_ads = true
	ok(not Ads.interstitial_due(), "remove ads works")
	ok(Ads.rewarded_ready() and await Ads.show_rewarded(), "rewards stay available")
	ok(not get_tree().paused, "unpaused after ads")
	Save.data.coins = 5
	Save.reset_all()
	ok(Save.data.no_ads and Save.data.coins == 0, "reset keeps purchase")
	print("unit done, fails=", fails)
	get_tree().quit(fails)
