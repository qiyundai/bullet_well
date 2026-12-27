extends Node
## Plays pretend thumb movements into Thumb at 60 and 120 Hz and checks what they are read as.
var fails := 0
var hz := 60.0
var t: Thumb
var game: Game
var at := Vector2.ZERO
var clock := 0.0

func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	fails += 0 if c else 1

## A fresh thumb resting on the glass, on a fresh run.
func rest() -> void:
	if game != null:
		game.free()
	game = Game.new()
	game.set_process(false)
	add_child(game)
	game.begin({})
	t = Thumb.new()
	game.thumb = t
	at = Vector2(200, 1000)
	clock = 0.0
	t.down(0, at, clock, false)
	move(Vector2.ZERO, 0.2)

## Moves by `by` over `secs`, stepping the real player along. Returns how long until the run input was `until`.
func move(by: Vector2, secs: float, noise := 0.0, until := 9.0) -> float:
	var n := maxi(1, roundi(secs * hz))
	var when := INF
	for i in n:
		at += by / n
		clock += 1.0 / hz
		if by != Vector2.ZERO or noise > 0.0:
			t.drag(0, at + Vector2(randf_range(-noise, noise), randf_range(-noise, noise)), clock)
		if when == INF and t.run() == until:
			when = (i + 1) / hz
		step()
	return when

func step() -> void:
	game.input_x = t.run()
	game.jump_held = t.held()
	game.player.tick(1.0 / hz)

func rise(hold: float) -> float:
	var y0 := game.player.position.y
	var best := 0.0
	if t.down(1, Vector2(560, 1000), clock, true):
		game.player.press_jump()
	for i in int(hz):
		if i / hz >= hold:
			t.up(1)
		step()
		best = maxf(best, y0 - game.player.position.y)
	return best

func _ready() -> void:
	Device.pc = false
	Save.save_path = "user://test_thumb.json"
	Save.data = Save.defaults()
	Save._sanitize()
	Save.data.settings.sfx = 0.0
	Sfx.apply_volumes()
	for h: float in [60.0, 120.0]:
		hz = h
		print("%d Hz" % hz)
		checks()
		dial()
	print("THUMB fails=%d" % fails)
	get_tree().quit(fails)

## The response dial: every position works, further right is never slower, and the end has no lag of its own.
func dial() -> void:
	var last := INF
	for r: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		Save.data.settings.thumb_response = r
		rest()
		var x0 := game.player.position.x
		move(Vector2.ZERO, 1.0, 0.7)
		var still := game.player.position.x == x0
		move(Vector2(40, 0), 0.08)
		move(Vector2.ZERO, 0.3, 0.7)
		var ran := game.player.vel.x > 340.0
		var n := 0
		while game.player.vel.x > -340.0 and n < 100:
			move(Vector2(-500.0 / hz, 0), 1.0 / hz)
			n += 1
		var ms := n / hz * 1000.0
		ok(still and ran and ms <= last, "dial at %d%%: rests still, runs, full turn in %d ms" % [r * 100.0, roundi(ms)])
		last = ms
	ok(last <= 17.0, "zero lag turns at full speed within one frame")
	Save.data.settings.thumb_response = 0.5


func checks() -> void:
	for dir: float in [1.0, -1.0]:
		var side := "right" if dir > 0.0 else "left"
		rest()
		var w := move(Vector2(40 * dir, 0), 0.04, 0.0, dir)
		ok(w <= 0.034, "leaning %s runs within %d ms" % [side, roundi(w * 1000.0)])
		move(Vector2.ZERO, 0.2, 0.8)
		ok(game.player.vel.x * dir > 340.0, "at full speed (%.0f)" % game.player.vel.x)
		w = move(Vector2(-15 * dir, 0), 0.05, 0.0, 0.0)
		var x0 := game.player.position.x
		move(Vector2.ZERO, 0.3, 0.8)
		ok(w <= 0.051 and t.run() == 0.0 and absf(game.player.position.x - x0) < 22.0, "easing back stops it, sliding on by %.0f" % absf(game.player.position.x - x0))
		move(Vector2(20 * dir, 0), 0.03)
		ok(t.run() == dir, "leaning on again sets off again")
		# However far the thumb wandered, turning takes the same distance.
		for far: float in [10.0, 150.0, 400.0]:
			rest()
			move(Vector2((20 + far) * dir, 0), 0.2)
			w = move(Vector2(-30 * dir, 0), 0.03, 0.0, -dir)
			ok(w <= 0.026 or hz < 100.0 and w <= 0.034, "turns %d ms after wandering %d %s" % [roundi(w * 1000.0), far, side])
	rest()
	move(Vector2(60, 0), 0.05)
	t.drag(0, at - Vector2(200, 0), clock + 0.01)
	ok(t.run() == -1.0, "a turn inside one event counts")
	rest()
	var x1 := game.player.position.x
	move(Vector2.ZERO, 2.0, 3.0)
	ok(game.player.position.x == x1, "a trembling thumb stands still")
	rest()
	move(Vector2(40, 0), 0.04)
	var kept := true
	for i in 40:
		move(Vector2.ZERO, 0.05, 3.0)
		kept = kept and t.run() == 1.0
	ok(kept, "and a trembling lean never lets go")
	move(Vector2(-25, 0), 1.2, 0.5)
	ok(t.run() == 1.0, "nor does a thumb that slowly relaxes")
	rest()
	move(Vector2(40, 0), 0.04)
	move(Vector2(-26, 0), 0.08)
	ok(t.run() == -1.0, "a gentle turn still turns")
	rest()
	move(Vector2(8, -500), 0.5, 1.0)
	ok(t.run() == 0.0 and not t.held(), "drifting up the glass does nothing")
	move(Vector2(40, 0), 0.04)
	move(Vector2(5, 500), 0.4, 1.0)
	ok(t.run() == 1.0, "nor does drifting down while running")
	t.up(0)
	ok(t.run() == 0.0, "lifting stops")
	t.down(0, at, clock, false)
	move(Vector2(40, 0), 0.04)
	t.down(2, at + Vector2(50, 50), clock, false)
	t.drag(2, at + Vector2(0, 50), clock + 0.1)
	ok(t.run() == -1.0, "the newest finger wins")
	t.up(2)
	ok(t.run() == 1.0, "and hands back when it lifts")
	rest()
	var tall := rise(0.3)
	rest()
	var hop := rise(0.04)
	ok(tall > 150.0 and hop > 15.0 and hop < tall * 0.6, "holding jumps high (%.0f), tapping hops (%.0f)" % [tall, hop])
