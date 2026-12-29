class_name Enemy extends Node2D

const SIZE := {"crawler": 62.0, "spider": 60.0, "spitter": 64.0, "frog": 56.0}
const FULL_SIZE := {"bat": 66.0, "hedgehog": 54.0, "thwomp": 82.0, "saw": 74.0, "turret": 62.0, "slug": 58.0, "bomb": 58.0, "ghost": 66.0, "eye": 68.0, "jelly": 66.0}

var game: Game
var kind := "crawler"
var alive := true
var dead := false            # ready to be freed
var radius := 24.0
var vel := Vector2.ZERO
var plat: Platform
var side := -1.0
var _full_frozen := 0.0
var state := 0
var t := 0.0
var cool := 0.0
var _sprite := Sprite2D.new()
var _base_scale := 1.0
var _anchor := Vector2.ZERO
var _frames: Array[Texture2D] = []
var _behavior: Callable


static func is_placed(k: String) -> bool:
	if not Device.demo:
		if k in ["slug", "bomb", "turret", "saw", "thwomp"]:
			return true
	return k in ["spitter", "frog"]


func setup(g: Game, k: String, pos: Vector2, on: Platform = null, s := 0.0) -> void:
	game = g
	kind = k
	position = pos
	plat = on
	side = s if s != 0.0 else (-1.0 if randf() < 0.5 else 1.0)
	z_index = 4
	_anchor = pos
	var width: float = SIZE.get(k, 0.0)
	var animated := k == "crawler"
	if k in SIZE:
		_behavior = Callable(self, "_tick_" + k)
	if not Device.demo:
		if k in FULL_SIZE:
			width = FULL_SIZE[k]
			animated = k == "bat"
			_behavior = Callable(self, "_full_tick_" + k)
			_full_setup()
	radius = width * 0.38
	t = randf() * 2.0
	if animated:
		_frames = [DB.tex("enemies/%s_a" % k), DB.tex("enemies/%s_b" % k)]
	else:
		_frames = [DB.tex("enemies/" + k)]
	_sprite.texture = _frames[0]
	_base_scale = width / maxf(_frames[0].get_width(), _frames[0].get_height())
	_sprite.scale = Vector2.ONE * _base_scale
	add_child(_sprite)
	match k:
		"crawler":
			position.x = Game.LEFT + 20.0 if side < 0 else Game.RIGHT - 20.0
			_sprite.rotation = -PI * 0.5
			_sprite.flip_v = side < 0
		"spitter":
			cool = 1.0


func _full_setup() -> void:
	match kind:
		"bat":
			position.x = Game.LEFT + 20.0 if side < 0 else Game.RIGHT - 20.0
			vel.x = -side * 170.0
		"hedgehog":
			vel.x = side * 130.0
		"turret":
			position.x = Game.LEFT + 26.0 if side < 0 else Game.RIGHT - 26.0
			_sprite.flip_h = side > 0
			cool = 1.2
		"bomb":
			cool = 1.0
		"eye":
			cool = 1.6
		"saw":
			vel.x = side * 190.0


func shootable() -> bool:
	if not Device.demo:
		if kind == "saw":
			return false
	return alive and not (kind == "crawler" and state == 1)


func tick(dt: float) -> void:
	if not alive:
		vel.y += 1500.0 * dt
		position += vel * dt
		rotation += 9.0 * dt * side
		dead = position.y > game.cam_y + game.view_h * 0.5 + 120.0
		return
	if not Device.demo:
		if _full_frozen > 0.0:
			_full_frozen -= dt
			dt *= 0.3
			_sprite.modulate = Color(0.6, 0.85, 1.4)
		else:
			_sprite.modulate = Color.WHITE
	dt *= game.enemy_speed
	t += dt
	cool -= dt
	if _frames.size() > 1:
		_sprite.texture = _frames[int(t * 7.0) % 2]
	_behavior.call(dt)
	if position.y > game.cam_y + game.view_h * 0.5 + (260.0 if kind != "crawler" else 520.0):
		dead = true
	_touch()


