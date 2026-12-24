class_name LavaSurface extends Node2D

var game: Game


func _init() -> void:
	z_index = 8


func _process(_d: float) -> void:
	visible = game.lava_active()
	if visible:
		queue_redraw()


func _draw() -> void:
	var y := game.lava_y
	var bottom := game.cam_y + game.view_h * 0.5 + 60.0
	if y > bottom:
		return
	for layer: Array in [[0.0, Color.BLACK], [7.0, Color("ffd23c")], [16.0, Color("ff6a1f")], [44.0, Color("c42a14")]]:
		var pts := PackedVector2Array()
		for i in 25:
			var x := Game.LEFT + i * (Game.RIGHT - Game.LEFT) / 24.0
			pts.append(Vector2(x, y + layer[0] + sin(x * 0.03 + game.time * 2.4) * 6.0 + sin(x * 0.011 - game.time * 1.7) * 5.0))
		pts.append(Vector2(Game.RIGHT, bottom + 100.0))
		pts.append(Vector2(Game.LEFT, bottom + 100.0))
		draw_colored_polygon(pts, layer[1])
