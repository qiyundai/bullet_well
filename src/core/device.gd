class_name Device
## Which edition is running, and what the player is holding.

## Desktop edition: wide layout, focus navigation, no ads. Tests flip this to check the phone edition.
## The "phone" export feature picks the phone edition where the system is not one, such as a web build.
static var pc := not (OS.has_feature("mobile") or OS.has_feature("phone"))
## Demo build: a few unlocks and the first stages only. Set by the "demo" export feature; DB.DEMO lists what is in it.
static var demo := OS.has_feature("demo") or "demo" in OS.get_cmdline_user_args()
static var using_pad := false
static var pad_id := 0
## True while the player navigates with keys or a controller, so the focus outline shows.
static var nav := false


## Sorts out the last used device. Returns true when navigation style changed.
static func note(e: InputEvent) -> bool:
	var was := [using_pad, nav]
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		using_pad = true
		pad_id = e.device
		nav = true
	elif e is InputEventKey:
		using_pad = false
		nav = true
	elif e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 2.0):
		using_pad = false
		nav = false
	return was != [using_pad, nav]


static func move_axis() -> float:
	return Input.get_axis("run_left", "run_right")


static func jump_down() -> bool:
	return Input.is_action_pressed("jump")


## Keys and pad controls for running and jumping. WASD also moves through menus, where arrows,
## d-pad, stick, Enter, Space, A, B and Esc already work by engine default.
static func setup_actions() -> void:
	if InputMap.has_action("jump"):
		return
	for d: Array in [["run_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], -1.0], ["run_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], 1.0],
			["jump", [KEY_SPACE, KEY_W, KEY_UP], [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER], 0.0]]:
		InputMap.add_action(d[0], 0.3)
		for k: Key in d[1]:
			_bind(d[0], k)
		for j: JoyButton in d[2]:
			var e := InputEventJoypadButton.new()
			e.device = -1
			e.button_index = j
			InputMap.action_add_event(d[0], e)
		if d[3] != 0.0:
			var m := InputEventJoypadMotion.new()
			m.device = -1
			m.axis = JOY_AXIS_LEFT_X
			m.axis_value = d[3]
			InputMap.action_add_event(d[0], m)
	for pair: Array in [["ui_left", KEY_A], ["ui_right", KEY_D], ["ui_up", KEY_W], ["ui_down", KEY_S]]:
		_bind(pair[0], pair[1])
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)


static func _bind(action: String, k: Key) -> void:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = k
	InputMap.action_add_event(action, e)


## The name of a control on the device in use.
static func prompt(id: String) -> String:
	if not using_pad:
		return {"run": "A / D", "jump": "Space", "accept": "Enter", "back": "Esc", "pause": "Esc"}[id]
	var brand := Input.get_joy_name(pad_id).to_lower()
	var sony := "ps3" in brand or "ps4" in brand or "ps5" in brand or "dual" in brand or "playstation" in brand
	var swapped := "nintendo" in brand or "switch" in brand
	return {"run": "Left stick", "jump": "Cross" if sony else "B" if swapped else "A", "accept": "Cross" if sony else "B" if swapped else "A",
		"back": "Circle" if sony else "A" if swapped else "B", "pause": "Options" if sony else "+" if swapped else "Menu"}[id]
