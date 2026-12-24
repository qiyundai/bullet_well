class_name Pickup extends Node2D

var game: Game
var kind := "coin"
var dead := false
var pulled := false
var _vel := Vector2.ZERO
var _t := 0.0
var _falls := false
var _y0 := 0.0
var _sprite := Sprite2D.new()
var _base := 1.0


func setup(g: Game, k: String, pos: Vector2, v := Vector2.ZERO) -> void:
	game = g
	kind = k
	position = pos
	_y0 = pos.y
	_vel = v
	_falls = v != Vector2.ZERO
	_t = pos.x * 0.01 + pos.y * 0.013
	z_index = 2
	_sprite.texture = DB.tex("shots/homing" if k == "charge" else "pickups/" + k)
	_base = (30.0 if k == "coin" else 38.0 if k == "gem" else 50.0) / maxf(_sprite.texture.get_width(), _sprite.texture.get_height())
	add_child(_sprite)
	if k == "charge":
		_sprite.rotation = -PI * 0.25
	if not is_coin():
		var glow := Sprite2D.new()
		glow.texture = Art.ring()
		glow.show_behind_parent = true
		glow.scale = Vector2.ONE * 0.62
		glow.modulate = Color("ff4b55") if k == "charge" else Color("ffe98a")
		add_child(glow)


func is_coin() -> bool:
	return kind == "coin" or kind == "gem"


func tick(dt: float) -> void:
	_t += dt
	_sprite.scale = Vector2(_base * (cos(_t * 4.0) if kind == "coin" else 1.0), _base * (1.0 + 0.05 * sin(_t * 5.0)))
	var p := game.player
	var d := p.position - position
	var reach := 34.0 if is_coin() else 44.0
	if is_coin():
		var pull := 60.0 + 26.0 * Save.upgrade_level("magnet") + (420.0 if game.powers.has("magnet") else 0.0)
		if p.alive and (pulled or d.length() < pull):
			pulled = true
			_vel = _vel.move_toward(d.normalized() * 1000.0, 5200.0 * dt)
			position += _vel * dt
		elif _falls:
			_vel.y = minf(_vel.y + 900.0 * dt, 420.0)
			position += _vel * dt
			position.x = clampf(position.x, Game.LEFT + 16.0, Game.RIGHT - 16.0)
	else:
		position.y = _y0 + sin(_t * 2.6) * 6.0
	if p.alive and d.length() < reach:
		dead = true
		game.collect(self)
	elif kind == "charge" and (game.boss == null or not game.boss.alive):
		dead = true
	elif position.y > game.cam_y + game.view_h * 0.5 + 160.0:
		dead = true
