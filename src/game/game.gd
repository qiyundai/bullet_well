class_name Game extends Node2D
## One run. Owns every entity and steps them in a fixed order.
## Uses its own light collision instead of the physics server: cheap on phones, and testable headless.

signal perk_offered(choices: Array)
signal died(cause: String, can_revive: bool)
signal banner(title: String, sub: String, color: Color)
signal hud_dirty

const MID := 360.0
const WIDE_HALF := 450.0
const WIDE_VIEW := 1060.0      # how much height the desktop camera shows
const STEP := 1.0 / 60.0
const COIN_MULTIPLIER := 1.5
const COMBO_TIME := 3.5
const JUMP_REACH := 230.0       # full jump height, see Player constants
const START_Y := -35.0

## Inner faces of the two walls. The desktop well is wider; both stay centred on MID.
static var LEFT := 64.0
static var RIGHT := 656.0

var player: Player
var gun: Gun
var fx: FX
var boss: Boss
var platforms: Array[Platform] = []
var bullets: Array[Bullet] = []
var enemies: Array[Enemy] = []
var shots: Array[EnemyShot] = []
var pickups: Array[Pickup] = []

var input_x := 0.0
var jump_held := false
var thumb: Thumb                # phones: one- or two-thumb control, when it is switched on
var ticking := false
var over := false
var bot: RefCounted           # tests plug an autopilot in here

var score := 0
var height := 0
var bonus_score := 0
var combo := 0
var combo_left := 0.0
var perks := {}
var powers := {}              # id -> seconds left
var event := ""
var event_left := 0.0
var wind := 0.0
var enemy_speed := 1.0
var rerolls := 0
var biome_idx := 0
var biome: Dictionary
var palette := {"tint": Color.WHITE, "dark": Color.BLACK}
var run := {}
var challenge := {}
var revives_used := 0

var cam_y := -200.0
var view_h := 1280.0          # world units on screen, after zoom
var view_w := 720.0
var zoom := 1.0
var wide := false
var paid_rerolls := 0
var _full_lava_y := INF
var rng := RandomNumberGenerator.new()
var time := 0.0

var _camera := Camera2D.new()
var _backdrop: Backdrop
var _world := Node2D.new()
var _best_y := INF
var _acc := 0.0
var _shake := 0.0
var _hitstop := 0.0
var _slow := 0.0
var _next_row_y := 0.0
var _last_main := Vector2(360, 0)
var _last_kind := "normal"
var _spawn_t := 4.0
var _pending: Array[String] = []
var _next_event := 32
var _next_perk := 20
var _perk_n := 0
var _boss_done := {}
var _biome_cache := {}
var _fang_kills := 0
var _full_last_shield_score := 0
var _over_t := -1.0
var _cause := ""
var _bonus_mult_shown := 1


func ranked() -> bool:
	return challenge.has("run_id")


func upgrade_level(id: String) -> int:
	return 0 if ranked() else Save.upgrade_level(id)


