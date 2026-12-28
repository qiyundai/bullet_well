extends Node
## Plays pretend thumb movements into Thumb at 60 and 120 Hz and checks what they are read as.
var fails := 0
var hz := 60.0
var t: Thumb
var game: Game
var at := Vector2.ZERO
var clock := 0.0
var jumps := 0        # asked for by a movement
var takeoffs := 0     # really left the ground
var air := 0          # jumps made in the air

func ok(c: bool, what: String) -> void:
	print(("  ok   " if c else "  FAIL ") + what)
	fails += 0 if c else 1

## A fresh thumb resting on the glass, on a fresh run.
func rest(one := false, fixed := false) -> void:
	if game != null:
		game.free()
	game = Game.new()
	game.set_process(false)
	add_child(game)
	game.begin({})
	for p in game.platforms:
		if p.position.y < -40.0:
			p.position.y -= 5000.0      # only the ground, so every jump is the same
	t = Thumb.new(one, fixed)
	jumps = 0
	takeoffs = 0
	air = 0
	game.thumb = t
	at = Vector2(200, 1000)
	t.centre = at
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
			if t.drag(0, at + Vector2(randf_range(-noise, noise), randf_range(-noise, noise)), clock, game.player):
				jumps += 1
				game.player.press_jump()
		if when == INF and t.run() == until:
			when = (i + 1) / hz
		step()
	return when

func step() -> void:
	t.tick(game.player, 1.0 / hz, clock)
	game.input_x = t.run()
	game.jump_held = t.held()
	var p := game.player
	var stood := p.floor_plat != null
	var spare := p.air_jumps
	p.tick(1.0 / hz)
	takeoffs += 1 if stood and p.floor_plat == null and p.vel.y < 0.0 else 0
	air += 1 if not stood and p.air_jumps < spare else 0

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
	Device.setup_actions()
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
		slides()
		one_thumb()
		fixed_two()
		fixed_one()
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
		ok(still and ran and ms <= last, "two thumb dial at %d%%: rests still, runs, full turn in %d ms" % [r * 100.0, roundi(ms)])
		last = ms
	ok(last <= 17.0, "zero lag turns at full speed within one frame")
	Save.data.settings.thumb_response = 0.5


## One thumb drags the blob along.
func slides() -> void:
	rest(true)
	var x0 := game.player.position.x
	move(Vector2(80, 0), 0.3)
	move(Vector2.ZERO, 0.4)
	var went := game.player.position.x - x0
	ok(absf(went - 136.0) < 6.0 and absf(game.player.vel.x) < 8.0, "sliding 80 moves the blob 136 and stops (%.1f)" % went)
	rest(true)
	x0 = game.player.position.x
	move(Vector2(80, 0), 0.05)
	var far := 0.0
	for i in int(hz):
		clock += 1.0 / hz
		step()
		far = maxf(far, game.player.position.x - x0)
	ok(far < 144.0, "a fast slide does not overshoot (%.1f)" % far)
	rest(true)
	move(Vector2(30, 0), 0.5)
	ok(game.player.vel.x > 60.0 and game.player.vel.x < 160.0, "a slow slide walks (%.0f)" % game.player.vel.x)
	var last_ms := INF
	var last_on := INF
	for r: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		Save.data.settings.one_response = r
		rest(true)
		x0 = game.player.position.x
		move(Vector2.ZERO, 2.0, 0.8)
		var still := absf(game.player.position.x - x0) < 6.0
		move(Vector2(200, 0), 0.15)
		var n := 0
		while game.player.vel.x > -200.0 and n < 100:
			move(Vector2(-800.0 / hz, 0), 1.0 / hz)
			n += 1
		var ms := n / hz * 1000.0
		rest(true)
		move(Vector2(200, 0), 0.15)
		x0 = game.player.position.x
		fly(0.8)
		var on := game.player.position.x - x0
		ok(still and jumps == 0 and ms <= last_ms and on <= last_on + 1.0, "one thumb dial at %d%%: rests still, turns in %d ms, runs on %.0f after the thumb stops" % [r * 100.0, roundi(ms), on])
		last_ms = ms
		last_on = on
	ok(last_ms <= 34.0 and last_on < 36.0, "zero lag turns within two frames and stops with the thumb")
	Save.data.settings.one_response = 0.5


