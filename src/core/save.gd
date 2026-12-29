extends Node
## Player profile: persistence, economy, unlocks, missions, achievements, dailies.

signal coins_changed
signal unlocked(kind: String, id: String)
signal achievement(data: Dictionary)

const PATH := "user://profile.json"
const DEMO_PATH := "user://demo.json"      # the demo never touches full-game progress
const VERSION := 2
const PLAY_GIFTS := [2, 5, 9]
const KINDS := {"character": "CHARACTERS", "gun": "GUNS", "hat": "HATS", "trail": "TRAILS"}

var data: Dictionary = {}
var well_clock := Time.get_unix_time_from_system
var save_path := PATH   # tests point this elsewhere


func _ready() -> void:
	if Device.demo:
		save_path = DEMO_PATH
	load_profile()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		if not data.is_empty():
			flush()


static func defaults() -> Dictionary:
	return {
		"version": VERSION, "coins": 0, "xp": 0, "level": 1, "daily_well_owned": false, "online": "", "preview_guest": "", "unsent": [],
		"counts": {}, "counted": {"first": 0, "last": 0},
		"owned": {"character": ["pip"], "gun": ["blaster"], "hat": ["none"], "trail": ["none"]},
		"equipped": {"character": "pip", "gun": "blaster", "hat": "none", "trail": "none"},
		"seen": [], "upgrades": {}, "achievements": [],
		"stats": {"best": 0, "biome": 0, "kills": 0, "close": 0, "trick": 0, "bosses": 0, "boss_kinds": 0,
			"coins": 0, "runs": 0, "powerups": 0, "combo": 0, "dailies": 0, "missions": 0, "height": 0, "time": 0.0},
		"bosses_beaten": [], "missions": [], "mission_serial": 0,
		"daily": {"day": 0, "streak": 0, "challenge_day": 0, "challenge_best": 0, "challenge_won": 0,
			"gifts_claimed": 0, "run_day": 0, "run_count": 0},
		"settings": {"language": "", "music": 0.7, "sfx": 0.9, "haptics": true, "shake": true, "flip_controls": false, "button_scale": 1.0, "controls": "", "fixed_stick": false, "stick_left": false, "thumb_response": 0.5, "one_response": 0.5, "left_hint": true, "fullscreen": true, "share_counts": false, "share_asked": false},
		"tutorial_done": false, "last_score": 0,
	}


func load_profile() -> void:
	data = defaults()
	for path: String in [save_path, save_path + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(path)) == OK and parser.data is Dictionary:
			var profile: Dictionary = parser.data
			_merge(data, profile)
			if data.version == 1:
				data.daily_well_owned = profile.get("no_ads") == true
				var daily: Variant = profile.get("daily")
				if daily is Dictionary and daily.get("ad_day") == data.daily.run_day and daily.get("ad_count") is float:
					data.daily.gifts_claimed = int(daily.ad_count)
				data.version = VERSION
			break
	_sanitize()
	Languages.apply(data.settings.language)


## Copies known keys only, so an old or damaged file can never remove a field.
func _merge(into: Dictionary, from: Dictionary) -> void:
	for k: String in into:
		if not from.has(k):
			continue
		if into[k] is Dictionary and not k in ["upgrades", "counts"]:
			if from[k] is Dictionary:
				_merge(into[k], from[k])
		elif into[k] is float or into[k] is int:
			if from[k] is float or from[k] is int:
				into[k] = int(from[k]) if into[k] is int else float(from[k])
		elif typeof(into[k]) == typeof(from[k]):
			into[k] = from[k]


