class_name SettingsScreen extends Page

const CREDITS := "Made with Godot Engine.\nDrawn with help from OpenAI Codex.\nFonts: Frijole (OFL), Kenney Future (CC0).\nAds: AdMob plugin by Poing Studios (MIT).\nPurchases: godot-iap (MIT)."


var _grid: GridContainer


func _init(a: App) -> void:
	super(a, "Settings", 900.0)
	list = scroller()
	_fill()


func _exit_tree() -> void:
	Save.flush()


func _fill() -> void:
	clear(list)
	_grid = cards(1)
	list.add_child(_grid)
	_slider("Music", "ui/music", "music", 0.0, 1.0)
	_slider("Sounds", "ui/sound", "sfx", 0.0, 1.0)
	if Device.pc:
		_toggle("Fullscreen", "fullscreen")
	_toggle("Controller vibration" if Device.pc else "Vibration", "haptics")
	_toggle("Screen shake", "shake")
	if Device.pc:
		_controls()
	else:
		_toggle("Swap control sides", "flip_controls")
		_slider("Button size", "ui/gear", "button_scale", 0.75, 1.35)
	if Iap.available():
		_grid.add_child(_wide("Remove ads  %s" % Iap.price, "purple", Iap.buy))
	if Iap.can_restore():
		_grid.add_child(_wide("Restore purchase", "dark", Iap.restore))
	if Ads.privacy_options_required():
		_grid.add_child(_wide("Ad privacy choices", "dark", Ads.show_privacy_options))
	if ReleaseConfig.PRIVACY_URL != "":
		_grid.add_child(_wide("Privacy policy", "dark", func() -> void: OS.shell_open(ReleaseConfig.PRIVACY_URL)))
	if ReleaseConfig.SUPPORT_EMAIL != "":
		_grid.add_child(_wide("Contact support", "dark", func() -> void: OS.shell_open("mailto:" + ReleaseConfig.SUPPORT_EMAIL)))
	_grid.add_child(_wide("Replay tutorial", "dark", func() -> void:
		Save.data.tutorial_done = false
		app.start_run()))
	_grid.add_child(_wide("Erase progress", "red", _confirm_erase))
	list.add_child(Kit.centered(Kit.label(CREDITS, 18, Kit.MUTED, false, true)))
	list.add_child(Kit.centered(Kit.label("Version %s" % ProjectSettings.get_setting("application/config/version", "1.0.0"), 18, Kit.MUTED)))


func _ready() -> void:
	Iap.changed.connect(_fill)


func _wide(text: String, color: String, on_press: Callable) -> Button:
	var b := Kit.button(text, color, on_press, "", 26)
	b.custom_minimum_size = Vector2(0, 78)
	return b


func _card(title: String) -> HBoxContainer:
	var p := Kit.panel("card", 20)
	var r := Kit.hbox(16)
	var l := Kit.label(title, 25)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	p.add_child(r)
	_grid.add_child(p)
	return r


func _slider(title: String, _icon: String, key: String, lo: float, hi: float) -> void:
	var r := _card(title)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = Save.setting(key)
	s.custom_minimum_size = Vector2(320, 56)
	s.focus_mode = Control.FOCUS_ALL if Device.pc else Control.FOCUS_NONE
	var track := StyleBoxFlat.new()
	track.bg_color = Color("2a1214")
	track.set_corner_radius_all(10)
	track.set_border_width_all(4)
	track.border_color = Color.BLACK
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	var fill := track.duplicate()
	fill.bg_color = Kit.GOLD
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	for n: String in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(n, _knob())
	# Sliders have no focus box of their own: outline the whole card.
	var ring := Panel.new()
	ring.add_theme_stylebox_override("panel", Kit.focus_style())
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.visible = false
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.get_parent().add_child(holder)
	holder.add_child(ring)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -20)
	s.focus_entered.connect(ring.show)
	s.focus_exited.connect(ring.hide)
	s.value_changed.connect(func(v: float) -> void:
		Save.data.settings[key] = v
		Sfx.apply_volumes()
		if key == "sfx" and Device.nav:
			Sfx.play("coin"))
	if key == "sfx":
		s.drag_ended.connect(func(_c: bool) -> void: Sfx.play("coin"))
	r.add_child(s)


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


func _toggle(title: String, key: String) -> void:
	var r := _card(title)
	var on: bool = Save.setting(key)
	var b := Kit.button("On" if on else "Off", "green" if on else "dark", func() -> void:
		Save.set_setting(key, not Save.setting(key))
		if key == "fullscreen":
			app.apply_fullscreen()
		_fill.call_deferred(), "", 24)
	b.custom_minimum_size = Vector2(130, 66)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(b)


func _controls() -> void:
	var p := Kit.panel("card", 20)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 26)
	for t: String in ["", "Keyboard", "Controller", "Run", "A D or arrows", "Left stick or d-pad", "Jump", "Space, W or up", "A or right bumper", "Pause", "Esc", "Menu"]:
		g.add_child(Kit.label(t, 20, Kit.MUTED if t in ["Keyboard", "Controller"] else Kit.CREAM))
	p.add_child(g)
	_grid.add_child(p)


func _confirm_erase() -> void:
	app.set_overlay(ConfirmScreen.new(app, "Erase everything?", "Coins, unlocks and records will be gone for good.%s" % ("" if Device.pc else " A Remove Ads purchase stays."), "Erase", func() -> void:
		Save.reset_all()
		Sfx.apply_volumes()
		app.show_menu()))
