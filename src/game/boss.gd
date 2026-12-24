class_name Boss extends Node2D
## Hangs near the top of the screen while you keep climbing. Defeat it or outlast it.

const DURATION := 32.0

var game: Game
var id := "king"
var hp := 6
var max_hp := 6
var alive := true
var dead := false
var radius := 70.0
var time_left := DURATION
var _sprite := Sprite2D.new()
var _t := 0.0
var _cool := 2.2
var _hurt := 0.0
var _base := 1.0
var _y := -260.0       # offset from camera while entering
var _phase := 0
var _vel := Vector2.ZERO
var _spin := 0.0
var _charge := 3.0      # until the next pickup that hits back


func setup(g: Game, boss_id: String, tier: int) -> void:
	game = g
	id = boss_id
	max_hp = int(DB.BOSSES[id].hp) + tier * 3
	hp = max_hp
	z_index = 3
	_sprite.texture = DB.tex("bosses/" + id)
	_base = 190.0 / _sprite.texture.get_width()
	_sprite.scale = Vector2.ONE * _base
	add_child(_sprite)
	position = Vector2(Game.MID, game.cam_y - game.view_h * 0.5 - 200.0)
	_y = -game.view_h * 0.5 - 200.0


func tick(dt: float) -> void:
	_t += dt
	_hurt = maxf(0.0, _hurt - dt)
	_sprite.modulate = Color(3, 3, 3) if _hurt > 0.1 else Color.WHITE
	if not alive:
		_vel.y += 1100.0 * dt
		position += _vel * dt
		rotation += 2.5 * dt
		if randf() < 0.3:
			game.fx.puff(position + Vector2(randf_range(-60, 60), randf_range(-60, 60)), game.palette.tint, 3)
		dead = position.y > game.cam_y + game.view_h * 0.5 + 200.0
		return
	time_left -= dt
	var home := -game.view_h * 0.5 + 300.0
	if time_left <= 0.0:
		home = -game.view_h * 0.5 - 260.0
		if _y < home + 40.0:
			dead = true
			game.on_boss_gone(self, false)
	_y = move_toward(_y, home, 260.0 * dt)
	var sway := 150.0 if id != "clockeye" else 90.0
	sway *= (Game.RIGHT - Game.LEFT) / 592.0
	position = Vector2(Game.MID + sin(_t * 0.9) * sway, game.cam_y + _y + sin(_t * 2.1) * 12.0)
	_sprite.scale = Vector2(_base * (1.0 + 0.03 * sin(_t * 4.0)), _base * (1.0 - 0.03 * sin(_t * 4.0)))
	_cool -= dt * game.enemy_speed
	if _cool <= 0.0 and time_left > 1.0:
		_cool = _attack() * (1.0 if hp > max_hp / 2.0 else 0.75)
		_phase += 1
	_charge -= dt
	if _charge <= 0.0 and time_left > 4.0:
		_charge = 4.6
		game.spawn_charge()
	_touch()


func _aim() -> float:
	return (game.player.position - position).angle()


## Fires a pattern, returns seconds until the next one.
func _attack() -> float:
	match id:
		"king":
			if _phase % 2 == 0:
				for s: float in [-1.0, 1.0]:
					game.spawn_enemy("crawler", Vector2(0, game.cam_y + game.view_h * 0.5 + 60.0), null, s)
			else:
				for i in 3:
					game.enemy_shot(position + Vector2(0, 50), Vector2((i - 1) * 150.0, -120.0), "crawl", 620.0)
			return 3.2
		"fungus":
			for i in 5:
				game.enemy_shot(position + Vector2(0, 30), Vector2((i - 2) * 120.0, randf_range(-260, -120)), "spore", 420.0)
			return 2.7
		"yeti":
			var n := int((Game.RIGHT - Game.LEFT) / 118.0)
			var gap := randi() % n
			for i in n:
				# Wide wells get a second safe lane.
				if i != gap and (n <= 5 or i != (gap + 3) % n):
					game.enemy_shot(Vector2(lerpf(Game.LEFT, Game.RIGHT, (i + 0.5) / n), game.cam_y - game.view_h * 0.5 + 20.0), Vector2(0, 640.0), "ice", 0.0, 0.8)
			return 3.0
		"clockeye":
			_spin += 0.4
			for i in 6:
				game.enemy_shot(position, Vector2.from_angle(_spin + i * TAU / 6.0) * 230.0, "pellet", 0.0)
			if _phase % 3 == 2:
				game.enemy_shot(position, Vector2.from_angle(_aim()) * 700.0, "pellet", 0.0, 0.7)
			return 1.9
		"skull":
			for i in 3:
				game.enemy_shot(position + Vector2(0, 40), Vector2.from_angle(_aim() + (i - 1) * 0.28) * 330.0, "fire", 60.0, i * 0.18)
			if _phase % 3 == 0:
				game.lava_surge()
			return 2.3
		_:
			if _phase % 2 == 0:
				for i in 10:
					game.enemy_shot(position, Vector2.from_angle(_t + i * TAU / 10.0) * 210.0, "void", 0.0)
			else:
				game.spawn_enemy("ghost", position + Vector2(-120 if randf() < 0.5 else 120, 40))
				game.enemy_shot(position, Vector2.from_angle(_aim()) * 620.0, "void", 0.0, 0.7)
			return 2.4


func _touch() -> void:
	var p := game.player
	if p.alive and p.position.distance_to(position) < radius + 16.0:
		if p.jet > 0.0:
			damage(1)
		else:
			p.hurt((p.position - position).normalized(), id)


func damage(n: int) -> void:
	if not alive or _hurt > 0.0:
		return
	hp -= n
	_hurt = 0.18
	game.shake(6.0)
	Sfx.play("boss_hit")
	Haptics.medium()
	game.fx.burst(position + Vector2(randf_range(-40, 40), 30), game.palette.tint, 10)
	game.add_points(1, position + Vector2(0, 80))
	if hp <= 0:
		alive = false
		_vel = Vector2(randf_range(-80, 80), -420.0)
		game.on_boss_gone(self, true)