func begin(opts := {}) -> void:
	challenge = opts.get("challenge", {})
	if challenge.is_empty():
		rng.randomize()
	else:
		rng.seed = int(challenge.seed)
	run = {"score": 0, "kills": 0, "close": 0, "trick": 0, "bosses": 0, "boss_kinds": [], "coins": 0, "runs": 1, "powerups": 0,
		"combo": 0, "perks": 0, "events": 0, "springs": 0, "pacifist": 0, "height": 0, "time": 0.0, "biome": 0}
	var v := get_viewport_rect().size
	wide = Device.pc and v.x > v.y * 1.15
	LEFT = MID - (WIDE_HALF if wide else 296.0)
	RIGHT = MID + (WIDE_HALF if wide else 296.0)
	_fit_view()
	_backdrop = Backdrop.new()
	_backdrop.game = self
	add_child(_backdrop)
	add_child(_world)
	fx = FX.new()
	fx.game = self
	add_child(fx)
	if not Device.demo:
		var surface := LavaSurface.new()
		surface.game = self
		add_child(surface)
	player = Player.new()
	player.position = Vector2(MID, START_Y)
	player.setup(self)
	_world.add_child(player)
	gun = Gun.new()
	gun.setup(self, challenge.get("gun", Save.equipped("gun").id))
	_world.add_child(gun)
	_camera.position = Vector2(MID, 0)
	_camera.ignore_rotation = true
	add_child(_camera)
	_camera.make_current()

	var ground := Platform.new()
	ground.setup(self, "ground", Vector2(MID, 0), RIGHT - LEFT + 128.0, "brick")
	_add(ground, platforms)
	player.floor_plat = ground
	rerolls = upgrade_level("reroll")
	biome = biome_at(0)
	_apply_biome(true)
	_next_row_y = -20.0
	if not challenge.is_empty():
		take_perk(challenge.perk, false)
		_next_event = 12
	cam_y = _target_cam()
	_best_y = cam_y
	_fill_rows()
	var head := upgrade_level("start") * 8
	if head > 0 and challenge.is_empty():
		player.jet_until = -head * DB.PX_PER_POINT
	_camera.position.y = cam_y
	_backdrop.follow(cam_y, 1.0)
	ticking = true


## Phones show the world 1:1. Desktop zooms in so the wider well fills more of the screen.
func _fit_view() -> void:
	var v := get_viewport_rect().size
	zoom = minf(v.y / WIDE_VIEW, v.x / (RIGHT - LEFT + 60.0)) if wide else 1.0
	view_h = v.y / zoom
	view_w = v.x / zoom
	_camera.zoom = Vector2(zoom, zoom)


func perk(id: String) -> int:
	return int(perks.get(id, 0))


func _add(node: Node2D, list: Array) -> void:
	list.append(node)
	_world.add_child(node)


# --- Main loop --------------------------------------------------------------

func _process(delta: float) -> void:
	if not ticking:
		return
	_acc = minf(_acc + delta, 0.1)
	while _acc > 0.0 and ticking:
		var dt := minf(_acc, STEP)
		_acc -= dt
		step(dt)


func step(dt: float) -> void:
	if _hitstop > 0.0:
		_hitstop -= dt
		return
	_fit_view()
	if bot != null:
		bot.think(self, dt)
	elif thumb != null:
		thumb.tick(player, dt, Time.get_ticks_usec() / 1e6)
		input_x = clampf(thumb.run() + Device.move_axis(), -1.0, 1.0)
		jump_held = thumb.held() or Device.jump_down()
	time += dt
	_slow = maxf(0.0, _slow - dt)
	# Slow motion hits the world harder than the player, so it feels like an advantage.
	var slow := powers.has("hourglass")
	var world_dt := dt * (0.42 if slow else 1.0) * (0.35 if _slow > 0.0 else 1.0)
	var player_dt := dt * (0.8 if slow else 1.0) * (0.55 if _slow > 0.0 else 1.0)
	enemy_speed = pow(0.85, perk("snow")) * (0.9 if player.char_id == "mope" else 1.0)

	_tick_timers(dt)
	for p in platforms:
		p.tick(world_dt)
	player.tick(player_dt)
	gun.tick(player_dt, world_dt)
	# These lists can grow while they are stepped, so index up to the starting size.
	for i in bullets.size():
		bullets[i].tick(world_dt)
	for i in enemies.size():
		enemies[i].tick(world_dt)
	for i in shots.size():
		shots[i].tick(world_dt)
	if boss != null:
		boss.tick(world_dt)
	for i in pickups.size():
		pickups[i].tick(dt)
	fx.tick(dt)
	_tick_camera(dt)
	if not Device.demo:
		_full_tick_lava(world_dt)
	if not over:
		_tick_score()
		_tick_spawns(world_dt)
		if player.alive and player.position.y - 40.0 > cam_y + view_h * 0.5:
			player.fell()
	elif _over_t > 0.0:
		_over_t -= dt
		if _over_t <= 0.0:
			ticking = false
			died.emit(_cause, revives_used == 0 and challenge.is_empty())
	_fill_rows()
	_sweep(platforms)
	_sweep(bullets)
	_sweep(enemies)
	_sweep(shots)
	_sweep(pickups)
	if boss != null and boss.dead:
		boss.queue_free()
		boss = null


