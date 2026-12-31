extends Node2D


const DragIndicator = preload("res://scens/ui/drag_indicator.gd")
const SoftShadows = preload("res://scens/effects/soft_shadows.gd")
const FinishShow = preload("res://scens/effects/finish_show.gd")

# All in screen units; the screen is 400 units wide on every device
const SWIPE_LENGTH = 24.0
const SPEED_PER_SWIPE_SPEED = 3.85
# Physics frames everything must stand still before the board counts as settled
const STILL_FRAMES = 2
# After an undo, the time the physics server needs to catch up with the old board
const UNDO_FRAMES = 8
const STUCK_FRAMES = 80

@onready var player: Player = null
signal on_level_changed(level_num: int)
signal impact(strength: float)

var tileMap: TileMap = null
var current_level_num = 1
var current_num_steps = 0
var level_finished = false

var dragging = false
var drag_start: Vector2
var drag_start_time = 0
var queued_direction = Vector2.ZERO
var queued_speed = 0.0
var indicator = null
var shadows = null
var finish_show = null

var history = [] # the board before every step, for undo
var undo_requested = false
var still_frames = 0
var stuck = false # no swipe can move the player any more

func _ready():
	load_levles_config()
	shadows = SoftShadows.new()
	add_child(shadows)
	indicator = DragIndicator.new()
	add_child(indicator)

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		cancel_drag()

# Touches arrive here as mouse events (first finger only). Being "unhandled", the ones
# that land on buttons never get here.
func _unhandled_input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			start_drag(event.position)
		elif event.canceled:
			cancel_drag()
		else:
			finish_drag(event.position)
	elif event is InputEventMouseMotion and dragging:
		update_drag(event.position)

func start_drag(screen_position: Vector2):
	if level_finished or not is_instance_valid(player):
		return
	dragging = true
	drag_start = screen_position
	drag_start_time = Time.get_ticks_msec()
	update_drag(screen_position)

func update_drag(screen_position: Vector2):
	indicator.show()
	_update_preview(get_swipe_direction(screen_position - drag_start))

func _update_preview(direction: Vector2):
	var ready_to_move = direction != Vector2.ZERO and not is_anything_moving()
	player.visuals.strain = direction if ready_to_move else Vector2.ZERO
	indicator.show_direction(direction, player.position,
		ready_to_move and not player.is_movable(direction))

func finish_drag(screen_position: Vector2):
	if not dragging:
		return
	cancel_drag()
	var swipe = screen_position - drag_start
	var direction = get_swipe_direction(swipe)
	if direction != Vector2.ZERO:
		var duration = max((Time.get_ticks_msec() - drag_start_time) / 1000.0, 0.1)
		# Kept until everything stands still, so a swipe made too early isn't lost
		queued_direction = direction
		queued_speed = swipe.length() / duration * SPEED_PER_SWIPE_SPEED

func cancel_drag():
	dragging = false
	if indicator:
		indicator.hide()
	if is_instance_valid(player) and player.visuals:
		player.visuals.strain = Vector2.ZERO

# The dominant axis wins: a thumb never draws a perfectly straight line.
func get_swipe_direction(swipe: Vector2) -> Vector2:
	if swipe.length() < SWIPE_LENGTH:
		return Vector2.ZERO
	if abs(swipe.x) >= abs(swipe.y):
		return Vector2.RIGHT if swipe.x > 0 else Vector2.LEFT
	return Vector2.DOWN if swipe.y > 0 else Vector2.UP

func is_anything_moving() -> bool:
	for block in get_tree().get_nodes_in_group(MovingBlock.GROUP):
		if block.is_busy() and not block.is_queued_for_deletion():
			return true
	return false

func _physics_process(_delta):
	if not is_instance_valid(player) or level_finished:
		return
	if dragging:
		_update_preview(indicator.direction)
	if is_anything_moving():
		still_frames = 0
		return
	still_frames += 1
	if still_frames < STILL_FRAMES:
		return
	if undo_requested:
		undo_requested = false
		queued_direction = Vector2.ZERO
		if can_undo():
			load_board(history.pop_back())
			current_num_steps -= 1
			stuck = false
			still_frames = -UNDO_FRAMES
	elif queued_direction != Vector2.ZERO:
		var direction = queued_direction
		queued_direction = Vector2.ZERO
		var board = save_board()
		if player.move(direction, queued_speed):
			history.append(board)
			add_step()
			stuck = false
			still_frames = 0
		else:
			player.visuals.refuse(direction)
	elif still_frames == STUCK_FRAMES:
		stuck = is_player_stuck()

func is_player_stuck() -> bool:
	for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if player.is_movable(direction):
			return false
	return true

func can_undo() -> bool:
	return not history.is_empty() and not level_finished

# Takes back the last step, as soon as everything stands still.
func undo():
	if can_undo():
		undo_requested = true
		cancel_drag()

