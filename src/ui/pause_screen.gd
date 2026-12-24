class_name PauseScreen extends Dialog


func _init(a: App) -> void:
	super(a)
	title("Paused", 54)
	var g := a.game
	if not g.perks.is_empty():
		for p: Dictionary in DB.PERKS:
			if g.perk(p.id) > 0:
				var r := Kit.hbox(12)
				r.add_child(Kit.icon("perks/" + p.id, 46))
				var v := Kit.vbox(0)
				v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				v.add_child(Kit.label(p.name + (" x%d" % g.perk(p.id) if g.perk(p.id) > 1 else ""), 22))
				v.add_child(Kit.label(p.desc, 17, Kit.MUTED, false, true))
				r.add_child(v)
				box.add_child(r)
	action("Resume", "yellow", app.resume, "ui/play", 36)
	action("Restart", "blue", func() -> void: app.start_run(g.challenge), "ui/retry")
	action("Quit", "dark", app.show_menu, "ui/home")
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
