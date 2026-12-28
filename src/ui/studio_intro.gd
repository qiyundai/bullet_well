class_name StudioIntro extends CanvasLayer
## The Quiet Atlas logo on paper, once at startup, the same as in the studio's other games. Nothing to press.

signal leaving      # the paper starts to fade: whatever is underneath should be there now

const PAPER := Color("eee9db")
const FADE := 0.45
const STAY := 1.0

var _clock := 0.0
var _left := false
var _paper := ColorRect.new()
var _logo := TextureRect.new()


func _init() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_paper.color = PAPER
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_paper)
	_logo.texture = load("res://assets/brand/quiet_atlas.png")
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.modulate.a = 0.0
	_paper.add_child(_logo)
	_paper.resized.connect(_fit)


func _fit() -> void:
	var side := minf(_paper.size.x, _paper.size.y) * 0.6
	_logo.size = Vector2(side, side)
	_logo.position = (_paper.size - _logo.size) * 0.5


## A press meant for the logo must not reach the menu behind it.
func _input(_e: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	_clock += minf(dt, 0.05)      # slow first frames must not swallow the logo
	_logo.modulate.a = clampf(_clock / FADE, 0.0, 1.0)
	_paper.modulate.a = 1.0 - clampf((_clock - FADE - STAY) / FADE, 0.0, 1.0)
	if not _left and _clock >= FADE + STAY:
		_left = true
		leaving.emit()
	if _clock >= FADE * 2.0 + STAY:
		queue_free()
