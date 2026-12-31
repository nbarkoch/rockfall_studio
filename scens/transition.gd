extends CanvasLayer

# Autoload. A sheet of light that covers the screen while one scene is replaced by another.

const COVER_TIME = 0.25
const REVEAL_TIME = 0.4

var sheet = ColorRect.new()

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS # the score window pauses the game
	layer = 100
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.hide()
	add_child(sheet)

# While it shows, the sheet also swallows every touch.
func cover(color: Color):
	sheet.color = Color(color, 0.0)
	sheet.show()
	await _fade(1.0, COVER_TIME)

func open(scene_path: String):
	# Loaded on another thread, so the screen never freezes
	ResourceLoader.load_threaded_request(scene_path)
	while ResourceLoader.load_threaded_get_status(scene_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(scene_path))
	await get_tree().scene_changed
	for i in 2:
		await get_tree().process_frame
	await _fade(0.0, REVEAL_TIME)
	sheet.hide()

func _fade(alpha: float, time: float):
	var tween = create_tween()
	tween.tween_property(sheet, "color:a", alpha, time)
	await tween.finished
