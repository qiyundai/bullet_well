class_name Art
## Small procedural textures shared across the game.

static var _ring: Texture2D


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
