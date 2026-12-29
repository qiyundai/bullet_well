class_name Hud extends Control
## In-run display plus touch controls.

var app: App
var game: Game
var _score: Label
var _coins: Label
var _combo: Label
var _combo_bar: ProgressBar
var _biome_bar: ProgressBar
var _powers: HBoxContainer
var _perks: Container
var _perk_width := 0.0
var _place: Label
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _boss_name: Label
var _dark: ColorRect
var _touch: TouchControls
var _chips := {}
var _perk_sig := ""
var _banner_tween: Tween
var _hint: Label
var _hint_step := 0
var _best_said := false


func _init(a: App, g: Game) -> void:
	app = a
	game = g
	layout_direction = LAYOUT_DIRECTION_LTR
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var safe := app.safe_margins()
	# The prototype's giant score stays behind the action.
	var back := CanvasLayer.new()
	back.layer = -5
	add_child(back)
	_score = Kit.centered(Kit.label("0", 200, Color(1, 1, 1, 0.3)))
	_score.add_theme_font_override("font", Kit.HEAD)
	_score.set_anchors_preset(Control.PRESET_FULL_RECT)
	_score.offset_top = 210 + safe.x
	back.add_child(_score)

	_dark = ColorRect.new()
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = "shader_type canvas_item; uniform vec2 at; uniform vec2 view; uniform float amount;
void fragment(){ float d = distance(UV * view, at); COLOR = vec4(0.02, 0.01, 0.03, amount * smoothstep(150.0, 330.0, d)); }"
	_dark.material = mat
	_dark.visible = false
	add_child(_dark)

	_touch = TouchControls.new(game)
	add_child(_touch)

	if game.wide:
		_build_wide()
	else:
		_build_tall(safe)

	_banner = Kit.vbox(4)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -340
	_banner.offset_right = 340
	_banner.offset_top = app.view_size().y * 0.27
	_banner_title = Kit.centered(Kit.label("", 50, Color.WHITE, true, true))
	_banner_sub = Kit.centered(Kit.label("", 26, Kit.CREAM, false, true))
	_banner_sub.add_theme_constant_override("outline_size", 10)
	_banner_sub.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_child(_banner_title)
	_banner.add_child(_banner_sub)
	_banner.modulate.a = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	game.banner.connect(show_banner)
	game.perk_offered.connect(func(_c: Array) -> void:
		if _banner_tween != null:
			_banner_tween.kill()
		_banner.modulate.a = 0.0)

	if game.ranked():
		show_banner("RANKED", "Daily Well", Kit.GOLD)
	elif not Save.data.tutorial_done:
		_hint = Kit.centered(Kit.label("", 30, Color.WHITE, false, true))
		_hint.add_theme_constant_override("outline_size", 14)
		_hint.add_theme_color_override("font_outline_color", Color.BLACK)
		_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
		_hint.offset_top = app.view_size().y * 0.42
		_hint.offset_left = 80
		_hint.offset_right = -80
		add_child(_hint)
	elif not game.challenge.is_empty():
		show_banner("DAILY CHALLENGE", Languages.text("Beat %d to win") % int(game.challenge.goal), Kit.GOLD)
	else:
		show_banner(game.biome.name, "", game.biome.tint)


func _build_tall(safe: Vector2) -> void:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var side := int(maxf(18.0, (app.view_size().x - 720.0) * 0.5 + 18.0))
	for s: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, side)
	m.add_theme_constant_override("margin_top", int(safe.x) + 16)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	var v := Kit.vbox(8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)

	var top := Kit.hbox(12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := Kit.panel("dark", 12)
	var r := Kit.hbox(8)
	r.add_child(Kit.icon("pickups/coin", 32))
	_coins = Kit.label("0", 26, Kit.GOLD)
	_coins.custom_minimum_size.x = 44
	r.add_child(_coins)
	pill.add_child(r)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pill)
	_biome_bar = Kit.bar(0.0, Color.WHITE, 20)
	_biome_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_biome_bar)
	top.add_child(Kit.icon_button("ui/pause", app.pause, "dark", 80))
	v.add_child(top)

	_boss_box = Kit.vbox(2)
	_boss_name = Kit.centered(Kit.label("", 24, Color("ff8a8f"), true))
	_boss_bar = Kit.bar(1.0, Color("ff4b55"), 26)
	_boss_box.add_child(_boss_name)
	_boss_box.add_child(_boss_bar)
	_boss_box.visible = false
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_boss_box)

	_powers = Kit.hbox(8)
	_powers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_powers)
	_perks = HFlowContainer.new()
	_perks.add_theme_constant_override("h_separation", 2)
	_perks.add_theme_constant_override("v_separation", 2)
	_perks.modulate.a = 0.85
	_perks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_perks)

	_combo = Kit.label("", 40, Kit.GOLD, true)
	_combo_bar = Kit.bar(1.0, Kit.GOLD, 14)
	_combo_bar.custom_minimum_size.x = 130
	_combo_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(_combo)
	v.add_child(_combo_bar)


