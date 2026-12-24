class_name ChallengeScreen extends Page


func _init(a: App) -> void:
	super(a, "Daily Well")
	var c := Save.daily_challenge()
	var won: bool = int(Save.data.daily.challenge_won) == Save.today()
	var best: int = Save.data.daily.challenge_best if int(Save.data.daily.challenge_day) == Save.today() else 0
	body.add_child(Kit.label("A new set of rules every day. No revives, unlimited tries.", 23, Kit.MUTED, false, true))
	# Wide: rules on the left, the goal and Play on the right.
	var rules: Container = body
	var goal: Container = body
	if a.wide():
		body.add_child(Kit.spacer())
		var split := Kit.hbox(60)
		body.add_child(split)
		rules = Kit.expand(Kit.vbox(16))
		goal = Kit.expand(Kit.vbox(22))
		goal.alignment = BoxContainer.ALIGNMENT_CENTER
		split.add_child(rules)
		split.add_child(goal)
	var gun := DB.find(DB.GUNS, c.gun)
	var perk := DB.find(DB.PERKS, c.perk)
	var ev: Dictionary = DB.EVENTS[c.event]
	for r: Array in [["guns/" + gun.id, "Gun", gun.name, gun.desc], ["perks/" + perk.id, "Free perk", perk.name, perk.desc],
			["ui/calendar", "Weather", String(ev.name).capitalize(), "This event keeps coming back."]]:
		var card := Kit.panel("card", 20)
		var row := Kit.hbox(18)
		row.add_child(Kit.icon(r[0], 88))
		var v := Kit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Kit.label(r[1], 20, Kit.MUTED))
		v.add_child(Kit.label(r[2], 28, Kit.GOLD))
		v.add_child(Kit.label(r[3], 20, Kit.CREAM, false, true))
		row.add_child(v)
		card.add_child(row)
		rules.add_child(card)
	if not a.wide():
		goal.add_child(Kit.spacer())
	goal.add_child(Kit.centered(Kit.label("Score %d" % int(c.goal), 58, Kit.CREAM, true)))
	var rr := Kit.hbox(8)
	rr.alignment = BoxContainer.ALIGNMENT_CENTER
	if won:
		rr.add_child(Kit.label("Won today!", 28, Color("8be04a")))
	else:
		rr.add_child(Kit.label("to win", 26, Kit.MUTED))
		rr.add_child(Kit.icon("pickups/coin", 38))
		rr.add_child(Kit.label(str(int(c.coins)), 30, Kit.GOLD))
	goal.add_child(rr)
	if best > 0:
		goal.add_child(Kit.centered(Kit.label("Your best today: %d" % best, 24, Kit.MUTED)))
	if not a.wide():
		goal.add_child(Kit.spacer())
	else:
		body.add_child(Kit.spacer())
	var b := Kit.button("PLAY", "yellow", func() -> void: app.start_run(c), "ui/play", 44)
	b.custom_minimum_size.y = 120
	goal.add_child(b)
	first = b
