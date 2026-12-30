extends CharacterBody2D

class_name MovingBlock

# The faster the swipe, the faster the slide. MAX_SPEED must stay low enough that one
# physics tick can never jump over a hole or a redirection arrow. That is why the
# project runs 240 physics ticks per second: lowering that means lowering MAX_SPEED.
const MIN_SPEED = 1300.0
const MAX_SPEED = 8800.0
# A very short build-up gives weight without making anyone wait
const START_SPEED_RATIO = 0.5
const BUILD_UP_TIME = 0.05
const FULL_IMPACT_SPEED = 2200.0
const TILE_SIZE = 104
const HALF_TILE_SIZE = TILE_SIZE / 2.0
const DIRECTION_LAYERS = {
	Vector2.UP: 28, 
	Vector2.DOWN: 29,
	Vector2.LEFT: 30,
	Vector2.RIGHT: 31,
}
const GROUP = "moving_blocks"

# Onready variables
@onready var roomManager = get_node("/root/RoomManager")
@onready var audioStreamPlayer = $AudioStreamPlayer
@onready var shadowSprite = $ShadowSprite2D
@onready var sprite2D = $AnimatedSprite2D
@onready var collisionShape = $CollisionShape2D
@onready var area2d = $Area2D
@onready var area2dCollisionShape = $Area2D/CollisionShape2D

# Movement variables
var current_speed = 0.0
var target_speed = MIN_SPEED
var current_direction = Vector2.ZERO
var move_from_p: Vector2
var disable_silding = false # true while falling into a hole
var pure_collision_mask: int
var pusher = null
var fog_instance: Node2D = null
var visuals = null
var sync_frames = 0

# Preloads
const StoneVisuals = preload("res://scens/effects/stone_visuals.gd")
var fog_effect = preload("res://scens/effects/small_fog.tscn")

func _ready():
	add_to_group(GROUP)
	visuals = StoneVisuals.new()
	add_child(visuals)
	visuals.setup(self, sprite2D, shadowSprite, audioStreamPlayer)
	pure_collision_mask = collision_mask
	place(_to_grid(position))
	_setup_physics()

func _setup_physics():
	slide_on_ceiling = false
	floor_stop_on_slope = true
	floor_block_on_wall = true
	platform_floor_layers = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

func _to_grid(p: Vector2) -> Vector2:
	var half = Vector2(HALF_TILE_SIZE, HALF_TILE_SIZE)
	return ((p - half) / TILE_SIZE).round() * TILE_SIZE + half

# Puts the body somewhere immediately, with no movement or animation.
func place(new_position: Vector2):
	position = new_position
	move_from_p = new_position

# Snaps the body, while the sprite glides over the remaining distance.
func snap_to(new_position: Vector2):
	visuals.absorb_jump(position - new_position)
	place(new_position)

func is_busy() -> bool:
	return current_speed != 0 or disable_silding or position != move_from_p

func set_layer_direction(direction: Vector2):
	collision_mask = _mask_for(direction)

func _mask_for(direction: Vector2) -> int:
	return pure_collision_mask | (1 << DIRECTION_LAYERS[direction])

func redirect(direction: Vector2, from_position: Vector2):
	snap_to(from_position)
	pusher = null
	current_direction = direction
	set_layer_direction(direction)

# Returns true if the body really started to move.
func move(direction: Vector2, speed: float) -> bool:
	if current_speed != 0 or disable_silding or not is_movable(direction):
		return false
	locate()
	current_direction = direction
	target_speed = clamp(speed, MIN_SPEED, MAX_SPEED)
	current_speed = target_speed * START_SPEED_RATIO
	set_layer_direction(direction)
	create_fog_effect()
	visuals.start_slide()
	return true

func create_fog_effect():
	remove_fog_effect() 
	fog_instance = fog_effect.instantiate()
	fog_instance.position = current_direction * (TILE_SIZE / -3.0)
	if current_direction == Vector2.LEFT:
		fog_instance.flipped = true
	add_child(fog_instance)

func remove_fog_effect():
	if is_instance_valid(fog_instance):
		fog_instance.request_remove()
	fog_instance = null

func _physics_process(delta):
	if sync_frames > 0:
		sync_frames -= 1
		return
	_maintain_axis_alignment()
	
	if pusher != null and pusher.current_direction != current_direction:
		pusher = null
	
	if current_speed != 0:
		_handle_collisions()
		_update_movement(delta)
	elif move_from_p != position:
		_reset_position()
	elif not disable_silding:
		_handle_idle()

func _maintain_axis_alignment():
	if abs(current_direction.x) > 0:
		position.y = move_from_p.y
	elif abs(current_direction.y) > 0:
		position.x = move_from_p.x

func _handle_collisions():
	for i in get_slide_collision_count():
		var collision = get_slide_collision(i)
		var collider = collision.get_collider()
		var collision_normal = collision.get_normal()
		
		if current_direction.dot(collision_normal) <= -0.95:
			if _should_block_on_collision(collider, collision_normal):
				crash()
				break

func _should_block_on_collision(collider, collision_normal):
	if collider is TileMap or collider is StaticBody2D:
		return true
	elif self is Statue and collider is Statue and collider.current_speed == 0:
		# A statue passes its momentum on to the statue it hits
		if is_movable(current_direction):
			collider.move(-collision_normal.round(), target_speed)
		return true
	elif collider is MovingBlock:
		return not is_movable(current_direction)
	return false

