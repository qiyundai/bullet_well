class_name LanguageScreen extends Page


func _init(a: App) -> void:
	super(a, "Language", 900.0)
	list = scroller()
	var grid := cards(2)
	list.add_child(grid)
	for locale: String in Languages.NAMES:
		var selected: bool = locale == Save.setting("language")
		var b := Kit.button(Languages.NAMES[locale], "green" if selected else "dark", _select.bind(locale), "", 24)
		if locale != "":
			var label: Label = b.get_node("Row/Text")
			label.add_theme_font_override("font", Languages.font(locale))
		grid.add_child(b)
		if selected:
			first = b


func _select(locale: String) -> void:
	Save.set_setting("language", locale)
	Languages.apply(locale)
	if Device.demo:
		get_window().title = tr("Bullet Well Demo")
	app.set_screen(SettingsScreen.new(app))


func on_back() -> bool:
	app.set_screen(SettingsScreen.new(app))
	return true
