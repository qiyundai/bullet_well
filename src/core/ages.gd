extends Node
## Where a law requires it, asks the phone's store for the player's age range before Global scores and play counts.
## Only whether those two are allowed is kept, never the age, and nothing is sent anywhere.

signal changed

const YOUNGEST := 13

var needed := OS.has_feature("android") or OS.has_feature("ios")
var busy := false
var _store: Object
var _again := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## "yes" is kept between launches. "no" means the store reported a player under 13. Blank means no answer yet.
func online() -> bool:
	return not needed or Save.data.online == "yes"


func check() -> void:
	if not needed or busy:
		return
	busy = true
	if _store == null:
		if Engine.has_singleton("AgeCheck"):
			_store = Engine.get_singleton("AgeCheck")
		elif ClassDB.class_exists("AgeCheck"):
			_store = ClassDB.instantiate("AgeCheck")
		else:
			push_error("The age check is missing from this build")
	var answer := "later"
	if _store != null:
		_store.ask()
		answer = _store.take()
		# The store may be waiting for the player, so there is no time limit.
		while answer == "":
			await get_tree().process_frame
			answer = _store.take()
	busy = false
	_settle(answer)


## Tries again after a lost connection. Any other answer stands until the next launch.
func retry() -> void:
	if _again:
		check()


## from:N    the youngest age the player can be
## unknown   a law applies here but no age was given
## free      no law asks for a check
## unable    this phone or copy of the game can't check
## later     the connection or store failed for now
func _settle(answer: String) -> void:
	var before := online()
	_again = answer == "later"
	if answer.begins_with("from:"):
		Save.data.online = "yes" if int(answer.trim_prefix("from:")) >= YOUNGEST else "no"
	elif answer != "later" and Save.data.online != "no":
		Save.data.online = "yes" if answer in ["free", "unable"] else ""
	if Save.data.online == "no":
		Save.forget_online()
	Save.flush()
	if online() != before:
		changed.emit()
