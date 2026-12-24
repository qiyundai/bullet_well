class_name Art
## Loaded pictures and music, kept in memory so nothing hitches mid-run, plus small drawn textures.

const WARM := ["sprites/fx", "sprites/shots", "sprites/shots/safe", "sprites/enemies", "sprites/pickups", "sprites/platforms", "sprites/bosses", "bg", "audio"]

static var _ring: Texture2D
static var _kept := {}
static var _queue: PackedStringArray = []
static var _listed := false


static func keep(path: String) -> Resource:
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]


## Loads one waiting file. Call once a frame.
static func warm() -> void:
	if not _listed:
		_listed = true
		for dir: String in WARM:
			for f in ResourceLoader.list_directory("res://assets/" + dir):
				if f.get_extension() in ["png", "webp", "ogg"]:
					_queue.append("res://assets/%s/%s" % [dir, f])
	if not _queue.is_empty():
		keep(_queue[-1])
		_queue.remove_at(_queue.size() - 1)


static func ring() -> Texture2D:
	if _ring == null:
		var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := Vector2(x - 63.5, y - 63.5).length()
				var edge := clampf(3.0 - absf(d - 57.0), 0.0, 1.0)
				var fill := 0.16 if d < 57.0 else 0.0
				im.set_pixel(x, y, Color(1, 1, 1, maxf(edge, fill)))
		_ring = ImageTexture.create_from_image(im)
	return _ring
