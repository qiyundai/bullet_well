class_name Bullet extends Node2D

const FORGIVE := 0.3
## Shots whose look comes from what they do, so the party popper can borrow them.
const ART := {"seek": "homing", "wave": "zapper", "return": "boomerang", "freeze": "freeze", "gold": "golden",
	"wrap": "cosmic", "rocket": "rocket", "stick": "crossbow", "rail": "rail", "flame": "flame"}
const SPINS := {"boomerang": 17.0, "ball": 7.0, "shotgun": 9.0, "zapper": 11.0, "cosmic": 0.0, "bubble": 0.0}
## Drawn height compared with a plain ball of the same hit size.
const BULK := {"homing": 1.35, "rocket": 1.15, "rail": 0.8, "crossbow": 1.05, "minigun": 1.0, "boomerang": 1.25, "zapper": 1.35,
	"cosmic": 1.4, "flame": 1.25}

var game: Game
var vel := Vector2.ZERO
var radius := 7.0
var bounces := 0
var max_bounces := 4
var life := 14.0
var age := 0.0
var pierce := 0
var bonus := 0
var special := ""
var dead := false
var catching := false
var _near_min := INF
var _near_done := false
var _trail: PackedVector2Array = []
var _hit: Array = []
var _color := Color("ff8a2a")
var _art := "blaster"
var _tex: Texture2D
var _gray: Texture2D
var _smoke_t := 0.0


func setup(g: Game, pos: Vector2, v: Vector2, data: Dictionary, sp: String) -> void:
	game = g
	position = pos
	vel = v
	special = sp
	z_index = 5
	radius = 7.0 * float(data.get("size", 1.0))
	pierce = int(data.get("pierce", 0))
	bonus = int(data.get("bonus", 0))
	life = float(data.get("life", 14.0))
	max_bounces = 0 if int(data.bounces) <= -50 and sp != "wrap" and sp != "wave" and sp != "gold" and sp != "freeze" \
		else clampi(4 + int(game.score / 90.0) + int(data.bounces), 1, 16)
	match sp:
		"freeze": _color = Color("8fe0ff")
		"gold": _color = Color("ffd23c")
		"wave": _color = Color("ffe94a")
		"return": _color = Color("b07aff")
		"wrap": _color = Color("d05aff")
		"rail": _color = Color("7ffcff")
		"flame": _color = Color("ff6a1f")
		"seek": _color = Color("ff4b55")
	match String(data.id):
		"bubble": _color = Color("ff9ad5")
		"ball": _color = Color("6fe04a")
		"revolver": _color = Color("7db4ff")
		"minigun": _color = Color("ffd23c")
	_art = ART.get(sp, "blaster" if data.id == "party" else String(data.id))
	_tex = DB.tex("shots/" + _art)
	_gray = DB.tex("shots/safe/" + _art)


func harmless() -> bool:
	if catching or special == "seek" or game.powers.has("ghostbullet"):
		return true
	if game.player.char_id == "boo" and bounces == 0 and special != "wrap":
		return true
	return age < FORGIVE + 0.35 * game.perk("phase")


func tick(dt: float) -> void:
	age += dt
	life -= dt
	if life <= 0.0:
		_expire()
		return
	if special == "wave":
		position += vel.orthogonal().normalized() * cos(age * 13.0) * 190.0 * dt
	if special == "return" and age > 0.55:
		catching = age > 0.75
		vel = vel.move_toward((game.player.position - position).normalized() * 640.0, 2600.0 * dt)
		if age > 5.0:
			life = 0.0
	if special == "seek":
		_seek(dt)
	elif game.perk("eye") > 0 and not catching:
		_steer(dt)
	if special == "seek" or special == "rocket":
		_smoke_t -= dt
		if _smoke_t <= 0.0:
			_smoke_t = 0.045
			game.fx.smoke(position - vel.normalized() * 26.0, 17.0, -vel * 0.06)
	_trail.append(position)
	if _trail.size() > 9:
		_trail.remove_at(0)
	position += vel * dt
	_walls()
	if dead:
		return
	if special == "seek":
		queue_redraw()
		return
	_metal()
	if absf(position.y - game.cam_y) > game.view_h * 0.5 + 420.0:
		dead = true
		return
	_hit_enemies()
	if not dead:
		_hit_player()
	queue_redraw()


## Boss charges home in on the boss and ignore everything else.
func _seek(dt: float) -> void:
	if game.boss == null or not game.boss.alive:
		dead = true
		return
	var want := (game.boss.position - position).normalized() * 900.0
	vel = vel.move_toward(want, 2600.0 * dt)
	if game.boss.position.distance_to(position) < game.boss.radius and game.boss._hurt <= 0.0:
		dead = true
		game.fx.blast(position, 62.0)
		Sfx.play("explode", 0.6)
		game.boss.damage(1)


func _steer(dt: float) -> void:
	var best: Node2D = null
	var bd := 240.0
	for e: Enemy in game.enemies:
		if e.alive and e.shootable() and not e in _hit:
			var d := e.position.distance_to(position)
			if d < bd:
				bd = d
				best = e
	if best != null:
		var want := (best.position - position).angle()
		vel = Vector2.from_angle(rotate_toward(vel.angle(), want, 2.4 * game.perk("eye") * dt)) * vel.length()


