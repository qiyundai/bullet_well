class_name FX extends Node2D
## Every particle, ring and floating label, drawn in one node to stay cheap on phones.

const MAX_PARTS := 420
const MAX_SMOKE := 60

var game: Game
var _parts: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _texts: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _smoke: Array[Dictionary] = []
var _blasts: Array[Dictionary] = []
var _blast_tex: Array[Texture2D] = []
var _smoke_tex: Array[Texture2D] = []
var _flame_tex: Array[Texture2D] = []
var _flash_tex: Texture2D
var _clock := 0.0
var _font: Font = Kit.HEAD if Languages.current == "en" else Languages.font(Languages.current)


func _init() -> void:
	z_index = 20
	for i in 6:
		_blast_tex.append(DB.tex("fx/blast_%d" % i))
	for i in 3:
		_smoke_tex.append(DB.tex("fx/smoke_%d" % i))
		_flame_tex.append(DB.tex("fx/flame_%d" % i))
	_flash_tex = DB.tex("fx/flash")


func tick(dt: float) -> void:
	_clock += dt
	for list: Array[Dictionary] in [_parts, _rings, _texts, _flashes, _smoke, _blasts]:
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
	_flashes.clear()
	_smoke.clear()
	_blasts.clear()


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


## A painted fireball about as wide as the area it covers.
func blast(p: Vector2, radius: float) -> void:
	if _blasts.size() > 11:
		_blasts.pop_front()
	_blasts.append({"p": p, "r": radius, "a": randf() * TAU, "t": 0.0, "life": 0.42})
	for i in 7:
		_part(p, Vector2.from_angle(randf() * TAU) * randf_range(160, 460), Color("ffb03c"), randf_range(3, 7), randf_range(0.3, 0.6), 700.0)


func smoke(p: Vector2, r: float, v := Vector2.ZERO) -> void:
	if _smoke.size() < MAX_SMOKE:
		_smoke.append({"p": p, "v": v + Vector2(randf_range(-14, 14), randf_range(-14, 14)), "g": -40.0, "r": r * randf_range(0.8, 1.2), "a": randf() * TAU,
			"t": 0.0, "life": randf_range(0.35, 0.55)})


## Which exhaust picture to show right now.
func flame_frame() -> Texture2D:
	return _flame_tex[int(_clock * 18.0) % 3]


func ring(p: Vector2, c: Color, radius: float) -> void:
	_rings.append({"p": p, "c": c, "r": radius, "t": 0.0, "life": 0.38})


func flash(p: Vector2, ang: float) -> void:
	_flashes.append({"p": p, "a": ang, "t": 0.0, "life": 0.07})


func text(p: Vector2, s: String, c := Color.WHITE, size := 26) -> void:
	if _texts.size() > 12:
		_texts.pop_front()
	# Keep the whole label between the walls, however wide the well is.
	var half := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5 + 12.0
	p.x = clampf(p.x, Game.LEFT + half, maxf(Game.LEFT + half, Game.RIGHT - half))
	_texts.append({"p": p, "s": s, "c": c, "size": size, "t": 0.0, "life": 0.9, "v": Vector2(0, -90), "g": 80.0})


func _sprite(tex: Texture2D, p: Vector2, width: float, angle: float, tint: Color) -> void:
	var size := Vector2(width, width * tex.get_height() / tex.get_width())
	draw_set_transform(p, angle)
	draw_texture_rect(tex, Rect2(-size * 0.5, size), false, tint)


func _draw() -> void:
	for d in _smoke:
		var k: float = d.t / d.life
		_sprite(_smoke_tex[mini(int(k * 3.0), 2)], d.p, d.r * (0.8 + 1.1 * k), d.a, Color(1, 1, 1, 0.75 * (1.0 - k)))
	for d in _blasts:
		var k: float = d.t / d.life
		_sprite(_blast_tex[mini(int(k * 6.0), 5)], d.p, d.r * 2.25, d.a, Color(1, 1, 1, 1.0 - maxf(0.0, k - 0.6) * 1.8))
	for d in _flashes:
		_sprite(_flash_tex, d.p + Vector2.from_angle(d.a) * 12.0, 46.0, d.a, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	for d in _parts:
		var k: float = 1.0 - d.t / d.life
		draw_circle(d.p, d.r * k + 1.5, Color(0, 0, 0, d.c.a * 0.8))
		draw_circle(d.p, d.r * k, d.c)
	for d in _rings:
		var k: float = d.t / d.life
		draw_arc(d.p, d.r * (0.25 + 0.75 * ease(k, 0.4)), 0, TAU, 36, Color(d.c, 1.0 - k), 9.0 * (1.0 - k) + 1.0)
	for d in _texts:
		var k: float = d.t / d.life
		var w := _font.get_string_size(d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.size).x
		var at: Vector2 = d.p - Vector2(w * 0.5, 0)
		var a := 1.0 - maxf(0.0, k - 0.6) / 0.4
		draw_string_outline(_font, at, d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.size, 10, Color(0, 0, 0, a))
		draw_string(_font, at, d.s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.size, Color(d.c, a))
