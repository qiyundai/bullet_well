class_name CollectionScreen extends Page
## Characters, hats and trails share one page; guns get their own. Tap to preview, then equip or buy.

const TITLES := {"character": "Blobs", "hat": "Hats", "trail": "Trails", "gun": "Guns"}

var kind := ""
var picked := ""
var _hero := HeroView.new(2.15)
var _stage := Control.new()
var _name: Label
var _desc: Label
var _action := VBoxContainer.new()
var _tabs := HBoxContainer.new()
var _grid := GridContainer.new()
var _stats := VBoxContainer.new()
var _scroll: VBoxContainer


func _init(a: App, k: String) -> void:
	super(a, "Guns" if k == "gun" else "Wardrobe")
	var card := Kit.panel("card", 30 if a.wide() else 22)
	var wide := a.wide()
	var row: BoxContainer = Kit.vbox(18) if wide else Kit.hbox(18)
	_stage.custom_minimum_size = Vector2(380, 330) if wide else Vector2(232, 220)
	_hero.position = Vector2(140, 312) if wide else Vector2(76, 206)
	_hero.zoom = 3.3 if wide else 2.15
	_stage.add_child(_hero)
	row.add_child(_stage)
	var info := Kit.vbox(8)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_BEGIN if wide else BoxContainer.ALIGNMENT_CENTER
	_name = Kit.label("", 34, Kit.CREAM, true, true)
	_desc = Kit.label("", 22, Kit.MUTED, false, true)
	info.add_child(_name)
	info.add_child(_desc)
	_stats.add_theme_constant_override("separation", 4)
	info.add_child(_stats)
	info.add_child(_action)
	row.add_child(info)
	card.add_child(row)
	_tabs.add_theme_constant_override("separation", 10)
	if wide:
		var split := Kit.hbox(22)
		split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(split)
		card.custom_minimum_size.x = 430
		split.add_child(card)
		var right := Kit.vbox(12)
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.add_child(right)
		if k != "gun":
			right.add_child(_tabs)
		_scroll = scroller()
		_scroller.reparent.call_deferred(right, false)
	else:
		body.add_child(card)
		if k != "gun":
			body.add_child(_tabs)
		_scroll = scroller()
	_grid.columns = 5 if wide else 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_grid)
	_show_kind(k)


func _exit_tree() -> void:
	Save.flush()


func _show_kind(k: String) -> void:
	kind = k
	picked = Save.data.equipped[k]
	# Opening a tab clears its "new" marks.
	for id: String in Save.data.owned[k]:
		if not (k + id) in Save.data.seen:
			Save.data.seen.append(k + id)
	clear(_tabs)
	for t: String in ["character", "hat", "trail"]:
		var b := Kit.button(TITLES[t], "yellow" if t == k else "dark", _show_kind.bind(t), "", 26)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 72)
		_tabs.add_child(b)
	_refresh()


func _refresh() -> void:
	clear(_grid)
	for item: Dictionary in Save.items(kind):
		_grid.add_child(_tile(item))
	_show_detail()


func _tile(item: Dictionary) -> Control:
	var own := Save.owns(kind, item.id)
	var on: bool = Save.data.equipped[kind] == item.id
	var b := Kit.button("", "green" if on else "card" if own else "dark", func() -> void:
		picked = item.id
		if Save.owns(kind, picked):
			Save.equip(kind, picked)
		_refresh())
	b.custom_minimum_size = Vector2(0, 178 if Languages.current == "en" else 206)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if item.id == picked:
		first = b
		b.modulate = Color(1.18, 1.18, 1.18)
	var v := Kit.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var art: Control
	if kind == "trail":
		art = TrailSwatch.new(item.colors)
	elif item.id == "none":
		art = Kit.icon("ui/back", 84)
		art.modulate.a = 0.35
	else:
		art = Kit.icon({"character": "characters/", "gun": "guns/", "hat": "hats/"}[kind] + item.id, 84)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not own and item.unlock.has("ach"):
		art.modulate = Color(0, 0, 0, 0.75)       # secret shape until earned
	elif not own:
		art.modulate = Color(0.62, 0.62, 0.62)
	v.add_child(art)
	# Long names take two lines.
	var n := Kit.centered(Kit.label(item.name, 19, Color.WHITE if on else Kit.CREAM, false, true))
	n.add_theme_constant_override("line_spacing", -1)
	if on:
		n.add_theme_constant_override("outline_size", 8)
		n.add_theme_color_override("font_outline_color", Color.BLACK)
	v.add_child(n)
	if not own:
		var r := Kit.hbox(4)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not DB.available(kind, item.id):
			r.add_child(Kit.icon("ui/lock", 22))
			r.add_child(Kit.fit(Kit.label("Full game", 18, Color("ffb3a0")), 102.0))
		elif item.unlock.has("coins"):
			r.add_child(Kit.icon("pickups/coin", 22))
			r.add_child(Kit.label(Kit.commas(item.unlock.coins), 19, Kit.GOLD))
		else:
			r.add_child(Kit.icon("ui/lock", 22))
			r.add_child(Kit.label(Languages.text("LV %d") % item.unlock.level if item.unlock.has("level") else "Trophy", 18, Color("8fc4ff")))
		v.add_child(r)
	return b


func _show_detail() -> void:
	var item := DB.find(Save.items(kind), picked)
	_hero.override = {kind: picked}
	_name.text = tr(item.name)
	_desc.text = tr(item.get("desc", "A look. Purely for style."))
	clear(_stats)
	if kind == "gun":
		for s: Array in [["Fire rate", clampf(0.62 / float(item.rate), 0.1, 1.0)], ["Speed", clampf(item.speed / 900.0, 0.1, 1.0)],
				["Bounces", clampf((3.0 + item.bounces) / 9.0, 0.0, 1.0)]]:
			var r := Kit.hbox(10)
			var l := Kit.label(s[0], 18, Kit.MUTED)
			l.custom_minimum_size.x = 100
			r.add_child(l)
			var bar := Kit.bar(s[1], Color("ff8a5a"), 16)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(bar)
			_stats.add_child(r)
	clear(_action)
	if Save.owns(kind, picked):
		_action.add_child(Kit.label("Equipped", 24, Color("8be04a")))
	elif not DB.available(kind, picked):
		_action.add_child(Kit.label("In the full game", 22, Color("ffb3a0"), false, true))
	elif item.unlock.has("coins"):
		_action.add_child(Kit.price_button(int(item.unlock.coins), func() -> void:
			if Save.buy(kind, picked):
				Sfx.play("unlock")
				Haptics.medium()
				_refresh()))
	else:
		_action.add_child(Kit.label(Save.unlock_text(item), 22, Color("8fc4ff"), false, true))


class TrailSwatch extends Control:
	var colors: Array
	var _t := 0.0

	func _init(c: Array) -> void:
		colors = c
		custom_minimum_size = Vector2(110, 84)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		for i in 9:
			var k := i / 8.0
			var p := Vector2(8 + k * 92.0, 44 + sin(_t * 3.0 + k * 5.0) * 18.0)
			if colors.is_empty():
				draw_arc(p, 4.0, 0, TAU, 12, Color(1, 1, 1, 0.25), 2.0)
			else:
				draw_circle(p, 4.0 + k * 9.0 + 2.5, Color.BLACK)
				draw_circle(p, 4.0 + k * 9.0, Color(colors[i % colors.size()]))
