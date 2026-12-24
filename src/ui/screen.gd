class_name Screen extends Control
## Base for full-screen pages: safe area, a centred 720-wide column, optional header.

var app: App
var body := VBoxContainer.new()
var _coins: Label


func _init(a: App) -> void:
	app = a
	set_anchors_preset(Control.PRESET_FULL_RECT)


func frame(pad := 24) -> void:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var safe := app.safe_margins()
	var side := maxf(pad, (app.view_size().x - 720.0) * 0.5 + pad)
	m.add_theme_constant_override("margin_left", int(side))
	m.add_theme_constant_override("margin_right", int(side))
	m.add_theme_constant_override("margin_top", int(safe.x) + pad)
	m.add_theme_constant_override("margin_bottom", int(safe.y) + pad)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	body.add_theme_constant_override("separation", 16)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(body)


func dim(alpha := 0.72) -> void:
	var c := ColorRect.new()
	c.color = Color(0.05, 0.02, 0.025, alpha)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)


func wallpaper() -> void:
	var t := TextureRect.new()
	t.texture = load("res://assets/bg/brick.webp")
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.modulate = Color(0.42, 0.36, 0.38)
	add_child(t)


func header(title: String, back: Callable) -> void:
	var row := Kit.hbox(14)
	row.add_child(Kit.icon_button("ui/back", back))
	var l := Kit.label(title, 38, Kit.CREAM, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	row.add_child(coin_pill())
	body.add_child(row)


func coin_pill() -> Control:
	var p := Kit.panel("dark", 12)
	var r := Kit.hbox(8)
	r.add_child(Kit.icon("pickups/coin", 34))
	_coins = Kit.label(Kit.commas(Save.data.coins), 26, Kit.GOLD)
	r.add_child(_coins)
	p.add_child(r)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Save.coins_changed.connect(_update_coins)
	return p


func _update_coins() -> void:
	if is_instance_valid(_coins):
		_coins.text = Kit.commas(Save.data.coins)


func scroller() -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll_deadzone = 12
	body.add_child(s)
	var v := Kit.vbox(14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(v)
	return v


## Android back button. Return true when handled.
func on_back() -> bool:
	return false