func _sweep(list: Array) -> void:
	for i in range(list.size() - 1, -1, -1):
		if list[i].dead:
			if player.floor_plat == list[i]:
				player.floor_plat = null
			list[i].queue_free()
			list.remove_at(i)


func _tick_timers(dt: float) -> void:
	for id: String in powers.keys():
		powers[id] -= dt
		if powers[id] <= 0.0:
			powers.erase(id)
	if combo > 0:
		combo_left -= dt
		if combo_left <= 0.0:
			combo = 0
	if event != "":
		event_left -= dt
		match event:
			"coinrain":
				if randf() < dt * 7.0:
					_spawn_pickup("coin", Vector2(randf_range(LEFT + 20, RIGHT - 20), cam_y - view_h * 0.5 - 30.0), Vector2(0, 160))
			"rush":
				if randf() < dt * 1.1:
					spawn_enemy("crawler", Vector2(0, cam_y + view_h * 0.5 + 50.0))
			"wind":
				wind = sin(time * 0.9) * 130.0
		if event_left <= 0.0:
			event = ""
			wind = 0.0
			if not over:
				run.events += 1


func _target_cam() -> float:
	return player.position.y - view_h * 0.12


func _tick_camera(dt: float) -> void:
	if player.alive:
		var want := _target_cam()
		_best_y = minf(_best_y, want)
		cam_y = lerpf(cam_y, clampf(want, _best_y, _best_y + view_h * 0.17), 1.0 - exp(-14.0 * dt))
		cam_y = minf(cam_y, 120.0 - view_h * 0.5 + 40.0)
	_shake = maxf(0.0, _shake - dt * 28.0)
	_camera.position.y = cam_y
	_camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (_shake if Save.setting("shake") else 0.0)
	_backdrop.follow(cam_y, dt)
	for i in range(platforms.size() - 1, -1, -1):
		if platforms[i].position.y > cam_y + view_h * 0.5 + 220.0:
			platforms[i].dead = true


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func on_screen(p: Vector2) -> bool:
	return absf(p.y - cam_y) < view_h * 0.5 - 10.0


func gravity_scale() -> float:
	var scale_factor := 0.6 if event == "moon" else 1.0
	if not Device.demo:
		if biome.base == "void":
			scale_factor *= 0.72
	return scale_factor


# --- Score, biomes, pacing --------------------------------------------------

func _tick_score() -> void:
	height = maxi(height, int((START_Y - player.position.y) / DB.PX_PER_POINT))
	score = height + bonus_score
	run.time = time
	if run.kills == 0:
		run.pacifist = score
	if not Device.demo:
		if player.char_id == "lottie" and score - _full_last_shield_score >= 90:
			_full_last_shield_score = score
			player.add_shield()
	var idx := DB.biome_index_at(score)
	if idx != biome_idx:
		biome_idx = idx
		run.biome = idx
		biome = biome_at(idx)
		_apply_biome(false)
	if player.jet_until != INF:
		return
	if boss == null and biome.boss != "" and not _boss_done.has(biome_idx) and score >= DB.biome_start(biome_idx + 1) - 26:
		_boss_done[biome_idx] = true
		_start_boss(biome.boss)
	elif event == "" and boss == null and score >= _next_event:
		_start_event()
	if score >= _next_perk and player.alive and player.jet <= 0.0:
		_perk_n += 1
		_next_perk = score + 30 + _perk_n * 5
		offer_perks()