## Lets the clock run with the thumb still, and returns how high the blob got.
func fly(secs := 1.0) -> float:
	var y0 := game.player.position.y
	var best := 0.0
	for i in int(secs * hz):
		clock += 1.0 / hz
		step()
		best = maxf(best, y0 - game.player.position.y)
	return best


func one_thumb() -> void:
	for r: float in [0.0, 0.5, 1.0]:
		Save.data.settings.one_response = r
		var at_dial := "at %d%% " % (r * 100.0)
		var bad := 0
		for deg: float in [0.0, 15.0, 30.0]:
			for sp: float in [300.0, 1000.0, 2500.0]:
				rest(true)
				var dir := Vector2.from_angle(deg_to_rad(-deg))
				for i in 4:
					move(dir * 150.0, 150.0 / sp, 0.4)
					move(-dir * 150.0, 150.0 / sp, 0.4)
				bad += jumps
		ok(bad == 0, at_dial + "slides slanted up to 30 degrees are never jumps (%d)" % bad)
		var missed := 0
		var pushed := 0.0
		for way: float in [-1.0, 1.0]:
			for deg: float in [0.0, 18.0, -18.0]:
				for f: Array in [[60.0, 0.05], [120.0, 0.07], [200.0, 0.12]]:
					rest(true)
					var x0 := game.player.position.x
					move(Vector2(0, f[0] * way).rotated(deg_to_rad(deg)), f[1], 0.4)
					missed += absi(jumps - 1)
					# Bringing the thumb straight back is not a second jump.
					move(Vector2(0, -f[0] * way * 0.8).rotated(deg_to_rad(deg)), 0.14, 0.4)
					missed += absi(jumps - 1)
					fly(0.3)
					pushed = maxf(pushed, absf(game.player.position.x - x0))
		ok(missed == 0, at_dial + "a flick up or down is one jump, also when the thumb comes back (%d wrong)" % missed)
		ok(pushed < 30.0, at_dial + "a flick hardly pushes the blob sideways (%.0f)" % pushed)
		rest(true)
		var y0 := at.y
		for i in 6:
			move(Vector2(0, -100.0 if i % 2 == 0 else 100.0), 0.07, 0.4)
			fly(1.1)
		ok(jumps == 6 and absf(at.y - y0) < 1.0, at_dial + "up and down in turn is six jumps with no drift (%d)" % jumps)
		rest(true)
		for i in 5:
			move(Vector2(0, -80), 0.06, 0.4)
			move(Vector2(0, 80), 0.14, 0.4)
			fly(0.9)
		ok(jumps == 5, at_dial + "so are flicks that always go up (%d)" % jumps)
		rest(true)
		move(Vector2(0, -120), 0.07)
		var tall := fly()
		rest(true)
		move(Vector2(0, -32), 0.04)
		var hop := fly()
		ok(tall > 150.0 and hop > 15.0 and (hop < tall * 0.6 or r == 1.0), at_dial + "a long flick jumps high (%.0f), a short one hops (%.0f)" % [tall, hop])
	Save.data.settings.one_response = 0.5
	rest(true)
	move(Vector2(0, -300), 1.2, 0.5)
	ok(jumps == 0 and absf(t.run()) < 0.1, "one thumb drifting slowly up does nothing")
	rest(true)
	move(Vector2(0, -120), 0.07)
	t.up(0)
	ok(fly() > 150.0 and not t.held(), "lifting off keeps the full jump, then lets go")
	rest(true)
	move(Vector2(100, -100), 0.07)
	ok(jumps == 1 and t.run() > 0.9, "a diagonal flick jumps sideways")
	rest(true)
	move(Vector2(0, -120), 0.07)
	fly(0.65)
	var fell := game.player.vel.y
	move(Vector2(0, 60), 0.05)
	ok(fell > 0.0 and jumps == 2, "a flick while falling asks for another jump")
	ok(not t.held(), "and drops a glide")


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


