extends Node
## Sound effects (pooled) and crossfading music.

const DIR := "res://assets/audio/"
const VARY := ["jump", "land", "shoot", "ricochet", "coin", "kill", "crumble", "crack", "spring"]

var _cache := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var _music: Array[AudioStreamPlayer] = []
var _current := ""
var _active := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "SFX"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		add_child(p)
		_music.append(p)
	apply_volumes()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if OS.has_feature("mobile"):
				AudioServer.set_bus_mute(0, true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if not get_tree().paused:
				AudioServer.set_bus_mute(0, false)


func apply_volumes() -> void:
	for pair: Array in [["Music", "music", 0.6], ["SFX", "sfx", 1.0]]:
		var v: float = float(Save.setting(pair[1])) * pair[2]
		var i := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)


func has(id: String) -> bool:
	return ResourceLoader.exists(DIR + id + ".wav")


func play(id: String, volume := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -1000)) < 35:
		return
	_last[id] = now
	if not _cache.has(id):
		_cache[id] = load(DIR + id + ".wav") if has(id) else null
	if _cache[id] == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _cache[id]
	p.volume_db = linear_to_db(volume)
	p.pitch_scale = randf_range(0.93, 1.08) if id in VARY else 1.0
	p.play()


func music(id: String) -> void:
	if id == _current:
		return
	_current = id
	var stream: AudioStreamOggVorbis = Art.keep(DIR + "music_%s.ogg" % id)
	stream.loop = true
	var old := _music[_active]
	_active = 1 - _active
	var now := _music[_active]
	now.stream = stream
	now.volume_db = -40.0
	now.play()
	var t := create_tween().set_parallel()
	t.tween_property(now, "volume_db", 0.0, 0.8)
	t.tween_property(old, "volume_db", -60.0, 1.2)
	t.chain().tween_callback(old.stop)
