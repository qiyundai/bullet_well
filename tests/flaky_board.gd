extends "res://src/core/leaderboard.gd"
## Stands in for the score server. Runs keep their first score, as on the real one.

var problem := ""
var scores := {}
var calls: Array[String] = []


func endpoint() -> String:
	return "test" if Save.free_sunday() else ""


func _request(path: String, method: int, body := "") -> Dictionary:
	calls.append(path)
	var failure := problem
	await get_tree().process_frame
	if failure != "":
		return {"error": failure}
	if method == HTTPClient.METHOD_PUT:
		var id := path.get_file()
		var score: int = JSON.parse_string(body).score
		if scores.get(id, score) != score:
			return {"error": "already_used"}
		scores[id] = score
	var best: Variant = scores.values().max()
	return {"day": Save.well_day(), "board": "standard", "entries": [], "total": scores.size(),
		"personal": null if best == null else {"rank": 1, "score": best}}
