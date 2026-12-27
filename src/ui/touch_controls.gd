class_name TouchControls extends Control
## Three schemes, picked on the first launch or in settings:
## - Two thumbs: one leans to run, the other taps to jump, read by Thumb.
## - One thumb: it slides to run and flicks up or down to jump, also read by Thumb.
## - Buttons: run on one side, jump on the other. Zones are far bigger than the art.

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


func thumb() -> bool:
	return not Device.pc and scheme() != "buttons"


## "two", "one" or "buttons".
static func scheme() -> String:
	var s: String = Save.setting("controls")
	return s if s in ["one", "buttons"] else "two"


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
	if Device.pc:
		return
	if thumb():
		_thumb_input(e)
		return
	if e is InputEventScreenTouch:
		if e.pressed and e.position.y > get_viewport_rect().size.y * 0.3:
			_touches[e.index] = e.position
			if _zone(e.position) == 2:
				game.player.press_jump()
		else:
			_touches.erase(e.index)
	elif e is InputEventScreenDrag and _touches.has(e.index):
		_touches[e.index] = e.position


func _thumb_input(e: InputEvent) -> void:
	if game.thumb == null:
		return
	var now := Time.get_ticks_usec() / 1e6
	if e is InputEventScreenTouch:
		# Let go of fingers at any time, but a press on a menu is not a control.
		if not e.pressed:
			game.thumb.up(e.index)
		elif game.ticking and e.position.y > size.y * 0.3 and game.thumb.down(e.index, e.position, now, _jump_side(e.position)):
			game.player.press_jump()
	elif e is InputEventScreenDrag:
		# A finger we do not know was already resting there when the run began: it may start leaning.
		if game.ticking and not game.thumb.fingers.has(e.index) and not _jump_side(e.position) and not game.thumb.taps.has(e.index):
			game.thumb.down(e.index, e.position, now, false)
		if not game.ticking and game.thumb.one and game.thumb.fingers.has(e.index):
			game.thumb.down(e.index, e.position, now, false)      # moving over a menu is not a slide
			return
		if game.thumb.drag(e.index, e.position, now, game.player) and game.ticking:
			game.player.press_jump()


func _jump_side(p: Vector2) -> bool:
	return scheme() == "two" and (p.x > size.x * 0.5) != bool(Save.setting("flip_controls"))


## The system may keep the "finger lifted" event to itself when another app or an ad takes over.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(game) and game.thumb != null:
		game.thumb.clear()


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
	if not thumb():
		game.thumb = null
	elif game.thumb == null or game.thumb.one != (scheme() == "one"):
		game.thumb = Thumb.new(scheme() == "one")
	if game.thumb != null and not game.ticking:
		game.thumb.travel = 0.0
	if game.thumb != null:
		var k := Device.jump_down()
		if k and not _was_jump:
			game.player.press_jump()
		_was_jump = k
		queue_redraw()
		return
	var x := 0.0
	var jump := false
	for p: Vector2 in _touches.values():
		match _zone(p):
			0: x -= 1.0
			1: x += 1.0
			2: jump = true
	x += Device.move_axis()
	var key := Device.jump_down()
	if key and not _was_jump:
		game.player.press_jump()
	_was_jump = key
	game.input_x = clampf(x, -1.0, 1.0)
	game.jump_held = jump or key
	queue_redraw()


func _draw() -> void:
	if Device.pc or not (DisplayServer.is_touchscreen_available() or highlight):
		return
	if thumb():
		_draw_thumb()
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


