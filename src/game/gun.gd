class_name Gun extends Node2D
## A weight on a loose arm. It lags behind movement, sags with gravity, kicks when fired.
## That is the whole trick of the game: you aim by moving.

const ARM := 28.0
const DRAG := 12.0
const KICK := 20.0

var game: Game
var data: Dictionary
var angle := PI * 0.5
var spin := 0.0
var timer := 1.6
var interval := 1.6
var _sprite := Sprite2D.new()
var _pulse := 0.0
var _flash := 0.0


func setup(g: Game, id: String) -> void:
	game = g
	data = DB.find(DB.GUNS, id)
	z_index = 7
	_sprite.texture = DB.tex("guns/" + id)
	var s := 46.0 / maxf(_sprite.texture.get_width(), _sprite.texture.get_height())
	_sprite.scale = Vector2(s, s)
	_sprite.position.x = 10.0
	add_child(_sprite)


## A change of player velocity throws the arm the other way.
func kick(dv: Vector2) -> void:
	spin = clampf(spin - dv.dot(_tangent()) / ARM * 0.9, -34.0, 34.0)


func _tangent() -> Vector2:
	return Vector2(-sin(angle), cos(angle))


func aim() -> Vector2:
	return Vector2.from_angle(angle)


func shot_interval() -> float:
	var base := 0.42 + 1.4 * exp(-0.0085 * game.score)
	var m: float = float(data.rate) * pow(1.15, game.perk("snail"))
	if not Device.demo:
		if game.player.char_id == "bolt":
			m *= 1.12
	if game.event == "overdrive":
		m *= 0.45
	return maxf(0.16, base * m)


func tick(dt: float, world_dt: float) -> void:
	var p := game.player
	var t := _tangent()
	var hand_v := p.vel + t * ARM * spin
	var acc := Vector2(0, p.gravity()) - hand_v * DRAG
	spin += acc.dot(t) / ARM * dt
	spin = clampf(spin, -34.0, 34.0)
	angle = wrapf(angle + spin * dt, -PI, PI)

	position = p.position + aim() * 34.0 + Vector2(0, 4)
	rotation = angle
	_sprite.flip_v = absf(angle) > PI * 0.5
	visible = p.alive
	interval = shot_interval()
	var firing := p.alive and p.jet <= 0.0 and p.jet_until == INF and game.event != "jam" and not game.over
	if firing:
		timer -= world_dt
		if timer <= 0.0:
			timer = interval
			_fire()
	_pulse = clampf(1.0 - timer / minf(0.3, interval), 0.0, 1.0) if firing else 0.0
	_flash = maxf(0.0, _flash - dt * 9.0)
	_sprite.modulate = Color(0.55, 0.55, 0.55) if game.event == "jam" else Color.WHITE.lerp(Color(1.8, 1.1, 0.8), _pulse)
	_sprite.position.x = 10.0 - _flash * 9.0
	queue_redraw()


func _fire() -> void:
	var id: String = data.id
	var count: int = int(data.get("count", 1)) + game.perk("twin")
	var spread: float = data.get("spread", 0.13)
	var speed: float = data.speed
	for i in count:
		var off := (i - (count - 1) * 0.5) * spread
		var b := Bullet.new()
		var sp := ""
		if not Device.demo:
			sp = data.get("special", "")
			if sp == "party":
				sp = ["", "wave", "return", "freeze", "gold", "wrap"][randi() % 6]
		b.setup(game, position + aim() * 20.0, Vector2.from_angle(angle + off) * speed, data, sp)
		game.add_bullet(b)
	# Recoil always climbs, like a real gun, so rapid fire sprays upward.
	var side := signf(cos(angle)) if absf(cos(angle)) > 0.12 else game.player.facing
	spin -= side * KICK * float(data.get("recoil", 1.0))
	_flash = 1.0
	Sfx.play("shoot_" + id if Sfx.has("shoot_" + id) else "shoot", 0.7)
	game.fx.flash(position + aim() * 34.0, angle)


func _draw() -> void:
	if game == null or not game.player.alive:
		return
	# Laser sight: brightens just before the shot.
	var c := Color(1, 0.35, 0.25, 0.18 + 0.7 * _pulse)
	for i in 6:
		draw_circle(Vector2(46.0 + i * 20.0, 0), 2.4 + _pulse, c)
	draw_circle(Vector2(-6, 0), 7.0, Color.BLACK)
	draw_circle(Vector2(-6, 0), 4.6, game.player.foot_color)
