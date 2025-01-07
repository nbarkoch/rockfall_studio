extends Node2D
class_name BlockOneSideEntryFloor

@onready var static_body = get_node("StaticBody2D")
@onready var collision_shape = get_node("StaticBody2D/CollisionShape2D")
@onready var animated_sprite = get_node("StaticBody2D/AnimatedSprite2D")
@onready var roomManager = get_node("/root/RoomManager")

@export_enum("UP", "DOWN", "LEFT", "RIGHT")
var direction: String = "UP"

var allowed_direction = Vector2.RIGHT
var tile_size = 104

const directions = {
	"UP": Vector2.UP,
	"DOWN": Vector2.DOWN,
	"LEFT": Vector2.LEFT,
	"RIGHT": Vector2.RIGHT,
}

const layers = {
	"UP": 29, #DOWN
	"DOWN": 28, #UP
	"LEFT": 31, #RIGHT
	"RIGHT": 30, #LEFT
}

func set_sprite():
	allowed_direction = directions[direction]
	animated_sprite.play(direction.to_lower())

func set_collision():
	# Create thin line collision based on direction
	var shape = collision_shape.shape as RectangleShape2D
	match direction:
		"LEFT", "RIGHT":
			shape.size = Vector2(4, tile_size) # Thin vertical line
		"UP", "DOWN":
			shape.size = Vector2(tile_size, 4) # Thin horizontal line
	
	# Position the collision line at the appropriate edge
	match direction:
		"LEFT":
			collision_shape.position.x = -tile_size/2
		"RIGHT":
			collision_shape.position.x = tile_size/2
		"UP":
			collision_shape.position.y = -tile_size/2
		"DOWN":
			collision_shape.position.y = tile_size/2
			
	static_body.collision_layer = 1 << layers[direction]
	
func _ready():
	set_sprite()
	set_collision()
