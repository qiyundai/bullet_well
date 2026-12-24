extends Node
## Loads every game script so parse errors surface.
func _ready() -> void:
	var bad := 0
	for d: String in ["core", "data", "game", "ui"]:
		for f in DirAccess.get_files_at("res://src/" + d):
			if f.ends_with(".gd"):
				var s: GDScript = load("res://src/%s/%s" % [d, f])
				if s == null or not s.can_instantiate():
					bad += 1
					print("BAD ", f)
	print("parse done, bad=", bad)
	get_tree().quit(bad)
