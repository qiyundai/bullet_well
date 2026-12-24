class_name ConfirmScreen extends Dialog


func _init(a: App, heading: String, detail: String, verb: String, yes: Callable) -> void:
	super(a)
	title(heading)
	text(detail)
	action(verb, "red", yes)
	first = action("Cancel", "dark", func() -> void: app.set_overlay(null))


func on_back() -> bool:
	app.set_overlay(null)
	return true
