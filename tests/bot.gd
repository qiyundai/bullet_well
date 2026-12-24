class_name TestBot extends RefCounted
## Autopilot: hops to the next ledge up and side-steps bullets. `god` never dies, for coverage runs.

var god := false
var skill := 1.0        # chance of reacting to a threat
var _target: Platform
var _react := 0.0
var _stuck := 0.0
var _last_y := 0.0

func think(g: Game, dt: float) -> void:
	var p := g.player
	if god:
		p.shields = p.max_shields()
	if not p.alive:
		return
	_stuck = _stuck + dt if absf(p.position.y - _last_y) < 60.0 else 0.0
	if _stuck == 0.0:
		_last_y = p.position.y
	_react -= dt
	var feet := p.position.y + Player.FEET
	if p.floor_plat != null or _target == null or not is_instance_valid(_target) or _target.dead or not _target.solid or feet > _target.position.y + 235.0 \
			or p.vel.y < -700.0:
		_target = _pick(g, feet)
	var tx := _target.position.x if _target != null else 360.0
	var dx := tx - p.position.x
	g.input_x = 0.0 if absf(dx) < 10.0 else signf(dx)
	var want_jump := false
	if p.floor_plat != null and _target != null and _target != p.floor_plat:
		want_jump = absf(dx) < 300.0
	# Threats
	if _react <= 0.0 and randf() < skill:
		for b in g.bullets:
			if b.harmless():
				continue
			var d := p.position - b.position
			if d.length() < 150.0 and d.dot(b.vel) > 0.0 and absf(d.cross(b.vel.normalized())) < 34.0:
				if p.floor_plat != null:
					want_jump = true
				else:
					g.input_x = signf(d.x) if absf(b.vel.x) < absf(b.vel.y) else g.input_x
				_react = 0.1
	if want_jump:
		p.press_jump()
	g.jump_held = _target == null or feet > _target.position.y - 26.0
	if _stuck > 6.0:
		_stuck = 0.0
		if god:
			p.jet = 0.6

func _pick(g: Game, feet: float) -> Platform:
	var best: Platform = null
	var bs := -INF
	var pl := g.player
	# In the air, aim for whatever the current arc can still reach.
	var apex := 180.0 if pl.floor_plat != null else pl.vel.y * pl.vel.y / (2.0 * pl.gravity()) - 25.0 if pl.vel.y < 0.0 else -10.0
	for p in g.platforms:
		var up := feet - p.position.y
		if (up < 30.0 and pl.floor_plat != null) or up > apex or up < -400.0 or not p.solid:
			continue
		var s := up - absf(p.position.x - g.player.position.x) * 0.7
		if s > bs:
			bs = s
			best = p
	return best if best != null else g.player.floor_plat
