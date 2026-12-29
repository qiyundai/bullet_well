class_name Player extends Node2D
## The blob. Movement numbers come from the prototype, scaled for a taller screen.

const SPEED := 345.0
const JUMP := -560.0
const HOLD_FORCE := 1300.0
const HOLD_TIME := 0.18
const JUMP_CUT := 2.2
const GRAVITY := 1250.0
const MAX_FALL := 1050.0
const FEET := 35.0
const HALF_W := 14.0
const COYOTE := 0.1
const BUFFER := 0.13
const PACK_W := 76.0

var game: Game
var vel := Vector2.ZERO
var floor_plat: Platform
var facing := 1.0
var alive := true
var shields := 0
var invuln := 0.0
var jet := 0.0
var jet_until := INF          # head start: fly until this y
var air_jumps := 0
var self_revives := 0
var char_id := "pip"

var _hold := 0.0
var _jumping := false
var _coyote := 0.0
var _buffer := 0.0
var _time := 0.0
var _foot_phase := 0.0
var _squash := Vector2.ONE
var _visual := Node2D.new()
var _body := Sprite2D.new()
var _shield := Sprite2D.new()
var _pack := Node2D.new()
var _flames: Array[Sprite2D] = []
var _smoke_t := 0.0
var foot_color := Color.WHITE
var _corpse_spin := 0.0
var _trail_colors: Array = []
var _trail: PackedVector2Array = []
var _trail_t := 0.0


func setup(g: Game) -> void:
	game = g
	char_id = "pip" if game.ranked() else Save.equipped("character").id
	foot_color = DB.find(DB.CHARACTERS, char_id).foot
	z_index = 6
	add_child(_visual)
	_visual.add_child(_pack)
	var tanks := Sprite2D.new()
	tanks.texture = DB.tex("fx/jetpack")
	tanks.scale = Vector2.ONE * (PACK_W / tanks.texture.get_width())
	for s: float in [-1.0, 1.0]:
		var f := Sprite2D.new()
		f.centered = false
		f.position = Vector2(s * PACK_W * 0.36, tanks.texture.get_height() * tanks.scale.y * 0.5 - 5.0)
		_pack.add_child(f)
		_flames.append(f)
	_pack.add_child(tanks)
	_pack.position = Vector2(0, 5)
	_pack.visible = false
	_body.texture = DB.tex("characters/" + char_id)
	_body.scale = Vector2.ONE * (66.0 / _body.texture.get_height())
	_visual.add_child(_body)
	var hat: String = Save.equipped("hat").id
	if hat != "none":
		var sprite := Sprite2D.new()
		sprite.texture = DB.tex("hats/" + hat)
		var s := 44.0 / sprite.texture.get_width()
		sprite.scale = Vector2(s, s)
		sprite.position.y = -24.0 - sprite.texture.get_height() * s * 0.38
		_visual.add_child(sprite)
	_trail_colors = Save.equipped("trail").colors
	_shield.texture = Art.ring()
	_shield.modulate = Color("7fd8ff")
	_shield.visible = false
	add_child(_shield)
	if not Device.demo:
		if char_id == "wraps":
			shields = 1
		if char_id == "stitch" and game.challenge.is_empty():
			self_revives = 1


func max_shields() -> int:
	return 1 + game.perk("vest")


func add_shield() -> void:
	shields = mini(shields + 1, max_shields())


func jump_scale() -> float:
	return (1.0 + 0.05 * game.perk("boots")) * (1.05 if char_id == "ribbert" else 1.0)


func top_speed() -> float:
	return SPEED * (1.0 + 0.08 * game.perk("boots")) * (1.12 if char_id == "tango" else 1.0)


func gravity() -> float:
	return GRAVITY * game.gravity_scale()


func max_air_jumps() -> int:
	if not Device.demo:
		if char_id == "rattles":
			return game.perk("spring") + 1
	return game.perk("spring")


func press_jump() -> void:
	_buffer = BUFFER


