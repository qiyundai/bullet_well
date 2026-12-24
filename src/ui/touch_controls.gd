class_name TouchControls extends Control
## Two thumbs: run on one side, jump on the other. Zones are far bigger than the art.

const R := 66.0

var game: Game
var highlight := false
var _touches := {}
var _t := 0.0
var _was_jump := false


func _init(g: Game) -> void:
	game = g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _centers() -> Array:
	var v := get_viewport_rect().size
	var s: float = Save.setting("button_scale")
	var pad := maxf(0.0, (v.x - 900.0) * 0.12)
	var y := v.y - 120.0 * s - 30.0
	var l := Vector2(pad + 88.0 * s + 8.0, y)
	var r := Vector2(pad + 88.0 * s + 8.0 + 158.0 * s, y)
	var j := Vector2(v.x - pad - 104.0 * s, y - 6.0)
	if Save.setting("flip_controls"):
		l.x = v.x - pad - 88.0 * s - 8.0 - 158.0 * s
		r.x = v.x - pad - 88.0 * s - 8.0
		j.x = pad + 104.0 * s
	return [l, r, j]


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and e.position.y > get_viewport_rect().size.y * 0.3:
			_touches[e.index] = e.position
			if _zone(e.position) == 2:
				game.player.press_jump()
		else:
			_touches.erase(e.index)
	elif e is InputEventScreenDrag and _touches.has(e.index):
		_touches[e.index] = e.position


func _zone(p: Vector2) -> int:
	var c := _centers()
	var mid := get_viewport_rect().size.x * 0.5
	var jump_right: bool = c[2].x > mid
	if (p.x > mid) == jump_right:
		return 2
	return 0 if p.x < (c[0].x + c[1].x) * 0.5 else 1


func _process(d: float) -> void:
	_t += d
	if not is_instance_valid(game):
		return
	if not game.ticking and not _touches.is_empty():
		_touches.clear()      # the finger that opened a menu must not steer afterwards
	if game.bot != null:
		return
	var x := 0.0
	var jump := false
	for p: Vector2 in _touches.values():
		match _zone(p):
			0: x -= 1.0
			1: x += 1.0
			2: jump = true
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		x -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		x += 1.0
	x += Input.get_joy_axis(0, JOY_AXIS_LEFT_X) if absf(Input.get_joy_axis(0, JOY_AXIS_LEFT_X)) > 0.3 else 0.0
	var key := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	if key and not _was_jump:
		game.player.press_jump()
	_was_jump = key
	game.input_x = clampf(x, -1.0, 1.0)
	game.jump_held = jump or key
	queue_redraw()


func _draw() -> void:
	if not (DisplayServer.is_touchscreen_available() or highlight):
		return
	var c := _centers()
	var s: float = Save.setting("button_scale")
	var on := [game.input_x < 0.0, game.input_x > 0.0, game.jump_held]
	for i in 3:
		var r := R * s * (1.18 if i == 2 else 1.0)
		var a := 0.62 if on[i] else 0.3
		if highlight:
			a = 0.55 + 0.3 * sin(_t * 5.0)
		draw_circle(c[i], r, Color(0, 0, 0, a * 0.75))
		draw_arc(c[i], r - 4.0, 0, TAU, 48, Color(1, 1, 1, a + 0.1), 5.0, true)
		var d := Vector2.LEFT if i == 0 else Vector2.RIGHT if i == 1 else Vector2.UP
		var n := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([c[i] + d * r * 0.5, c[i] - d * r * 0.3 + n * r * 0.45, c[i] - d * r * 0.3 - n * r * 0.45]), Color(1, 1, 1, a + 0.25))
