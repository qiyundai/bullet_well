class_name MissionScreen extends Page


func _init(a: App) -> void:
	super(a, "Missions")
	body.add_child(Kit.label("Finish one and a new one takes its place.", 22, Kit.MUTED, false, true))
	list = scroller()
	_fill()


func _fill() -> void:
	clear(list)
	scroll_keys = true
	for i: int in Save.data.missions.size():
		list.add_child(row(Save.data.missions[i], _claim.bind(i)))
	list.add_child(Kit.centered(Kit.label(Languages.text("%d completed") % Save.data.stats.missions, 22, Kit.MUTED)))


func _claim(i: int) -> void:
	if Save.claim_mission(i) > 0:
		Sfx.play("unlock")
		Haptics.medium()
		_fill()


static func row(m: Dictionary, claim: Callable) -> Control:
	var done := Save.mission_done(m)
	var card := Kit.panel("card", 20)
	var r := Kit.hbox(14)
	var v := Kit.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Kit.label(Save.mission_text(m), 25, Kit.CREAM, false, true))
	var pr := Kit.hbox(10)
	var bar := Kit.bar(float(m.progress) / float(m.goal), Color("8be04a") if done else Color("5aa9ff"), 24)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr.add_child(bar)
	pr.add_child(Kit.label("%d/%d" % [int(m.progress), int(m.goal)], 20, Kit.MUTED))
	v.add_child(pr)
	r.add_child(v)
	if done and claim.is_valid():
		var b := Kit.button("+%d" % int(m.coins), "green", claim, "pickups/coin", 24)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(b)
	else:
		r.add_child(Kit.icon("pickups/coin", 30))
		r.add_child(Kit.label(str(int(m.coins)), 24, Kit.GOLD))
	card.add_child(r)
	return card