func tick(dt: float) -> void:
	_time += dt
	if not alive:
		vel.y += GRAVITY * dt
		position += vel * dt
		rotation += _corpse_spin * dt
		if position.x < Game.LEFT + 20.0 or position.x > Game.RIGHT - 20.0:
			vel.x = -vel.x * 0.6
			position.x = clampf(position.x, Game.LEFT + 20.0, Game.RIGHT - 20.0)
		return
	invuln = maxf(0.0, invuln - dt)
	_buffer -= dt
	_coyote -= dt
	var before := vel
	var ax := game.input_x
	if absf(ax) > 0.05:
		facing = signf(ax)

	var top := top_speed()
	var accel := 5200.0 if absf(ax) > 0.05 else 4200.0
	if game.thumb != null:
		accel /= maxf(game.thumb.delay(), 0.001)
	if not Device.demo:
		if floor_plat != null and floor_plat.kind == "ice":
			accel = 1000.0 if absf(ax) > 0.05 else 420.0
	vel.x = move_toward(vel.x, ax * top, accel * dt)

	if jet > 0.0 or position.y > jet_until:
		_tick_jet(dt)
	else:
		_tick_jump(dt)
		if floor_plat == null:
			vel.y = minf(vel.y + gravity() * dt, MAX_FALL)
			if not Device.demo:
				if char_id == "crumbs" and game.jump_held and vel.y > 130.0:
					vel.y = 130.0

	var prev_feet := position.y + FEET
	position += vel * dt
	position.x += game.wind * dt
	position.x = clampf(position.x, Game.LEFT + HALF_W, Game.RIGHT - HALF_W)
	_collide(prev_feet)
	game.gun.kick(vel - before)
	_animate(dt, ax)


func _tick_jet(dt: float) -> void:
	jet = maxf(0.0, jet - dt)
	if jet_until != INF:
		if position.y <= jet_until:
			jet_until = INF
			vel.y = -420.0
			return
	vel.y = move_toward(vel.y, -900.0, 5200.0 * dt)
	floor_plat = null
	invuln = maxf(invuln, 0.5)
	_smoke_t -= dt
	if _smoke_t <= 0.0:
		_smoke_t = 0.03
		for s: float in [-1.0, 1.0]:
			game.fx.smoke(position + Vector2(s * PACK_W * 0.36, 62), 20.0, Vector2(0, 120))
		game.fx.puff(position + Vector2(randf_range(-28, 28), 56), Color("ffb03c"), 1, 90.0)


func _tick_jump(dt: float) -> void:
	if floor_plat != null:
		_coyote = COYOTE
		air_jumps = max_air_jumps()
	if _buffer > 0.0 and (_coyote > 0.0 or air_jumps > 0):
		if _coyote <= 0.0:
			air_jumps -= 1
			game.fx.ring(position + Vector2(0, 34), Color.WHITE, 34.0)
		vel.y = JUMP * jump_scale()
		_buffer = 0.0
		_coyote = 0.0
		_hold = 0.0
		_jumping = true
		if floor_plat != null:
			floor_plat.on_leave()
		floor_plat = null
		_squash = Vector2(0.78, 1.24)
		Sfx.play("jump")
		game.fx.puff(position + Vector2(0, FEET), Color(1, 1, 1, 0.7), 4, 60.0)
	if _jumping:
		if game.jump_held and _hold < HOLD_TIME and vel.y < 0.0:
			vel.y -= HOLD_FORCE * jump_scale() * dt
			_hold += dt
		elif not game.jump_held:
			if vel.y < 0.0:
				vel.y /= JUMP_CUT
			_jumping = false
		if vel.y >= 0.0:
			_jumping = false


func _collide(prev_feet: float) -> void:
	var feet := position.y + FEET
	if floor_plat != null:
		if not floor_plat.solid or absf(position.x - floor_plat.position.x) > floor_plat.half + HALF_W - 2.0:
			floor_plat.on_leave()
			floor_plat = null
		else:
			position.x = clampf(position.x + floor_plat.carry, Game.LEFT + HALF_W, Game.RIGHT - HALF_W)
			position.y = floor_plat.position.y - FEET
			vel.y = 0.0
			return
	if vel.y < 0.0:
		return
	for p: Platform in game.platforms:
		if not p.solid or absf(position.x - p.position.x) > p.half + HALF_W - 2.0:
			continue
		if prev_feet <= p.position.y + 6.0 and feet >= p.position.y:
			_land(p)
			return


func _land(p: Platform) -> void:
	position.y = p.position.y - FEET
	_squash = Vector2(1.25, 0.76)
	_jumping = false
	var bounce := p.on_land()
	if bounce > 0.0:
		vel.y = -bounce
		air_jumps = max_air_jumps()
		_squash = Vector2(0.7, 1.35)
		game.run.springs += 1
		return
	floor_plat = p
	vel.y = 0.0
	Sfx.play("land", 0.35)


