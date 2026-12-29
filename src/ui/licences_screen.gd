class_name LicencesScreen extends Page
## Every licence the game has to show: a list, and the full text of whichever one is picked.

const ANDROID := "res://assets/licences/android.json"
const CHUNK := 1500          # letters per label: long texts scroll smoothly when most labels are off screen

var _list_scroll: ScrollContainer
var _reader: ScrollContainer
var _page: VBoxContainer
var _waiting: PackedStringArray
var _opened_from: Control
var _font := SystemFont.new()


func _init(a: App) -> void:
	super(a, "Licences", 900.0)
	_font.font_names = ["Roboto", "Segoe UI", "Helvetica Neue", "sans-serif"]
	list = scroller()
	_list_scroll = _scroller
	_page = scroller()
	_page.add_theme_constant_override("separation", 0)
	_reader = _scroller
	_reader.hide()
	_scroller = _list_scroll
	_section("Game engine")
	_entry("Godot Engine", Engine.get_license_text)
	_entry("Parts inside Godot", godot_parts)
	_section("Fonts")
	_entry("Frijole", _file.bind("res://assets/fonts/Frijole-OFL.txt"))
	for family: String in ["Noto Sans", "Noto Sans Arabic", "Noto Sans CJK", "Noto Sans Devanagari", "Noto Sans Thai"]:
		_entry(family, _file.bind("res://assets/fonts/noto/%s-OFL.txt" % family.replace(" ", "")))
	_entry("Kenney Future Narrow", func() -> String: return "Kenney Future Narrow by Kenney (www.kenney.nl), with a redrawn X.\n\nReleased under Creative Commons Zero (CC0 1.0):\nhttps://creativecommons.org/publicdomain/zero/1.0/")
	_section("Purchases")
	_entry("godot-iap and OpenIAP", func() -> String: return _file("res://addons/godot-iap/LICENSE") + "\n\n" + _file("res://addons/godot-iap/THIRD_PARTY_NOTICES.md"))
	if not Device.pc and FileAccess.file_exists(ANDROID):
		_section("Android libraries")
		var used := {}
		for e: Dictionary in JSON.parse_string(_file(ANDROID)).entries:
			var title: String = e.get("title", (e.names[0] as String).trim_suffix(" library"))
			if not e.has("title") and e.names.size() > 1:
				title += " + " + (tr("%d more") % (e.names.size() - 1))
			used[title] = int(used.get(title, 0)) + 1
			if used[title] > 1:
				title += " (%d)" % used[title]
			_entry(title, func() -> String: return e.text, tr("Used by: %s") % ", ".join(PackedStringArray(e.names)))


static func _file(path: String) -> String:
	return FileAccess.get_file_as_string(path)


## The engine lists its own parts, so this always matches the version the game was built with.
static func godot_parts() -> String:
	var out := PackedStringArray()
	for c: Dictionary in Engine.get_copyright_info():
		var lines := PackedStringArray([c.name])
		for p: Dictionary in c.parts:
			for who: String in p.copyright:
				lines.append("Copyright (c) " + who)
			lines.append("Licence: " + p.license)
		out.append("\n".join(lines))
	var texts := Engine.get_license_info()
	for id: String in texts:
		out.append("----- %s -----\n\n%s" % [id, texts[id]])
	return "\n\n".join(out)


func _section(text: String) -> void:
	list.add_child(Kit.label(text, 24, Kit.GOLD))


func _entry(text: String, source: Callable, attribution := "") -> void:
	var b := Kit.button(text, "dark", Callable(), "", 24)
	Kit.fit(b.get_node("Row/Text"), 560.0)
	b.custom_minimum_size = Vector2(0, 72)
	b.pressed.connect(func() -> void:
		_opened_from = b
		read(text, source.call(), attribution))
	list.add_child(b)


func read(heading: String, text: String, attribution := "") -> void:
	clear(_page)
	_page.add_child(Kit.label(heading, 28, Kit.GOLD, false, true))
	_page.add_child(Kit.spacer(14))
	if not attribution.is_empty():
		_page.add_child(Kit.label(attribution + "\n", 17, Kit.CREAM, false, true))
	_waiting = pieces(text)
	_list_scroll.hide()
	_reader.show()
	_reader.scroll_vertical = 0
	_scroller = _reader
	scroll_keys = true
	first = null


## Cuts a text between lines. Joined with line breaks, the pieces are the original text again.
static func pieces(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var part := PackedStringArray()
	var size := 0
	for line in text.split("\n"):
		if size + line.length() > CHUNK and not part.is_empty():
			out.append("\n".join(part))
			part.clear()
			size = 0
		part.append(line)
		size += line.length() + 1
	out.append("\n".join(part))
	return out


func _process(d: float) -> void:
	super(d)
	for i in mini(3, _waiting.size()):
		var l := Kit.label("", 17, Kit.CREAM, false, true)
		l.text = _waiting[0]
		l.add_theme_font_override("font", _font)
		_page.add_child(l)
		_waiting.remove_at(0)


func on_back() -> bool:
	if not _reader.visible:
		app.set_overlay(null)
		return true
	_waiting.clear()
	_reader.hide()
	_list_scroll.show()
	_scroller = _list_scroll
	scroll_keys = false
	first = _opened_from
	if Device.nav:
		_opened_from.grab_focus()
	return true
