class_name Haptics

static func _go(ms: int, amp: float) -> void:
	if not Save.setting("haptics"):
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amp)
	elif Device.using_pad:
		Input.start_joy_vibration(Device.pad_id, amp * 0.7, amp * 0.6 if amp > 0.5 else 0.0, ms / 1000.0 * 2.5)


static func light() -> void:
	_go(12, 0.35)


static func medium() -> void:
	_go(25, 0.6)


static func heavy() -> void:
	_go(60, 1.0)
