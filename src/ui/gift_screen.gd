class_name GiftScreen extends Page


func _init(a: App) -> void:
	super(a, "Gifts")
	list = scroller()
	_fill()


func _fill() -> void:
	clear(list)
	var streak: int = Save.data.daily.streak
	var ready := Save.daily_ready()
	list.add_child(Kit.label("Daily gift", 30, Kit.CREAM, true))
	list.add_child(Kit.label("Miss a day? Your place is kept.", 21, Kit.MUTED, false, true))
	var g := GridContainer.new()
	g.columns = 7 if app.wide() else 4
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	var n := DB.DAILY_REWARDS.size()
	var at := streak % n
	# After claiming day 7 show the finished week until tomorrow.
	if not ready and at == 0 and streak > 0:
		at = n
	for i in n:
		var taken := i < at
		var p := Kit.panel("green" if i == at and ready else "dark" if taken else "card", 12)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := Kit.vbox(4)
		v.add_child(Kit.centered(Kit.label(Languages.text("Day %d") % (i + 1), 20)))
		var ic := Kit.icon("pickups/chest" if i == n - 1 else "pickups/coin", 60)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		v.add_child(Kit.centered(Kit.fit(Kit.label("Taken" if taken else str(DB.DAILY_REWARDS[i]), 22, Kit.MUTED if taken else Kit.GOLD), 110.0)))
		p.add_child(v)
		if taken:
			p.modulate.a = 0.6
		g.add_child(p)
	list.add_child(g)
	if ready:
		list.add_child(Kit.button("Claim", "green", func() -> void:
			var c := Save.claim_daily()
			app.toast("pickups/gift", Languages.text("+%d coins") % c, "See you tomorrow")
			_fill(), "pickups/gift", 32))
	else:
		list.add_child(Kit.centered(Kit.label("Next gift tomorrow", 24, Kit.MUTED)))
	list.add_child(Kit.spacer(12))

	list.add_child(Kit.label("Bonus gifts", 30, Kit.CREAM, true))
	var runs := Save.runs_today()
	var claimed: int = Save.data.daily.gifts_claimed
	list.add_child(Kit.label("Earned by playing. They reset every day.", 21, Kit.MUTED, false, true))
	var grid := cards(3)
	list.add_child(grid)
	for i: int in Save.PLAY_GIFTS.size():
		var goal: int = Save.PLAY_GIFTS[i]
		var p := Kit.panel("card" if i >= claimed else "dark", 20)
		var v := Kit.vbox(10)
		v.add_child(Kit.centered(Kit.label(Languages.text("Finish %d runs") % goal, 25)))
		v.add_child(Kit.bar(float(runs) / goal, Color("8be04a") if runs >= goal else Color("5aa9ff"), 24))
		if i < claimed:
			v.add_child(Kit.centered(Kit.label("Taken", 24, Kit.MUTED)))
		elif i == claimed and runs >= goal:
			v.add_child(Kit.button("+%d" % (80 + int(Save.data.level) * 5), "green", func() -> void:
				app.toast("pickups/coin", Languages.text("+%d coins") % Save.claim_play_gift(), "")
				_fill(), "pickups/coin", 26))
		else:
			v.add_child(Kit.centered(Kit.label("%d / %d" % [mini(runs, goal), goal], 24, Kit.MUTED)))
		p.add_child(v)
		grid.add_child(p)
