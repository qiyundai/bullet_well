class_name MenuScreen extends Screen

const LEDGE_Y := 0.587      # where the painted ledge sits in the artwork
const WIDE_LEDGE_Y := 0.731

var _logo: TextureRect
var _bg: TextureRect
var _no_ads: Button


func _init(a: App) -> void:
	super(a)
	back_hint = "Quit" if Device.pc else ""
	_bg = TextureRect.new()
	_bg.texture = load("res://assets/brand/%s.webp" % ("menu_wide" if a.wide() else "menu_bg"))
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_bg)
	var hero := HeroView.new(2.6 if a.wide() else 2.5)
	add_child(hero)
	if a.wide():
		_build_wide(hero)
		return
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
	if Device.demo:
		body.add_child(Kit.centered(Kit.label("DEMO", 34, Kit.CREAM, true)))
	if Save.data.stats.best > 0:
		body.add_child(Kit.centered(Kit.label("BEST %d" % Save.data.stats.best, 34, Kit.GOLD, true)))

	# Side buttons.
	var side := Kit.hbox(0)
	var left := Kit.vbox(14)
	var gift := Kit.icon_button("pickups/gift", func() -> void: app.set_screen(GiftScreen.new(app)), "dark", 92)
	if Save.daily_ready() or Save.play_gift_ready():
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
	first = play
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
		nav.add_child(_nav_tile(item))
	body.add_child(nav)

	# Stand the hero on the painted ledge, whatever the aspect ratio crops.
	var place := func() -> void:
		var v := app.view_size()
		var img := _bg.texture.get_size()
		var k := maxf(v.x / img.x, v.y / img.y)
		hero.position = Vector2(v.x * 0.5 - img.x * k * 0.04, v.y * 0.5 + (LEDGE_Y - 0.5) * img.y * k + 2.0)
	resized.connect(place)
	place.call_deferred()


func _nav_tile(item: Array) -> Button:
	var b := Kit.button("", "dark", item[2])
	b.custom_minimum_size = Vector2(0, 118)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := Kit.vbox(2)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(Kit.icon(item[0], 56))
	var cap := Kit.centered(Kit.label(item[1], 18))
	v.add_child(cap)
	cap.ready.connect(func() -> void: Kit.fit(cap, 104.0))
	b.add_child(v)
	if item[3] > 0:
		Kit.badge(b, item[3])
	return b


## Desktop: logo and blob in the light on the left, everything to press on the right.
func _build_wide(hero: HeroView) -> void:
	var left := Kit.vbox(6)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	_logo = TextureRect.new()
	_logo.texture = load("res://assets/brand/logo.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(760, 330)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_logo)
	if Device.demo:
		left.add_child(Kit.centered(Kit.label("DEMO", 34, Kit.CREAM, true)))
	if Save.data.stats.best > 0:
		left.add_child(Kit.centered(Kit.label("BEST %d" % Save.data.stats.best, 40, Kit.GOLD, true)))

	var side := Kit.vbox(16)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	var top := Kit.hbox(12)
	var lv := Kit.panel("dark", 12)
	var lr := Kit.hbox(10)
	lr.add_child(Kit.label("LV %d" % Save.data.level, 26, Kit.GOLD))
	var xp := Kit.bar(float(Save.data.xp) / DB.xp_for_level(Save.data.level), Color("5aa9ff"), 20)
	xp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(xp)
	lv.add_child(lr)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(lv)
	top.add_child(coin_pill())
	lv.add_theme_stylebox_override("panel", Kit.style("dark", 18))
	side.add_child(top)
	first = Kit.button("PLAY", "yellow", func() -> void: app.start_run(), "ui/play", 52)
	first.custom_minimum_size.y = 136
	side.add_child(first)
	var daily := Kit.button("Daily Well", "blue", func() -> void: app.set_screen(ChallengeScreen.new(app)), "ui/calendar", 30)
	daily.custom_minimum_size.y = 88
	if int(Save.data.daily.challenge_won) != Save.today() and Save.data.stats.runs >= 3:
		Kit.badge(daily)
	side.add_child(daily)
	var grid := cards(3)
	for item: Array in [
		["characters/" + Save.data.equipped.character, "Blobs", func() -> void: app.set_screen(CollectionScreen.new(app, "character")), _new_items(["character", "hat", "trail"])],
		["guns/" + Save.data.equipped.gun, "Guns", func() -> void: app.set_screen(CollectionScreen.new(app, "gun")), _new_items(["gun"])],
		["perks/bounty", "Upgrades", func() -> void: app.set_screen(UpgradeScreen.new(app)), 0],
		["ui/list", "Missions", func() -> void: app.set_screen(MissionScreen.new(app)), Save.data.missions.filter(Save.mission_done).size()],
		["ui/trophy", "Trophies", func() -> void: app.set_screen(TrophyScreen.new(app)), 0],
		["pickups/gift", "Gifts", func() -> void: app.set_screen(GiftScreen.new(app)), int(Save.daily_ready()) + int(Save.play_gift_ready())]]:
		var b := _nav_tile(item)
		b.custom_minimum_size.y = 128
		grid.add_child(b)
	side.add_child(grid)
	var row := Kit.hbox(14)
	for p: Array in [["Settings", func() -> void: app.set_screen(SettingsScreen.new(app)), "ui/gear"], ["Quit", app.ask_quit, ""]]:
		var b := Kit.button(p[0], "dark", p[1], p[2], 24)
		b.custom_minimum_size = Vector2(0, 76)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	side.add_child(row)

	var place := func() -> void:
		var v := app.view_size()
		var img := _bg.texture.get_size()
		var k := maxf(v.x / img.x, v.y / img.y)
		var x := v.x * 0.5 + (0.30 - 0.5) * img.x * k
		hero.position = Vector2(x, v.y * 0.5 + (WIDE_LEDGE_Y - 0.5) * img.y * k + 2.0)
		left.position = Vector2(x - 380.0, v.y * 0.045)
		var w := 540.0
		side.position = Vector2(v.x - w - maxf(70.0, (v.x - 1728.0) * 0.25 + 70.0), 30.0)
		side.size = Vector2(w, v.y - 60.0)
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