## Returns true when the hit landed (shield or death).
func hurt(from_dir: Vector2, cause: String) -> bool:
	if not alive or invuln > 0.0 or jet > 0.0 or jet_until != INF or game.over:
		return false
	if shields > 0:
		shields -= 1
		invuln = 1.3
		vel = Vector2(from_dir.x * 160.0, -380.0)
		floor_plat = null
		game.fx.ring(position, Color("7fd8ff"), 120.0)
		game.shake(9.0)
		Sfx.play("shield_break")
		Haptics.heavy()
		return true
	if not Device.demo:
		if self_revives > 0:
			self_revives -= 1
			game.fx.text(position + Vector2(0, -60), tr("STITCHED UP!"), Color("a5e07a"))
			rescue(false)
			return true
	alive = false
	_corpse_spin = randf_range(6.0, 11.0) * (1.0 if from_dir.x >= 0.0 else -1.0)
	vel = Vector2(from_dir.x * 260.0, -430.0)
	floor_plat = null
	game.on_player_died(cause)
	return true


func fell() -> void:
	if not alive or game.over:
		return
	var saved := false
	if game.perks.get("parachute_left", 0) > 0:
		game.perks.parachute_left -= 1
		saved = true
	elif shields > 0:
		shields -= 1
		saved = true
	if not Device.demo:
		if not saved and self_revives > 0:
			self_revives -= 1
			saved = true
	if saved:
		game.fx.text(position + Vector2(0, -60), tr("SAVED!"), Color("7fd8ff"))
		rescue(false)
	else:
		alive = false
		vel = Vector2(0, -300)
		_corpse_spin = 7.0
		var cause := "fall"
		if not Device.demo:
			if game._full_lava_active():
				cause = "lava"
		game.on_player_died(cause)


## Launch back into play.
func rescue(full: bool) -> void:
	alive = true
	rotation = 0.0
	position.x = clampf(position.x, Game.LEFT + 76.0, Game.RIGHT - 76.0)
	position.y = minf(position.y, game.cam_y + game.view_h * 0.3)
	vel = Vector2(0, -900)
	jet = 1.5 if full else 0.7
	invuln = 3.2 if full else 2.2
	floor_plat = null
	game.fx.ring(position, Color.WHITE, 160.0)
	Sfx.play("powerup")


func _animate(dt: float, ax: float) -> void:
	_trail_t += dt
	if not _trail_colors.is_empty() and _trail_t > 0.028:
		_trail_t = 0.0
		_trail.append(position + Vector2(0, 6))
		if _trail.size() > 14:
			_trail.remove_at(0)
	_squash = _squash.lerp(Vector2.ONE, 1.0 - exp(-12.0 * dt))
	var bob := sin(_time * TAU * 1.5) * 2.0
	_visual.scale = Vector2(facing * _squash.x, _squash.y)
	_body.position.y = bob
	_visual.rotation = lerpf(_visual.rotation, vel.x * 0.0003, 0.2)
	var moving := absf(ax) > 0.05 and floor_plat != null
	_foot_phase = _foot_phase + 14.0 * dt if moving else lerpf(_foot_phase, 0.0, 0.2)
	_visual.modulate.a = 0.45 if invuln > 0.0 and jet <= 0.0 and fmod(_time, 0.16) < 0.08 else 1.0
	_pack.visible = alive and (jet > 0.0 or position.y > jet_until)
	if _pack.visible:
		for f in _flames:
			f.texture = game.fx.flame_frame()
			f.scale = Vector2.ONE * (19.0 / f.texture.get_width()) * Vector2(1.0, randf_range(0.85, 1.2))
			f.offset.x = -f.texture.get_width() * 0.5
	_shield.visible = shields > 0
	if _shield.visible:
		_shield.scale = Vector2.ONE * (0.78 + 0.03 * sin(_time * 5.0) + 0.08 * (shields - 1))
	queue_redraw()


func _draw() -> void:
	var a := _visual.modulate.a
	var n := _trail.size()
	for i in n if alive else 0:
		var k := (i + 1.0) / n
		draw_circle(_trail[i] - position, 3.0 + 12.0 * k, Color(Color(_trail_colors[i % _trail_colors.size()]), 0.15 + 0.6 * k))
	for i in 2:
		var ph := _foot_phase + PI * i
		var p := Vector2((-11.0 if i == 0 else 12.0) + cos(ph) * 3.0, 31.0 + minf(0.0, sin(ph) * 5.0))
		if floor_plat == null:
			p.y += clampf(-vel.y * 0.012, -5.0, 5.0)
		draw_circle(p, 7.5, Color(0, 0, 0, a))
		draw_circle(p, 5.0, Color(foot_color, a))