## Past the last biome, themes and rosters are remixed with rising intensity.
func biome_at(idx: int) -> Dictionary:
	if _biome_cache.has(idx):
		return _biome_cache[idx]
	var n := DB.stages()
	var out: Dictionary
	if idx < n:
		out = DB.BIOMES[idx].duplicate()
		out.base = out.id
	else:
		var a: Dictionary = DB.BIOMES[1 + (idx * 5) % (n - 1)]
		var b: Dictionary = DB.BIOMES[1 + (idx * 5 + (1 if Device.demo else 2)) % (n - 1)]
		out = a.duplicate()
		out.base = a.id
		out.name = tr("Deep %s") % tr(a.name).trim_prefix("The ")
		out.tip = tr("Something from the %s followed you.") % tr(b.name).trim_prefix("The ")
		if Device.demo and idx == n:
			out.tip = "That's every demo stage. How deep can you go?"
		out.plats = a.plats.duplicate()
		for k: String in b.plats:
			out.plats[k] = int(out.plats.get(k, 0)) + int(b.plats[k] / 2.0)
		out.enemies = a.enemies + b.enemies
		out.rate = 3.0
	_biome_cache[idx] = out
	return out


func _apply_biome(first: bool) -> void:
	palette = {"tint": biome.tint, "dark": biome.dark}
	_backdrop.show_biome(biome.base, first)
	if boss == null:
		_biome_music()
	if not Device.demo:
		_full_lava_y = cam_y + view_h * 0.5 + 420.0 if biome.base == "lava" else INF
	if not first:
		banner.emit(biome.name, biome.tip, biome.tint)
		Sfx.play("biome")
		Haptics.medium()
		shake(7.0)


func _biome_music() -> void:
	var track := "fungus" if biome.base == "fungus" else "brick"
	if not Device.demo:
		match biome.base:
			"ice": track = "fungus"
			"clock", "lava": track = "clock"
			"void": track = "void"
	Sfx.music(track)


func _start_event() -> void:
	var keys: Array = DB.EVENTS.keys()
	event = challenge.event if not challenge.is_empty() else keys[rng.randi() % keys.size()]
	if not Device.demo:
		if event == "blackout" and biome.base == "lava":
			event = "coinrain"
	event_left = float(DB.EVENTS[event].time)
	_next_event = score + rng.randi_range(34, 50)
	var e: Dictionary = DB.EVENTS[event]
	banner.emit(e.name, e.get("sub", ""), Color("8be04a") if e.good else Color("ff5a4a"))
	Sfx.play("event")


func _start_boss(id: String) -> void:
	event = ""
	wind = 0.0
	boss = Boss.new()
	boss.setup(self, id, maxi(0, biome_idx - (2 if Device.demo else 5)))
	_world.add_child(boss)
	banner.emit(DB.BOSSES[id].name, "Grab rockets to hit back, or outlast it", Color("ff4b55"))
	Sfx.play("boss")
	Sfx.music("boss")
	Haptics.heavy()


## Drops a boss-seeking pickup on a ledge just ahead of the player.
func spawn_charge() -> void:
	for c in pickups:
		if c.kind == "charge":
			return
	var best: Platform = null
	for p in platforms:
		var up := player.position.y - p.position.y
		if up > 120.0 and up < 480.0 and p.solid and p.kind != "bolt" and (best == null or p.position.y > best.position.y):
			best = p
	if best != null:
		_spawn_pickup("charge", best.position + Vector2(0, -46))


func on_boss_gone(b: Boss, killed: bool) -> void:
	_next_event = maxi(_next_event, score + 12)
	_biome_music()
	if not killed:
		banner.emit("IT GOT BORED", "You outlasted it", Color.WHITE)
		return
	run.bosses += 1
	if not b.id in run.boss_kinds:
		run.boss_kinds.append(b.id)
	add_points(20, b.position, "BOSS DOWN")
	hitstop(0.12)
	shake(18.0)
	fx.ring(b.position, Color.WHITE, 260.0)
	fx.blast(b.position + Vector2(0, 60), 85.0)
	Sfx.play("boss_down")
	for s in shots:
		s.dead = true
	for i in 22:
		_spawn_pickup("coin", b.position, Vector2(randf_range(-260, 260), randf_range(-420, -80)))
	for i in 2:
		_spawn_pickup("gem", b.position, Vector2(randf_range(-120, 120), -300))


func hitstop(t: float) -> void:
	_hitstop = maxf(_hitstop, t)


# --- Lava -------------------------------------------------------------------