## Marks each thumb: arrows around it light up with the way it runs or flicks. A slide also shows where it is sending the blob. The first lesson shows ghost thumbs.
func _draw_thumb() -> void:
	if game.thumb == null:
		return
	for f: Dictionary in game.thumb.fingers.values():
		_draw_lean(f.at, f.dir if not game.thumb.one else signf(game.thumb.travel) if absf(game.thumb.travel) > 14.0 else 0.0, 0.22)
		if game.thumb.one:
			_draw_flick(f.at, game.thumb.flicked if Time.get_ticks_usec() / 1e6 - game.thumb.flicked_at < 0.2 else 0.0, 0.12)
	for p: Vector2 in game.thumb.taps.values():
		draw_arc(p, 62.0, 0, TAU, 48, Color(1, 1, 1, 0.45), 5.0, true)
	if game.thumb.one and game.player.alive and absf(game.thumb.travel) > 14.0:
		var to := game.get_viewport().canvas_transform * (game.player.position + Vector2(game.thumb.travel, Player.FEET - 6.0))
		to.x = clampf(to.x, 20.0, size.x - 20.0)
		var a := clampf((absf(game.thumb.travel) - 14.0) / 40.0, 0.0, 0.7)
		draw_circle(to, 8.0, Color(0, 0, 0, a * 0.8))
		draw_circle(to, 5.0, Color(1, 1, 1, a))
	if not highlight:
		return
	if game.thumb.one:
		if game.thumb.fingers.is_empty():
			_draw_one_lesson()
		return
	var side := -1.0 if Save.setting("flip_controls") else 1.0
	var y := size.y - 200.0
	if game.thumb.fingers.is_empty():
		var lean := clampf(sin(_t * 2.6) * 2.0, -1.0, 1.0)
		var at := Vector2(size.x * 0.5 - side * (size.x * 0.5 - 165.0) + lean * 22.0, y)
		_draw_lean(at, signf(lean) if absf(lean) > 0.6 else 0.0, 0.4)
		_draw_ghost(at, 1.0)
	if game.thumb.taps.is_empty():
		var at := Vector2(size.x * 0.5 + side * (size.x * 0.5 - 145.0), y)
		var t := fmod(_t, 1.2)
		var on := t < 0.35
		draw_arc(at, 50.0 + minf(t, 0.35) * 90.0, 0, TAU, 48, Color(1, 1, 1, 0.7 if on else 0.25), 5.0, true)
		_draw_arrow(at + Vector2(0, -108), Vector2.UP, 0.9 if on else 0.4)
		_draw_ghost(at, 0.86 if on else 1.1)


## A ghost thumb slides both ways, flicks up, slides again from up there and flicks down.
func _draw_one_lesson() -> void:
	var half := 2.4
	var t := fmod(_t, half * 2.0)
	var second := t >= half
	t = fmod(t, half)
	var home := Vector2(size.x * 0.5 + 185.0, size.y - 220.0)
	var slide := sin(t / 1.6 * TAU) if t < 1.6 else 0.0
	var way := signf(cos(t / 1.6 * TAU)) if t < 1.6 else 0.0
	var k := smoothstep(1.7, 1.82, t)
	var at := home + Vector2(slide * 80.0, lerpf(50.0, -50.0, 1.0 - k if second else k))
	for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		_draw_arrow(home + v * 140.0, v, 0.9 if v.x == way else 0.4)
	_draw_flick(home, (1.0 if second else -1.0) if t > 1.7 and t < 2.1 else 0.0, 0.4)
	_draw_ghost(at, 1.0)


func _draw_flick(at: Vector2, way: float, dim: float) -> void:
	for v: Vector2 in [Vector2.UP, Vector2.DOWN]:
		_draw_arrow(at + v * 112.0, v, 0.9 if v.y == way else dim)


func _draw_lean(at: Vector2, dir: float, dim: float) -> void:
	for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		_draw_arrow(at + v * 92.0, v, 0.9 if v.x == dir else dim)


func _draw_arrow(at: Vector2, v: Vector2, a: float) -> void:
	var n := v.orthogonal() * 19.0
	draw_colored_polygon(PackedVector2Array([at + v * 19.0, at - v * 13.0 + n, at - v * 13.0 - n]), Color(0, 0, 0, a * 0.5))
	draw_colored_polygon(PackedVector2Array([at + v * 14.0, at - v * 10.0 + n * 0.75, at - v * 10.0 - n * 0.75]), Color(1, 1, 1, a))


func _draw_ghost(at: Vector2, s: float) -> void:
	draw_circle(at, 40.0 * s, Color(0, 0, 0, 0.45))
	draw_circle(at, 34.0 * s, Color(1, 1, 1, 0.75))
