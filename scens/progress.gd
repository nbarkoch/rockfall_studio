class_name Progress

# What the player has reached, kept between launches: the fewest steps per level file.

const PATH = "user://progress.json"

static var data = _read()

static func _read() -> Dictionary:
	var saved = null
	if FileAccess.file_exists(PATH):
		saved = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return saved if saved is Dictionary else {"steps": {}, "sound": true}

static func _write():
	FileAccess.open(PATH, FileAccess.WRITE).store_string(JSON.stringify(data))

static func save_steps(level: Dictionary, steps: int):
	var file = level["file"]
	data["steps"][file] = min(steps, data["steps"].get(file, steps))
	_write()

static func is_solved(level: Dictionary) -> bool:
	return data["steps"].has(level["file"])

# 3 for the shortest way, 2 up to maxSteps, 1 for any solution, 0 when not solved yet.
static func get_stars(level: Dictionary) -> int:
	if not is_solved(level):
		return 0
	var steps = data["steps"][level["file"]]
	if steps <= level["minSteps"]:
		return 3
	return 2 if steps <= level["maxSteps"] else 1

# The first level not solved yet is the last one that is open.
static func get_open_level(levels: Array) -> int:
	for i in levels.size():
		if not is_solved(levels[i]):
			return i + 1
	return levels.size()

static func set_sound(on: bool):
	data["sound"] = on
	_write()
	apply_sound()

static func apply_sound():
	AudioServer.set_bus_mute(0, not data["sound"])
