class_name PauseScreen extends Dialog


func _init(a: App) -> void:
	super(a)
	back_hint = "Resume"
	title("Paused", 54)
	var g := a.game
	# Many perks on a wide screen: a wider card with four columns, so the buttons stay in view.
	var many := a.wide() and g.perks.size() > 8
	if many:
		column = 1320.0
	var held := cards(4 if many else 2)
	if not g.perks.is_empty():
		if a.wide() or g.perks.size() <= 6:
			box.add_child(held)
		else:
			# A long list scrolls so the buttons always stay on screen.
			var s := ScrollContainer.new()
			s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			s.scroll_deadzone = 12
			s.custom_minimum_size.y = a.view_size().y * 0.36
			s.add_child(held)
			box.add_child(s)
		for p: Dictionary in DB.PERKS:
			if g.perk(p.id) > 0:
				var r := Kit.hbox(12)
				r.add_child(Kit.icon("perks/" + p.id, 46))
				var v := Kit.vbox(0)
				v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				v.add_child(Kit.label(tr(p.name) + (" x%d" % g.perk(p.id) if g.perk(p.id) > 1 else ""), 22))
				v.add_child(Kit.label(p.desc, 17, Kit.MUTED, false, true))
				r.add_child(v)
				held.add_child(r)
	if not Device.pc and TouchControls.scheme() != "buttons":
		box.add_child(ResponseDial.new())
	action("Resume", "yellow", app.resume, "ui/play", 36)
	var restart := action("Scores", "blue", app.show_leaderboard, "ui/trophy") if g.ranked() else action("Restart", "blue", app.start_run.bind(g.challenge), "ui/retry")
	var leave := action("Quit", "dark", app.show_menu, "ui/home")
	if a.wide():
		var pair := Kit.hbox(16)
		box.add_child(pair)
		for b: Button in [restart, leave]:
			b.reparent(pair, false)
			Kit.expand(b)
	var row := Kit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for p: Array in [["ui/music", "music", 0.7], ["ui/sound", "sfx", 0.9]]:
		var b := Kit.icon_button(p[0], func() -> void: pass, "dark", 84)
		var paint := func() -> void: b.modulate.a = 1.0 if float(Save.setting(p[1])) > 0.0 else 0.4
		b.pressed.connect(func() -> void:
			Save.set_setting(p[1], 0.0 if float(Save.setting(p[1])) > 0.0 else p[2])
			Sfx.apply_volumes()
			paint.call())
		paint.call()
		row.add_child(b)
	box.add_child(row)


func on_back() -> bool:
	app.resume()
	return true
