extends Area2D

@onready var roomManager = get_node("/root/RoomManager")
@onready var animation_player = $AnimationPlayer
@onready var block_handler = $BlockHandler
@onready var hole_area_2d = $HoleArea2D

# Slows the original (nearly instant) animation down so the drop is visible
const FALL_SPEED = 0.35
const DEPTH = 45
const MOVING_STATUE_EXTRA_DEPTH = 20

var inside_hole = null
var capturedBody = null
var tempMapHanlder = null
var sync_frames = 0

func _ready():
	add_to_group("holes")

# After an undo: the physics server still reports the old overlaps for a moment.
func sync_with(blocks: Array):
	sync_frames = 6
	inside_hole = null
	for block in blocks:
		if block.is_fallen() and block.position.distance_to(position) < 5:
			inside_hole = block

func _physics_process(_delta):
	if sync_frames > 0:
		sync_frames -= 1
		return
	var found_underground_block = false
	
	for body in hole_area_2d.get_overlapping_bodies():
		if body is MovingBlock and body.collision_layer == 2:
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
		if body is MovingBlock and not body.disable_silding:
			var player_map = body.get_parent()
			if player_map is TileMap:    
				start_fall_sequence(body, player_map)
				break

func start_fall_sequence(body, player_map):
	inside_hole = body
	tempMapHanlder = player_map
	body.block()
	body.disable_silding = true
	body.visuals.absorb_jump(body.position - position)
	tempMapHanlder.remove_child(body)
	block_handler.add_child(body)
	body.place(Vector2.ZERO)
	body.shadowSprite.visible = false
	capturedBody = body
	animation_player.play("fall", -1, FALL_SPEED)

func _on_animation_player_animation_finished(anim_name):
	if anim_name == "fall" and capturedBody and tempMapHanlder:
		block_handler.remove_child(capturedBody)
		tempMapHanlder.add_child(capturedBody)
		capturedBody.place(position)
		capturedBody.disable_silding = false
		capturedBody.z_index = -2
		capturedBody.visuals.sink(DEPTH)
		capturedBody.collision_layer = 2
		capturedBody.collision_mask = 2
		capturedBody.area2d.collision_layer = 2
		capturedBody.area2d.collision_mask = 2
		if capturedBody is MovingStatue:
			capturedBody.visuals.sink(MOVING_STATUE_EXTRA_DEPTH)
			capturedBody.visuals.absorb_jump(Vector2(0, -MOVING_STATUE_EXTRA_DEPTH))
		if capturedBody is Statue:
			capturedBody.z_index = -1
		if capturedBody is MovingBlock:
			capturedBody.pure_collision_mask = 2
		roomManager.impact.emit(0.8)
	capturedBody = null
	tempMapHanlder = null

func _on_body_entered(_body):
	# Bodies can't be moved in the tree while the physics server reports collisions
	try_capture_block.call_deferred()