## Desktop: everything lives beside the well, so nothing covers the action.
func _build_wide() -> void:
	var view := app.view_size()
	var gap := (view.x - (Game.RIGHT - Game.LEFT) * game.zoom) * 0.5
	# Keep clear of the lit part of the wall.
	var w := clampf(gap - 200.0, 170.0, 300.0)
	var inset := maxf(20.0, minf(gap - 176.0 - w, 70.0))
	var left := Kit.vbox(14)
	left.custom_minimum_size.x = w
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	left.position = Vector2(inset, 34)
	_place = Kit.label("", 24, Kit.CREAM)
	left.add_child(_place)
	_biome_bar = Kit.bar(0.0, Color.WHITE, 24)
	left.add_child(_biome_bar)
	var r := Kit.hbox(10)
	r.add_child(Kit.icon("pickups/coin", 42))
	_coins = Kit.label("0", 34, Kit.GOLD)
	r.add_child(_coins)
	left.add_child(r)
	_powers = Kit.hbox(8)
	left.add_child(_powers)
	_combo = Kit.label("", 64, Kit.GOLD, true)
	_combo_bar = Kit.bar(1.0, Kit.GOLD, 18)
	left.add_child(_combo)
	left.add_child(_combo_bar)

	var right := Kit.vbox(12)
	right.custom_minimum_size.x = w
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right)
	right.position = Vector2(view.x - inset - w, 34)
	var row := Kit.hbox(12)
	var best := Kit.label(Languages.text("BEST %d") % Save.data.stats.best if Save.data.stats.best > 0 else "", 26, Kit.MUTED)
	best.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	best.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.fit(best, w - 72.0 - 12.0)
	row.add_child(best)
	var pause := Kit.icon_button("ui/pause", app.pause, "dark", 72)
	pause.focus_mode = Control.FOCUS_NONE
	row.add_child(pause)
	right.add_child(row)
	_perks = Kit.vbox(8)
	_perk_width = inset + w - 50.0 - 14.0
	_perks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_perks)

	_boss_box = Kit.vbox(2)
	_boss_name = Kit.centered(Kit.label("", 28, Color("ff8a8f"), true))
	_boss_bar = Kit.bar(1.0, Color("ff4b55"), 28)
	_boss_box.add_child(_boss_name)
	_boss_box.add_child(_boss_bar)
	_boss_box.visible = false
	_boss_box.custom_minimum_size.x = 580
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss_box)
	_boss_box.position = Vector2(view.x * 0.5 - 290.0, 20)


func show_banner(title: String, sub: String, color: Color) -> void:
	_banner_title.text = tr(title)
	_banner_title.add_theme_color_override("font_color", color.lightened(0.25))
	_banner_sub.text = tr(sub)
	if _banner_tween != null:
		_banner_tween.kill()
	_banner.pivot_offset = Vector2(340, 40)
	_banner.scale = Vector2(1.5, 1.5)
	_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.parallel().tween_property(_banner, "modulate:a", 1.0, 0.12)
	_banner_tween.tween_interval(1.7)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.35)


