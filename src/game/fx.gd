class_name FX extends Node2D
## Every particle, ring and floating label, drawn in one node to stay cheap on phones.

const MAX_PARTS := 420

var game: Game
var _parts: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _texts: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _font: Font = preload("res://assets/fonts/Frijole-Regular.ttf")


func _init() -> void:
	z_index = 20


func tick(dt: float) -> void:
	for list: Array[Dictionary] in [_parts, _rings, _texts, _flashes]:
		for i in range(list.size() - 1, -1, -1):
			var d := list[i]
			d.t += dt
			if d.t >= d.life:
				list.remove_at(i)
			elif d.has("v"):
				d.v.y += d.g * dt
				d.p += d.v * dt
	queue_redraw()


func clear() -> void:
	_parts.clear()
	_rings.clear()
	_texts.clear()


func _part(p: Vector2, v: Vector2, c: Color, r: float, life: float, g := 0.0) -> void:
	if _parts.size() < MAX_PARTS:
		_parts.append({"p": p, "v": v, "c": c, "r": r, "t": 0.0, "life": life, "g": g})


func puff(p: Vector2, c: Color, n := 6, speed := 110.0) -> void:
	for i in n:
		_part(p, Vector2.from_angle(randf() * TAU) * speed * randf_range(0.3, 1.0), c, randf_range(3, 8), randf_range(0.25, 0.5))


func burst(p: Vector2, c: Color, n := 16) -> void:
	for i in n:
		_part(p, Vector2.from_angle(randf() * TAU) * randf_range(120, 420), c if i % 3 else Color.WHITE, randf_range(4, 10), randf_range(0.35, 0.75), 900.0)


func sparks(p: Vector2, normal: Vector2, c: Color) -> void:
	for i in 5:
		_part(p, normal.rotated(randf_range(-1.1, 1.1)) * randf_range(120, 320), c, randf_range(2, 4.5), randf_range(0.15, 0.32), 400.0)


func debris(p: Vector2, half: float, c: Color) -> void:
	for i in 10:
		_part(p + Vector2(randf_range(-half, half), 0), Vector2(randf_range(-60, 60), randf_range(-140, 20)), c, randf_range(5, 11), 0.8, 1300.0)


func ring(p: Vector2, c: Color, radius: float) -> void:
	_rings.append({"p": p, "c": c, "r": radius, "t": 0.0, "life": 0.38})


func flash(p: Vector2, ang: float) -> void:
	_flashes.append({"p": p, "a": ang, "t": 0.0, "life": 0.07})


func text(p: Vector2, s: String, c := Color.WHITE, size := 26) -> void:
	if _texts.size() > 12:
		_texts.pop_front()
	p.x = clampf(p.x, 130.0, 590.0)
	_texts.append({"p": p, "s": s, "c": c, "size": size, "t": 0.0, "life": 0.9, "v": Vector2(0, -90), "g": 80.0})


func _draw() -> void:
	for d in _parts:
		var k: float = 1.0 - d.t / d.life
		draw_circle(d.p, d.r * k + 1.5, Color(0, 0, 0, d.c.a * 0.8))
		draw_circle(d.p, d.r * k, d.c)
	for d in _rings:
		var k: float = d.t / d.life
		draw_arc(d.p, d.r * (0.25 + 0.75 * ease(k, 0.4)), 0, TAU, 36, Color(d.c, 1.0 - k), 9.0 * (1.0 - k) + 1.0)
	for d in _flashes:
		var dir := Vector2.from_angle(d.a)
		draw_colored_polygon(PackedVector2Array([d.p - dir * 4 + dir.orthogonal() * 11, d.p + dir * 32, d.p - dir * 4 - dir.orthogonal() * 11]), Color("ffd23c"))
		draw_circle(d.p, 9, Color.WHITE)
	for d in _texts:
		var k: float = d.t / d.life
		var w := _font.get_string_size(d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.size).x
		var at: Vector2 = d.p - Vector2(w * 0.5, 0)
		var a := 1.0 - maxf(0.0, k - 0.6) / 0.4
		draw_string_outline(_font, at, d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.size, 10, Color(0, 0, 0, a))
		draw_string(_font, at, d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.size, Color(d.c, a))
