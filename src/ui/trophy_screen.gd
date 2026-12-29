class_name TrophyScreen extends Page


func _init(a: App) -> void:
	super(a, "Trophies")
	list = scroller()
	scroll_keys = true
	var s: Dictionary = Save.data.stats
	var stats := Kit.panel("card", 22)
	var g := GridContainer.new()
	g.columns = 8 if a.wide() else 4
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	for p: Array in [["Best", s.best], ["Runs", s.runs], ["Defeated", s.kills], ["Bosses", s.bosses], ["Ricochet kills", s.trick], ["Close calls", s.close],
			["Best combo", s.combo], ["Height climbed", s.height]]:
		g.add_child(Kit.expand(Kit.label(p[0], 20, Kit.MUTED, false, true)))
		g.add_child(Kit.label(Kit.commas(int(p[1])), 22, Kit.GOLD))
	stats.add_child(g)
	list.add_child(stats)
	list.add_child(Kit.label(Languages.text("%d of %d earned") % [Save.data.achievements.size(), DB.achievements().size()], 24, Kit.MUTED))
	# Closest to done first; earned ones sink to the bottom.
	var order := DB.achievements()
	order.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _rank(x) > _rank(y))
	var grid := cards()
	list.add_child(grid)
	for a2: Dictionary in order:
		grid.add_child(_row(a2))


static func _rank(a: Dictionary) -> float:
	return -1.0 if a.id in Save.data.achievements else float(Save.data.stats[a.stat]) / float(a.goal)


func _row(a: Dictionary) -> Control:
	var got: bool = a.id in Save.data.achievements
	var card := Kit.panel("card" if not got else "dark", 18)
	var r := Kit.hbox(14)
	var ic := Kit.icon("ui/trophy", 58)
	if not got:
		ic.modulate = Color(0.35, 0.35, 0.4)
	r.add_child(ic)
	var v := Kit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Kit.label(a.name, 25, Kit.GOLD if got else Kit.CREAM))
	v.add_child(Kit.label(Save.achievement_text(a), 20, Kit.MUTED, false, true))
	if not got:
		v.add_child(Kit.bar(float(Save.data.stats[a.stat]) / float(a.goal), Color("5aa9ff"), 18))
	for kind: String in ["character", "gun", "hat", "trail"]:
		for item: Dictionary in Save.items(kind):
			if item.unlock.get("ach", "") == a.id and DB.available(kind, item.id):
				v.add_child(Kit.label(Languages.text("Unlocks %s") % tr(item.name), 19, Color("8fc4ff")))
	r.add_child(v)
	r.add_child(Kit.icon("pickups/coin", 28))
	r.add_child(Kit.label(str(int(a.coins)), 22, Kit.GOLD))
	card.add_child(r)
	return card
