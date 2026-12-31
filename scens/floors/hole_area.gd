extends Area2D

@onready var roomManager = get_node("/root/RoomManager")
@onready var animation_player = $AnimationPlayer
@onready var hole_area_2d = $HoleArea2D

# Slows the original (nearly instant) animation down so the drop is visible
const FALL_SPEED = 0.35
const DEPTH = 45
const MOVING_STATUE_EXTRA_DEPTH = 20

# After a fall or an undo the physics server still reports the old overlaps for a moment
const SYNC_FRAMES = 6

var inside_hole = null
var capturedBody = null
var fall_depth = 0.0
var sync_frames = 0

func _ready():
	add_to_group("holes")

func sync_with(blocks: Array):
	sync_frames = SYNC_FRAMES
	inside_hole = null
	for block in blocks:
		if block.is_fallen() and block.position.distance_to(position) < 5:
			inside_hole = block

func _process(_delta):
	if capturedBody:
		var progress = animation_player.current_animation_position / animation_player.current_animation_length
		capturedBody.visuals.drop = fall_depth * progress * progress

func _physics_process(_delta):
	if sync_frames > 0:
		sync_frames -= 1
		return
	var found_underground_block = false
	
	# By position: Godot 4.8 areas don't notice a still stone that changed its layer
	for body in get_tree().get_nodes_in_group(MovingBlock.GROUP):
		if body.is_fallen() and body.position.distance_to(position) < MovingBlock.HALF_TILE_SIZE:
			found_underground_block = true
			if inside_hole != body:
				inside_hole = body
			break
	
	if !found_underground_block and inside_hole != null and capturedBody == null:
		inside_hole = null
		try_capture_block()

func try_capture_block():
	if inside_hole != null or sync_frames > 0:
		return
		
	var bodies = get_overlapping_bodies()
	for body in bodies:
		if body is MovingBlock and not body.disable_silding and not body.is_fallen():
			start_fall_sequence(body)
			break

# The body stays in the map while it falls, so it keeps being sorted with its neighbours.
func start_fall_sequence(body):
	inside_hole = body
	capturedBody = body
	fall_depth = DEPTH + (MOVING_STATUE_EXTRA_DEPTH if body is MovingStatue else 0)
	body.block()
	body.disable_silding = true
	body.snap_to(position)
	body.shadowSprite.visible = false
	body.visuals.start_drop(get_front_edge())
	animation_player.play("fall", -1, FALL_SPEED)

# Where the falling stone disappears behind what is in front of the pit.
func get_front_edge() -> float:
	var front = position + Vector2(0, MovingBlock.TILE_SIZE)
	for hole in get_tree().get_nodes_in_group("holes"):
		if hole.get_parent() == get_parent() and hole.position.distance_to(front) < 5:
			if hole.inside_hole and hole.capturedBody == null:
				return hole.inside_hole.visuals.get_top()
			return 100000.0 # an open pit hides nothing
	return global_position.y + MovingBlock.HALF_TILE_SIZE

func _on_animation_player_animation_finished(anim_name):
	if anim_name == "fall" and capturedBody:
		capturedBody.visuals.finish_drop(fall_depth)
		capturedBody.disable_silding = false
		capturedBody.z_index = -1 if capturedBody is Statue else -2
		capturedBody.collision_layer = 2
		capturedBody.collision_mask = 2
		capturedBody.pure_collision_mask = 2
		capturedBody.area2d.collision_layer = 2
		capturedBody.area2d.collision_mask = 2
		sync_frames = SYNC_FRAMES
		roomManager.impact.emit(0.8)
	capturedBody = null

func _on_body_entered(_body):
	# Bodies can't be moved in the tree while the physics server reports collisions
	try_capture_block.call_deferred()