func _touch() -> void:
	var p := game.player
	if not p.alive or p.jet > 0.0:
		return
	var q := Vector2(p.position.x, clampf(position.y, p.position.y - 16.0, p.position.y + 22.0))
	if q.distance_to(position) > radius + 11.0:
		return
	var stomper := game.perk("anvil") > 0
	if not Device.demo:
		stomper = kind != "saw" and (stomper or p.char_id == "boulder")
	if stomper and p.vel.y > 60.0 and p.position.y + 20.0 < position.y:
		p.vel.y = -620.0
		p.invuln = maxf(p.invuln, 0.25)
		game.kill_enemy(self, 0, 0, "stomp")
		return
	if not Device.demo:
		if kind == "bomb":
			_full_explode()
			return
	var dir := (p.position - position).normalized()
	p.hurt(dir if dir != Vector2.ZERO else Vector2.UP, kind)


func die(dir: Vector2) -> void:
	if not alive:
		return
	alive = false
	if not Device.demo:
		if kind == "bomb":
			_full_explode()
			return
	vel = Vector2(dir.x * 160.0, -320.0)
	z_index = 8


# --- Behaviours -------------------------------------------------------------

func _tick_crawler(dt: float) -> void:
	if state == 0:
		var speed := 170.0 + 190.0 * (1.0 - exp(-0.004 * game.score))
		position.y -= speed * dt
		_sprite.offset.x = sin(t * 18.0) * 6.0
		if position.y <= game.player.position.y and game.player.alive:
			state = 1
			_sprite.rotation = 0.0
			_sprite.flip_v = false
			var time := 0.52
			var d := game.player.position - position
			vel = Vector2(d.x / time, (d.y - 0.5 * 1250.0 * time * time) / time)
			_sprite.flip_h = d.x < 0.0
			Sfx.play("lunge", 0.5)
		elif position.y < game.cam_y - game.view_h * 0.5 - 200.0:
			dead = true
	else:
		vel.y += 1250.0 * dt
		position += vel * dt
		_sprite.rotation = vel.y * 0.0006 * (-1.0 if _sprite.flip_h else 1.0)


func _full_tick_bat(dt: float) -> void:
	position.x += vel.x * dt
	position.y = _anchor.y + sin(t * 3.2) * 46.0
	_anchor.y += (clampf(game.player.position.y - 60.0 - _anchor.y, -1.0, 1.0)) * 46.0 * dt
	if (position.x < Game.LEFT + 26.0 and vel.x < 0) or (position.x > Game.RIGHT - 26.0 and vel.x > 0):
		vel.x = -vel.x
		state += 1
		if state > 5:
			dead = true
			game.fx.puff(position, Color(0.3, 0.2, 0.4), 5)


func _tick_spider(dt: float) -> void:
	# Drops on a thread, dangles, climbs away.
	match state:
		0:
			position.y += 330.0 * dt
			if position.y > game.cam_y - 40.0 + sin(_anchor.x) * 160.0:
				state = 1
				cool = 2.6
		1:
			position.y += sin(t * 5.0) * 36.0 * dt
			position.x = _anchor.x + sin(t * 1.7) * 26.0
			if cool <= 0.0:
				state = 2
		2:
			position.y -= 260.0 * dt
			dead = position.y < game.cam_y - game.view_h * 0.5 - 120.0
	queue_redraw()


func _stick_to_ledge(h: float, dt: float) -> bool:
	if plat == null or not is_instance_valid(plat) or plat.dead:
		plat = null
		vel.y += 1200.0 * dt
		position.y += vel.y * dt
		return false
	position = Vector2(plat.position.x + _anchor.x, plat.position.y - h)
	return true


