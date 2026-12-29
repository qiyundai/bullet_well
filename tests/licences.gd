extends Node
## Every licence text is there, complete, and reads back whole from the page. Exit code = failures.
var fails := 0


func ok(c: bool, what: String) -> void:
	print("ok   " if c else "FAIL ", what)
	if not c:
		fails += 1


func words(s: String) -> String:
	return s.replace("\n", "").replace(" ", "").to_lower()


func buttons(l: LicencesScreen) -> Array:
	return l.list.get_children().filter(func(n: Node) -> bool: return n is Button)


func shown(l: LicencesScreen) -> String:
	var out := PackedStringArray()
	for n in l._page.get_children().slice(2):
		out.append((n as Label).text)
	return "\n".join(out)


func open(l: LicencesScreen, b: Button) -> String:
	b.pressed.emit()
	while not l._waiting.is_empty():
		await get_tree().process_frame
	return shown(l)


func _ready() -> void:
	Save.save_path = "user://test_licences.json"
	Save.data = Save.defaults()
	Save._sanitize()
	Languages.apply("en")
	Save.data.settings.sfx = 0.0
	Save.data.settings.controls = "two"
	Save.data.settings.share_asked = true
	Device.pc = false
	var app := App.new()
	add_child(app)
	app.set_screen(SettingsScreen.new(app))
	await get_tree().process_frame
	var link: Array = app._screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_node("Row/Text") and b.get_node("Row/Text").text == "Licences")
	ok(link.size() == 1, "Settings has a Licences button")
	link[0].pressed.emit()
	var l: LicencesScreen = app._overlay
	var texts := {}
	for b: Button in buttons(l):
		texts[b.get_node("Row/Text").text] = await open(l, b)
		ok(l._reader.visible and not l._list_scroll.visible, "opens " + b.get_node("Row/Text").text)
		l.on_back()
	ok(texts["Godot Engine"] == Engine.get_license_text(), "Godot's licence is complete")
	var parts: String = texts["Parts inside Godot"]
	var missing := []
	for c: Dictionary in Engine.get_copyright_info():
		for p: Dictionary in c.parts:
			for who: String in p.copyright:
				if not who in parts:
					missing.append(who)
	for id: String in Engine.get_license_info():
		if not Engine.get_license_info()[id] in parts:
			missing.append(id)
	ok(missing.is_empty(), "all %d parts of Godot and their licences %s" % [Engine.get_copyright_info().size(), missing])
	var ofl: String = texts["Frijole"]
	# The engine's copy stops a few words before the end of the last sentence.
	var body := words(Engine.get_license_info()["OFL-1.1"]).trim_suffix(".")
	ok("Font Diner" in ofl and "Reserved Font Name \"Frijole\"" in ofl and body in words(ofl) and "OTHER DEALINGS IN THE FONT SOFTWARE." in ofl, "Frijole has its copyright line and the full Open Font License")
	for family: String in ["Noto Sans", "Noto Sans Arabic", "Noto Sans CJK", "Noto Sans Devanagari", "Noto Sans Thai"]:
		var notice := FileAccess.get_file_as_string("res://assets/fonts/noto/%s-OFL.txt" % family.replace(" ", ""))
		ok(texts.get(family, "") == notice and notice.begins_with("Copyright") and body in words(notice), family + " shows the full font notice")
	var iap: String = texts["godot-iap and OpenIAP"]
	ok("Copyright (c) 2025 hyo.dev" in iap and "Copyright (c) 2020-2024 Miguel de Icaza" in iap and iap.count("THE SOFTWARE IS PROVIDED") == 2, "godot-iap and SwiftGodot")
	var android: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LicencesScreen.ANDROID))
	ok(texts.size() == 10 + android.entries.size(), "%d Android texts, each with its own button" % android.entries.size())
	var all := "\n".join(PackedStringArray(texts.values()))
	ok(android.entries.all(func(e: Dictionary) -> bool: return e.text in all and e.text.length() > 500), "Android texts are complete")
	var gdap := ConfigFile.new()
	gdap.load("res://addons/godot-iap/android/GodotIap.gdap")
	var age := RegEx.create_from_string("ANDROID_LIBRARIES := (\\[.*\\])").search(FileAccess.get_file_as_string("res://addons/age-check/plugin.gd"))
	ok(android.made_for == Array(gdap.get_value("dependencies", "remote")) + JSON.parse_string(age.get_string(1)), "made for the add-on versions in use (else run tools/build_licences.py)")
	l.on_back()
	ok(app._overlay == null and app._screen is SettingsScreen, "back returns to Settings")
	Device.pc = true
	l = LicencesScreen.new(app)
	ok(buttons(l).size() == 10, "PC lists no Android libraries")
	l.free()
	print("LICENCES %d failed" % fails)
	get_tree().quit(fails)
