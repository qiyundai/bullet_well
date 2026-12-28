class_name ThumbBot extends TestBot
## The same autopilot, but it may only move two pretend thumbs: one leans at human speed, overshoots and trembles,
## the other takes time to come down and to lift. Or one that does both, with slanted flicks up and down in turn,
## or on a fixed stick up and back to the middle.

const REACH := 900.0       # UI units per second
const TAP_DELAY := 0.03
const TAP_MIN := 0.06
const TAP_GAP := 0.05

var _at := Vector2(180, 1000)
var _want := 0.0
var _extra := 0.0
var _tap := -1.0           # seconds since deciding to tap
var _down := false
var _gap := 0.0
var _one := false
var _fixed := false
var _flick := -1.0         # seconds since a flick began
var _way := -1.0
var _slant := 0.0
var _up := 0.0             # seconds to stay up on a fixed stick


func _init(one := false, fixed := false) -> void:
	_one = one
	_fixed = fixed


func think(g: Game, dt: float) -> void:
	if g.thumb == null:
		g.thumb = Thumb.new(_one, _fixed)
		g.thumb.centre = _at
		g.thumb.down(0, _at, g.time, false)
	var p := g.player
	var kept := p._buffer
	p._buffer = -1.0
	super(g, dt)
	var want_jump := p._buffer > 0.0
	p._buffer = kept
	var t := g.thumb
	if g.input_x != _want:
		_want = g.input_x
		_extra = randf_range(0.0, 10.0 if _want == 0.0 else 40.0)
	var go := 0.0
	if t.run() != _want:
		go = signf(_want - t.run()) * REACH * dt
	elif _extra > 0.0:
		go = (_want if _want != 0.0 else signf(_at.x - t.fingers[0].far)) * minf(_extra, REACH * dt)
		_extra -= absf(go)
	if _one:
		_think_one(g, p, dt, want_jump)
		return
	_at.x += go
	t.drag(0, _at + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)), g.time)
	_gap -= dt
	if want_jump and _tap < 0.0 and _gap <= 0.0:
		_tap = 0.0
	if _tap >= 0.0:
		_tap += dt
		if not _down and _tap >= TAP_DELAY:
			_down = true
			if t.down(1, Vector2(560, 1000), g.time, true):
				p.press_jump()
		elif _down and _tap > TAP_DELAY + TAP_MIN and not g.jump_held:
			t.up(1)
			_down = false
			_tap = -1.0
			_gap = TAP_GAP
	g.input_x = t.run()
	g.jump_held = t.held()


## Slides at human speed, slanted like a real thumb arc. A flick is 110 units in 70 ms, and it cannot slide meanwhile.
func _think_one(g: Game, p: Player, dt: float, want_jump: bool) -> void:
	var t := g.thumb
	_gap -= dt
	if want_jump and _flick < 0.0 and _gap <= 0.0:
		_flick = 0.0
		_slant = randf_range(-0.3, 0.3)
	if _flick >= 0.0:
		_flick += dt
		_at += Vector2(_slant, 1.0) * _way * 110.0 / 0.07 * dt
		if _flick >= 0.07:
			_flick = -1.0
			_gap = 0.12
			if _fixed:
				_up = 0.15
			else:
				_way = -_way
	elif _fixed:
		_up -= dt
		if _up <= 0.0:
			_at.y = move_toward(_at.y, t.centre.y, REACH * dt)
		var to := t.centre.x + _want * (60.0 + _extra * 0.5)
		_at.x = move_toward(_at.x, to, 1300.0 * dt)
	else:
		var goal := _target.position.x - p.position.x if _target != null and is_instance_valid(_target) else 0.0
		# Side-stepping a bullet: the parent already picked a direction away from the ledge.
		if g.input_x != 0.0 and signf(g.input_x) != signf(goal):
			goal = g.input_x * 120.0
		var dx := clampf((goal - t.travel) / t.tune(Thumb.REACH), -1300.0 * dt, 1300.0 * dt)
		if absf(dx) > 3.0:
			_at += Vector2(dx, -dx * 0.35)
	if t.drag(0, _at + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)), g.time, p):
		p.press_jump()
	t.tick(p, dt, g.time)
	g.input_x = t.run()
	g.jump_held = t.held()
