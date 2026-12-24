class_name ReviveScreen extends Dialog
## One optional second chance per run. No fake urgency: it waits for an answer.


func _init(a: App, _cause: String) -> void:
	super(a, 0.6)
	back_hint = "End run"
	title("One more try?", 46)
	box.add_child(Kit.centered(Kit.label(str(a.game.score), 96, Color.WHITE, true)))
	var best: int = Save.data.stats.best
	if a.game.score <= best and best - a.game.score <= 25:
		text("Only %d from your best" % (best - a.game.score + 1), 26, Kit.GOLD)
	if Device.pc:
		var cost := a.game.revive_cost()
		action("Revive  %s" % Kit.commas(cost), "green", _pay, "pickups/coin", 38)
		text("You have %s" % Kit.commas(Save.data.coins), 22)
	else:
		action("Revive", "green", _watch, "ui/video", 38)
	action("End run", "dark", app.finish_run)


func _pay() -> void:
	if Save.spend(app.game.revive_cost()):
		Save.flush()
		app.revive()


func _watch() -> void:
	if await Ads.show_rewarded():
		app.revive()
	else:
		app.finish_run()


func on_back() -> bool:
	app.finish_run()
	return true
