class_name Scores
extends RefCounted
## Top five scores and the sound setting, kept in the user's data folder.

const KEEP := 5

var path: String
var top: Array[int] = []
var sound := true


func _init(file := "user://skakac.cfg") -> void:
	path = file
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		for v: Variant in cfg.get_value("scores", "top", []):
			if v is int:
				top.append(v)
		sound = bool(cfg.get_value("options", "sound", true))
	_tidy()


## Returns the rank (1 to 5), or 0 if the score did not make the list.
func add(score: int) -> int:
	if score <= 0:
		return 0
	var rank := 1
	for s in top:
		if s >= score:
			rank += 1
	if rank > KEEP:
		return 0
	top.insert(rank - 1, score)
	_tidy()
	save()
	return rank


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("scores", "top", top)
	cfg.set_value("options", "sound", sound)
	if cfg.save(path) != OK:
		push_warning("Could not save scores")


func _tidy() -> void:
	top.sort()
	top.reverse()
	if top.size() > KEEP:
		top.resize(KEEP)
