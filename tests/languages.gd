extends Node

var failures := 0
var messages := 0


func check(ok: bool, subject: String) -> void:
	if not ok:
		failures += 1
		push_error(subject)


func _ready() -> void:
	var automatic := Languages.current
	Save.save_path = "user://test_languages.json"
	Save.data = Save.defaults()
	Save._sanitize()
	Save.data.settings.controls = "two"
	Save.data.settings.share_asked = true
	Save.data.coins = 432
	check(Languages.resolve("zh-Hant-HK") == "zh_TW", "Traditional Chinese")
	check(Languages.resolve("zh_SG") == "zh_CN", "Simplified Chinese")
	check(Languages.resolve("pt-PT") == "pt_BR", "Portuguese fallback")
	check(Languages.resolve("es_MX") == "es", "Spanish region")
	check(Languages.resolve("unknown") == "en", "Unknown language")
	var csv := FileAccess.open("res://src/i18n/messages.csv", FileAccess.READ)
	var header := csv.get_csv_line()
	var entries: Array[PackedStringArray] = []
	var keys := {}
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size() == 1 and row[0] == "":
			continue
		check(row.size() == header.size() and not keys.has(row[0]), row[0])
		keys[row[0]] = true
		entries.append(row)
	for key in ["Licences", "Game engine", "Parts inside Godot", "Fonts", "Purchases", "Android libraries", "Used by: %s", "%d more"]:
		check(key in keys, "Missing licence label: " + key)
	for group: Array in [DB.BIOMES, DB.BOSSES.values(), DB.EVENTS.values(), DB.CHARACTERS, DB.GUNS, DB.HATS, DB.TRAILS, DB.UPGRADES, DB.PERKS, DB.POWERUPS.values(), DB.ACHIEVEMENTS, DB.MISSIONS]:
		for item: Dictionary in group:
			for field: String in ["name", "tip", "sub", "desc", "text"]:
				if field in item and not (field == "name" and item in DB.CHARACTERS):
					check(item[field] in keys, "Missing key: " + item[field])
	check(header.size() == Languages.NAMES.size() - 1, "Catalogue size")
	var app := App.new()
	add_child(app)
	for i in range(1, header.size()):
		var locale := header[i]
		var picker := LanguageScreen.new(app)
		app.set_screen(picker)
		picker._select(locale)
		check(app._screen is SettingsScreen and Languages.current == locale, locale + " selection")
		var font := Languages.font(locale)
		var characters := {}
		for row in entries:
			var value := Languages.text(row[0])
			check(value != "" and value == row[i], locale + " lookup: " + row[0])
			check(value.count("%s") == row[0].count("%s") and value.count("%d") == row[0].count("%d"), locale + " format: " + row[0])
			for ch in value:
				characters[ch] = true
			messages += 1
		for ch: String in Languages.NAMES[locale]:
			characters[ch] = true
		for ch: String in characters:
			if ch.unicode_at(0) > 32 and ch.unicode_at(0) not in [0x200c, 0x200d, 0x200e, 0x200f]:
				check(font.has_char(ch.unicode_at(0)), locale + " missing glyph: " + ch)
		var label := Kit.label("Language")
		check(label.text != "Language" and label.text == Languages.text("Language"), locale + " label")
		label.free()
		Save.load_profile()
		check(Languages.current == locale and Save.data.coins == 432, locale + " save")
		for m: Dictionary in Save.data.missions:
			check("%d" not in Save.mission_text(m), locale + " mission")
		for trophy: Dictionary in DB.achievements():
			check("%d" not in Save.achievement_text(trophy), locale + " trophy")
		await get_tree().process_frame
	Languages.apply("en")
	check(Languages.text("PLAY") == "PLAY", "English")
	Languages.apply("")
	check(Languages.current == automatic, "Automatic")
	app.free()
	await get_tree().process_frame
	print("Languages: %d messages, %d failures" % [messages, failures])
	get_tree().quit(mini(failures, 100))
