extends Node

signal sent(standings: Dictionary)
signal _finished

const LOCAL_URL := "http://127.0.0.1:8787/v1"
const PREVIEW_URL := "https://bullet-well-daily-preview.pianoquin4126.workers.dev/v1"
const SUNDAY_URL := "https://bullet-well-sunday.pianoquin4126.workers.dev/v1"
const TRY_LATER := ["offline", "rate_limited"]

var _sending := false


func endpoint() -> String:
	if OS.is_debug_build():
		var args := OS.get_cmdline_user_args()
		if "leaderboard-local" in args:
			return LOCAL_URL
		if "leaderboard-preview" in args:
			return PREVIEW_URL if OS.get_environment("BULLET_WELL_PREVIEW_KEY").length() == 64 else ""
	return SUNDAY_URL if Save.free_sunday() else ""


func enabled() -> bool:
	return Iap.daily_available() and not endpoint().is_empty() and Ages.online()


func board(wide: bool) -> String:
	return ("demo-" if Device.demo else "") + ("wide" if wide else "standard")


func standings(wide: bool) -> Dictionary:
	return await _request("/boards/" + board(wide), HTTPClient.METHOD_GET)


func enter(wide: bool) -> Dictionary:
	return await _request("/boards/" + board(wide) + "/runs", HTTPClient.METHOD_POST)


## Remembers a finished score until the server answers for it. The caller saves the profile.
func keep(run_id: String, score: int) -> void:
	Save.data.unsent.append({"run_id": run_id, "score": score})


func submit(run_id: String, score: int) -> Dictionary:
	var result := {"error": "expired"}
	if enabled():
		result = await _request("/runs/" + run_id, HTTPClient.METHOD_PUT, JSON.stringify({"score": score}))
	if not result.get("error") in TRY_LATER:
		Save.data.unsent = Save.data.unsent.filter(func(r: Dictionary) -> bool: return r.run_id != run_id)
		Save.flush()
	return result


## Sends scores left over from a lost connection. Repeats are safe: the server keeps one score per run.
func send_unsent() -> Dictionary:
	if _sending:
		await _finished
		return {}
	_sending = true
	var result := {}
	for run: Dictionary in Save.data.unsent.duplicate():
		result = await submit(run.run_id, int(run.score))
		if result.get("error") in TRY_LATER:
			break
		if result.get("personal") is Dictionary:
			sent.emit(result)
	_sending = false
	_finished.emit()
	return result


func _request(path: String, method: int, body := "") -> Dictionary:
	if not enabled():
		return {"error": "disabled"}
	var guest: String = Save.data.preview_guest
	if guest.length() != 64 or not guest.is_valid_hex_number(false) or guest != guest.to_lower():
		Save.data.preview_guest = Crypto.new().generate_random_bytes(32).hex_encode()
		Save.flush()
	var http := HTTPRequest.new()
	http.timeout = 6.0
	http.max_redirects = 0
	http.body_size_limit = 16384
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(http)
	var headers := PackedStringArray(["Authorization: Bearer " + Save.data.preview_guest, "Content-Type: application/json"])
	var url := endpoint()
	if url == PREVIEW_URL:
		headers.append("X-Preview-Key: " + OS.get_environment("BULLET_WELL_PREVIEW_KEY"))
	if http.request(url + path, headers, method, body) != OK:
		http.queue_free()
		return {"error": "offline"}
	var response: Array = await http.request_completed
	http.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] >= 500:
		return {"error": "offline"}
	var bytes: PackedByteArray = response[3]
	var data: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if data is Dictionary and data.has("error"):
		return data
	if response[1] in [200, 201] and data is Dictionary and data.has_all(["day", "board"]):
		if method == HTTPClient.METHOD_POST and data.get("run_id") is String:
			return data
		if data.get("entries") is Array and data.has_all(["personal", "total"]):
			return data
	return {"error": "offline"}
