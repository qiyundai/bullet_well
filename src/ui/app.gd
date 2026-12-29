class_name App extends Node
## Root of the game: switches between menu, run and overlays.

var game: Game
var hud: Hud
var _ui := CanvasLayer.new()
var _overlay_layer := CanvasLayer.new()
var _toast_layer := CanvasLayer.new()
var _screen: Screen
var _overlay: Screen
var _toasts: Array[Dictionary] = []
var _toast_busy := false
var _transitioning := false
var _hints := HintBar.new()
var _live := false            # launched for real, not from a test
var _focus_on := 0            # screen that last had the focus set up
var _focus_at := Vector2.ZERO
var _lost := 0
var _top_since := 0
var _mouse_idle := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_ui.layer = 10
	_overlay_layer.layer = 20
	_toast_layer.layer = 40
	for l: CanvasLayer in [_ui, _overlay_layer, _toast_layer]:
		add_child(l)
	Save.achievement.connect(func(a: Dictionary) -> void: toast("ui/trophy", a.name, Languages.text("+%d coins") % int(a.coins)))
	Iap.message.connect(func(t: String) -> void: toast("ui/bag", t, ""))
	Iap.well_day_changed.connect(_refresh_well)
	Ages.changed.connect(_online_changed)
	Leaderboard.sent.connect(func(s: Dictionary) -> void: toast("ui/trophy", "Ranked score sent", Languages.text("Rank #%d") % int(s.personal.rank)))
	var resend := Timer.new()
	resend.wait_time = 30.0
	resend.autostart = true
	resend.timeout.connect(func() -> void:
		if game == null:
			Ages.retry()
			Leaderboard.send_unsent())
	add_child(resend)
	_live = scene_file_path != ""
	if Device.demo:
		get_window().title = tr("Bullet Well Demo")
	_toast_layer.add_child(_hints)
	Device.setup_actions()
	if Device.pc:
		_fit_window()
		if _live:
			get_window().min_size = Vector2i(960, 540)
			if not "windowed" in OS.get_cmdline_user_args():
				apply_fullscreen()
		Input.joy_connection_changed.connect(func(id: int, on: bool) -> void:
			if not on and Device.using_pad and id == Device.pad_id:
				pause())
	get_viewport().size_changed.connect(_on_resize)
	if _live and DisplayServer.get_name() != "headless":
		play_intro()
	else:
		_open()
	Iap.start.call_deferred()


func play_intro() -> void:
	var intro := StudioIntro.new()
	intro.leaving.connect(_open)
	add_child(intro)


func _open() -> void:
	show_menu()
	Ages.check()
	if _live and not Device.pc and Save.setting("controls") == "":
		set_overlay(ControlsScreen.new(self, _ask_share))
	elif _live:
		_ask_share()


func _ask_share() -> void:
	if Ages.online() and not Save.setting("share_asked"):
		set_overlay(ShareScreen.new(self))


func _online_changed() -> void:
	if _screen is ChallengeScreen or _screen is LeaderboardScreen:
		show_daily()
	elif _live and _screen is MenuScreen and _overlay == null:
		_ask_share()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if OS.has_feature("mobile") or _live:
				pause()


func _input(e: InputEvent) -> void:
	if not Device.pc:
		return
	if e is InputEventMouseMotion and e.relative.length() > 2.0:
		_mouse_idle = 0.0
	if Device.note(e):
		Kit.refresh_focus()
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_F11 or (e.keycode == KEY_ENTER and e.alt_pressed)):
		Save.set_setting("fullscreen", not Save.setting("fullscreen"))
		apply_fullscreen()
		get_viewport().set_input_as_handled()
	# A jump still being mashed must not press the first button of a screen that just opened.
	elif _overlay != null and e.is_action("ui_accept") and Time.get_ticks_msec() - _top_since < 500:
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		# B is close to the jump button: during play only Esc and Menu pause.
		if e is InputEventJoypadButton and game != null and _overlay == null:
			return
		get_viewport().set_input_as_handled()
		_go_back()
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START and game != null:
		if _overlay is PauseScreen:
			resume()
		else:
			pause()


## Desktop: keeps exactly one control focused, hides an idle cursor, shows prompts.
func _process(d: float) -> void:
	Art.warm()
	if not Device.pc:
		return
	_mouse_idle += d
	var top := _overlay if _overlay != null else _screen
	if _live:
		var hide_mouse := (top == null and _mouse_idle > 1.5) or (Device.nav and _mouse_idle > 0.5)
		var mode := Input.MOUSE_MODE_HIDDEN if hide_mouse else Input.MOUSE_MODE_VISIBLE
		if Input.mouse_mode != mode:
			Input.mouse_mode = mode
	_hints.show_for(top)
	if top == null:
		return
	var f := get_viewport().gui_get_focus_owner()
	if f != null and top.is_ancestor_of(f):
		_focus_at = f.get_global_rect().get_center()
		_lost = 0
		if Engine.get_process_frames() % 4 == 0:
			top.link_focus(f)
		return
	# Lists rebuild after a purchase: wait for their layout, then return to the same spot.
	_lost += 1
	if _lost < 3:
		return
	_lost = 0
	var want := top.default_focus() if _focus_on != top.get_instance_id() else top.nearest_focus(_focus_at)
	_focus_on = top.get_instance_id()
	if want != null:
		want.grab_focus()


func _go_back() -> void:
	if _overlay != null:
		_overlay.on_back()
	elif game != null:
		pause()
	elif _screen != null and not _screen.on_back():
		if Device.pc:
			ask_quit()
		else:
			get_tree().quit()


func ask_quit() -> void:
	set_overlay(ConfirmScreen.new(self, "Leaving the well?", "Your progress is saved.", "Quit", func() -> void:
		Save.flush()
		get_tree().quit()))


