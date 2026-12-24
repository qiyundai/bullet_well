class_name EnemyShot extends Node2D

const COLORS := {"spore": Color("8be04a"), "pellet": Color("ffd23c"), "void": Color("c05aff"), "fire": Color("ff5a1f"), "ice": Color("a8e4ff"), "crawl": Color("ff4b55")}

var game: Game
var vel := Vector2.ZERO
var kind := "spore"
var gravity := 0.0
var radius := 9.0
var dead := false
var delay := 0.0       # shows a warning line first
var _t := 0.0
var _tex: Texture2D


func setup(g: Game, pos: Vector2, v: Vector2, k: String, grav: float, wait := 0.0) -> void:
	game = g
	position = pos
	vel = v
	kind = k
	gravity = grav
	delay = wait
	z_index = 5
	_tex = DB.tex("shots/enemy_" + k)


func tick(dt: float) -> void:
	if dead:
		return
	_t += dt
	queue_redraw()
	if delay > 0.0:
		delay -= dt
		return
	vel.y += gravity * dt
	position += vel * dt
	if kind == "fire" and randf() < 14.0 * dt:
		game.fx.puff(position, Color("ffb03c"), 1, 40.0)
	dead = position.x < Game.LEFT or position.x > Game.RIGHT or absf(position.y - game.cam_y) > game.view_h * 0.5 + 220.0
	if dead:
		if position.x < Game.LEFT or position.x > Game.RIGHT:
			game.fx.puff(position, COLORS[kind], 3, 70.0)
		return
	var p := game.player
	var q := Vector2(p.position.x, clampf(position.y, p.position.y - 18.0, p.position.y + 22.0))
	if p.alive and q.distance_to(position) < radius + 11.0 and p.hurt(vel.normalized(), kind):
		dead = true


func _draw() -> void:
	var c: Color = COLORS[kind]
	if delay > 0.0:
		var a := 0.25 + 0.35 * absf(sin(_t * 16.0))
		draw_dashed_line(Vector2.ZERO, vel.normalized() * 1500.0, Color(c, a), 5.0, 18.0)
		return
	var h := 2.0 * (radius + 5.0)
	var size := Vector2(h * _tex.get_width() / _tex.get_height(), h)
	if kind == "fire" or kind == "ice":
		var a := vel.angle()
		draw_set_transform(Vector2.ZERO, a, Vector2(1.0, -1.0 if absf(a) > PI * 0.5 else 1.0))
		draw_texture_rect(_tex, Rect2(Vector2(radius + 6.0 - size.x, -h * 0.5), size), false)
		return
	# Faces rock from side to side, plain shapes spin.
	var turn := sin(_t * 9.0) * 0.35 if kind == "spore" or kind == "crawl" else _t * 7.0 * (-1.0 if vel.x < 0.0 else 1.0)
	draw_set_transform(Vector2.ZERO, turn)
	draw_texture_rect(_tex, Rect2(-size * 0.5, size), false)