func _process(_dt: float) -> void:
	if not is_instance_valid(game):
		return
	_score.text = str(game.score)
	_coins.text = str(int(game.run.coins))
	var a := DB.biome_start(game.biome_idx)
	var b := DB.biome_start(game.biome_idx + 1)
	_biome_bar.value = float(game.score - a) / float(b - a)
	if _place != null and _place.text != tr(game.biome.name):
		_place.text = tr(game.biome.name)
		_place.add_theme_font_size_override("font_size", 24)
		Kit.fit(_place, _perk_width + 50.0)
	_combo.text = "x%d" % game.combo if game.combo > 1 else ""
	_combo_bar.visible = game.combo > 1
	_combo_bar.value = game.combo_left / (Game.COMBO_TIME + 0.5 * game.upgrade_level("nerve"))
	_boss_box.visible = game.boss != null and game.boss.alive
	if _boss_box.visible:
		_boss_name.text = tr(DB.BOSSES[game.boss.id].name)
		_boss_bar.value = float(game.boss.hp) / game.boss.max_hp
	_dark.visible = game.event == "blackout"
	if _dark.visible:
		var v := app.view_size()
		var mat: ShaderMaterial = _dark.material
		mat.set_shader_parameter("view", v)
		mat.set_shader_parameter("at", v * 0.5 + (game.player.position - Vector2(Game.MID, game.cam_y)) * game.zoom)
		mat.set_shader_parameter("amount", 0.93 * clampf(minf(game.event_left, float(DB.EVENTS.blackout.time) - game.event_left) * 2.0, 0.0, 1.0))
	_sync_powers()
	_sync_perks()
	_tutorial()
	if not _best_said and Save.data.stats.best >= 20 and game.score > Save.data.stats.best:
		_best_said = true
		show_banner("NEW BEST!", "", Kit.GOLD)
		Sfx.play("unlock")


func _sync_powers() -> void:
	for id: String in _chips.keys():
		if not game.powers.has(id):
			_chips[id].queue_free()
			_chips.erase(id)
	for id: String in game.powers:
		if not _chips.has(id):
			var p := Kit.panel("dark", 10)
			var v := Kit.vbox(4)
			var ic := Kit.icon("pickups/" + id, 44)
			v.add_child(ic)
			var bar := Kit.bar(1.0, Color("8be04a"), 12)
			bar.custom_minimum_size.x = 48
			bar.name = "Bar"
			v.name = "V"
			v.add_child(bar)
			p.add_child(v)
			_powers.add_child(p)
			p.set_meta("full", game.powers[id])
			_chips[id] = p
		var chip: Control = _chips[id]
		chip.set_meta("full", maxf(chip.get_meta("full"), game.powers[id]))
		(chip.get_node("V/Bar") as ProgressBar).value = float(game.powers[id]) / float(chip.get_meta("full"))


func _sync_perks() -> void:
	var sig := str(game.perks)
	if sig == _perk_sig:
		return
	_perk_sig = sig
	for c in _perks.get_children():
		c.queue_free()
	for p: Dictionary in DB.PERKS:
		if game.wide:
			var n := game.perk(p.id)
			if n > 0:
				var r := Kit.hbox(10)
				r.add_child(Kit.icon("perks/" + p.id, 40))
				var l := Kit.label(tr(p.name) + (" x%d" % n if n > 1 else ""), 20, Kit.CREAM)
				r.add_child(l)
				_perks.add_child(r)
				Kit.fit(l, _perk_width)
			continue
		for i in game.perk(p.id):
			_perks.add_child(Kit.icon("perks/" + p.id, 34))


## Three short, dismissible lessons in the very first run.
func _tutorial() -> void:
	if _hint == null:
		return
	var texts := ["Use the arrows to run.\nHold jump to go higher.", "The gun fires by itself and trails behind you.\nRun right and it points left.",
		"Your own bullets bounce back.\nGrey is safe. Colour hurts!", ""]
	if TouchControls.scheme() == "one":
		texts[0] = "Push the stick to run.\nPush up to jump.\nHold it up to keep jumping." if TouchControls.fixed() else "Slide a thumb to run.\nFlick up or down to jump."
	elif _touch.thumb():
		var sides := [tr("Right"), tr("Left")] if Save.setting("flip_controls") else [tr("Left"), tr("Right")]
		texts[0] = tr("%s thumb: push to run.\n%s thumb: tap to jump." if TouchControls.fixed() else "%s thumb: lean to run.\n%s thumb: tap to jump.") % sides
	elif Device.pc:
		texts[0] = Languages.text("%s to run.\nHold %s to jump higher.") % [tr(Device.prompt("run")), tr(Device.prompt("jump"))]
	var gates := [2, 6, 11]
	if _hint_step < 3 and game.score >= gates[_hint_step]:
		_hint_step += 1
	_hint.text = tr(texts[_hint_step])
	_touch.highlight = _hint_step == 0