func _sanitize() -> void:
	if not data.settings.language in Languages.NAMES:
		data.settings.language = ""
	data.daily.gifts_claimed = clampi(data.daily.gifts_claimed, 0, PLAY_GIFTS.size())
	data.coins = maxi(0, data.coins)
	data.level = maxi(1, data.level)
	for kind: String in KINDS:
		var ids := items(kind).map(func(d: Dictionary) -> String: return d.id)
		data.owned[kind] = data.owned[kind].filter(func(id: Variant) -> bool: return id in ids and DB.available(kind, id))
		if not ids[0] in data.owned[kind]:
			data.owned[kind].append(ids[0])
		if not data.equipped[kind] in data.owned[kind]:
			data.equipped[kind] = ids[0]
	for u: Dictionary in DB.UPGRADES:
		data.upgrades[u.id] = clampi(int(data.upgrades.get(u.id, 0)), 0, DB.upgrade_max(u))
	data.unsent = data.unsent.filter(func(r: Variant) -> bool:
		return r is Dictionary and r.get("run_id") is String and (r.get("score") is float or r.get("score") is int))
	for key: String in data.counts.keys():
		if data.counts[key] is float or data.counts[key] is int:
			data.counts[key] = int(data.counts[key])
		else:
			data.counts.erase(key)
	data.missions = data.missions.filter(func(m: Variant) -> bool:
		return m is Dictionary and m.has_all(["id", "goal", "progress", "coins"]) and DB.MISSIONS.any(func(d: Dictionary) -> bool: return d.id == m.id))
	while data.missions.size() < 3:
		data.missions.append(_new_mission())
	check_unlocks()


func flush() -> void:
	var text := JSON.stringify(data)
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(save_path, save_path + ".bak")
	DirAccess.rename_absolute(tmp, save_path)


func reset_all() -> void:
	var keep_daily_well: bool = data.daily_well_owned
	var language: String = data.settings.language
	var online: String = data.online
	data = defaults()
	data.online = online
	data.settings.language = language
	data.daily_well_owned = keep_daily_well
	_sanitize()
	flush()
	coins_changed.emit()


## Removes everything Global scores and play counts keep on this device.
func forget_online() -> void:
	data.preview_guest = ""
	data.unsent = []
	data.counts = {}
	data.counted = {"first": 0, "last": 0}
	data.settings.share_counts = false
	data.settings.share_asked = false


# --- Economy ----------------------------------------------------------------

func add_coins(n: int) -> void:
	data.coins += maxi(0, n)
	coins_changed.emit()


func spend(n: int) -> bool:
	if data.coins < n:
		return false
	data.coins -= n
	coins_changed.emit()
	return true


func setting(key: String) -> Variant:
	return data.settings[key]


func set_setting(key: String, value: Variant) -> void:
	data.settings[key] = value
	flush()


func upgrade_level(id: String) -> int:
	return int(data.upgrades.get(id, 0))


func buy_upgrade(id: String) -> bool:
	var u := DB.find(DB.UPGRADES, id)
	var lv := upgrade_level(id)
	if lv >= DB.upgrade_max(u) or not spend(int(u.costs[lv])):
		return false
	data.upgrades[id] = lv + 1
	flush()
	return true


# --- Items ------------------------------------------------------------------

func items(kind: String) -> Array:
	match kind:
		"character": return DB.CHARACTERS
		"gun": return DB.GUNS
		"hat": return DB.HATS
		_: return DB.TRAILS


func owns(kind: String, id: String) -> bool:
	return id in data.owned[kind]


func equipped(kind: String) -> Dictionary:
	return DB.find(items(kind), data.equipped[kind])


func equip(kind: String, id: String) -> void:
	if owns(kind, id):
		data.equipped[kind] = id
		flush()


func buy(kind: String, id: String) -> bool:
	var item := DB.find(items(kind), id)
	if owns(kind, id) or not DB.available(kind, id) or not item.unlock.has("coins") or not spend(int(item.unlock.coins)):
		return false
	_grant(kind, id)
	equip(kind, id)
	return true


func _grant(kind: String, id: String) -> void:
	data.owned[kind].append(id)
	unlocked.emit(kind, id)