func _tick_spitter(dt: float) -> void:
	_anchor.x = 0.0
	_stick_to_ledge(28.0, dt)
	var wind := clampf(1.0 - cool / 0.5, 0.0, 1.0) if cool > 0.0 else 0.0
	_sprite.scale = Vector2(_base_scale * (1.0 + 0.2 * wind), _base_scale * (1.0 - 0.15 * wind))
	if cool <= 0.0:
		cool = 2.6
		if game.on_screen(position):
			var d := game.player.position - position
			var time := clampf(d.length() / 330.0, 0.7, 1.4)
			game.enemy_shot(position + Vector2(0, -14), Vector2(d.x / time, (d.y - 0.5 * 700.0 * time * time) / time), "spore", 700.0)


func _tick_frog(dt: float) -> void:
	if state == 0:
		_anchor.x = 0.0
		if not _stick_to_ledge(23.0, dt):
			state = 1
			return
		_sprite.flip_h = game.player.position.x < position.x
		_sprite.scale.y = _base_scale * (0.8 if cool < 0.25 else 1.0)
		if cool <= 0.0 and game.on_screen(position):
			var best: Platform = null
			for p: Platform in game.platforms:
				if p != plat and p.solid and p.position.distance_to(position) < 300.0 and p.kind != "ground":
					if best == null or p.position.distance_to(game.player.position) < best.position.distance_to(game.player.position):
						best = p
			cool = 1.9
			if best != null:
				var time := 0.62
				var d := best.position + Vector2(0, -24) - position
				vel = Vector2(d.x / time, (d.y - 0.5 * 1250.0 * time * time) / time)
				plat = best
				state = 1
				cool = time
	else:
		vel.y += 1250.0 * dt
		position += vel * dt
		if cool <= 0.0 and plat != null:
			state = 0
			cool = 1.7


func _full_tick_hedgehog(dt: float) -> void:
	vel.y = minf(vel.y + 900.0 * dt, 560.0)
	var prev := position.y + 22.0
	position += vel * dt
	_sprite.rotation += vel.x * 0.045 * dt
	if position.x < Game.LEFT + 24.0 or position.x > Game.RIGHT - 24.0:
		vel.x = -vel.x
		position.x = clampf(position.x, Game.LEFT + 24.0, Game.RIGHT - 24.0)
	for p: Platform in game.platforms:
		if p.solid and absf(position.x - p.position.x) < p.half + 8.0 and prev <= p.position.y + 4.0 and position.y + 22.0 >= p.position.y and vel.y > 0:
			position.y = p.position.y - 22.0
			vel.y = -170.0 if vel.y > 260.0 else 0.0


func _full_tick_thwomp(dt: float) -> void:
	match state:
		0:
			_sprite.offset = Vector2.ZERO
			var p := game.player.position
			if game.on_screen(position) and absf(p.x - position.x) < 58.0 and p.y > position.y:
				state = 1
				cool = 0.42
		1:
			_sprite.offset = Vector2(randf_range(-9, 9), randf_range(-9, 9))
			if cool <= 0.0:
				state = 2
				Sfx.play("lunge", 0.6)
		2:
			vel.y = minf(vel.y + 2600.0 * dt, 900.0)
			position.y += vel.y * dt


func _full_tick_saw(dt: float) -> void:
	position.x += vel.x * dt
	_sprite.rotation += 11.0 * dt
	if (position.x < Game.LEFT + 30.0 and vel.x < 0) or (position.x > Game.RIGHT - 30.0 and vel.x > 0):
		vel.x = -vel.x
	queue_redraw()


func _full_tick_turret(_dt: float) -> void:
	var near := absf(game.player.position.y - position.y) < 220.0
	if not near:
		cool = maxf(cool, 0.7)
	_sprite.offset.x = randf_range(-6, 6) if near and cool < 0.45 else 0.0
	if cool <= 0.0:
		cool = 2.1
		game.enemy_shot(position + Vector2(-side * 30.0, -4), Vector2(-side * 330.0, 0), "pellet", 0.0)
		Sfx.play("shoot", 0.4)


func _full_tick_slug(dt: float) -> void:
	if plat != null and is_instance_valid(plat):
		_anchor.x = sin(t * 1.3) * maxf(0.0, plat.half - 16.0)
		_sprite.flip_h = cos(t * 1.3) < 0.0
	_stick_to_ledge(20.0, dt)


