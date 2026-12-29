class_name Kit
## Builders for the inked UI style. Screens are composed from these.

const HEAD: Font = preload("res://assets/fonts/Frijole-Regular.ttf")
const GOLD := Color("ffd23c")
const CREAM := Color("faf0de")
const MUTED := Color("cdb8ae")

static var _styles := {}
static var _focus: StyleBoxFlat


static func style(id: String, pad := 18) -> StyleBoxTexture:
	var k := "%s%d" % [id, pad]
	if not _styles.has(k):
		var s := StyleBoxTexture.new()
		s.texture = load("res://assets/ui/%s.png" % id)
		s.set_texture_margin_all(30)
		s.set_content_margin_all(pad)
		# The painted border is thick, so text needs more room at the sides.
		s.content_margin_left = pad + 10
		s.content_margin_right = pad + 10
		_styles[k] = s
	return _styles[k]


## Shared outline for the selected control. Invisible while the mouse is in use.
static func focus_style() -> StyleBoxFlat:
	if _focus == null:
		_focus = StyleBoxFlat.new()
		_focus.draw_center = false
		_focus.set_border_width_all(6)
		_focus.set_corner_radius_all(24)
		_focus.set_expand_margin_all(6)
		refresh_focus()
	return _focus


static func refresh_focus() -> void:
	focus_style().border_color = Color("fff3b0") if Device.nav else Color.TRANSPARENT


## A keycap or pad button for prompts.
static func key(text: String) -> Control:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = CREAM
	s.border_color = Color.BLACK
	s.set_border_width_all(4)
	s.border_width_bottom = 7
	s.set_corner_radius_all(10)
	s.set_content_margin_all(8)
	s.content_margin_left = 12
	s.content_margin_right = 12
	p.add_theme_stylebox_override("panel", s)
	p.add_child(label(text, 19, Color.BLACK))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func label(text: String, size := 24, color := CREAM, head := false, wrap := false) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = Languages.text(text)
	if Languages.current == "ar":
		l.text_direction = Control.TEXT_DIRECTION_AUTO
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if Languages.current != "en":
		l.add_theme_font_override("font", Languages.font(Languages.current))
	elif head:
		l.add_theme_font_override("font", HEAD)
	if head:
		l.add_theme_constant_override("outline_size", maxi(6, int(size * 0.28)))
		l.add_theme_color_override("font_outline_color", Color.BLACK)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func icon(path: String, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = DB.tex(path)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func panel(id := "card", pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(id, pad))
	return p


static func hbox(gap := 12) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	return b


static func vbox(gap := 12) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	return b


static func spacer(h := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if h == 0.0:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


## A chunky button. Anything can go inside through `content`.
static func button(text: String, color := "yellow", on_press := Callable(), icon_path := "", size := 28) -> Button:
	var b := Button.new()
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, style("grey" if st == "disabled" else color) if st != "focus" else focus_style())
	b.custom_minimum_size = Vector2(0, 84)
	b.focus_mode = Control.FOCUS_ALL if Device.pc else Control.FOCUS_NONE
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		b.scale = Vector2(0.95, 0.93))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		Haptics.light())
	if on_press.is_valid():
		b.pressed.connect(on_press)
	var row := hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.name = "Row"
	if icon_path != "":
		row.add_child(icon(icon_path, size * 1.55))
	if text != "":
		var l := label(text, size, Color.WHITE)
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.name = "Text"
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
	b.add_child(row)
	var grow := func() -> void:
		b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, row.get_combined_minimum_size().x + 48.0)
	if text != "":
		row.minimum_size_changed.connect(grow)
		row.ready.connect(grow)
		grow.call()
	return b


## Shrinks a one-line label until it fits.
static func fit(l: Label, width: float) -> Label:
	var size := l.get_theme_font_size("font_size")
	var font := l.get_theme_font("font")
	while size > 11 and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	l.add_theme_font_size_override("font_size", size)
	return l


static func icon_button(icon_path: String, on_press: Callable, color := "dark", size := 76.0) -> Button:
	var b := button("", color, on_press)
	b.custom_minimum_size = Vector2(size, size)
	var row: HBoxContainer = b.get_node("Row")
	row.add_child(icon(icon_path, size * 0.56))
	return b


static func set_text(b: Button, text: String) -> void:
	(b.get_node("Row/Text") as Label).text = Languages.text(text)


static func price_button(cost: int, on_press: Callable) -> Button:
	var b := button(commas(cost), "yellow", on_press, "pickups/coin", 24)
	b.disabled = Save.data.coins < cost
	b.custom_minimum_size.y = 72
	return b


## Red dot in a corner, for things waiting to be claimed.
static func badge(on: Control, count := 0) -> void:
	var d := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("ff3b46")
	s.border_color = Color.BLACK
	s.set_border_width_all(4)
	s.set_corner_radius_all(18)
	d.add_theme_stylebox_override("panel", s)
	d.size = Vector2(34, 34)
	d.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	d.position += Vector2(6, -6)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(d)
	if count > 0:
		var l := centered(label(str(count), 18, Color.WHITE))
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		d.add_child(l)


static func bar(value: float, color := GOLD, height := 24.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1.0
	p.step = 0.0
	p.value = clampf(value, 0.0, 1.0)
	p.custom_minimum_size = Vector2(60, height)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pair: Array in [["background", Color("2a1214")], ["fill", color]]:
		var s := StyleBoxFlat.new()
		s.bg_color = pair[1]
		s.border_color = Color.BLACK
		s.set_border_width_all(4)
		s.set_corner_radius_all(int(height * 0.5))
		p.add_theme_stylebox_override(pair[0], s)
	return p


static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-" if n < 0 else "") + out


static func pop(c: Control, delay := 0.0) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(0.6, 0.6)
	c.modulate.a = 0.0
	var t := c.create_tween().set_parallel()
	t.tween_property(c, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
	t.tween_property(c, "modulate:a", 1.0, 0.12).set_delay(delay)


static func slider(value: float, lo: float, hi: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(0, 56)
	s.focus_mode = Control.FOCUS_ALL if Device.pc else Control.FOCUS_NONE
	var track := StyleBoxFlat.new()
	track.bg_color = Color("2a1214")
	track.set_corner_radius_all(10)
	track.set_border_width_all(4)
	track.border_color = Color.BLACK
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	var fill := track.duplicate()
	fill.bg_color = GOLD
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	for n: String in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(n, _knob())
	return s


static var _knob_tex: ImageTexture

static func _knob() -> Texture2D:
	if _knob_tex == null:
		var img := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var d := Vector2(x - 23.5, y - 23.5).length()
				var c := Color.WHITE if d < 17.5 else Color.BLACK
				c.a = clampf(23.5 - d, 0.0, 1.0)
				img.set_pixel(x, y, c)
		_knob_tex = ImageTexture.create_from_image(img)
	return _knob_tex