## The stick stays put: only where the thumb is beside its middle counts.
func fixed_two() -> void:
	var last := INF
	for r: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		Save.data.settings.thumb_response = r
		rest(false, true)
		var x0 := game.player.position.x
		move(Vector2.ZERO, 1.0, 1.0)
		var still := game.player.position.x == x0
		move(Vector2(60, 0), 0.08)
		move(Vector2.ZERO, 0.3, 1.0)
		var ran := game.player.vel.x > 340.0
		var n := 0
		while game.player.vel.x > -340.0 and n < 100:
			move(Vector2(-900.0 / hz, 0), 1.0 / hz)
			n += 1
		var ms := n / hz * 1000.0
		ok(still and ran and ms <= last, "fixed, two thumbs at %d%%: rests still, runs, full turn in %d ms" % [r * 100.0, roundi(ms)])
		last = ms
	Save.data.settings.thumb_response = 0.5
	for dir: float in [1.0, -1.0]:
		rest(false, true)
		move(Vector2(200 * dir, 0), 0.2)
		move(Vector2(-150 * dir, 0), 0.1)
		ok(t.run() == dir and t.centre == Vector2(200, 1000), "the stick does not follow: coming back 150 of 200 still runs")
		move(Vector2(-50 * dir, 0), 0.05)
		ok(t.run() == 0.0, "back in the middle stops")
		move(Vector2(-30 * dir, 0), 0.05)
		ok(t.run() == -dir, "past it turns")
		t.up(0)
		ok(t.run() == 0.0, "lifting stops")
		t.down(0, t.centre + Vector2(50 * dir, 90), clock, false)
		ok(t.run() == dir, "landing beside the middle runs at once")
	rest(false, true)
	move(Vector2(3, -500), 0.4, 1.0)
	ok(t.run() == 0.0 and not t.held(), "going up the glass does nothing")
	move(Vector2(40, 0), 0.04)
	ok(t.run() == 1.0 and rise(0.3) > 150.0 and t.run() == 1.0, "the other thumb jumps on the run")


func fixed_one() -> void:
	for r: float in [0.0, 0.5, 1.0]:
		Save.data.settings.one_response = r
		var at_dial := "fixed at %d%% " % (r * 100.0)
		rest(true, true)
		var x0 := game.player.position.x
		move(Vector2.ZERO, 2.0, 1.0)
		ok(game.player.position.x == x0 and jumps == 0, at_dial + "a trembling thumb stands still")
		move(Vector2(t.tune(Thumb.DEAD) + 3.0, 0), 0.1)
		move(Vector2.ZERO, 0.4)
		var walk := game.player.vel.x
		move(Vector2(90, 0), 0.1)
		move(Vector2.ZERO, 0.4)
		ok(walk > 40.0 and walk < 240.0 and game.player.vel.x > 340.0, at_dial + "a small push walks (%.0f), a full one runs (%.0f)" % [walk, game.player.vel.x])
		var bad := 0
		for deg: float in [0.0, 15.0, 30.0]:
			for sp: float in [300.0, 1000.0, 2500.0]:
				rest(true, true)
				var dir := Vector2.from_angle(deg_to_rad(-deg))
				for i in 4:
					move(dir * 100.0, 100.0 / sp, 0.4)
					bad += 0 if t.run() > 0.9 else 1
					move(-dir * 200.0, 200.0 / sp, 0.4)
					bad += 0 if t.run() < -0.9 else 1
					move(dir * 100.0, 100.0 / sp, 0.4)
				bad += jumps
		ok(bad == 0, at_dial + "slanted pushes run both ways and never jump (%d wrong)" % bad)
		var missed := 0
		var pushed := 0.0
		var slowed := 0
		for way: float in [-1.0, 1.0]:
			for deg: float in [0.0, 18.0, -18.0]:
				for f: Array in [[60.0, 0.05], [120.0, 0.07], [200.0, 0.12]]:
					rest(true, true)
					x0 = game.player.position.x
					var by := Vector2(0, f[0] * way).rotated(deg_to_rad(deg))
					move(by, f[1], 0.4)
					missed += absi(jumps - 1)
					move(-by, 0.14, 0.4)
					missed += absi(jumps - 1)
					move(Vector2.ZERO, 0.3, 0.6)
					pushed = maxf(pushed, absf(game.player.position.x - x0))
					# The same flick in the middle of a run keeps running.
					rest(true, true)
					move(Vector2(85, 0), 0.08)
					move(Vector2.ZERO, 0.15, 0.4)
					var run := 1.0
					var n := maxi(1, roundi(f[1] * hz))
					for i in n:
						move(by / n, 1.0 / hz)
						run = minf(run, t.run())
					missed += absi(jumps - 1)
					slowed += 1 if run < 0.6 else 0
		ok(missed == 0, at_dial + "each flick is one jump, standing or running (%d wrong)" % missed)
		ok(pushed < 30.0, at_dial + "a crooked flick hardly pushes the blob sideways (%.0f)" % pushed)
		ok(slowed == 0, at_dial + "a flick does not break a run (%d did)" % slowed)
		rest(true, true)
		for i in 6:
			var by := Vector2(0, -100.0 if i % 2 == 0 else 100.0)
			move(by, 0.07, 0.4)
			move(-by, 0.14, 0.4)
			fly(1.1)
		ok(jumps == 6 and takeoffs == 6, at_dial + "up and down in turn, back to the middle each time, is six jumps (%d)" % takeoffs)
		hold_up(at_dial)
	Save.data.settings.one_response = 0.5
	rest(true, true)
	move(Vector2(0, -120).rotated(0.3), 0.07)
	fly(0.3)
	move(Vector2(-15, 0), 0.05)
	ok(t.run() == 0.0, "easing back after a crooked flick does not set off the wrong way")
	move(Vector2(-60, 0), 0.05)
	ok(t.run() < -0.6, "but crossing the middle runs")
	rest(true, true)
	move(Vector2(100, -100), 0.07)
	ok(jumps == 1 and t.run() > 0.9, "a diagonal flick jumps sideways")
	t.up(0)
	ok(t.run() == 0.0, "lifting stops")