func _full_lava_active() -> bool:
	return _full_lava_y != INF


func _full_lava_surge() -> void:
	if _full_lava_active():
		_full_lava_y -= 60.0


func _full_tick_lava(dt: float) -> void:
	if not _full_lava_active():
		return
	var bottom := cam_y + view_h * 0.5
	if not over:
		_full_lava_y -= (46.0 + minf(40.0, score * 0.03)) * dt
	_full_lava_y = clampf(_full_lava_y, bottom - view_h * 0.3, bottom + 420.0)
	if player.alive and not over and player.jet <= 0.0 and player.position.y + 26.0 > _full_lava_y:
		player.fell()
		_full_lava_y = maxf(_full_lava_y, bottom - 20.0)


# --- Level generation -------------------------------------------------------

func _fill_rows() -> void:
	while _next_row_y > cam_y - view_h * 0.5 - 420.0:
		_spawn_row()


func _spawn_row() -> void:
	var est := score + int(maxf(0.0, player.position.y - _next_row_y) / DB.PX_PER_POINT)
	var b := biome_at(DB.biome_index_at(est))
	var hard := clampf(est / 450.0, 0.0, 1.0)
	var low_g := 1.0
	var short_gap := _last_kind == "crumble"
	if not Device.demo:
		if b.base == "void":
			low_g = 1.2
		short_gap = short_gap or _last_kind in ["moving", "blink"]
	var gap := rng.randf_range(78.0, JUMP_REACH * lerpf(0.58, 0.76, hard) * low_g)
	if short_gap:
		gap = minf(gap, 138.0)
	var y := _next_row_y - gap
	var kind := _pick_kind(b, est)
	var width := rng.randf_range(lerpf(118.0, 82.0, hard), lerpf(156.0, 112.0, hard))
	if kind in ["spring", "shroom"]:
		width = minf(width, 96.0)
	var half := width * 0.5
	# Never further sideways than a comfortable jump covers.
	var air := 0.63 + sqrt(2.0 * maxf(0.0, JUMP_REACH - gap) / Player.GRAVITY)
	var reach := Player.SPEED * air * 0.62 + half * 0.5
	var lo := maxf(LEFT + half + 4.0, _last_main.x - reach)
	var hi := minf(RIGHT - half - 4.0, _last_main.x + reach)
	var x := rng.randf_range(lo, hi)
	# Avoid boring vertical ladders.
	if absf(x - _last_main.x) < 60.0:
		x = clampf(x + (110.0 if x < MID else -110.0), lo, hi)
	var p := _spawn_platform(kind, Vector2(x, y), width, DB.PLAT_ART[b.base])
	var taken := -9999.0
	# A wider well needs more side ledges to keep every column worth visiting.
	for i in 2 if wide else 1:
		if rng.randf() > (lerpf(0.72, 0.5, hard) if wide else lerpf(0.34, 0.2, hard)):
			continue
		var x2 := rng.randf_range(LEFT + half, RIGHT - half)
		var side_kind := kind
		if not Device.demo:
			if kind == "moving":
				continue
			if kind == "blink":
				side_kind = "normal"
		if absf(x2 - p.position.x) > width + 70.0 and absf(x2 - taken) > width + 40.0:
			taken = x2
			_spawn_platform(side_kind, Vector2(x2, y + rng.randf_range(-20, 20)), width * 0.85, DB.PLAT_ART[b.base])
	_decorate_row(p, est)
	_last_main = Vector2(p._x0, y)
	_last_kind = kind
	_next_row_y = y


func _pick_kind(b: Dictionary, est: int) -> String:
	if est < 4:
		return "normal"
	var kind: String = _weighted(b.plats)
	if not Device.demo:
		if kind == "blink" and _last_kind in ["blink", "crumble"]:
			kind = "normal"
	if kind == "spring" and _last_kind == "spring":
		kind = "normal"
	return kind


func _weighted(table: Dictionary) -> String:
	var total := 0.0
	for k: String in table:
		total += float(table[k])
	var r := rng.randf() * total
	for k: String in table:
		r -= float(table[k])
		if r <= 0.0:
			return k
	return table.keys()[0]


