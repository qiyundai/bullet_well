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


func setup(g: Game, pos: Vector2, v: Vector2, k: String, grav: float, wait := 0.0) -> void:
	game = g
	position = pos
	vel = v
	kind = k
	gravity = grav
	delay = wait
	z_index = 5


func tick(dt: float) -> void:
	_t += dt
	queue_redraw()
	if delay > 0.0:
		delay -= dt
		return
	vel.y += gravity * dt
	position += vel * dt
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
	if kind == "ice":
		var d := vel.normalized()
		var n := d.orthogonal()
		for s: Array in [[Color.BLACK, 1.35], [Color.WHITE, 1.1], [c, 0.85]]:
			draw_colored_polygon(PackedVector2Array([d * 24 * s[1], n * 9 * s[1] - d * 12 * s[1], -n * 9 * s[1] - d * 12 * s[1]]), s[0])
		return
	draw_circle(Vector2.ZERO, radius + 4.0, Color.BLACK)
	draw_circle(Vector2.ZERO, radius + 1.0, Color.WHITE)
	draw_circle(Vector2.ZERO, radius - 1.5, c)
