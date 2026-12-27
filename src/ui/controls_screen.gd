class_name ControlsScreen extends Dialog
## Picks a phone control scheme, with a small moving picture of each. Shown on the first launch and from settings.

const NAMES := {"two": "Two thumbs", "one": "One thumb", "buttons": "Buttons"}

var _done: Callable


## `done` runs after a choice. The first launch cannot be dismissed without one.
func _init(a: App, done := Callable()) -> void:
	super(a, 0.85)
	_done = done
	var first_time: bool = Save.setting("controls") == ""
	title("Pick your controls", 40)
	text("You can switch any time in Settings.", 20)
	_option("two", "One thumb leans to run. The other taps to jump.")
	_option("one", "Slide to run. Flick up or down to jump.")
	if not first_time:
		action("On-screen buttons", "dark", _pick.bind("buttons"), "", 24)


## Side of the screen that runs, as the player would say it.
static func run_side() -> String:
	return "Right" if Save.setting("flip_controls") else "Left"


func _option(id: String, what: String) -> void:
	var p := Kit.panel("dark", 18)
	var r := Kit.hbox(18)
	r.add_child(ControlsDemo.new(id == "one"))
	var v := Kit.vbox(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(Kit.label(NAMES[id], 28, Kit.GOLD))
	v.add_child(Kit.label(what, 19, Kit.CREAM, false, true))
	if id == "two":
		var flip := Kit.button("Run: %s thumb" % run_side(), "dark", Callable(), "", 20)
		flip.name = "Flip"
		flip.custom_minimum_size.y = 64
		flip.pressed.connect(func() -> void:
			Save.set_setting("flip_controls", not Save.setting("flip_controls"))
			Kit.set_text(flip, "Run: %s thumb" % run_side()))
		v.add_child(flip)
	var b := Kit.button("Choose", "yellow", _pick.bind(id), "", 26)
	b.name = "Choose_" + id
	b.custom_minimum_size.y = 76
	v.add_child(b)
	r.add_child(v)
	p.add_child(r)
	box.add_child(p)


func _pick(id: String) -> void:
	Save.set_setting("controls", id)
	app.set_overlay(null)
	if _done.is_valid():
		_done.call()


func on_back() -> bool:
	if Save.setting("controls") != "":
		app.set_overlay(null)
	return true
