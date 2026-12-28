class_name ControlsDemo extends Control
## A little phone that plays a control scheme: the blob does what the thumbs do.

const LOOP := 4.8
const JUMPS := [0.5, 1.7, 2.9, 4.1]     # seconds; in the one-thumb scheme these go up, down, up, down, or all up on a fixed stick
const AIR := 0.62

var one := false
var _t := 0.0
var _blob := DB.tex("characters/pip")


func _init(one_thumb: bool) -> void:
	one = one_thumb
	custom_minimum_size = Vector2(190, 300)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(d: float) -> void:
	_t = fmod(_t + d, LOOP)
	queue_redraw()


## -1 to 1: right for the first half of the loop, left for the second.
func _way() -> float:
	return 1.0 if _t < LOOP * 0.5 else -1.0


func _draw() -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("3a1a1e")
	frame.set_corner_radius_all(22)
	frame.set_border_width_all(6)
	frame.border_color = Color.BLACK
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	var floor_y := 158.0
	draw_rect(Rect2(20, floor_y, size.x - 40, 10), Color("c8452f"))
	# The blob runs across and back, and hops with every jump.
	var half := LOOP * 0.5
	var along := _t / half if _t < half else 2.0 - _t / half
	var jump := -1
	for i in JUMPS.size():
		if _t >= JUMPS[i]:
			jump = i
	var since: float = _t - JUMPS[jump] if jump >= 0 else 9.0
	var up := 4.0 * (since / AIR) * (1.0 - since / AIR) * 78.0 if since < AIR else 0.0
	var h := 46.0
	var w := h * _blob.get_width() / _blob.get_height()
	draw_texture_rect(_blob, Rect2(lerpf(38.0, size.x - 38.0, along) - w * 0.5, floor_y - h - up, w, h), false)
	# Thumbs
	var y := size.y - 66.0
	var lean := lerpf(-_way(), _way(), smoothstep(0.0, 0.14, fmod(_t, half))) * 9.0
	if one:
		# Each flick leaves the thumb at the other end; it never has to come back first.
		var high := jump % 2 == 0 or TouchControls.fixed()
		var k := smoothstep(0.0, 0.1, since) if jump >= 0 else 1.0
		var at := Vector2(size.x * 0.5 + lerpf(-36.0, 36.0, along), y + lerpf(22.0, -22.0, k if high else 1.0 - k))
		var mid := Vector2(size.x * 0.5, y)
		if TouchControls.fixed():
			mid.x += -26.0 if Save.setting("stick_left") else 26.0
			_base(mid)
			at = Vector2(mid.x + lean * 1.4, lerpf(y, at.y, 0.6 if since < 0.3 else 0.0))
		_lean_arrows(mid, 42.0 if TouchControls.fixed() else 72.0)
		for v: Vector2 in [Vector2.UP, Vector2.DOWN]:
			_arrow(mid + v * (44.0 if TouchControls.fixed() else 54.0), v, 1.0 if since < 0.3 and (v.y < 0.0) == high else 0.25)
		_thumb(at, 1.0)
		return
	var side := -1.0 if Save.setting("flip_controls") else 1.0
	var run := Vector2(size.x * 0.5 - side * 38.0, y)
	var tap := Vector2(size.x * 0.5 + side * 50.0, y)
	if TouchControls.fixed():
		_base(run)
		lean *= 1.4
	_lean_arrows(run, 38.0)
	_thumb(run + Vector2(lean, 0), 1.0)
	if since < 0.3:
		draw_arc(tap, 20.0 + since * 40.0, 0, TAU, 32, Color(1, 1, 1, 1.0 - since * 3.0), 3.0, true)
	_arrow(tap + Vector2(0, -42), Vector2.UP, 1.0 if since < 0.3 else 0.25)
	_thumb(tap, 0.85 if since < 0.2 else 1.0)


func _base(at: Vector2) -> void:
	draw_circle(at, 30.0, Color(0, 0, 0, 0.35), true, -1.0, true)
	draw_arc(at, 29.0, 0, TAU, 40, Color(1, 1, 1, 0.6), 2.5, true)


func _lean_arrows(at: Vector2, off: float) -> void:
	for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		_arrow(at + v * off, v, 1.0 if v.x == _way() else 0.25)


func _arrow(at: Vector2, v: Vector2, a: float) -> void:
	var n := v.orthogonal() * 8.0
	draw_colored_polygon(PackedVector2Array([at + v * 7.0, at - v * 5.0 + n, at - v * 5.0 - n]), Color(1, 1, 1, a))


func _thumb(at: Vector2, s: float) -> void:
	draw_circle(at, 20.0 * s, Color(0, 0, 0, 0.6), true, -1.0, true)
	draw_circle(at, 16.0 * s, Color(1, 1, 1, 0.92), true, -1.0, true)
