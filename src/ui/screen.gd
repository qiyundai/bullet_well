class_name Screen extends Control
## Base for full-screen pages: safe area, a centred column, optional header.
## On desktop one control always holds the focus; see App._process.

var app: App
var body := VBoxContainer.new()
var column := 720.0
var first: Control            # takes the focus when the screen opens
var back_hint := "Back"
var scroll_keys := false      # up and down scroll pages that have nothing to select
var _coins: Label
var _scroller: ScrollContainer


func _init(a: App) -> void:
	app = a
	set_anchors_preset(Control.PRESET_FULL_RECT)


func frame(pad := 24) -> void:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var safe := app.safe_margins()
	var fit := func() -> void:
		var side := maxf(pad, (app.view_size().x - column) * 0.5 + pad)
		m.add_theme_constant_override("margin_left", int(side))
		m.add_theme_constant_override("margin_right", int(side))
	fit.call()
	resized.connect(fit)
	m.add_theme_constant_override("margin_top", int(safe.x) + pad)
	m.add_theme_constant_override("margin_bottom", int(safe.y) + pad + (44 if column > 720.0 else 0))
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
	var b := Kit.icon_button("ui/back", back)
	b.set_meta("back", true)
	row.add_child(b)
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
	s.follow_focus = true
	_scroller = s
	s.scroll_deadzone = 12
	body.add_child(s)
	# The margin keeps focus outlines from being cut off at the edges.
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Device.pc:
		for side: String in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + side, 12)
	s.add_child(m)
	var v := Kit.vbox(14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(v)
	return v


## Cards in a grid on wide screens, stacked on narrow ones.
func cards(columns := 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns if app.wide() else 1
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.child_entered_tree.connect(func(n: Node) -> void: (n as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL)
	return g


func focusables() -> Array[Control]:
	var out: Array[Control] = []
	for c: Control in find_children("*", "Control", true, false):
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not c.is_queued_for_deletion() and not c is ScrollContainer:
			out.append(c)
	return out


func default_focus() -> Control:
	if is_instance_valid(first) and first.is_inside_tree() and not first.is_queued_for_deletion():
		return first
	var all := focusables()
	for c in all:
		if not c.has_meta("back"):
			return c
	return all[0] if not all.is_empty() else null


## What an arrow key should select. The engine's own guess jumps diagonally between uneven rows:
## prefer things straight ahead, and only move sideways along the same row.
func neighbor(from: Control, dir: Vector2) -> Control:
	var a := from.get_global_rect()
	var best: Control = null
	var best_score := INF
	var i := 0 if dir.x != 0.0 else 1
	var j := 1 - i
	for c in focusables():
		if c == from:
			continue
		var b := c.get_global_rect()
		var gap := b.position[i] - a.end[i] if dir[i] > 0.0 else a.position[i] - b.end[i]
		if gap < -10.0:
			continue
		var apart := maxf(0.0, maxf(b.position[j] - a.end[j], a.position[j] - b.end[j]))
		if apart > 0.0 and i == 0:
			continue
		var score := gap + apart * 3.0 + absf(b.get_center()[j] - a.get_center()[j]) * 0.2
		if score < best_score:
			best_score = score
			best = c
	return best


func link_focus(c: Control) -> void:
	for p: Array in [["left", Vector2.LEFT], ["right", Vector2.RIGHT], ["top", Vector2.UP], ["bottom", Vector2.DOWN]]:
		var n := neighbor(c, p[1])
		c.set("focus_neighbor_" + p[0], c.get_path_to(n) if n != null else NodePath("."))


func nearest_focus(at: Vector2) -> Control:
	var best: Control = null
	for c in focusables():
		if best == null or c.get_global_rect().get_center().distance_squared_to(at) < best.get_global_rect().get_center().distance_squared_to(at):
			best = c
	return best


func _process(d: float) -> void:
	if not Device.pc or not is_instance_valid(_scroller):
		return
	var v := 0.0
	for id in Input.get_connected_joypads():
		var a := Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y)
		v += a if absf(a) > 0.25 else 0.0
	if scroll_keys:
		v += Input.get_axis("ui_up", "ui_down")
	if v != 0.0:
		_scroller.scroll_vertical += int(clampf(v, -1.0, 1.0) * d * 1300.0)


## Android back button, Esc or B. Return true when handled.
func on_back() -> bool:
	return false
