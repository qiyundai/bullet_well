class_name ChallengeScreen extends Page


var _actions := Kit.vbox(10)


func _init(a: App) -> void:
	super(a, "Daily Well")
	var c := Save.daily_challenge()
	var won: bool = int(Save.data.daily.challenge_won) == c.day
	var best: int = Save.data.daily.challenge_best if int(Save.data.daily.challenge_day) == c.day else 0
	var info := "Free Sunday  /  Ends at 00:00 UTC" if Save.free_sunday() else "Unlimited tries. No revives."
	body.add_child(Kit.centered(Kit.label(info, 23, Kit.GOLD if Save.free_sunday() else Kit.MUTED, false, true)))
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
			["ui/calendar", "Weather", tr(ev.name).capitalize(), "This event keeps coming back."]]:
		var card := Kit.panel("card", 20)
		var row := Kit.hbox(18)
		row.add_child(Kit.icon(r[0], 88))
		var v := Kit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Kit.label(r[1], 20, Kit.MUTED))
		v.add_child(Kit.label(r[2], 28, Kit.GOLD, false, true))
		v.add_child(Kit.label(r[3], 20, Kit.CREAM, false, true))
		row.add_child(v)
		card.add_child(row)
		rules.add_child(card)
	if not a.wide():
		goal.add_child(Kit.spacer())
	goal.add_child(Kit.centered(Kit.label(Languages.text("Score %d") % int(c.goal), 58, Kit.CREAM, true)))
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
		goal.add_child(Kit.centered(Kit.label(Languages.text("Your best today: %d") % best, 24, Kit.MUTED)))
	if not a.wide():
		goal.add_child(Kit.spacer())
	else:
		body.add_child(Kit.spacer())
	goal.add_child(_actions)
	Iap.changed.connect(_refresh_actions)
	_refresh_actions()
	if Iap.available():
		Counts.add("shop:view")


func _refresh_actions() -> void:
	clear(_actions)
	if Iap.daily_available():
		var play := Kit.button("PLAY", "yellow", func() -> void: app.start_run(Save.daily_challenge()), "ui/play", 44)
		play.custom_minimum_size.y = 120
		_actions.add_child(play)
		if Leaderboard.enabled():
			_actions.add_child(Kit.button("Global scores", "blue", app.show_leaderboard, "ui/trophy", 28))
		if Iap.store_required and not Save.data.daily_well_owned and Iap.price != "":
			var unlock := Kit.button(Languages.text("Unlock every day  %s") % Iap.price, "purple", Iap.buy, "ui/lock", 28)
			unlock.disabled = Iap.busy
			_actions.add_child(unlock)
		first = play
		return
	_actions.add_child(Kit.centered(Kit.label("Free Sundays (UTC)  /  Unlock every day", 22, Kit.CREAM, false, true)))
	if Iap.busy:
		var checking := Kit.button("Checking store…", "dark", Callable(), "ui/lock", 28)
		checking.disabled = true
		first = checking
	elif Iap.available():
		first = Kit.button(Languages.text("Unlock  %s") % Iap.price, "yellow", Iap.buy, "ui/lock", 32)
	else:
		first = Kit.button("Retry store", "blue", Iap.retry, "ui/retry", 28)
	_actions.add_child(first)
	if Iap.can_restore():
		_actions.add_child(Kit.button("Restore purchase", "dark", Iap.restore, "", 24))
