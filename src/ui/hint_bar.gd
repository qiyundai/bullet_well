class_name HintBar extends HBoxContainer
## Button prompts in the corner, matching whichever device was used last.

var _sig := ""


func _init() -> void:
	add_theme_constant_override("separation", 10)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 26
	offset_bottom = -18
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_for(top: Screen) -> void:
	var items: Array = []
	if top != null and Device.nav:
		items = [["accept", "Select"]]
		if top.back_hint != "":
			items.append(["back", top.back_hint])
	var sig := "%s%s%s%s" % [items, Device.using_pad, Device.prompt("accept"), Languages.current]
	if sig == _sig:
		return
	_sig = sig
	for c in get_children():
		c.queue_free()
	for i: Array in items:
		add_child(Kit.key(Device.prompt(i[0])))
		var l := Kit.label(i[1], 20, Kit.CREAM)
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		add_child(l)
		add_child(Control.new())
