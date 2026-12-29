class_name LavaSurface extends Node2D

const COLS := 24
const TILE := 420.0

var game: Game
var _tex: Texture2D = preload("res://assets/bg/lava_pool.webp")
var _bubble: Texture2D
var _pop: Texture2D
var _bubbles: Array[Dictionary] = []
var _next := 0.0


func _init() -> void:
	z_index = 8
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_bubble = DB.tex("fx/bubble")
	_pop = DB.tex("fx/bubble_pop")


func _process(d: float) -> void:
	visible = game._full_lava_active()
	if not visible:
		return
	queue_redraw()
	if not game.ticking or game._full_lava_y > game.cam_y + game.view_h * 0.5 + 30.0:
		return
	_next -= d
	if _next <= 0.0:
		_next = randf_range(0.12, 0.4)
		_bubbles.append({"x": randf_range(Game.LEFT + 30.0, Game.RIGHT - 30.0), "w": randf_range(26.0, 58.0), "t": 0.0, "popped": false})
	for i in range(_bubbles.size() - 1, -1, -1):
		var b := _bubbles[i]
		b.t += d
		if b.t > 0.75 and not b.popped:
			b.popped = true
			for j in 3:
				game.fx.sparks(Vector2(b.x, _surface(b.x) - b.w * 0.3), Vector2.UP, Color("ffb03c"))
		if b.t > 0.92:
			_bubbles.remove_at(i)


func _surface(x: float) -> float:
	return game._full_lava_y + sin(x * 0.03 + game.time * 2.4) * 6.0 + sin(x * 0.011 - game.time * 1.7) * 5.0


## A band that follows the waves, from `a` to `b` below the surface.
func _band(a: float, b: float, ca: Color, cb: Color, tex: Texture2D = null) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in COLS + 1:
		var x := Game.LEFT + i * (Game.RIGHT - Game.LEFT) / COLS
		var y := _surface(x)
		for e: Array in [[a, ca], [b, cb]]:
			pts.append(Vector2(x, y + e[0]))
			cols.append(e[1])
			uvs.append(Vector2(x + sin(game.time * 0.5) * 30.0 + game.time * 14.0, e[0] - game.time * 9.0) / TILE)
		if i > 0:
			var n := i * 2
			idx.append_array([n - 2, n, n - 1, n, n + 1, n - 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(),
		tex.get_rid() if tex != null else RID())


func _draw() -> void:
	var depth := game.cam_y + game.view_h * 0.5 + 80.0 - game._full_lava_y
	if depth < -20.0:
		return
	depth = maxf(depth, 60.0)
	_band(-90.0, 4.0, Color(1, 0.45, 0.1, 0.0), Color(1, 0.45, 0.1, 0.5))
	for b in _bubbles:
		var k := minf(b.t / 0.6, 1.0)
		var tex := _pop if b.popped else _bubble
		var w: float = b.w * (1.25 if b.popped else ease(k, 0.5))
		var h := w * tex.get_height() / tex.get_width()
		draw_texture_rect(tex, Rect2(b.x - w * 0.5, _surface(b.x) + 9.0 - h, w, h), false)
	_band(14.0, depth, Color.WHITE, Color.WHITE.lerp(Color(0.5, 0.3, 0.3), clampf(depth / 700.0, 0.0, 1.0)), _tex)
	_band(0.0, 7.0, Color.BLACK, Color.BLACK)
	_band(6.0, 17.0, Color("ffe04a"), Color("ffb52a"))
	_band(17.0, 44.0, Color(1, 0.55, 0.12, 0.9), Color(1, 0.4, 0.1, 0.0))