func _spawn_platform(kind: String, pos: Vector2, width: float, art: String) -> Platform:
	var p := Platform.new()
	p.setup(self, kind, pos, width, art)
	_add(p, platforms)
	return p


func _decorate_row(p: Platform, est: int) -> void:
	if est < 2:
		return
	var luck := 1.0 + 0.12 * upgrade_level("luck") + 0.3 * perk("clover")
	var top := p.position + Vector2(0, -30)
	var supports_enemy := p.kind != "spring"
	if not Device.demo:
		supports_enemy = supports_enemy and p.kind != "blink"
	if not _pending.is_empty() and supports_enemy:
		var kind: String = _pending.pop_front()
		if not Device.demo:
			if kind in ["turret", "saw", "thwomp"]:
				var at := Vector2(p.position.x, p.position.y - 62.0)
				if kind == "thwomp":
					at = Vector2(clampf(p.position.x + rng.randf_range(-240, 240), LEFT + 60, RIGHT - 60), p.position.y - 150.0)
				spawn_enemy(kind, at)
				return
		spawn_enemy(kind, p.position + Vector2(0, -26), p)
		return
	if rng.randf() < 0.042 * luck and est > 6:
		var table := {}
		for k: String in DB.POWERUPS:
			table[k] = DB.POWERUPS[k].w
		_spawn_pickup(_weighted(table), top + Vector2(0, -14))
	elif rng.randf() < 0.36 * minf(luck, 1.6):
		var n := rng.randi_range(1, 3)
		if rng.randf() < 0.4:
			# An arc that hints at the jump from the last ledge.
			for i in 4:
				var k := (i + 1) / 5.0
				_spawn_pickup("coin", _last_main.lerp(p.position, k) + Vector2(0, -50.0 - sin(k * PI) * 80.0))
		elif rng.randf() < 0.05:
			_spawn_pickup("gem", top)
		else:
			for i in n:
				_spawn_pickup("coin", top + Vector2((i - (n - 1) * 0.5) * 34.0, 0))


func _spawn_pickup(kind: String, pos: Vector2, v := Vector2.ZERO) -> void:
	var c := Pickup.new()
	c.setup(self, kind, pos, v)
	_add(c, pickups)


func _full_add_bolt(pos: Vector2, left: bool) -> void:
	_spawn_platform("bolt", Vector2(LEFT + 34.0 if left else RIGHT - 34.0, pos.y), 68.0, "plank")
	Sfx.play("land", 0.6)


# --- Enemies ----------------------------------------------------------------

func _tick_spawns(dt: float) -> void:
	if score < 16 or player.jet_until != INF:
		return
	_spawn_t -= dt
	if _spawn_t > 0.0 or enemies.size() >= (12 if wide else 9):
		return
	_spawn_t = float(biome.rate) * (0.6 + 0.4 * exp(-score / 320.0)) * randf_range(0.8, 1.2) * (1.6 if boss != null else 1.0)
	var table := {}
	for e: Array in biome.enemies:
		table[e[0]] = int(table.get(e[0], 0)) + int(e[1])
	var kind := _weighted(table)
	if Enemy.is_placed(kind):
		if _pending.size() < 3:
			_pending.append(kind)
		return
	var above := cam_y - view_h * 0.5 - 60.0
	if kind == "crawler":
		spawn_enemy(kind, Vector2(0, cam_y + view_h * 0.5 + 50.0))
		return
	if not Device.demo:
		if kind == "bat":
			spawn_enemy(kind, Vector2(0, player.position.y - 200.0))
			return
		if kind == "ghost":
			spawn_enemy(kind, Vector2(LEFT + 40.0 if randf() < 0.5 else RIGHT - 40.0, cam_y + view_h * 0.5 + 30.0))
			return
	spawn_enemy(kind, Vector2(randf_range(LEFT + 80, RIGHT - 80), above))


func spawn_enemy(kind: String, pos: Vector2, on: Platform = null, side := 0.0) -> void:
	var e := Enemy.new()
	e.setup(self, kind, pos, on, side)
	_add(e, enemies)


