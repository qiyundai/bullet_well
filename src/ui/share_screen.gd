class_name ShareScreen extends Dialog
## Asks once whether to share play counts. Both answers look alike, and going back means no.


func _init(a: App) -> void:
	super(a)
	title("Share play counts?", 40)
	text("They show us what to improve: how many runs are played, how far they get and what ends them.")
	text("No name, account or player ID. Change it any time in Settings.", 20)
	first = action("Share", "blue", _answer.bind(true))
	action("No thanks", "blue", _answer.bind(false))


func _answer(yes: bool) -> void:
	Counts.share(yes)
	app.set_overlay(null)


func on_back() -> bool:
	_answer(false)
	return true
