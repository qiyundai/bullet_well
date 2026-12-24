class_name HeroView extends Control
## The equipped blob with hat and gun, for menus. Origin is the feet.

var zoom := 2.6
var override := {}      # kind -> id, to preview items
var _t := 0.0
var _swing := 0.0
var _tex := {}            # drawing needs the textures kept alive


func _init(z := 2.6) -> void:
	zoom = z
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(d: float) -> void:
	_t += d
	_swing = sin(_t * 1.7) * 0.35 + 0.15
	queue_redraw()


func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = DB.tex(path)
	return _tex[path]


func _id(kind: String) -> String:
	return override.get(kind, Save.data.equipped[kind])


func _draw() -> void:
	var ch := DB.find(DB.CHARACTERS, _id("character"))
	var foot: Color = ch.foot
	var bob := sin(_t * TAU * 0.9) * 2.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(zoom, zoom))
	for x: float in [-11.0, 12.0]:
		draw_circle(Vector2(x, -6.0), 7.5, Color.BLACK)
		draw_circle(Vector2(x, -6.0), 5.0, foot)
	var body := _load("characters/" + ch.id)
	var s := 66.0 / body.get_height()
	var w := body.get_width() * s
	draw_texture_rect(body, Rect2(-w * 0.5, -70.0 + bob, w, 66.0), false)
	var hat := _id("hat")
	if hat != "none":
		var ht := _load("hats/" + hat)
		var hs := 44.0 / ht.get_width()
		var hh := ht.get_height() * hs
		draw_texture_rect(ht, Rect2(-22.0, -61.0 + bob - hh * 0.88, 44.0, hh), false)
	var gun := _load("guns/" + _id("gun"))
	var gs := 46.0 / maxf(gun.get_width(), gun.get_height())
	var gsz := gun.get_size() * gs
	draw_set_transform(Vector2(24, -34 + bob) * zoom, _swing, Vector2(zoom, zoom))
	draw_texture_rect(gun, Rect2(Vector2(-6, -gsz.y * 0.5), gsz), false)
	draw_circle(Vector2.ZERO, 7.0, Color.BLACK)
	draw_circle(Vector2.ZERO, 4.6, foot)
