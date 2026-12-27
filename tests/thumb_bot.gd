class_name ThumbBot extends TestBot
## The same autopilot, but it may only move two pretend thumbs: one leans at human speed, overshoots and trembles,
## the other takes time to come down and to lift.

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

func think(g: Game, dt: float) -> void:
	if g.thumb == null:
		g.thumb = Thumb.new()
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
