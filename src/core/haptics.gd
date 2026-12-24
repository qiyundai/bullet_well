class_name Haptics

static func _go(ms: int, amp: float) -> void:
	if Save.setting("haptics") and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amp)


static func light() -> void:
	_go(12, 0.35)


static func medium() -> void:
	_go(25, 0.6)


static func heavy() -> void:
	_go(60, 1.0)