## Grants everything earned through levels and achievements.
func check_unlocks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: Dictionary in DB.achievements():
		if not a.id in data.achievements and float(data.stats[a.stat]) >= float(a.goal):
			data.achievements.append(a.id)
			add_coins(int(a.coins))
			achievement.emit(a)
			out.append({"type": "achievement", "data": a})
	for kind: String in KINDS:
		for item: Dictionary in items(kind):
			if owns(kind, item.id) or not DB.available(kind, item.id):
				continue
			var u: Dictionary = item.unlock
			if (u.has("level") and data.level >= int(u.level)) or (u.has("ach") and u.ach in data.achievements):
				_grant(kind, item.id)
				out.append({"type": "item", "kind": kind, "data": item})
	return out


func unlock_text(item: Dictionary) -> String:
	var u: Dictionary = item.unlock
	if u.has("level"):
		return Languages.text("Reach level %d") % int(u.level)
	if u.has("ach"):
		var a := DB.find(DB.ACHIEVEMENTS, u.ach)
		return "%s: %s" % [tr(a.name), achievement_text(a)]
	return ""


static func achievement_text(a: Dictionary) -> String:
	var g := int(a.goal)
	match a.stat:
		"best": return Languages.text("Score %d in one run") % g
		"biome": return Languages.text("Reach %s") % Languages.text(DB.BIOMES[g].name)
		"kills": return Languages.text("Defeat %d enemies") % g
		"close": return Languages.text("Get %d close calls") % g
		"trick": return Languages.text("Get %d ricochet kills") % g
		"bosses": return Languages.text("Defeat a boss") if g == 1 else Languages.text("Defeat %d bosses") % g
		"boss_kinds": return Languages.text("Defeat all %d bosses") % g
		"coins": return Languages.text("Collect %d coins") % g
		"runs": return Languages.text("Play %d runs") % g
		"powerups": return Languages.text("Grab %d power-ups") % g
		"combo": return Languages.text("Reach a %dx combo") % g
		"dailies": return Languages.text("Claim %d daily rewards") % g
		_: return Languages.text("Complete %d missions") % g


# --- Missions ---------------------------------------------------------------

func _new_mission() -> Dictionary:
	var active: Array = data.missions.map(func(m: Dictionary) -> String: return m.id)
	var pool := DB.MISSIONS.filter(func(d: Dictionary) -> bool:
		return not d.id in active and data.stats.biome >= int(d.get("min_biome", 0)))
	var d: Dictionary = pool.pick_random()
	var tier := int(data.stats.missions / 3.0)
	data.mission_serial += 1
	return {"id": d.id, "goal": mini(int(d.base) + int(d.step) * tier, int(d.cap)), "progress": 0,
		"coins": mini(60 + tier * 10, 300), "n": data.mission_serial}


static func mission_text(m: Dictionary) -> String:
	return Languages.text(DB.find(DB.MISSIONS, m.id).text) % int(m.goal)


func mission_done(m: Dictionary) -> bool:
	return int(m.progress) >= int(m.goal)


func claim_mission(index: int) -> int:
	var m: Dictionary = data.missions[index]
	if not mission_done(m):
		return 0
	add_coins(int(m.coins))
	add_xp(40)
	data.stats.missions += 1
	data.missions[index] = _new_mission()
	check_unlocks()
	flush()
	return int(m.coins)


# --- Levels -----------------------------------------------------------------

## Returns the number of levels gained. Each level pays coins.
func add_xp(n: int) -> int:
	data.xp += n
	var gained := 0
	while data.xp >= DB.xp_for_level(data.level):
		data.xp -= DB.xp_for_level(data.level)
		data.level += 1
		gained += 1
		add_coins(level_reward(data.level))
	return gained


static func level_reward(level: int) -> int:
	return 40 + level * 10


# --- End of run -------------------------------------------------------------

