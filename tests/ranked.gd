extends Node
## Ranked scores survive a lost connection. Needs no server.

var fails := 0
var app: App


func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("FAIL ", what)


func frames(n := 6) -> void:
	for i in n:
		await get_tree().process_frame


func says(text: String) -> bool:
	return app.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return text in l.text and not l.is_queued_for_deletion())


func finish(id: String, score: int) -> void:
	var c := Save.daily_challenge()
	c.run_id = id
	app.start_run(c)
	app.game.score = score
	app.finish_run()
	await frames()


func _ready() -> void:
	Device.pc = false
	Save.save_path = "user://test_ranked.json"
	Save.data = Save.defaults()
	Save._sanitize()
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-27T12:00:00")
	Iap.refresh_day()
	Leaderboard.set_script(preload("res://tests/flaky_board.gd"))
	app = App.new()
	add_child(app)
	await frames()
	ok(Leaderboard.calls.is_empty(), "nothing to send, nothing asked")

	Leaderboard.problem = "offline"
	await finish("a", 31)
	ok(app._overlay is ResultScreen and says("Score saved"), "a failed send says the score is kept")
	if "capture" in OS.get_cmdline_user_args():
		await get_tree().create_timer(1.2).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS") + "/unsent.png")
	app.show_menu()
	await frames()
	ok(Save.data.unsent.size() == 1, "leaving the results keeps it")
	Save.data = {}
	Save.load_profile()
	ok(Save.data.unsent.size() == 1 and Save.data.unsent[0].run_id == "a", "closing the game keeps it")
	await finish("b", 12)
	app.show_menu()
	await frames()
	Leaderboard.problem = "rate_limited"
	await Leaderboard.send_unsent()
	ok(Save.data.unsent.size() == 2, "a busy server keeps both")

	Leaderboard.problem = ""
	app.start_run()
	var asked: int = Leaderboard.calls.size()
	var timer: Timer = app.find_children("*", "Timer", false, false)[0]
	timer.timeout.emit()
	await frames()
	ok(Leaderboard.calls.size() == asked, "no sending during a run")
	app.end_game()
	timer.timeout.emit()
	timer.timeout.emit()
	await frames(12)
	ok(Leaderboard.scores == {"a": 31, "b": 12} and Save.data.unsent.is_empty(), "both go out once the connection is back")
	ok(Leaderboard.calls.size() == asked + 2, "each only once")
	ok(says("Ranked score sent") or app._toasts.any(func(t: Dictionary) -> bool: return t.title == "Ranked score sent"), "and the player hears about it")
	Save.load_profile()
	ok(Save.data.unsent.is_empty(), "sent scores stay sent")

	Leaderboard.problem = "offline"
	await finish("c", 40)
	Leaderboard.problem = ""
	app.show_leaderboard()
	await frames(12)
	ok(Leaderboard.scores.get("c") == 40 and not (app._screen as LeaderboardScreen)._play.disabled, "opening the scores sends it first")

	await finish("d", 9)
	ok(says("Rank #1") and Save.data.unsent.is_empty(), "a normal send leaves nothing behind")
	app.show_menu()

	Leaderboard.problem = "offline"
	await finish("e", 50)
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-28T00:00:00")
	app.show_menu()
	await frames()
	ok(Save.data.unsent.is_empty() and not Leaderboard.scores.has("e"), "a finished day is dropped")

	Save.data.unsent = [7, {"run_id": 3, "score": 1}, {"run_id": "x"}, {"run_id": "y", "score": 2.0}]
	Save._sanitize()
	ok(Save.data.unsent.size() == 1, "junk is cleaned up")
	print("ranked done, fails=", fails)
	get_tree().quit(fails)