func _walls() -> void:
	var lo := Game.LEFT + radius
	var hi := Game.RIGHT - radius
	if position.x >= lo and position.x <= hi:
		return
	var left := position.x < lo
	if special == "return" and catching:
		position.x = clampf(position.x, lo, hi)
		return
	if special == "wrap":
		position.x = hi if left else lo
		_trail.clear()
		bounces += 1
		game.fx.puff(position, _color, 4, 80.0)
		dead = bounces > max_bounces
		return
	position.x = lo if left else hi
	game.fx.sparks(position, Vector2(1 if left else -1, 0), _color)
	match special:
		"stick":
			game.add_bolt(Vector2(position.x, position.y), left)
			dead = true
			return
		"rocket":
			_expire()
			return
	bounces += 1
	if bounces > max_bounces:
		dead = true
		return
	vel.x = -vel.x
	Sfx.play("ricochet", 0.28)


## Brass ledges are solid to bullets.
func _metal() -> void:
	for p: Platform in game.platforms:
		if p.kind != "metal" or not p.solid:
			continue
		var c := p.position + Vector2(0, 11)
		var d := position - c
		if absf(d.x) < p.half + radius and absf(d.y) < 11.0 + radius and d.y * vel.y < 0.0:
			if special == "rail" or special == "return":
				return
			vel.y = -vel.y
			position.y = c.y + signf(d.y) * (11.0 + radius)
			bounces += 1
			game.fx.sparks(position, Vector2(0, signf(d.y)), _color)
			Sfx.play("ricochet", 0.28)
			if special == "rocket" or bounces > max_bounces:
				_expire()
			return


func _hit_enemies() -> void:
	for e: Enemy in game.enemies:
		if e.alive and not e in _hit and e.position.distance_to(position) < e.radius + radius:
			if e.kind == "saw":
				vel = vel.bounce((position - e.position).normalized())
				bounces += 1
				game.fx.sparks(position, vel.normalized(), _color)
				return
			if not e.shootable():
				continue
			_hit.append(e)
			game.kill_enemy(e, bounces, bonus, special)
			_impact()
			if dead:
				return
	if game.boss != null and game.boss.alive and not game.boss in _hit and game.boss.position.distance_to(position) < game.boss.radius + radius:
		_hit.append(game.boss)
		game.boss.damage(1 + (1 if special == "rocket" else 0))
		_impact()


func _impact() -> void:
	if special == "rocket":
		_expire()
	elif pierce > 0:
		pierce -= 1
	elif special != "return":
		dead = true


func _hit_player() -> void:
	var p := game.player
	if not p.alive:
		return
	# Distance to the blob's spine.
	var q := Vector2(p.position.x, clampf(position.y, p.position.y - 18.0, p.position.y + 22.0))
	var d := position.distance_to(q)
	if special == "return" and age > 0.75 and d < 40.0:
		dead = true
		game.add_points(1, p.position + Vector2(0, -50), "CATCH")
		Sfx.play("coin")
		return
	if harmless():
		return
	if d < 13.0 + radius * 0.75:
		if p.hurt(vel.normalized(), "bullet"):
			dead = true
			if special == "rocket":
				_expire()
		return
	if _near_done:
		return
	if d < 52.0 + radius:
		_near_min = minf(_near_min, d)
	if _near_min < INF and d > _near_min + 14.0:
		_near_done = true
		if p.invuln <= 0.0:
			game.close_call(position)


func _expire() -> void:
	dead = true
	if special == "rocket":
		game.explode(position, 105.0, true, bonus)
	elif special == "flame":
		game.fx.puff(position, Color(0.4, 0.4, 0.4, 0.5), 3, 40.0)


func _draw() -> void:
	var safe := harmless() and special != "seek"
	var c := Color(0.75, 0.75, 0.75) if safe else _color
	var n := _trail.size()
	if _art != "bubble":
		for i in n - 1:
			var k := (i + 1.0) / n
			draw_line(_trail[i] - position, _trail[i + 1] - position, Color(c, 0.06 + 0.42 * k), radius * (0.35 + 1.0 * k))
	var r := radius
	var tint := Color(1, 1, 1, 0.72 if safe else 1.0)
	if special == "flame":
		r *= 0.6 + age
		var burnt := clampf((age - 0.25) * 2.6, 0.0, 1.0)
		tint = Color(1.0 - 0.55 * burnt, 1.0 - 0.6 * burnt, 1.0 - 0.6 * burnt, 1.0 - 0.45 * burnt)
	var tex := _gray if safe else _tex
	var h := 2.0 * (r + 3.5) * float(BULK.get(_art, 1.0))
	var size := Vector2(h * tex.get_width() / tex.get_height(), h)
	if SPINS.has(_art):
		if _art == "bubble":
			size *= Vector2(1.0 + 0.07 * sin(age * 9.0), 1.0 - 0.07 * sin(age * 9.0))
		draw_set_transform(Vector2.ZERO, age * float(SPINS[_art]) * (-1.0 if vel.x < 0.0 else 1.0))
		draw_texture_rect(tex, Rect2(-size * 0.5, size), false, tint)
		return
	# The nose sits on the hit circle and the tail hangs behind it, so near misses are honest.
	var a := vel.angle()
	draw_set_transform(Vector2.ZERO, a, Vector2(1.0, -1.0 if absf(a) > PI * 0.5 else 1.0))
	var tail := r + 5.0 - size.x
	if special == "seek" or special == "rocket":
		var f := game.fx.flame_frame()
		var fs := Vector2(h * 0.62, h * 0.62 * f.get_height() / f.get_width())
		draw_set_transform(Vector2.ZERO, a + PI * 0.5)
		draw_texture_rect(f, Rect2(Vector2(-fs.x * 0.5, -tail - h * 0.12), fs), false, Color(1, 1, 1, tint.a))
		draw_set_transform(Vector2.ZERO, a, Vector2(1.0, -1.0 if absf(a) > PI * 0.5 else 1.0))
	draw_texture_rect(tex, Rect2(Vector2(tail, -size.y * 0.5), size), false, tint)
