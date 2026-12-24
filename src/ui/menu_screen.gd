class_name MenuScreen extends Screen

const LEDGE_Y := 0.587      # where the painted ledge sits in the artwork

var _logo: TextureRect
var _bg: TextureRect
var _no_ads: Button


func _init(a: App) -> void:
	super(a)
	_bg = TextureRect.new()
	_bg.texture = load("res://assets/brand/menu_bg.webp")
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_bg)
	var hero := HeroView.new(2.5)
	add_child(hero)
	frame()

	# Top bar: level, coins, settings.
	var top := Kit.hbox(12)
	var lv := Kit.panel("dark", 12)
	var lr := Kit.hbox(10)
	lr.add_child(Kit.label("LV %d" % Save.data.level, 26, Kit.GOLD))
	var xp := Kit.bar(float(Save.data.xp) / DB.xp_for_level(Save.data.level), Color("5aa9ff"), 20)
	xp.custom_minimum_size.x = 120
	lr.add_child(xp)
	lv.add_child(lr)
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lv)
	top.add_child(Kit.expand(Control.new()))
	top.add_child(coin_pill())
	top.add_child(Kit.icon_button("ui/gear", func() -> void: app.set_screen(SettingsScreen.new(app))))
	body.add_child(top)

	_logo = TextureRect.new()
	_logo.texture = load("res://assets/brand/logo.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(0, 280)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_logo)
	if Save.data.stats.best > 0:
		body.add_child(Kit.centered(Kit.label("BEST %d" % Save.data.stats.best, 34, Kit.GOLD, true)))

	# Side buttons.
	var side := Kit.hbox(0)
	var left := Kit.vbox(14)
	var gift := Kit.icon_button("pickups/gift", func() -> void: app.set_screen(GiftScreen.new(app)), "dark", 92)
	if Save.daily_ready():
		Kit.badge(gift)
	left.add_child(gift)
	var daily := Kit.icon_button("ui/calendar", func() -> void: app.set_screen(ChallengeScreen.new(app)), "dark", 92)
	if int(Save.data.daily.challenge_won) != Save.today() and Save.data.stats.runs >= 3:
		Kit.badge(daily)
	left.add_child(daily)
	_no_ads = Kit.icon_button("ui/video", Iap.buy, "purple", 92)
	_no_ads.get_node("Row").visible = false
	var na := Kit.centered(Kit.label("NO\nADS", 22, Color.WHITE))
	na.set_anchors_preset(Control.PRESET_FULL_RECT)
	na.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_no_ads.add_child(na)
	_no_ads.visible = Iap.available()
	Iap.changed.connect(_on_iap)
	left.add_child(_no_ads)
	side.add_child(Kit.expand(Control.new()))
	side.add_child(left)
	body.add_child(side)
	body.add_child(Kit.spacer())

	var play := Kit.button("PLAY", "yellow", func() -> void: app.start_run(), "ui/play", 52)
	play.custom_minimum_size = Vector2(400, 132)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(play)
	var pulse := play.create_tween().set_loops()
	pulse.tween_property(play, "rotation", 0.012, 0.7).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(play, "rotation", -0.012, 0.7).set_trans(Tween.TRANS_SINE)
	play.resized.connect(func() -> void: play.pivot_offset = play.size * 0.5)

	var nav := Kit.hbox(10)
	for item: Array in [
		["characters/" + Save.data.equipped.character, "Blobs", func() -> void: app.set_screen(CollectionScreen.new(app, "character")), _new_items(["character", "hat", "trail"])],
		["guns/" + Save.data.equipped.gun, "Guns", func() -> void: app.set_screen(CollectionScreen.new(app, "gun")), _new_items(["gun"])],
		["perks/bounty", "Upgrades", func() -> void: app.set_screen(UpgradeScreen.new(app)), 0],
		["ui/list", "Missions", func() -> void: app.set_screen(MissionScreen.new(app)), Save.data.missions.filter(Save.mission_done).size()],
		["ui/trophy", "Trophies", func() -> void: app.set_screen(TrophyScreen.new(app)), 0]]:
		var b := Kit.button("", "dark", item[2])
		b.custom_minimum_size = Vector2(0, 118)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := Kit.vbox(2)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Kit.icon(item[0], 56)
		v.add_child(ic)
		var cap := Kit.centered(Kit.label(item[1], 18))
		cap.ready.connect(func() -> void: Kit.fit(cap, 104.0))
		v.add_child(cap)
		b.add_child(v)
		if item[3] > 0:
			Kit.badge(b, item[3])
		nav.add_child(b)
	body.add_child(nav)

	# Stand the hero on the painted ledge, whatever the aspect ratio crops.
	var place := func() -> void:
		var v := app.view_size()
		var img := _bg.texture.get_size()
		var k := maxf(v.x / img.x, v.y / img.y)
		hero.position = Vector2(v.x * 0.5 - img.x * k * 0.04, v.y * 0.5 + (LEDGE_Y - 0.5) * img.y * k + 2.0)
	resized.connect(place)
	place.call_deferred()


func _ready() -> void:
	await get_tree().process_frame
	_logo.pivot_offset = _logo.size * 0.5
	_logo.scale = Vector2(1.25, 1.25)
	_logo.create_tween().tween_property(_logo, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_iap() -> void:
	_no_ads.visible = Iap.available()


static func _new_items(kinds: Array) -> int:
	var n := 0
	for kind: String in kinds:
		for id: String in Save.data.owned[kind]:
			if not (kind + id) in Save.data.seen and not Save.items(kind)[0].id == id:
				n += 1
	return n
