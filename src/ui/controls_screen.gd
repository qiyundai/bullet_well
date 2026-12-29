class_name ControlsScreen extends Dialog
## Picks a phone control scheme, with a small moving picture of each. Shown on the first launch and from settings.

const NAMES := {"two": "Two thumbs", "one": "One thumb", "buttons": "Buttons"}

var _done: Callable
var _one_text: Label


## `done` runs after a choice. The first launch cannot be dismissed without one.
func _init(a: App, done := Callable()) -> void:
	super(a, 0.85)
	_done = done
	var first_time: bool = Save.setting("controls") == ""
	title("Pick your controls", 40)
	text("You can switch any time in Settings.", 20)
	var stick := Kit.button(stick_text(), "dark", Callable(), "", 20)
	stick.name = "Stick"
	stick.custom_minimum_size.y = 64
	stick.pressed.connect(func() -> void:
		Save.set_setting("fixed_stick", not TouchControls.fixed())
		Kit.set_text(stick, stick_text())
		_one_text.text = tr(_one_what()))
	box.add_child(stick)
	_option("two", "One thumb leans to run. The other taps to jump.")
	_one_text = _option("one", _one_what())
	if not first_time:
		action("On-screen buttons", "dark", _pick.bind("buttons"), "", 24)


## Side of the screen that runs, as the player would say it.
static func run_side() -> String:
	return "Right" if Save.setting("flip_controls") else "Left"


static func stick_name() -> String:
	return "Stays put" if TouchControls.fixed() else "Follows thumb"


static func stick_text() -> String:
	return Languages.text("Stick: %s") % Languages.text(stick_name()).to_lower()


func _one_what() -> String:
	return "Push to run. Push up to jump, hold it to keep jumping." if TouchControls.fixed() else "Slide to run. Flick up or down to jump."


## Returns the description, which can change with the stick.
func _option(id: String, what: String) -> Label:
	var p := Kit.panel("dark", 18)
	var r := Kit.hbox(18)
	r.add_child(ControlsDemo.new(id == "one"))
	var v := Kit.vbox(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(Kit.label(NAMES[id], 28, Kit.GOLD))
	var l := Kit.label(what, 19, Kit.CREAM, false, true)
	v.add_child(l)
	if id == "two":
		var flip := Kit.button(Languages.text("Run: %s thumb") % tr(run_side()), "dark", Callable(), "", 20)
		flip.name = "Flip"
		flip.custom_minimum_size.y = 64
		flip.pressed.connect(func() -> void:
			Save.set_setting("flip_controls", not Save.setting("flip_controls"))
			Kit.set_text(flip, Languages.text("Run: %s thumb") % tr(run_side())))
		v.add_child(flip)
	var b := Kit.button("Choose", "yellow", _pick.bind(id), "", 26)
	b.name = "Choose_" + id
	b.custom_minimum_size.y = 76
	v.add_child(b)
	r.add_child(v)
	p.add_child(r)
	box.add_child(p)
	return l


func _pick(id: String) -> void:
	Save.set_setting("controls", id)
	app.set_overlay(null)
	if _done.is_valid():
		_done.call()


func on_back() -> bool:
	if Save.setting("controls") != "":
		app.set_overlay(null)
	return true