func _full_tick_bomb(dt: float) -> void:
	_anchor.x = 0.0
	_stick_to_ledge(26.0, dt)
	if state == 0:
		if game.player.alive and game.player.position.distance_to(position) < 120.0:
			state = 1
			cool = 0.85
			Sfx.play("crack")
	else:
		var k := 1.0 + 0.16 * absf(sin(t * 22.0))
		_sprite.scale = Vector2.ONE * _base_scale * k
		_sprite.modulate = Color(2.0, 1.2, 1.0) if fmod(t, 0.16) < 0.08 else Color.WHITE
		if cool <= 0.0:
			_full_explode()
	queue_redraw()


func _full_explode() -> void:
	alive = false
	dead = true
	game.explode(position, 125.0, true, 0)


func _full_tick_ghost(dt: float) -> void:
	# Shy: only moves while you face away from it.
	var d := game.player.position - position
	var watched := signf(-d.x) == game.player.facing
	_sprite.modulate = Color(1, 1, 1, 0.45 if watched else 1.0)
	_sprite.flip_h = d.x < 0.0
	if not watched:
		position += d.normalized() * 135.0 * dt
	position.y += sin(t * 4.0) * 16.0 * dt
	if t > 16.0:
		dead = true
		game.fx.puff(position, Color(0.7, 1, 0.95, 0.6), 8)


func _full_tick_eye(dt: float) -> void:
	var want := Vector2(Game.LEFT + 86.0 if side < 0 else Game.RIGHT - 86.0, game.cam_y - game.view_h * 0.24)
	position = position.lerp(want + Vector2(sin(t) * 40.0, cos(t * 1.4) * 34.0), 1.0 - exp(-1.6 * dt))
	_sprite.rotation = sin(t * 2.0) * 0.12
	if cool < 0.5 and cool > 0.0:
		_sprite.scale = Vector2.ONE * _base_scale * (1.0 + 0.25 * (0.5 - cool))
	if cool <= 0.0:
		cool = 3.1
		_sprite.scale = Vector2.ONE * _base_scale
		state += 1
		if game.on_screen(position):
			var a := (game.player.position - position).angle()
			for i in 3:
				game.enemy_shot(position, Vector2.from_angle(a + (i - 1) * 0.3) * 270.0, "void", 0.0)
	if state > 5:
		dead = true
		game.fx.puff(position, Color(0.4, 0.2, 0.7), 8)


func _full_tick_jelly(dt: float) -> void:
	position.y += (52.0 + maxf(0.0, sin(t * 3.0)) * 120.0) * dt
	position.x = _anchor.x + sin(t * 1.1) * 110.0
	position.x = clampf(position.x, Game.LEFT + 34.0, Game.RIGHT - 34.0)
	_sprite.scale = Vector2(_base_scale * (1.0 - 0.1 * sin(t * 3.0)), _base_scale * (1.0 + 0.14 * sin(t * 3.0)))


func _draw() -> void:
	if not alive:
		return
	if kind == "spider":
		draw_line(Vector2(0, -20), Vector2(0, game.cam_y - game.view_h * 0.5 - 100.0 - position.y), Color(1, 1, 1, 0.6), 2.5)
	if not Device.demo:
		_full_draw()


func _full_draw() -> void:
	if kind == "saw":
		var l := Game.LEFT + 24.0 - position.x
		var r := Game.RIGHT - 24.0 - position.x
		draw_line(Vector2(l, 0), Vector2(r, 0), Color(0, 0, 0, 0.55), 7.0)
		draw_dashed_line(Vector2(l, 0), Vector2(r, 0), Color(1, 0.85, 0.5, 0.65), 3.0, 12.0)
	elif kind == "bomb" and state == 1:
		draw_arc(Vector2.ZERO, 125.0, 0, TAU, 40, Color(1, 0.3, 0.1, 0.55), 4.0)
