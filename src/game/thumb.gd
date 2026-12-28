class_name Thumb extends RefCounted
## Reads the thumbs on the glass.
## Two thumbs work like keys: one leans left or right to run, the other taps to jump.
## One thumb drags the blob along: it slides to move, and a flick up or down jumps.
## Lengths are UI units (720 across the screen, so 10 is about a millimetre on a phone).
##
## A slide leaves `travel`, the distance the blob still owes the thumb, and the blob runs that off at up to its
## top speed. So a slow slide is a gentle walk and a fast one a full kick, which is what swings the gun.
##
## A lean is measured from the furthest point the thumb has reached, not from where it landed. So the thumb
## can wander anywhere and turning back always takes the same few millimetres.
##
## A fixed stick stays where it is drawn, and only where the thumb is beside its middle counts.
## With one thumb, holding it up jumps again at every landing.

## The player sets how quickly it responds. Each of these is [relaxed, balanced, zero lag].
const LEAN := [14.0, 8.0, 3.0]        # from rest, this far starts a run
const EASE := [16.0, 10.0, 4.0]       # back this far from the furthest point stops it...
const TURN := [18.0, 10.0, 3.0]       # ...and this much further runs the other way
const SNAP := [4000.0, 600.0, 0.0]    # units per second; coming back faster than this skips the stop and turns at once
const DELAY := [1.0, 0.6, 0.0]        # how long the blob takes to change speed, compared with keys
const CREEP := 30.0          # units per second; a thumb slowly relaxing has not let go

# Fixed stick.
const DEAD := [20.0, 12.0, 5.0]       # this far from the middle starts a run; back inside half of it stops
const PUSH := [80.0, 55.0, 20.0]      # one thumb: full speed from here, a walk closer in
const WALK := 0.25                    # and this slow right beside the middle
const UP := [60.0, 52.0, 40.0]        # one thumb: held this far above the middle keeps jumping, until back inside 0.6 of it...
const UP_SLOPE := [0.7, 0.45]         # ...and steeper than this to begin, flatter than that to end: a slanted push only runs
const NUDGE := 10.0          # a crooked flick from a standstill does not set off: only moving this far sideways does

# One thumb. The middle is the original feel; towards zero lag the blob stops sooner after the thumb does.
const REACH := [1.2, 1.7, 2.4]        # how far the blob goes for each unit the thumb slides
const OWED := [220.0, 170.0, 30.0]    # a thumb outruns the blob, so forget anything beyond this
const SETTLE := [0.09, 0.07, 0.02]    # seconds; full speed until this close to the goal, then ease in
const BACK := [8.0, 6.0, 6.0]         # sliding back this far drops what is left and turns at once
const STILL := [0.0, 0.0, 6.0]        # too short a way to set off for: without it, a tremble would shake a blob with no lag
const SLIDE_DELAY := [1.3, 1.0, 0.0]  # as DELAY
const STEEP := 2.5           # movement steeper than this is a flick or the thumb coming back, not a slide
const STEEP_FLICK := 1.5     # and once it is a flick, only a clear slant counts

# Both directions jump, so the thumb never has to be brought back for the next one.
const FLICK := [30.0, 22.0, 15.0]     # this far up or down...
const FLICK_TIME := 0.075             # ...within this time is a flick
const FULL := [54.0, 46.0, 34.0]      # at least this long is a full jump, shorter is a hop
const SLOPE := 0.8           # thumbs swing in an arc, so a slanted lean is not a flick
const REARM := 9.0           # turning back this far readies the next flick
const REST := 0.06           # so does holding still this long
const RETURN := 0.25         # straight after a flick, the opposite one is just the thumb coming back...
const RISE := 0.6            # ...and so it is while that jump still climbs, but not on a later bounce

var one := false
var fixed := false
var centre := Vector2.ZERO    # middle of the fixed stick
var travel := 0.0            # one thumb: how far the blob still has to go
var fingers := {}            # running thumb: index -> state
var taps := {}               # jumping thumb: index -> position
var flicked := 0.0           # way of the last jump flick, for the picture
var flicked_at := -9.0

var _run := 0.0
var _back := 0.0
var _held := false           # one thumb: stands in for a jump button that is down
var _let_go := false         # a flick while falling drops a glide


func _init(one_thumb := false, fixed_stick := false) -> void:
	one = one_thumb
	fixed = fixed_stick


func clear() -> void:
	fingers.clear()
	taps.clear()
	travel = 0.0
	_back = 0.0
	_run = 0.0
	_held = false


