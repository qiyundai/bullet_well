class_name Platform extends Node2D
## One-way ledge. position is the centre of its top edge.

const THICK := 24.0

var game: Game
var kind := "normal"
var half := 50.0
var solid := true
var carry := 0.0
var dead := false
var _art := "brick"
var _t := 0.0
var _full_life := INF
var _crumble := -1.0
var _regrow := 0.0
var _full_amp := 0.0
var _full_speed := 0.0
var _x0 := 0.0
var _squash := 0.0
var _alpha := 1.0
var _tex: Texture2D


func setup(g: Game, k: String, pos: Vector2, width: float, art: String) -> void:
	game = g
	kind = k
	position = pos
	half = width * 0.5
	z_index = 1
	_x0 = pos.x
	_t = randf() * TAU
	_art = {"spring": "spring", "shroom": "moss"}.get(k, art)
	if not Device.demo:
		if k in ["ice", "metal"]:
			_art = k
	_tex = DB.tex("platforms/" + _art)
	if k == "ground":
		_tex = load("res://assets/bg/wall_brick.png")
		texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	if not Device.demo:
		if k == "moving":
			_full_amp = randf_range(70.0, 130.0)
			_x0 = clampf(pos.x, Game.LEFT + half + _full_amp, Game.RIGHT - half - _full_amp)
			_full_speed = randf_range(0.9, 1.4) * (1.0 + minf(game.score, 600) / 1200.0)
			position.x = _x0 + sin(_t) * _full_amp
		elif k == "bolt":
			_full_life = 7.0


func _full_tick_motion(dt: float) -> void:
	match kind:
		"moving":
			var x := _x0 + sin(_t * _full_speed) * _full_amp
			carry = x - position.x
			position.x = x
		"blink":
			var ph := fmod(_t, 3.4)
			solid = ph < 2.3
			_alpha = 1.0 if ph < 1.7 else (0.45 + 0.4 * absf(sin(_t * 18.0)) if solid else 0.13)
		"bolt":
			_full_life -= dt
			_alpha = 1.0 if _full_life > 1.5 else 0.4 + 0.5 * absf(sin(_full_life * 14.0))
			if _full_life <= 0.0:
				dead = true
				solid = false


func tick(dt: float) -> void:
	_t += dt
	carry = 0.0
	_squash = move_toward(_squash, 0.0, dt * 5.0)
	if not Device.demo:
		_full_tick_motion(dt)
	if _regrow > 0.0:
		_regrow -= dt
		_alpha = 0.0 if _regrow > 0.7 else 0.15 + 0.3 * absf(sin(_regrow * 16.0))
		if _regrow <= 0.0:
			_alpha = 1.0
			solid = true
	elif _crumble >= 0.0:
		_crumble -= dt
		if _crumble <= 0.0:
			# It grows back, so a fall can never leave you without a way up.
			_crumble = -1.0
			_regrow = 2.6
			solid = false
			Sfx.play("crumble", 0.6)
			game.fx.debris(position + Vector2(0, 10), half, game.palette.tint)
	queue_redraw()


## Returns launch speed for bouncy ledges, else 0.
func on_land() -> float:
	_squash = 1.0
	if kind == "spring":
		Sfx.play("spring")
		return 1060.0
	if kind == "shroom":
		Sfx.play("spring", 0.7)
		return 860.0
	if (kind == "crumble" or game.event == "quake") and _crumble < 0.0 and _regrow <= 0.0 and position.y < -10.0:
		_crumble = 0.62
		Sfx.play("crack", 0.6)
	return 0.0


func on_leave() -> void:
	pass


func _draw() -> void:
	if kind == "ground":
		# Well floor.
		draw_texture_rect_region(_tex, Rect2(Game.LEFT - position.x, 0, Game.RIGHT - Game.LEFT, 220), Rect2(0, 0, Game.RIGHT - Game.LEFT, 220))
		draw_line(Vector2(Game.LEFT - position.x, 0), Vector2(Game.RIGHT - position.x, 0), Color.BLACK, 7.0)
		return
	var off := Vector2(0, _squash * 5.0)
	if _crumble >= 0.0:
		off += Vector2(randf_range(-2, 2), randf_range(-2, 2))
	var h := THICK * (1.0 - _squash * 0.2)
	if not Device.demo:
		if kind == "bolt":
			draw_rect(Rect2(-half, -1, half * 2.0, 12), Color(0, 0, 0, _alpha))
			draw_rect(Rect2(-half + 3, 2, half * 2.0 - 6, 6), Color(Color("c98a4a"), _alpha))
			return
	# Two halves of a long slab: caps stay crisp at any width.
	var ts := _tex.get_size()
	var src_w := minf(half * ts.y / THICK, ts.x * 0.5)
	var c := Color(1, 1, 1, _alpha)
	draw_texture_rect_region(_tex, Rect2(-half + off.x, off.y - 2.0, half + 0.5, h + 4.0), Rect2(0, 0, src_w, ts.y), c)
	draw_texture_rect_region(_tex, Rect2(off.x, off.y - 2.0, half, h + 4.0), Rect2(ts.x - src_w, 0, src_w, ts.y), c)
	if kind == "crumble":
		var ink := Color(0, 0, 0, 0.85 * _alpha)
		for x: float in [-0.5, 0.02, 0.46]:
			var o := Vector2(x * half, 0) + off
			draw_polyline(PackedVector2Array([o, o + Vector2(5, 7), o + Vector2(-2, 13), o + Vector2(4, 21)]), ink, 3.0)
	elif kind == "shroom":
		for i in 3:
			draw_circle(Vector2((i - 1) * half * 0.55, 6.0 + off.y), 5.0, Color(1, 1, 1, 0.9))
	if not Device.demo:
		if kind == "moving":
			draw_circle(Vector2(0, 11) + off, 6.0, Color.BLACK)
			draw_circle(Vector2(0, 11) + off, 3.0, Color("ffd23c"))
