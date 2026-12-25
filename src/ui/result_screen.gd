class_name ResultScreen extends Dialog

var _run: Dictionary
var _coin_label: Label
var _double: Button
var _claimed := false


func _init(a: App, run: Dictionary, out: Dictionary, won: int) -> void:
	super(a, 0.62)
	back_hint = "Menu"
	_run = run
	var best: int = Save.data.stats.best
	if out.record and run.score > 0:
		title("New best!", 46, Kit.GOLD)
		Sfx.play("unlock")
	else:
		title(["Ouch", "Self-inflicted", "Physics wins", "Bad bounce", "So close"].pick_random(), 42)
	var big := Kit.centered(Kit.label("0", 110, Color.WHITE, true))
	box.add_child(big)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: big.text = str(int(v)), 0.0, float(run.score), minf(0.9, 0.2 + run.score * 0.01))
	if not out.record:
		text("Best %d" % best, 24)

	var line := Kit.hbox(26)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for p: Array in [["ui/skull", str(run.kills)], ["pickups/coin", str(run.coins)], ["perks/adrenaline", str(run.close)]]:
		var r := Kit.hbox(6)
		r.add_child(Kit.icon(p[0], 38))
		var l := Kit.label(p[1], 28, Kit.GOLD if p[0] == "pickups/coin" else Kit.CREAM)
		if p[0] == "pickups/coin":
			_coin_label = l
		r.add_child(l)
		line.add_child(r)
	box.add_child(line)

	if won > 0:
		text("Daily challenge won! +%d coins" % won, 25, Color("8be04a"))

	# Level bar animates from where it was.
	var lr := Kit.hbox(10)
	var lv := Kit.label("LV %d" % int(out.before.level), 24, Color("8fc4ff"))
	lr.add_child(lv)
	var bar := Kit.bar(float(out.before.xp) / DB.xp_for_level(int(out.before.level)), Color("5aa9ff"), 26)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(bar)
	lr.add_child(Kit.label("+%d XP" % int(out.xp), 20, Kit.MUTED))
	box.add_child(lr)
	var t2 := create_tween()
	t2.tween_interval(0.5)
	for i: int in out.levels:
		t2.tween_property(bar, "value", 1.0, 0.35)
		t2.tween_callback(func() -> void:
			bar.value = 0.0
			lv.text = "LV %d" % (int(out.before.level) + i + 1)
			Sfx.play("levelup" if Sfx.has("levelup") else "unlock"))
	t2.tween_property(bar, "value", float(Save.data.xp) / DB.xp_for_level(Save.data.level), 0.4)

	var gifts := HFlowContainer.new()
	gifts.add_theme_constant_override("h_separation", 12)
	gifts.add_theme_constant_override("v_separation", 12)
	gifts.alignment = FlowContainer.ALIGNMENT_CENTER
	for r: Dictionary in out.rewards:
		if r.type == "item" and gifts.get_child_count() < 4:
			var p := Kit.panel("green", 10)
			var v := Kit.vbox(0)
			var ic := Kit.icon({"character": "characters/", "gun": "guns/", "hat": "hats/", "trail": ""}[r.kind] + (r.data.id if r.kind != "trail" else "pickups/star"), 66)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(ic)
			v.add_child(Kit.centered(Kit.label(r.data.name, 18)))
			p.add_child(v)
			gifts.add_child(p)
	if gifts.get_child_count() > 0:
		text("Unlocked", 26, Color("8be04a"))
		box.add_child(gifts)
	else:
		_next_goal()

	var done := 0
	for m: Dictionary in Save.data.missions:
		if Save.mission_done(m):
			done += 1
	if done > 0:
		action("%d mission%s ready" % [done, "" if done == 1 else "s"], "purple", func() -> void:
			app.leave_results(func() -> void:
				app.show_menu()
				app.set_screen(MissionScreen.new(app))), "ui/list", 24)

	if run.coins >= 10 and Ads.rewarded_ready():
		_double = action("Double coins", "blue", _watch, "ui/video", 28)
	var row := Kit.hbox(14)
	var home := Kit.icon_button("ui/home", func() -> void: app.leave_results(app.show_menu), "dark", 112)
	row.add_child(home)
	var again := Kit.button("Again", "yellow", func() -> void: app.leave_results(app.start_run.bind(app.game.challenge)), "ui/retry", 42)
	again.custom_minimum_size.y = 112
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(again)
	first = again
	box.add_child(row)


## Always leave the player with something nearby to aim for.
func _next_goal() -> void:
	var pick := {}
	var why := ""
	var kind := ""
	var near := INF
	for k: String in ["character", "gun", "hat", "trail"]:
		for item: Dictionary in Save.items(k):
			if Save.owns(k, item.id) or item.unlock.has("ach") or not DB.available(k, item.id):
				continue
			var d: float
			if item.unlock.has("coins"):
				d = maxf(0.0, item.unlock.coins - Save.data.coins) / 60.0
			else:
				d = (item.unlock.level - Save.data.level) * 3.0
			if d < near:
				near = d
				pick = item
				kind = k
				why = ("%s coins to go" % Kit.commas(int(item.unlock.coins) - Save.data.coins) if Save.data.coins < item.unlock.coins else "You can afford this!") \
					if item.unlock.has("coins") else "Unlocks at level %d" % int(item.unlock.level)
	if pick.is_empty():
		if Device.demo and Save.KINDS.keys().all(func(k: String) -> bool: return Save.data.owned[k].size() >= DB.DEMO[k].size()):
			text("Demo complete!", 26, Color("8be04a"))
			text("The full game has %d more unlocks and %d more stages." % [_full_game_unlocks(), DB.BIOMES.size() - DB.stages()], 20)
		return
	var p := Kit.panel("dark", 14)
	var r := Kit.hbox(14)
	r.add_child(Kit.icon({"character": "characters/", "gun": "guns/", "hat": "hats/", "trail": ""}[kind] + (pick.id if kind != "trail" else "pickups/star"), 60))
	var v := Kit.vbox(0)
	v.add_child(Kit.label("Next: %s" % pick.name, 24))
	v.add_child(Kit.label(why, 20, Kit.GOLD))
	r.add_child(v)
	p.add_child(r)
	box.add_child(p)


static func _full_game_unlocks() -> int:
	var n := 0
	for k: String in Save.KINDS:
		n += Save.items(k).filter(func(i: Dictionary) -> bool: return not DB.available(k, i.id)).size()
	return n


func _watch() -> void:
	if _claimed:
		return
	if await Ads.show_rewarded():
		_claimed = true
		Save.add_coins(_run.coins)
		Save.flush()
		_coin_label.text = str(int(_run.coins) * 2)
		_double.disabled = true
		Kit.set_text(_double, "Doubled!")
		Sfx.play("unlock")


func on_back() -> bool:
	app.leave_results(app.show_menu)
	return true
