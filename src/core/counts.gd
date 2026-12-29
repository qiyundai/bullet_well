extends Node
## Optional play counts for the Quiet Atlas console. Off until the player says yes.
## Only small tallies leave the device, such as one more endless run or one more score of 25 to 49.
## There is no player id, no exact score and no order of events, so nothing ties two tallies to one player.

const LOCAL_URL := "http://127.0.0.1:8788/v1/bullet-well"
const URL := "https://counts.quietatlas.io/v1/bullet-well"
const SCORES := [0, 10, 25, 50, 100, 200, 400]
const SECONDS := [0, 15, 30, 60, 120, 300]
const RETURNS := [1, 7, 30]      # days after the first counted one
const MOST := 50                 # of one kind waiting to be sent

var url := _endpoint()
var _sending := false


## Test builds never reach the real totals.
static func _endpoint() -> String:
	if "counts-local" in OS.get_cmdline_user_args() and OS.is_debug_build():
		return LOCAL_URL
	return "" if OS.is_debug_build() else URL


func enabled() -> bool:
	return Save.setting("share_counts") and url != "" and Ages.online()


## Either answer also settles the first-launch question. No keeps nothing back to send later.
func share(on: bool) -> void:
	Save.data.settings.share_counts = on
	Save.data.settings.share_asked = true
	Save.data.counts = {}
	Save.data.counted = {"first": 0, "last": 0}
	Save.flush()
	opened()


## The first time each day. Returning is counted by age, so it needs no player id.
func opened() -> void:
	if not enabled():
		return
	var day := Save.well_day()
	var c: Dictionary = Save.data.counted
	if int(c.last) < day:
		c.last = day
		add("open")
		if int(c.first) == 0:
			c.first = day
			add("new")
		elif day - int(c.first) in RETURNS:
			add("back:%d" % (day - int(c.first)))
		Save.flush()
	send()


func finished(game: Game, summary: Dictionary) -> void:
	if not enabled():
		return
	add("run:" + ("ranked" if game.ranked() else "endless" if game.challenge.is_empty() else "daily"))
	add("score:%d" % step(summary.score, SCORES))
	add("time:%d" % step(summary.time, SECONDS))
	add("biome:%d" % clampi(summary.biome, 0, DB.BIOMES.size() - 1))
	add("end:" + ending(game.cause()))
	add("controls:" + controls())
	Save.flush()
	send()


func add(key: String) -> void:
	if enabled():
		Save.data.counts[key] = mini(int(Save.data.counts.get(key, 0)) + 1, MOST)


static func step(value: float, steps: Array) -> int:
	return steps[steps.bsearch(floori(maxf(value, 0.0)), false) - 1]


static func ending(cause: String) -> String:
	if cause in ["bullet", "fall", "lava"]:
		return cause
	return "boss" if DB.BOSSES.has(cause) else "enemy"


static func controls() -> String:
	if Device.pc:
		return "pad" if Device.using_pad else "keys"
	var scheme := TouchControls.scheme()
	return scheme + ("-fixed" if TouchControls.fixed() and scheme != "buttons" else "")


static func platform() -> String:
	return OS.get_name().to_lower() + ("-demo" if Device.demo else "")


## Tallies stay in the profile until the service has them, so offline play counts later.
func send() -> void:
	if _sending or not enabled() or Save.data.counts.is_empty():
		return
	_sending = true
	var sent: Dictionary = Save.data.counts
	Save.data.counts = {}
	var http := HTTPRequest.new()
	http.timeout = 6.0
	http.max_redirects = 0
	http.body_size_limit = 1024
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(http)
	var body := JSON.stringify({"app": ProjectSettings.get_setting("application/config/version"), "os": platform(), "counts": sent})
	var keep := http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body) != OK
	if not keep:
		var response := []
		http.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void: response.append(code))
		var left := false
		while response.is_empty():
			left = left or http.get_http_client_status() in [HTTPClient.STATUS_REQUESTING, HTTPClient.STATUS_BODY]
			await get_tree().process_frame
		# Once they left without a reply the service may have them, and a lost tally beats a doubled one.
		keep = (response[0] == 0 and not left) or response[0] == 429 or response[0] >= 500
	http.queue_free()
	_sending = false
	if keep and enabled():
		for key: String in sent:
			Save.data.counts[key] = mini(int(Save.data.counts.get(key, 0)) + int(sent[key]), MOST)
	Save.flush()
