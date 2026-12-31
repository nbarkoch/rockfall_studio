extends Node2D

# While the finger is down: a stone arrow next to the player, pointing the way it will slide.

const SoftShapes = preload("res://scens/ui/soft_shapes.gd")

const ARROW_DISTANCE = 104.0 # the middle of the next cell
const HEAD_ROOM = 28.0 # the statue is taller than its cell: the upward arrow is higher
const NUDGE = 7.0
const DULL_TOP = Color(0.60, 0.52, 0.45)
const DULL_SIDE = Color(0.42, 0.34, 0.30)

# The shape of the arrows carved in the floor
var arrow = SoftShapes.rounded([
	Vector2(35, 0), Vector2(3, -31), Vector2(-4, -24), Vector2(3, -9),
	Vector2(-33, -8), Vector2(-33, 8), Vector2(3, 9), Vector2(-4, 24), Vector2(3, 31)], 4.0)

var player_position: Vector2
var direction = Vector2.ZERO
var blocked = false
var strength = 0.0
var time = 0.0

func _ready():
	z_index = 100
	hide()

func show_direction(p_direction: Vector2, p_player_position: Vector2, p_blocked: bool):
	if direction != p_direction:
		strength = 0.0
		time = 0.0
	direction = p_direction
	player_position = p_player_position
	blocked = p_blocked

func _process(delta):
	if visible:
		time += delta
		strength = move_toward(strength, 1.0, delta * 6.0)
		queue_redraw()

func _draw():
	if direction == Vector2.ZERO:
		return
	var distance = ARROW_DISTANCE + (HEAD_ROOM if direction == Vector2.UP else 0.0)
	if not blocked:
		distance += NUDGE * sin(time * 7.0)
	# Pops up a little too large and settles
	var pop = lerpf(0.5, 1.0, strength) + 0.25 * sin(strength * PI)
	var place = Transform2D(direction.angle(), Vector2.ONE * pop, 0.0, player_position + direction * distance)
	if blocked:
		# The way is closed: a dull, motionless stone
		SoftShapes.draw_slab(self, arrow, place, pop, strength, DULL_TOP, DULL_SIDE)
	else:
		SoftShapes.draw_slab(self, arrow, place, pop, strength)
