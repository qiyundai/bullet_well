extends Node

var failed := 0


func check(condition: bool, description: String) -> void:
	if not condition:
		failed += 1
		printerr("FAIL ", description)


func capture(screen: String) -> void:
	if "capture" in OS.get_cmdline_user_args():
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://%s.png" % screen)


func _ready() -> void:
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-26T23:59:59")
	Iap.refresh_day()
	if Leaderboard.endpoint().is_empty():
		printerr("Use the preview launcher or start the local Worker with -- leaderboard-local")
		get_tree().quit(1)
		return
	Device.pc = "wide" in OS.get_cmdline_user_args()
	get_window().size = Vector2i(1280, 720) if Device.pc else Vector2i(450, 800)
	Save.save_path = "user://test_leaderboard_%s.json" % Leaderboard.board(Device.pc)
	Save.data = Save.defaults()
	Save._sanitize()
	Save.data.upgrades.reroll = 2
	Save.data.owned.character.append("tango")
	Save.data.equipped.character = "tango"
	Iap.store_required = true
	var app := App.new()
	add_child(app)
	app.show_leaderboard()
	check(app._screen is ChallengeScreen and not Leaderboard.enabled(), "purchase gate")
	check(Save.data.preview_guest.is_empty(), "locked requests never create an identity")
	Save.well_clock = func() -> int: return Time.get_unix_time_from_datetime_string("2026-12-27T00:00:00")
	Iap.refresh_day()
	check(Leaderboard.enabled() and not Save.data.daily_well_owned, "Sunday grants guest access")
	Device.demo = true
	check(Leaderboard.enabled() and Leaderboard.board(true) == "demo-wide", "demo has separate rankings")
	Device.demo = false
	app.show_daily()
	await capture("daily")
	app.show_leaderboard()
	var screen := app._screen as LeaderboardScreen
	for i in 800:
		if not screen._refresh.disabled:
			break
		await get_tree().create_timer(0.01).timeout
	if screen._play.disabled:
		printerr("FAIL ", screen._status.text)
		get_tree().quit(1)
		return
	var day := screen._day
	var identity: String = Save.data.preview_guest
	Save.load_profile()
	check(identity.length() == 64 and Save.data.preview_guest == identity, "guest persists")
	await get_tree().create_timer(0.1).timeout
	check(screen.body.get_combined_minimum_size().x <= app.view_size().x, "scores fit viewport")
	await capture("scores")
	await screen._enter()
	if app.game == null:
		printerr("FAIL no ranked game")
		get_tree().quit(1)
		return
	check(app.game.ranked() and app.game.challenge.seed == Save.daily_challenge(day).seed, "server day seed")
	check(app.game.player.char_id == "pip" and app.game.rerolls == 0, "ranked loadout")
	var ticket: String = app.game.challenge.run_id
	var wide := app.game.wide
	check(wide == Device.pc, "expected playfield")
	app.game.score = 12
	app.game.on_player_died("bullet")
	for i in 400:
		if app._overlay != null:
			break
		await get_tree().create_timer(0.01).timeout
	if not app._overlay is ResultScreen:
		printerr("FAIL ranked death must skip revive")
		get_tree().quit(1)
		return
	var result := app._overlay as ResultScreen
	await get_tree().process_frame
	for i in 800:
		if not (result.first as Button).disabled:
			break
		await get_tree().create_timer(0.01).timeout
	var data := await Leaderboard.standings(wide)
	await capture("placed")
	check(data.get("personal") is Dictionary and data.personal.score == 12, "ranked result submitted")
	check(Save.data.daily.challenge_best == 0, "offline challenge unchanged")
	check(not Save.data.daily_well_owned, "ranking never grants purchase ownership")
	var replay := await Leaderboard.submit(ticket, 13)
	check(replay.get("error") == "already_used", "cannot reuse a run")
	check(Save.data.unsent.is_empty(), "an answered score is not kept")
	var second := await Leaderboard.enter(wide)
	Leaderboard.keep(second.run_id, 15)
	Save.flush()
	Save.load_profile()
	var late := await Leaderboard.send_unsent()
	check(late.get("personal") is Dictionary and late.personal.score == 15 and Save.data.unsent.is_empty(), "a kept score arrives later")
	Leaderboard.keep(second.run_id, 15)
	late = await Leaderboard.send_unsent()
	check(not late.has("error") and Save.data.unsent.is_empty(), "sending it twice is harmless")
	(result.first as Button).pressed.emit()
	await get_tree().create_timer(0.2).timeout
	check(app._screen is LeaderboardScreen, "results return to scores")
	app._go_back()
	check(app._screen is ChallengeScreen, "scores return to Daily Well")
	app.start_run(Save.daily_challenge())
	check(not app.game.ranked() and app.game.player.char_id == "tango" and app.game.rerolls > 0, "offline loadout preserved")
	app.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("LEADERBOARD done, failures=", failed)
	get_tree().quit(1 if failed else 0)