## Returns true when this touch is a jump.
func down(i: int, at: Vector2, now: float, jumps: bool) -> bool:
	up(i)
	if jumps and not one:
		taps[i] = at
		return true
	fingers[i] = {"at": at, "when": now, "dir": 0.0, "far": at.x, "lo": at.x - tune(LEAN), "hi": at.x + tune(LEAN),
		"slid": 0.0, "log": [[now, at, 0.0]], "way": 0.0, "from": at.y, "end": at.y, "moved": now, "hop": false, "jumped": 0.0, "jumped_at": -9.0, "pin": INF, "up": false}
	if fixed:
		_stick(fingers[i], Vector2.ZERO)
		_push_up(fingers[i])
	return false


func up(i: int) -> void:
	fingers.erase(i)
	taps.erase(i)


## Returns true when this movement is a jump.
func drag(i: int, at: Vector2, now: float, p: Player = null) -> bool:
	if taps.has(i):
		taps[i] = at
	if not fingers.has(i):
		return false
	var f: Dictionary = fingers[i]
	var d: Vector2 = at - f.at
	var gap := maxf(now - float(f.when), 0.001)
	f.at = at
	f.when = now
	if fixed:
		_stick(f, d)
		_push_up(f)
	elif not one:
		_lean(f, d.x, gap)
	if not one:
		return false
	# Tiny movements always count, or a trembling thumb would slowly drift.
	if not fixed and (d.length() < 3.0 or absf(d.y) < absf(d.x) * (STEEP if f.way == 0.0 else STEEP_FLICK)):
		f.slid += d.x * tune(REACH)
		_slide(d.x * tune(REACH))
	return _flick(f, d, now, p)


## Once per simulated step.
func tick(p: Player, dt: float, now: float) -> void:
	if not one:
		return
	for f: Dictionary in fingers.values():
		if f.way != 0.0 and now - float(f.moved) > REST:
			_settle(f, now)
	if fingers.is_empty() and p.vel.y >= 0.0:
		_held = false
	if held_up() and p.floor_plat != null:
		p.press_jump()
		_held = true
		var f: Dictionary = fingers.values().back()
		f.jumped = -1.0
		f.jumped_at = now
	_let_go = _let_go and p.floor_plat == null and p.vel.y > 0.0
	travel = move_toward(travel, 0.0, maxf(0.0, p.vel.x * signf(travel)) * dt)
	_run = 0.0 if absf(travel) < tune(STILL) else clampf(travel / (tune(SETTLE) * p.top_speed()), -1.0, 1.0)


## Run input, -1 to 1. Unless the thumb slides, the newest finger that runs wins.
func run() -> float:
	if one and not fixed:
		return _run
	return 0.0 if fingers.is_empty() else fingers.values().back().dir


## The fixed stick of one thumb is pushed up.
func held_up() -> bool:
	return one and fixed and not fingers.is_empty() and fingers.values().back().up


func held() -> bool:
	return _held and not _let_go if one else not taps.is_empty()


static func response_key(one_thumb: bool) -> String:
	return "one_response" if one_thumb else "thumb_response"


## How long the blob takes to change speed, compared with keys.
func delay() -> float:
	return tune(SLIDE_DELAY if one and not fixed else DELAY)


func tune(v: Array) -> float:
	var r: float = Save.setting(response_key(one)) * 2.0
	return lerpf(v[0], v[1], r) if r < 1.0 else lerpf(v[1], v[2], r - 1.0)


## Two thumbs run at full speed or not at all, like keys. One thumb can also walk.
func _stick(f: Dictionary, d: Vector2) -> void:
	var x: float = f.at.x - centre.x
	if one and f.way != 0.0 and absf(d.y) >= absf(d.x) * STEEP_FLICK or \
			one and f.dir == 0.0 and d.length() >= 3.0 and absf(d.y) >= absf(d.x) * STEEP:
		f.pin = f.at.x
		return
	var dead := tune(DEAD)
	if is_finite(f.pin):
		var by: float = f.at.x - f.pin
		if absf(by) < NUDGE:
			return
		# Coming back from where the flick drifted to is not a push to that side either.
		if f.dir == 0.0 and by * x < 0.0 and absf(x) > dead:
			f.pin = f.at.x - signf(by) * NUDGE * 0.99
			return
		f.pin = INF
	if absf(x) < dead * (0.5 if x * f.dir > 0.0 else 1.0):
		f.dir = 0.0
	else:
		f.dir = signf(x) * (clampf(remap(absf(x), dead, tune(PUSH), WALK, 1.0), WALK, 1.0) if one else 1.0)


func _push_up(f: Dictionary) -> void:
	var by: Vector2 = f.at - centre
	f.up = -by.y >= tune(UP) * (0.6 if f.up else 1.0) and -by.y >= absf(by.x) * UP_SLOPE[1 if f.up else 0]


