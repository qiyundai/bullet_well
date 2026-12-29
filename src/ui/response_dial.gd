class_name ResponseDial extends VBoxContainer
## How quickly the thumb takes effect, from relaxed to zero lag. Each thumb scheme keeps its own. Works in the middle of a run.

var _word := Kit.label("", 22, Kit.GOLD)


func _init() -> void:
	add_theme_constant_override("separation", 4)
	var row := Kit.hbox(12)
	var l := Kit.label("Thumb response", 25)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(_word)
	add_child(row)
	var key := Thumb.response_key(TouchControls.scheme() == "one")
	var s := Kit.slider(Save.setting(key), 0.0, 1.0)
	s.value_changed.connect(func(v: float) -> void:
		Save.data.settings[key] = v
		_name(v))
	s.drag_ended.connect(func(_c: bool) -> void: Save.flush())
	add_child(s)
	_name(s.value)


func _name(v: float) -> void:
	_word.text = tr("Zero lag" if v > 0.97 else "Quick" if v > 0.65 else "Balanced" if v > 0.3 else "Relaxed")
