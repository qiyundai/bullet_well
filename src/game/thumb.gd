class_name Thumb extends RefCounted
## Two thumbs on glass that work like keys: one leans left or right to run, the other taps to jump.
## Lengths are UI units (720 across the screen, so 10 is about a millimetre on a phone).
##
## A lean is measured from the furthest point the thumb has reached, not from where it landed. So the thumb
## can wander anywhere and turning back always takes the same few millimetres. Height never matters.

## The player sets how quickly it responds. Each of these is [relaxed, balanced, zero lag].
const LEAN := [14.0, 8.0, 3.0]        # from rest, this far starts a run
const EASE := [16.0, 10.0, 4.0]       # back this far from the furthest point stops it...
const TURN := [18.0, 10.0, 3.0]       # ...and this much further runs the other way
const SNAP := [4000.0, 600.0, 0.0]    # units per second; coming back faster than this skips the stop and turns at once
const DELAY := [1.0, 0.6, 0.0]        # how long the blob takes to change speed, compared with keys
const CREEP := 30.0          # units per second; a thumb slowly relaxing has not let go

var fingers := {}            # running side: index -> {at, when, dir, far, lo, hi}
var taps := {}               # jumping side: index -> position


func clear() -> void:
	fingers.clear()
	taps.clear()


## Returns true when this touch is a jump.
func down(i: int, at: Vector2, now: float, jumps: bool) -> bool:
	up(i)
	if jumps:
		taps[i] = at
		return true
	fingers[i] = {"at": at, "when": now, "dir": 0.0, "far": at.x, "lo": at.x - tune(LEAN), "hi": at.x + tune(LEAN)}
	return false


func up(i: int) -> void:
	fingers.erase(i)
	taps.erase(i)


func drag(i: int, at: Vector2, now: float) -> void:
	if taps.has(i):
		taps[i] = at
	if not fingers.has(i):
		return
	var f: Dictionary = fingers[i]
	# A resting thumb sends nothing, so a long gap says nothing about speed.
	var gap := maxf(now - float(f.when), 0.001)
	var back: float = (f.at.x - at.x) * f.dir / minf(gap, 0.017)
	f.at = at
	f.when = now
	if f.dir != 0.0:
		if (at.x - f.far) * f.dir > 0.0:
			f.far = at.x
		f.far = move_toward(f.far, at.x, CREEP * minf(gap, 0.1))
		var stop: float = f.far - f.dir * tune(EASE)
		if (at.x - stop) * f.dir >= 0.0:
			return
		if back > tune(SNAP):
			f.dir = -f.dir
			f.far = at.x
			return
		var again: float = stop + f.dir * tune(LEAN)
		var turn: float = stop - f.dir * tune(TURN)
		f.lo = minf(again, turn)
		f.hi = maxf(again, turn)
		f.dir = 0.0
	else:
		# Nor is a resting thumb that slowly wanders setting off.
		var shift := move_toward(0.0, at.x - (f.lo + f.hi) * 0.5, CREEP * minf(gap, 0.1))
		f.lo += shift
		f.hi += shift
	# A quick turn can stop and set off again within one event.
	if at.x < f.lo or at.x > f.hi:
		f.dir = -1.0 if at.x < f.lo else 1.0
		f.far = at.x
	else:
		# Easing back too far must not make setting off again any longer.
		f.lo = maxf(f.lo, at.x - tune(TURN))
		f.hi = minf(f.hi, at.x + tune(TURN))


## Run input: -1, 0 or 1. The newest finger wins.
func run() -> float:
	return 0.0 if fingers.is_empty() else fingers.values().back().dir


func held() -> bool:
	return not taps.is_empty()


static func tune(v: Array) -> float:
	var r: float = Save.setting("thumb_response") * 2.0
	return lerpf(v[0], v[1], r) if r < 1.0 else lerpf(v[1], v[2], r - 1.0)