func enemy_shot(pos: Vector2, v: Vector2, kind: String, grav := 0.0, delay := 0.0) -> void:
	if shots.size() > 50:
		return
	var s := EnemyShot.new()
	s.setup(self, pos, v, kind, grav, delay)
	_add(s, shots)


func add_bullet(b: Bullet) -> void:
	if bullets.size() > 60:
		bullets[0].dead = true
	_add(b, bullets)


func kill_enemy(e: Enemy, bounces: int, bonus: int, how: String) -> void:
	if not e.alive:
		return
	var info: Dictionary = DB.ENEMIES[e.kind]
	run.kills += 1
	var pts := int(info.pts) + bonus + 2 * perk("twin")
	if not Device.demo:
		if player.char_id == "scorch":
			pts += 1
	var label := ""
	if bounces > 0:
		run.trick += 1
		pts += 1 + perk("ricochet") * bounces
		label = "RICOCHET" if bounces < 3 else "TRICK SHOT!"
	if how == "stomp":
		label = "STOMP"
	bump_combo()
	add_points(pts, e.position + Vector2(0, -30), label)
	var coins := int(info.coins) + 2 * perk("bounty")
	if not Device.demo:
		if how == "gold":
			coins *= 2
	for i in mini(coins, 10):
		_spawn_pickup("coin", e.position, Vector2(randf_range(-150, 150), randf_range(-320, -160)))
	fx.burst(e.position, palette.tint, 14)
	fx.ring(e.position, Color.WHITE, 70.0)
	hitstop(0.035)
	shake(5.0)
	Sfx.play("kill")
	Haptics.light()
	if not Device.demo:
		if how == "freeze":
			for o in enemies:
				o._full_frozen = 3.5
	if perk("fangs") > 0:
		_fang_kills += 1
		if _fang_kills >= 8:
			_fang_kills = 0
			player.add_shield()
			fx.text(player.position + Vector2(0, -70), tr("Shield").to_upper(), Color("7fd8ff"))
	e.die(Vector2(signf(e.position.x - player.position.x), 0))
	if not Device.demo:
		if e.kind == "bomb":
			return
	if perk("blast") > 0 and how != "blast":
		explode(e.position, 110.0, false, 0)


func explode(pos: Vector2, r: float, hurts_player: bool, bonus: int) -> void:
	fx.ring(pos, Color("ffb03c"), r * 1.15)
	fx.blast(pos, r)
	shake(11.0)
	Sfx.play("explode")
	for i in enemies.size():
		var e := enemies[i]
		if e.alive and e.shootable() and e.position.distance_to(pos) < r + e.radius:
			kill_enemy(e, 0, bonus, "blast")
	if boss != null and boss.alive and boss.position.distance_to(pos) < r + boss.radius:
		boss.damage(2)
	if not Device.demo:
		if hurts_player and player.alive and player.position.distance_to(pos) < r + 6.0:
			player.hurt((player.position - pos).normalized(), "explosion")


# --- Points, combo, pickups -------------------------------------------------

func bump_combo() -> void:
	combo += 1
	combo_left = COMBO_TIME + 0.5 * upgrade_level("nerve")
	run.combo = maxi(run.combo, combo)


func combo_mult() -> int:
	return mini(1 + int(combo / 4.0), 4)


func add_points(n: int, pos: Vector2, label := "") -> void:
	var m := combo_mult() * (2 if powers.has("star") else 1) * (2 if event == "overdrive" else 1)
	bonus_score += n * m
	fx.text(pos, ("%s +%d" % [tr(label), n * m]).strip_edges(), Color("ffd23c") if m > 1 else Color.WHITE, 24 + mini(m, 4) * 3)
	hud_dirty.emit()


func close_call(pos: Vector2) -> void:
	run.close += 1
	bump_combo()
	var points := 1 + perk("adrenaline")
	if not Device.demo:
		if player.char_id == "shade":
			points *= 2
	add_points(points, pos + Vector2(0, -24), "CLOSE!")
	Sfx.play("close", 0.7)
	Haptics.light()
	if perk("adrenaline") > 0:
		_slow = 0.35