## One thumb holding the fixed stick up: a jump at every landing, and never one in the air.
func hold_up(at_dial: String) -> void:
	for secs: float in [0.07, 0.5]:
		for x: float in [0.0, 90.0, -90.0]:
			rest(true, true)
			game.player.air_jumps = 1
			move(Vector2(x, -100), secs, 0.4)
			move(Vector2.ZERO, 5.0, 0.8)
			var n := takeoffs
			ok(n >= 4 and air == 0 and (x == 0.0 or t.run() * signf(x) > 0.9),
				at_dial + "held up %s for %.1f s: %d jumps, none in the air (%d)" % ["and sideways" if x != 0.0 else "straight", secs + 5.0, n, air])
			# However it comes back, it stops there.
			for back: float in [0.05, 0.12, 0.3]:
				rest(true, true)
				move(Vector2(x, -100), secs, 0.4)
				move(Vector2.ZERO, 1.7, 0.8)
				n = takeoffs
				jumps = 0
				move(Vector2(-x, 100), back, 0.4)
				var late := takeoffs - n
				move(Vector2.ZERO, 1.5, 0.8)
				if jumps > 0 or takeoffs - n - late > 0 or t.held_up():
					ok(false, at_dial + "coming back in %.2f s from %.0f still jumped (%d, %d)" % [back, x, jumps, takeoffs - n - late])
	rest(true, true)
	var ground := game.player.position.y
	move(Vector2(0, -100), 0.07)
	var high := ground - game.player.position.y + fly(0.9)
	while takeoffs < 2 and clock < 3.0:
		fly(1.0 / hz)
	var again := ground - game.player.position.y + fly(0.9)
	ok(absf(high - again) < 12.0, at_dial + "the repeats are full jumps too (%.0f, %.0f)" % [high, again])
	t.up(0)
	fly(1.2)
	var done := takeoffs
	fly(1.5)
	ok(takeoffs == done and game.player.floor_plat != null, at_dial + "lifting ends it")
	rest(true, true)
	move(Vector2(0, -t.tune(Thumb.UP) * 0.5), 0.5, 0.4)
	fly(1.0)
	ok(takeoffs == 0, at_dial + "a thumb resting a little high does not jump")
	rest(true)
	move(Vector2(0, -120), 0.07)
	fly(3.0)
	ok(takeoffs == 1, at_dial + "a stick that follows the thumb still jumps once per flick (%d)" % takeoffs)
