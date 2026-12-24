class_name Backdrop extends Node2D
## Parallax back wall and the two solid side walls, with a crossfade between biomes.

const SHADER := "
shader_type canvas_item;
uniform sampler2D a : filter_linear;
uniform sampler2D b : filter_linear;
uniform float blend = 1.0;
uniform float scroll = 0.0;
uniform vec2 view = vec2(720.0, 1280.0);
uniform float tile = 720.0;
void fragment() {
	vec2 uv = vec2(((UV.x - 0.5) * view.x + tile * 0.5) / tile, (UV.y * view.y + scroll) / (tile * 1.5));
	uv = 1.0 - abs(mod(uv, 2.0) - 1.0);
	vec3 c = mix(texture(a, uv).rgb, texture(b, uv).rgb, blend);
	float v = smoothstep(1.15, 0.25, distance(UV, vec2(0.5, 0.42)));
	COLOR = vec4(c * mix(0.42, 0.88, v), 1.0);
}"

var game: Game
var _mat := ShaderMaterial.new()
var _rect := ColorRect.new()
var _wall_a: Texture2D
var _wall_b: Texture2D
var _blend := 1.0
var _cam := 0.0


func _init() -> void:
	z_index = -20
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_rect)
	# Walls draw above ledges and enemies so nothing pokes through.
	z_index = 9


func show_biome(id: String, instant: bool) -> void:
	var t: Texture2D = Art.keep("res://assets/bg/%s.webp" % id)
	_mat.set_shader_parameter("a", t if instant else _mat.get_shader_parameter("b"))
	_mat.set_shader_parameter("b", t)
	_wall_a = Art.keep("res://assets/bg/wall_%s.png" % id) if instant else _wall_b
	_wall_b = Art.keep("res://assets/bg/wall_%s.png" % id)
	_blend = 1.0 if instant else 0.0


func follow(cam_y: float, dt: float) -> void:
	_cam = cam_y
	_blend = minf(1.0, _blend + dt * 0.9)
	_mat.set_shader_parameter("blend", _blend)
	_mat.set_shader_parameter("scroll", cam_y * 0.45)
	_mat.set_shader_parameter("view", Vector2(game.view_w, game.view_h))
	_mat.set_shader_parameter("tile", 1000.0 if game.wide else 720.0)
	queue_redraw()


func _draw() -> void:
	if _wall_b == null:
		return
	var top := _cam - game.view_h * 0.5 - 40.0
	var h := game.view_h + 80.0
	var w := maxf(64.0, game.view_w * 0.5 - (Game.RIGHT - Game.MID)) + 40.0
	for side in 2:
		var x := Game.LEFT - w if side == 0 else Game.RIGHT
		var rect := Rect2(x, top, w, h)
		# Anchor the texture to the inner edge so wide screens just see more wall.
		var src := Rect2(-w if side == 0 else 0.0, top, w, h)
		draw_texture_rect_region(_wall_a, rect, src)
		if _blend < 1.0:
			draw_texture_rect_region(_wall_b, rect, src, Color(1, 1, 1, _blend))
		else:
			_wall_a = _wall_b
		var edge := Game.LEFT if side == 0 else Game.RIGHT
		if game.wide:
			# Fall off into darkness: keeps eyes on the well and the side panels readable.
			var out := -1.0 if side == 0 else 1.0
			var a := edge + out * 50.0
			var b := edge + out * 170.0
			var c := edge + out * (w + 40.0)
			var dark := Color(0.05, 0.02, 0.03, 0.9)
			draw_polygon(PackedVector2Array([Vector2(a, top), Vector2(b, top), Vector2(b, top + h), Vector2(a, top + h)]), PackedColorArray([Color(dark, 0), dark, dark, Color(dark, 0)]))
			if absf(c - edge) > 170.0:
				draw_rect(Rect2(minf(b, c), top, absf(c - b), h), dark)
		draw_line(Vector2(edge, top), Vector2(edge, minf(top + h, 0.0)), Color.BLACK, 7.0)
