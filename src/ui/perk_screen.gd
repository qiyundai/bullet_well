class_name PerkScreen extends Screen
## Pick one of three (or four). Choices ignore input briefly so a held jump can't pick for you.

var _cards := VBoxContainer.new()
var _reroll := HBoxContainer.new()
var _open_at := 0
var _taken := false
var _ad_used := false


func _init(a: App, choices: Array) -> void:
	super(a)
	dim(0.66)
	frame()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(Kit.centered(Kit.label("Pick a perk", 50, Kit.GOLD, true)))
	_cards.add_theme_constant_override("separation", 14)
	body.add_child(_cards)
	_reroll.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_reroll)
	_open_at = Time.get_ticks_msec()
	Sfx.play("perk")
	_deal(choices)


func _deal(choices: Array) -> void:
	for c in _cards.get_children():
		c.queue_free()
	var i := 0
	for p: Dictionary in choices:
		var b := Kit.button("", "card", _pick.bind(p.id))
		b.custom_minimum_size = Vector2(0, 150)
		var r := Kit.hbox(18)
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(Kit.icon("perks/" + p.id, 96))
		var v := Kit.vbox(4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var have := app.game.perk(p.id)
		v.add_child(Kit.label(p.name, 30, Kit.CREAM))
		v.add_child(Kit.label(p.desc, 22, Kit.MUTED, false, true))
		if have > 0:
			v.add_child(Kit.label("Level %d of %d" % [have + 1, int(p.max)], 19, Color("8be04a")))
		r.add_child(v)
		b.add_child(r)
		_cards.add_child(b)
		b.modulate.a = 0.0
		var t := b.create_tween()
		t.tween_interval(0.07 * i)
		t.tween_property(b, "modulate:a", 1.0, 0.15)
		i += 1
	for c in _reroll.get_children():
		c.queue_free()
	if app.game.rerolls > 0:
		_reroll.add_child(Kit.button("Reroll (%d)" % app.game.rerolls, "blue", func() -> void:
			app.game.rerolls -= 1
			_deal(app.game.perk_choices()), "ui/retry", 26))
	elif not _ad_used and Ads.rewarded_ready() and app.game.challenge.is_empty() and Save.data.stats.runs >= 3:
		_reroll.add_child(Kit.button("Reroll", "blue", _ad_reroll, "ui/video", 26))


func _ad_reroll() -> void:
	if await Ads.show_rewarded():
		_ad_used = true
		_deal(app.game.perk_choices())


func _pick(id: String) -> void:
	if _taken or Time.get_ticks_msec() - _open_at < 350:
		return
	_taken = true
	Haptics.medium()
	app.set_overlay(null)
	app.game.take_perk(id)


func on_back() -> bool:
	return true