func save_board() -> Dictionary:
	var board = {}
	for block in get_tree().get_nodes_in_group(MovingBlock.GROUP):
		if tileMap.is_ancestor_of(block):
			board[block] = block.save_state()
	return board

func load_board(board: Dictionary):
	for block in board:
		block.load_state(board[block])
	for hole in get_tree().get_nodes_in_group("holes"):
		if tileMap.is_ancestor_of(hole):
			hole.sync_with(board.keys())

func set_player(player: Player):
	self.player = player

func set_tileMap(tileMap: TileMap):
	self.tileMap = tileMap

func get_player_position():
	if player != null:
		return player.position
	return Vector2.ZERO
	
func add_step():
	current_num_steps += 1
	
func set_player_position(position: Vector2):
	player.place(position)
	player.show()

var dialog_layer: DialogLayer = null
const MAX_SCORE = 10
func finish_level():
	if level_finished:
		return
	level_finished = true
	Progress.save_steps(get_level_data(), current_num_steps)
	queued_direction = Vector2.ZERO
	cancel_drag()
	finish_show = FinishShow.new()
	add_child(finish_show)
	finish_show.finished.connect(show_finish_dialog)
	finish_show.start(tileMap, player, current_num_steps <= levels_data[current_level_num - 1]["minSteps"])

func show_finish_dialog():
	var min_steps = levels_data[current_level_num - 1]["minSteps"]
	var max_steps = min_steps * 4
	
	var score = int(MAX_SCORE - (((current_num_steps - min_steps) * MAX_SCORE)/(max_steps - min_steps)))
	score = clamp(score, 1, MAX_SCORE)
	get_tree().paused = true
	var dialog_layer_scene = load("res://scens/ui/dialog_layer.tscn")
	dialog_layer = dialog_layer_scene.instantiate()
	var title = ""
	if score >= 1 and score <= 3:
		title = "Could Be Better!"
	elif score >= 4 and score <= 7:
		title = "Good Job!"
	elif score >= 8 and score <= 10:
		title = "Congrats!"
	# Set the dialog content
	dialog_layer.content = """
	%s
	Score: %d
	Steps: %d
	""" % [title, score, current_num_steps]
	add_child(dialog_layer)  
	dialog_layer.enter()


func get_level_path(level_num: int) -> String:
	return "res://scens/levels/%s.tscn" % levels_data[level_num - 1]["file"]

func get_level_data() -> Dictionary:
	return levels_data[current_level_num - 1]

func load_level(level_num: int):
	current_level_num = level_num
	current_num_steps = 0
	level_finished = false
	queued_direction = Vector2.ZERO
	history.clear()
	undo_requested = false
	still_frames = 0
	stuck = false
	cancel_drag()
	var level_path = get_level_path(current_level_num)
	var tilemap_scene = load(level_path)
	var tilemap_instance: TileMap = tilemap_scene.instantiate()
	tilemap_instance.z_index = 0
	tilemap_instance.y_sort_enabled = true
	tilemap_instance.z_as_relative = true
	add_child(tilemap_instance)  
	set_tileMap((tilemap_instance))
	move_child(shadows, -1) # drawn over the floor of the new level
	shadows.set_map(tilemap_instance)
	if is_instance_valid(finish_show):
		finish_show.queue_free()
	finish_show = null
	
	var player_scene = load("res://scens/player_stuff/character.tscn")
	var player = player_scene.instantiate()
	player.z_index = 1
	player.y_sort_enabled = true
	player.z_as_relative = true
	tilemap_instance.add_child(player)
	player.hide() # until the starting point floor places it
	set_player(player)
	emit_signal("on_level_changed", level_num)


# Back to the home screen: nothing of the level may stay behind.
func leave_level():
	cancel_drag()
	level_finished = true
	history.clear()
	shadows.set_map(null)
	remove_child(tileMap)
	tileMap.queue_free()
	if is_instance_valid(finish_show):
		finish_show.queue_free()
	if dialog_layer != null:
		dialog_layer.queue_free()
		dialog_layer = null
	get_tree().paused = false

func to_next_level():
	# After the last level, start over
	change_level(current_level_num % levels_data.size() + 1)

func retry_level():
	change_level(current_level_num)

func change_level(level_num: int):
	if dialog_layer != null:
		if dialog_layer.leaving:
			return # a second tap while the dialog closes must not skip a level
		dialog_layer.exit()
	# Out of the tree at once: stones of the old board would push the new ones off their tiles
	remove_child(tileMap)
	tileMap.queue_free()
	load_level(level_num)
	
func dialogAnimationExitFinished():
	get_tree().paused = false
	dialog_layer.queue_free()
	dialog_layer = null

var levels_data = null
func load_levles_config():
	var file = "res://scens/levels/levels.json"
	var json_as_text = FileAccess.get_file_as_string(file)
	var json_as_dict = JSON.parse_string(json_as_text)
	if json_as_dict:
		levels_data = json_as_dict
