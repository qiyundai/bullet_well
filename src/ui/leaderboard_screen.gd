class_name LeaderboardScreen extends Screen

var _rows: VBoxContainer
var _status := Kit.centered(Kit.label("Loading scores…", 24, Kit.GOLD, false, true))
var _play := Kit.button("Play ranked", "yellow", _enter, "ui/play", 32)
var _refresh := Kit.icon_button("ui/retry", _load_scores, "blue", 84)
var _day := -1
var _wide := false


func _init(a: App) -> void:
	super(a)
	scroll_keys = true
	column = 960.0 if a.wide() else 720.0
	wallpaper()
	frame()
	header("Global scores", a.show_daily)
	body.add_child(_status)
	_rows = scroller()
	_rows.add_theme_constant_override("separation", 6)
	body.add_child(Kit.centered(Kit.label("Guest scores shared  /  Reset 00:00 UTC", 20, Kit.MUTED, false, true)))
	var actions := Kit.hbox(14)
	actions.add_child(_refresh)
	actions.add_child(Kit.expand(_play))
	body.add_child(actions)
	first = _play


func _ready() -> void:
	_load_scores()


func on_back() -> bool:
	app.show_daily()
	return true


func _load_scores() -> void:
	_play.disabled = true
	_refresh.disabled = true
	_wide = app.wide()
	_status.text = tr("Loading scores…")
	for child in _rows.get_children():
		child.queue_free()
	var data := await Leaderboard.send_unsent()
	if not data.get("error") in Leaderboard.TRY_LATER:
		data = await Leaderboard.standings(_wide)
	if is_queued_for_deletion():
		return
	_refresh.disabled = false
	if data.has("error"):
		_status.text = tr(_problem(data.error))
		first = _refresh
		return
	_day = int(data.day)
	var date := Time.get_date_string_from_unix_time(_day * 86400)
	var rules := Save.daily_challenge(_day)
	var gun := DB.find(DB.GUNS, rules.gun)
	var perk := DB.find(DB.PERKS, rules.perk)
	var board := tr("Wide" if _wide else "Standard")
	if Device.demo:
		board = tr("DEMO") + " · " + board
	_status.text = "   /   ".join([date, board, tr("Players: %d") % data.total])
	var loadout := Kit.hbox(12)
	loadout.alignment = BoxContainer.ALIGNMENT_CENTER
	for item: Array in [["characters/pip", "Pip"], ["guns/" + gun.id, gun.name], ["perks/" + perk.id, perk.name]]:
		loadout.add_child(Kit.icon(item[0], 44))
		loadout.add_child(Kit.fit(Kit.label(item[1], 22), 180))
	_rows.add_child(loadout)
	_rows.add_child(Kit.centered(Kit.label(Languages.text("%s  /  No upgrades or revives") % tr(DB.EVENTS[rules.event].name).capitalize(), 21, Kit.MUTED)))
	if data.entries.is_empty():
		_rows.add_child(Kit.spacer())
		var trophy := Kit.icon("ui/trophy", 108)
		trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_rows.add_child(trophy)
		_rows.add_child(Kit.centered(Kit.label("Set today's first score", 32, Kit.GOLD, true)))
		_rows.add_child(Kit.spacer())
	var found := false
	for entry: Dictionary in data.entries:
		_row(entry.rank, entry.name, entry.score, entry.me)
		found = found or entry.me
	if not found and data.personal != null:
		_row(data.personal.rank, "You", data.personal.score, true)
	_play.disabled = false
	first = _play


func _problem(code: String) -> String:
	match code:
		"sunday_closed": return "Free rankings open Sunday at 00:00 UTC."
		"rate_limited": return "Try again in a minute."
		_: return "Scores unavailable. Try again or play offline."


func _row(rank: int, guest: String, score: int, me: bool) -> void:
	var panel := Kit.panel("blue" if me else "dark", 14)
	var row := Kit.hbox(14)
	var place := Kit.label("#%d" % rank, 26, Kit.GOLD if rank <= 3 else Kit.MUTED)
	place.custom_minimum_size.x = 80
	row.add_child(place)
	if rank <= 3:
		row.add_child(Kit.icon("ui/trophy", 34))
	row.add_child(Kit.expand(Kit.label("You" if me else guest, 25)))
	row.add_child(Kit.label(Kit.commas(score), 26, Kit.GOLD))
	panel.add_child(row)
	_rows.add_child(panel)


func _enter() -> void:
	if _play.disabled:
		return
	_play.disabled = true
	_refresh.disabled = true
	var ticket := await Leaderboard.enter(_wide)
	if is_queued_for_deletion() or app._screen != self:
		return
	if ticket.has("error"):
		_status.text = tr(_problem(ticket.error))
		_refresh.disabled = false
		_play.disabled = false
		return
	if int(ticket.day) != _day or ticket.board != Leaderboard.board(app.wide()):
		_load_scores()
		return
	var challenge := Save.daily_challenge(_day)
	challenge.run_id = ticket.run_id
	app.start_run(challenge)
