class_name UpgradeScreen extends Page


func _init(a: App) -> void:
	super(a, "Upgrades")
	body.add_child(Kit.label("Permanent. They work in every run.", 22, Kit.MUTED))
	list = scroller()
	_fill()


func _fill() -> void:
	clear(list)
	var grid := cards()
	list.add_child(grid)
	for u: Dictionary in DB.UPGRADES:
		var lv := Save.upgrade_level(u.id)
		var card := Kit.panel("card", 20)
		var r := Kit.hbox(16)
		r.add_child(Kit.icon(u.icon, 74))
		var v := Kit.vbox(6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Kit.label(u.name, 27))
		v.add_child(Kit.label(u.desc, 20, Kit.MUTED, false, true))
		var pips := Kit.hbox(6)
		for i: int in u.costs.size():
			var p := Kit.bar(1.0 if i < lv else 0.0, Color("8be04a"), 18)
			p.custom_minimum_size.x = 38
			pips.add_child(p)
		v.add_child(pips)
		r.add_child(v)
		if lv < DB.upgrade_max(u):
			var b := Kit.price_button(int(u.costs[lv]), func() -> void:
				if Save.buy_upgrade(u.id):
					Sfx.play("unlock")
					Haptics.medium()
					_fill())
			b.custom_minimum_size.x = 150
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(b)
		else:
			var m := Kit.centered(Kit.label("MAX", 28, Kit.GOLD, true))
			if lv < u.costs.size():
				m = Kit.centered(Kit.label("More in the full game", 19, Color("ffb3a0"), false, true))
			m.custom_minimum_size.x = 150
			m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			r.add_child(m)
		card.add_child(r)
		grid.add_child(card)