func coin_value(n: int) -> int:
	var m := 1.0 + 0.08 * upgrade_level("coin")
	if not Device.demo:
		if player.char_id == "midas":
			m *= 1.3
	m *= COIN_MULTIPLIER
	var v := n * m
	# Keep fractions fair without tracking them.
	return int(v) + (1 if randf() < v - int(v) else 0)


func collect(c: Pickup) -> void:
	match c.kind:
		"coin":
			run.coins += coin_value(1)
			Sfx.play("coin", 0.55)
		"gem":
			run.coins += coin_value(10)
			fx.text(c.position, "+10", Color("7fd8ff"))
			Sfx.play("gem")
		_:
			_power(c.kind, c.position)
	hud_dirty.emit()


func _power(kind: String, pos: Vector2) -> void:
	if kind == "charge":
		Sfx.play("powerup")
		Haptics.medium()
		fx.ring(pos, Color("ff4b55"), 100.0)
		for i in 2:
			var b := Bullet.new()
			b.setup(self, pos, Vector2(-260.0 + 520.0 * i, -200.0), {"id": "seek", "bounces": 0, "size": 1.4}, "seek")
			add_bullet(b)
		return
	run.powerups += 1
	var info: Dictionary = DB.POWERUPS[kind]
	fx.text(pos + Vector2(0, -30), tr(info.name).to_upper(), Color("8be04a"))
	fx.ring(pos, Color("ffe98a"), 90.0)
	Sfx.play("powerup")
	Haptics.medium()
	match kind:
		"shield": player.add_shield()
		"jetpack": player.jet = float(info.time) * (1.0 + 0.1 * upgrade_level("power"))
		"chest":
			for i in rng.randi_range(10, 18):
				_spawn_pickup("coin", pos, Vector2(randf_range(-220, 220), randf_range(-420, -160)))
		_: powers[kind] = float(info.time) * (1.0 + 0.1 * upgrade_level("power"))


# --- Perks ------------------------------------------------------------------

func perk_choices() -> Array:
	var pool := DB.PERKS.filter(func(p: Dictionary) -> bool: return perk(p.id) < int(p.max))
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Dictionary = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	if not Device.demo:
		if player.char_id == "nova":
			return pool.slice(0, 4)
	return pool.slice(0, 3)


func offer_perks() -> void:
	var choices := perk_choices()
	if choices.is_empty():
		return
	ticking = false
	perk_offered.emit(choices)


func take_perk(id: String, resume := true) -> void:
	perks[id] = perk(id) + 1
	run.perks += 1
	match id:
		"vest": player.add_shield()
		"parachute": perks["parachute_left"] = int(perks.get("parachute_left", 0)) + 1
	if resume:
		_slow = 0.9        # a gentle beat to find your feet again
		ticking = true
	hud_dirty.emit()


# --- Death and revival ------------------------------------------------------

func on_player_died(cause: String) -> void:
	over = true
	_cause = cause
	_over_t = 1.15
	run.score = score
	run.height = height
	hitstop(0.09)
	shake(16.0)
	fx.burst(player.position, Color.WHITE, 24)
	fx.ring(player.position, Color("ff4b55"), 150.0)
	Sfx.play("hurt")
	Haptics.heavy()


func revive() -> void:
	revives_used += 1
	over = false
	for list: Array in [bullets, shots]:
		for o: Node2D in list:
			o.dead = true
	for e in enemies:
		if on_screen(e.position):
			e.dead = true
	if not Device.demo:
		if _full_lava_active():
			_full_lava_y = cam_y + view_h * 0.5 + 420.0
	player.rescue(true)
	ticking = true


func revive_cost() -> int:
	return 60 + score


func reroll_cost() -> int:
	return 40 * int(pow(2, paid_rerolls))


func cause() -> String:
	return _cause


func summary() -> Dictionary:
	run.score = score
	run.height = height
	run.time = time
	return run