func _update_movement(delta):
	if current_speed == 0:
		velocity = Vector2.ZERO
		return
	var acceleration = target_speed * (1.0 - START_SPEED_RATIO) / BUILD_UP_TIME
	current_speed = move_toward(current_speed, target_speed, acceleration * delta)
	velocity = current_direction * current_speed
	move_and_slide()
	_keep_inside_map()

# Some levels have openings with nothing behind them to stop a slide.
func _keep_inside_map():
	if is_fallen():
		# Pits can run under a wall or off the map: only other pits are open below
		if not _is_pit(position + current_direction * HALF_TILE_SIZE):
			crash()
		return
	var map = get_parent() as TileMap
	if map == null:
		return
	var used = map.get_used_rect()
	var area = Rect2(used.position * TILE_SIZE, used.size * TILE_SIZE)
	if self is Player:
		var half = Vector2(HALF_TILE_SIZE, HALF_TILE_SIZE)
		var inside = position.clamp(area.position + half, area.end - half)
		if inside != position:
			position = inside
			crash()
	elif not area.grow(TILE_SIZE * 2).has_point(position):
		vanish()

# Gone from the board, but kept so that undo can bring it back.
func vanish():
	block()
	place(position)
	hide()
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	area2d.collision_layer = 0
	area2d.collision_mask = 0

func save_state() -> Dictionary:
	return {
		"position": position,
		"visible": visible,
		"z_index": z_index,
		"layer": collision_layer,
		"mask": pure_collision_mask,
		"area_layer": area2d.collision_layer,
		"area_mask": area2d.collision_mask,
		"shadow_visible": shadowSprite.visible,
		"sprite_base": visuals.sprite_base,
	}

func load_state(state: Dictionary):
	# The physics server moves the bodies a moment later. Until then they seem to
	# overlap, and would push each other off their tiles.
	sync_frames = 4
	pure_collision_mask = state["mask"]
	block()
	collision_layer = state["layer"]
	area2d.collision_layer = state["area_layer"]
	area2d.collision_mask = state["area_mask"]
	z_index = state["z_index"]
	visible = state["visible"]
	set_physics_process(visible)
	shadowSprite.visible = state["shadow_visible"]
	visuals.sprite_base = state["sprite_base"]
	if position != state["position"]:
		snap_to(state["position"])

func is_fallen() -> bool:
	return collision_layer == 2

func _is_pit(p: Vector2) -> bool:
	var cell = _to_grid(p)
	for hole in get_tree().get_nodes_in_group("holes"):
		if hole.get_parent() == get_parent() and hole.position.distance_to(cell) < 5:
			return true
	return false

func _reset_position():
	velocity = Vector2.ZERO
	locate()
	move_and_slide()

func _handle_idle():
	velocity = Vector2.ZERO
	collision_mask = pure_collision_mask
	move_and_slide()

func is_movable(direction: Vector2, checked_bodies: Array = []) -> bool:
	if self in checked_bodies or disable_silding:
		return false
		
	if is_fallen() and not _is_pit(position + direction * TILE_SIZE):
		return false
		
	checked_bodies.append(self)
	
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + direction * TILE_SIZE,
		_mask_for(direction),
		[self]
	)
	var result = space_state.intersect_ray(query)
	
	if result:
		var collider = result.collider
		
		if not self is Statue and collider is Statue:
			return false
			
		if collider is MovingBlock:
			if collider.current_speed > 0:
				return true
			return collider.is_movable(direction, checked_bodies)
			
		return false
	
	return true

# Stops against something solid.
func crash():
	visuals.impact(current_direction, min(current_speed / FULL_IMPACT_SPEED, 1.0))
	block()

func block():
	current_direction = Vector2.ZERO
	velocity = Vector2.ZERO
	current_speed = 0.0
	pusher = null
	collision_mask = pure_collision_mask
	visuals.stop_slide()
	remove_fog_effect()

func locate():
	snap_to(_to_grid(position))
	pusher = null

func _on_area_2d_body_entered(body):
	if _can_be_pushed_by(body):
		_handle_potential_push(body)

func _can_be_pushed_by(body) -> bool:
	return current_speed == 0 \
		and body != self \
		and body is MovingBlock \
		and collision_layer == body.collision_layer \
		and pure_collision_mask == body.pure_collision_mask

func _handle_potential_push(body):
	if pusher != body and body.current_speed != 0:
		var collision_normal = (position - body.position).normalized()
		var body_direction = body.current_direction.normalized()
		
		if _is_aligned_with_pusher(body, body_direction) and\
		   _is_push_direction_valid(body_direction, collision_normal) and\
		   move(body_direction, body.target_speed):
				pusher = body
				# Match the pusher so both slide as one mass
				current_speed = body.current_speed

func _is_aligned_with_pusher(body, body_direction) -> bool:
	if abs(body_direction.x) > 0.9:
		return abs(position.y - body.position.y) < 5
	return abs(position.x - body.position.x) < 5

func _is_push_direction_valid(body_direction: Vector2, collision_normal: Vector2) -> bool:
	return body_direction.dot(collision_normal) >= 0.99

func _on_area_2d_body_exited(_body):
	pusher = null
