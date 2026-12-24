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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_ui.layer = 10
	_overlay_layer.layer = 20
	_toast_layer.layer = 40
	for l: CanvasLayer in [_ui, _overlay_layer, _toast_layer]:
		add_child(l)
	Save.achievement.connect(func(a: Dictionary) -> void: toast("ui/trophy", a.name, "+%d coins" % int(a.coins)))
	Iap.message.connect(func(t: String) -> void: toast("ui/bag", t, ""))
	get_viewport().size_changed.connect(_on_resize)
	show_menu()
	await get_tree().create_timer(0.8).timeout
	Ads.start()
	Iap.start()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if OS.has_feature("mobile"):
				pause()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_go_back()


func _go_back() -> void:
	if _overlay != null:
		_overlay.on_back()
	elif game != null:
		pause()
	elif _screen != null and not _screen.on_back():
		get_tree().quit()


func view_size() -> Vector2:
	return get_viewport().get_visible_rect().size


## Top and bottom insets for notches and home indicators, in UI units.
func safe_margins() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var k := view_size().y / maxf(win.y, 1.0)
	return Vector2(maxf(0.0, safe.position.y * k), maxf(0.0, (win.y - safe.end.y) * k))


func _on_resize() -> void:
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
	if s != null:
		_overlay_layer.add_child(s)


func show_menu() -> void:
	end_game()
	set_overlay(null)
	Sfx.music("brick")
	set_screen(MenuScreen.new(self))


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
	if can_revive and game.score >= 12 and Ads.rewarded_ready():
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
	if not game.challenge.is_empty():
		won = Save.finish_challenge(run.score)
	Save.data.tutorial_done = Save.data.tutorial_done or run.score >= 10
	var outcome := Save.commit_run(run)
	Ads.count_run()
	set_overlay(ResultScreen.new(self, run, outcome, won))


## Leaves the results page, showing an ad first when one is due.
func leave_results(next: Callable) -> void:
	if _transitioning:
		return
	_transitioning = true
	await Ads.maybe_interstitial()
	_transitioning = false
	next.call()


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
		v.add_child(Kit.label(d.title, 26, Kit.GOLD))
		if d.sub != "":
			v.add_child(Kit.label(d.sub, 20))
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
