class_name SettingsScreen extends Page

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
	_choice("Language", Languages.NAMES[Save.setting("language")], func() -> void: app.set_screen(LanguageScreen.new(app)))
	_slider("Music", "ui/music", "music", 0.0, 1.0)
	_slider("Sounds", "ui/sound", "sfx", 0.0, 1.0)
	if Device.pc:
		_toggle("Fullscreen", "fullscreen")
	_toggle("Controller vibration" if Device.pc else "Vibration", "haptics")
	_toggle("Screen shake", "shake")
	if Ages.online():
		_toggle("Share play counts", "share_counts")
	if Device.pc:
		_controls()
	else:
		var scheme := TouchControls.scheme()
		_choice("Controls", ControlsScreen.NAMES[scheme], func() -> void: app.set_overlay(ControlsScreen.new(app, _fill)))
		if scheme != "buttons":
			_choice("Stick", ControlsScreen.stick_name(), func() -> void:
				Save.set_setting("fixed_stick", not TouchControls.fixed())
				_fill.call_deferred())
		if scheme == "one" and TouchControls.fixed():
			_choice("Stick side", "Left" if Save.setting("stick_left") else "Right", func() -> void:
				Save.set_setting("stick_left", not Save.setting("stick_left"))
				_fill.call_deferred())
		if scheme != "one":
			_choice("Run with", Languages.text("%s thumb") % tr(ControlsScreen.run_side()), func() -> void:
				Save.set_setting("flip_controls", not Save.setting("flip_controls"))
				_fill.call_deferred())
		if scheme != "buttons":
			var p := Kit.panel("card", 20)
			p.add_child(ResponseDial.new())
			_grid.add_child(p)
		else:
			_slider("Button size", "ui/gear", "button_scale", 0.75, 1.35)
	if Iap.can_restore():
		_grid.add_child(_wide("Restore Daily Well", "dark", Iap.restore))
	if ReleaseConfig.PRIVACY_URL != "":
		_grid.add_child(_wide("Privacy policy", "dark", func() -> void: OS.shell_open(ReleaseConfig.PRIVACY_URL)))
	if ReleaseConfig.SUPPORT_EMAIL != "":
		_grid.add_child(_wide("Contact support", "dark", func() -> void: OS.shell_open("mailto:" + ReleaseConfig.SUPPORT_EMAIL)))
	_grid.add_child(_wide("Licences", "dark", func() -> void: app.set_overlay(LicencesScreen.new(app))))
	_grid.add_child(_wide("Replay tutorial", "dark", func() -> void:
		Save.data.tutorial_done = false
		app.start_run()))
	_grid.add_child(_wide("Erase progress", "red", _confirm_erase))
	var credits := "\n".join([tr("Made with Godot Engine."), tr("Drawn with help from OpenAI Codex."),
		tr("Fonts") + ": Frijole, Noto Sans (OFL), Kenney Future (CC0).", tr("Purchases") + ": godot-iap (MIT)."])
	list.add_child(Kit.centered(Kit.label(credits, 18, Kit.MUTED, false, true)))
	list.add_child(Kit.centered(Kit.label(Languages.text("Version %s") % ProjectSettings.get_setting("application/config/version", "1.0.0"), 18, Kit.MUTED)))


func _ready() -> void:
	Iap.changed.connect(_fill)
	Ages.changed.connect(_fill)


func _wide(text: String, color: String, on_press: Callable) -> Button:
	var b := Kit.button(text, color, on_press, "", 26)
	b.custom_minimum_size = Vector2(0, 78)
	return b


func _card(title: String) -> HBoxContainer:
	var p := Kit.panel("card", 20)
	var r := Kit.hbox(16)
	var l := Kit.label(title, 25, Kit.CREAM, false, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	p.add_child(r)
	_grid.add_child(p)
	return r


func _slider(title: String, _icon: String, key: String, lo: float, hi: float) -> void:
	var r := _card(title)
	var s := Kit.slider(Save.setting(key), lo, hi)
	s.custom_minimum_size.x = 320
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


func _choice(title: String, value: String, on_press: Callable) -> void:
	var b := Kit.button(value, "blue", on_press, "", 22)
	b.custom_minimum_size = Vector2(250, 66)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card(title).add_child(b)


func _toggle(title: String, key: String) -> void:
	var r := _card(title)
	var on: bool = Save.setting(key)
	var b := Kit.button("On" if on else "Off", "green" if on else "dark", func() -> void:
		Save.set_setting(key, not Save.setting(key))
		if key == "fullscreen":
			app.apply_fullscreen()
		elif key == "share_counts":
			Counts.share(Save.setting(key))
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
	var message := tr("Coins, unlocks and records will be gone for good.")
	if Save.data.daily_well_owned:
		message += " " + tr("Your Daily Well purchase stays.")
	app.set_overlay(ConfirmScreen.new(app, "Erase everything?", message, "Erase", func() -> void:
		Save.reset_all()
		Sfx.apply_volumes()
		app.show_menu()))