func view_size() -> Vector2:
	return get_viewport().get_visible_rect().size


## Desktop layout with room at the sides.
func wide() -> bool:
	var v := view_size()
	return Device.pc and v.x > v.y * 1.15


func _fit_window() -> void:
	var w := get_window()
	var base := Vector2i(1728, 972) if w.size.x > w.size.y * 1.15 else Vector2i(720, 1280)
	if w.content_scale_size != base:
		w.content_scale_size = base


func apply_fullscreen() -> void:
	get_window().mode = Window.MODE_FULLSCREEN if Save.setting("fullscreen") else Window.MODE_WINDOWED


## Top and bottom insets for notches and home indicators, in UI units.
func safe_margins() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var k := view_size().y / maxf(win.y, 1.0)
	return Vector2(maxf(0.0, safe.position.y * k), maxf(0.0, (win.y - safe.end.y) * k))


func _on_resize() -> void:
	if Device.pc:
		_fit_window()
		if hud != null:
			hud.queue_free()
			hud = Hud.new(self, game)
			_ui.add_child(hud)
	# Menus are cheap: rebuild instead of juggling anchors on fold or split-screen changes.
	if game == null and _screen is MenuScreen:
		set_screen(MenuScreen.new(self))


# --- Navigation -------------------------------------------------------------

func set_screen(s: Screen) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = s
	if s != null:
		_ui.add_child(s)


func set_overlay(s: Screen) -> void:
	if _overlay != null:
		_overlay.queue_free()
	_overlay = s
	_top_since = Time.get_ticks_msec()
	if s != null:
		_overlay_layer.add_child(s)
	if _screen != null:
		_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if s != null else Control.FOCUS_BEHAVIOR_INHERITED


func show_menu() -> void:
	end_game()
	set_overlay(null)
	Sfx.music("brick")
	set_screen(MenuScreen.new(self))
	Leaderboard.send_unsent()
	Counts.opened()


func _refresh_well() -> void:
	if _screen is ChallengeScreen or _screen is LeaderboardScreen:
		show_daily()
	elif _screen is MenuScreen:
		set_screen(MenuScreen.new(self))


func show_daily() -> void:
	end_game()
	set_overlay(null)
	Sfx.music("brick")
	set_screen(ChallengeScreen.new(self))


func show_leaderboard() -> void:
	if not Leaderboard.enabled():
		show_daily()
		return
	end_game()
	set_overlay(null)
	Sfx.music("brick")
	set_screen(LeaderboardScreen.new(self))


func end_game() -> void:
	if hud != null:
		hud.queue_free()
		hud = null
	if game != null:
		game.queue_free()
		game = null


func start_run(challenge := {}) -> void:
	if _transitioning:
		return
	if challenge.has("run_id") and (not Leaderboard.enabled() or game != null):
		show_leaderboard()
		return
	if not challenge.is_empty() and (not Iap.daily_available() or (not challenge.has("run_id") and challenge.day != Save.well_day())):
		show_daily()
		return
	_transitioning = true
	set_overlay(null)
	set_screen(null)
	end_game()
	game = Game.new()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	game.begin({"challenge": challenge} if not challenge.is_empty() else {})
	hud = Hud.new(self, game)
	_ui.add_child(hud)
	game.perk_offered.connect(func(choices: Array) -> void: set_overlay(PerkScreen.new(self, choices)))
	game.died.connect(_on_died)
	_transitioning = false


func _on_died(cause: String, can_revive: bool) -> void:
	if can_revive and game.score >= 12 and Save.data.coins >= game.revive_cost():
		set_overlay(ReviveScreen.new(self, cause))
	else:
		finish_run()


func revive() -> void:
	set_overlay(null)
	if game != null:
		game.revive()


func finish_run() -> void:
	var run := game.summary()
	var won := 0
	if not game.challenge.is_empty() and not game.ranked():
		won = Save.finish_challenge(run.score, game.challenge.day)
	Save.data.tutorial_done = Save.data.tutorial_done or run.score >= 10
	if game.ranked():
		Leaderboard.keep(game.challenge.run_id, run.score)
	var outcome := Save.commit_run(run)
	Counts.finished(game, run)
	set_overlay(ResultScreen.new(self, run, outcome, won))


func pause() -> void:
	if game != null and game.ticking and _overlay == null and not game.over:
		set_overlay(PauseScreen.new(self))
		game.ticking = false


func resume() -> void:
	set_overlay(null)
	if game != null:
		game.ticking = true


# --- Toasts -----------------------------------------------------------------

func toast(icon: String, title: String, sub: String) -> void:
	_toasts.append({"icon": icon, "title": title, "sub": sub})
	if not _toast_busy:
		_run_toasts()


func _run_toasts() -> void:
	_toast_busy = true
	while not _toasts.is_empty():
		var d: Dictionary = _toasts.pop_front()
		var p := Kit.panel("dark", 16)
		var r := Kit.hbox(14)
		r.add_child(Kit.icon(d.icon, 52))
		var v := Kit.vbox(0)
		v.add_child(Kit.fit(Kit.label(d.title, 26, Kit.GOLD), 555.0))
		if d.sub != "":
			v.add_child(Kit.fit(Kit.label(d.sub, 20), 555.0))
		r.add_child(v)
		p.add_child(r)
		_toast_layer.add_child(p)
		Sfx.play("unlock", 0.7)
		await get_tree().process_frame
		p.position = Vector2((view_size().x - p.size.x) * 0.5, -140.0)
		var t := create_tween()
		t.tween_property(p, "position:y", safe_margins().x + 20.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(1.7 if _toasts.size() < 3 else 0.9)
		t.tween_property(p, "position:y", -160.0, 0.2)
		await t.finished
		p.queue_free()
	_toast_busy = false