func commit_run(run: Dictionary) -> Dictionary:
	var s: Dictionary = data.stats
	var record: bool = run.score > s.best
	s.best = maxi(s.best, run.score)
	s.biome = maxi(s.biome, mini(run.biome, DB.stages() - 1))
	s.combo = maxi(s.combo, run.combo)
	s.runs += 1
	s.height += run.height
	data.daily.run_count = runs_today() + 1
	s.time += run.time
	for k: String in ["kills", "close", "trick", "bosses", "coins", "powerups"]:
		s[k] += int(run[k])
	for b: String in run.boss_kinds:
		if not b in data.bosses_beaten:
			data.bosses_beaten.append(b)
	s.boss_kinds = data.bosses_beaten.size()
	data.last_score = run.score
	for m: Dictionary in data.missions:
		var d := DB.find(DB.MISSIONS, m.id)
		var v := int(run.get(d.stat, 0))
		m.progress = mini(int(m.goal), maxi(int(m.progress), v) if d.mode == "run" else int(m.progress) + v)
	add_coins(run.coins)
	var before := {"level": data.level, "xp": data.xp}
	var xp := int((run.score + run.kills * 2 + run.close) * (1.0 + 0.06 * upgrade_level("study"))) + 5
	var levels := add_xp(xp)
	var rewards := check_unlocks()
	flush()
	return {"record": record, "xp": xp, "levels": levels, "before": before, "rewards": rewards}


# --- Dailies ----------------------------------------------------------------

static func today() -> int:
	var tz := int(Time.get_time_zone_from_system().bias) * 60
	return int((Time.get_unix_time_from_system() + tz) / 86400.0)


func daily_ready() -> bool:
	return today() > int(data.daily.day)


## Missing a day never resets progress; the track simply waits.
func claim_daily() -> int:
	if not daily_ready():
		return 0
	var n: int = DB.DAILY_REWARDS[int(data.daily.streak) % DB.DAILY_REWARDS.size()]
	data.daily.day = today()
	data.daily.streak += 1
	data.stats.dailies += 1
	add_coins(n)
	check_unlocks()
	flush()
	return n


func runs_today() -> int:
	if int(data.daily.run_day) != today():
		data.daily.run_day = today()
		data.daily.run_count = 0
		data.daily.gifts_claimed = 0
	return int(data.daily.run_count)


func play_gift_ready() -> bool:
	var runs := runs_today()
	var claimed: int = data.daily.gifts_claimed
	return claimed < PLAY_GIFTS.size() and runs >= PLAY_GIFTS[claimed]


func claim_play_gift() -> int:
	if not play_gift_ready():
		return 0
	data.daily.gifts_claimed += 1
	var n: int = 80 + int(data.level) * 5
	add_coins(n)
	flush()
	return n


func well_day() -> int:
	return floori(float(well_clock.call()) / 86400.0)


func free_sunday() -> bool:
	return posmod(well_day() + Time.WEEKDAY_THURSDAY, 7) == Time.WEEKDAY_SUNDAY


func daily_challenge(day: int = well_day()) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 7919
	var guns := DB.GUNS.filter(func(g: Dictionary) -> bool: return DB.available("gun", g.id))
	return {
		"day": day, "seed": rng.randi(), "gun": guns[rng.randi() % guns.size()].id,
		"perk": DB.PERKS[rng.randi() % DB.PERKS.size()].id,
		"event": DB.EVENTS.keys()[rng.randi() % DB.EVENTS.size()],
		"goal": 40 + 10 * rng.randi_range(0, 5), "coins": 250,
	}


func finish_challenge(score: int, day: int = well_day()) -> int:
	var c := daily_challenge(day)
	if int(data.daily.challenge_day) != day:
		data.daily.challenge_day = day
		data.daily.challenge_best = 0
	data.daily.challenge_best = maxi(int(data.daily.challenge_best), score)
	if score >= int(c.goal) and int(data.daily.challenge_won) != day:
		data.daily.challenge_won = day
		add_coins(int(c.coins))
		flush()
		return int(c.coins)
	flush()
	return 0