func _slide(dx: float) -> void:
	dx += _back
	_back = 0.0
	if dx * travel < 0.0 and absf(travel) > tune(BACK):
		# A resting thumb trembles: only a real turn cancels the rest of the trip.
		if absf(dx) < tune(BACK):
			_back = dx
			return
		travel = 0.0
	travel = clampf(travel + dx, -tune(OWED), tune(OWED))


func _lean(f: Dictionary, dx: float, gap: float) -> void:
	# A resting thumb sends nothing, so a long gap says nothing about speed.
	var back: float = -dx * f.dir / minf(gap, 0.017)
	var x: float = f.at.x
	if f.dir != 0.0:
		if (x - f.far) * f.dir > 0.0:
			f.far = x
		f.far = move_toward(f.far, x, CREEP * minf(gap, 0.1))
		var stop: float = f.far - f.dir * tune(EASE)
		if (x - stop) * f.dir >= 0.0:
			return
		if back > tune(SNAP):
			f.dir = -f.dir
			f.far = x
			return
		var again: float = stop + f.dir * tune(LEAN)
		var turn: float = stop - f.dir * tune(TURN)
		f.lo = minf(again, turn)
		f.hi = maxf(again, turn)
		f.dir = 0.0
	else:
		# Nor is a resting thumb that slowly wanders setting off.
		var shift := move_toward(0.0, x - (f.lo + f.hi) * 0.5, CREEP * minf(gap, 0.1))
		f.lo += shift
		f.hi += shift
	# A quick turn can stop and set off again within one event.
	if x < f.lo or x > f.hi:
		f.dir = -1.0 if x < f.lo else 1.0
		f.far = x
	else:
		# Easing back too far must not make setting off again any longer.
		f.lo = maxf(f.lo, x - tune(TURN))
		f.hi = minf(f.hi, x + tune(TURN))


func _flick(f: Dictionary, d: Vector2, now: float, p: Player) -> bool:
	var at: Vector2 = f.at
	var log: Array = f.log
	# A resting thumb sends nothing, so note where it was just before it set off.
	if now - float(log[-1][0]) > 0.02:
		log.append([now - 0.008, at - d, log[-1][2]])
	log.append([now, at, f.slid])
	while log.size() > 2 and now - float(log[0][0]) > FLICK_TIME:
		log.pop_front()
	if f.way != 0.0:
		if (at.y - f.end) * f.way > 0.0:
			if (at.y - f.end) * f.way > 1.0:
				f.moved = now
			f.end = at.y
		if absf(f.end - f.from) >= tune(FULL):
			f.hop = false          # long enough: keep the jump held
		if (f.end - at.y) * f.way > REARM:
			_settle(f, now)
		return false
	# The longest stretch inside the window, wherever in it the thumb turned.
	var from := at
	var slid: float = f.slid
	for e: Array in log:
		if now - float(e[0]) <= FLICK_TIME and absf(at.y - e[1].y) > absf(at.y - from.y):
			from = e[1]
			slid = e[2]
	var far := absf(at.y - from.y)
	if far < tune(FLICK) or far < absf(at.x - from.x) * SLOPE:
		return false
	# Letting a pushed-up stick back to its middle is not a flick down: that has to come out below.
	if fixed and at.y > from.y and from.y < centre.y - tune(DEAD) and at.y < centre.y + tune(FLICK):
		return false
	# What the first moments of a straight flick pushed sideways was not meant.
	if far > absf(at.x - from.x) * STEEP:
		travel -= f.slid - slid
	f.way = signf(at.y - from.y)
	f.from = from.y
	f.end = at.y
	f.moved = now
	var climbing := p != null and p.floor_plat == null and p.vel.y < 0.0
	if f.way == -f.jumped and now - float(f.jumped_at) < (RISE if climbing else RETURN):
		return false
	# Nor is the rest of a slow push up a second jump.
	if f.up and f.way < 0.0 and now - float(f.jumped_at) < RETURN:
		return false
	f.hop = far < tune(FULL)
	f.jumped = f.way
	f.jumped_at = now
	flicked = f.way
	flicked_at = now
	_held = true
	_let_go = p != null and p.floor_plat == null and p.vel.y > 0.0
	return true


## The flick is over. A short one lets go of the jump early.
func _settle(f: Dictionary, now: float) -> void:
	if f.hop and not f.up:
		_held = false
	f.hop = false
	f.way = 0.0
	f.log = [[now, f.at, f.slid]]
	# A run carried through a flick goes by where the thumb ended up.
	if fixed and f.dir != 0.0:
		f.pin = INF
		_stick(f, Vector2.ZERO)
