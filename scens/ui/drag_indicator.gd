extends Node2D

# Shows the drag while the finger is down: a ring where it started, a dot under the
# finger, and arrows running from the player in the direction it will slide.

const LIGHT = Color(1.0, 0.95, 0.82)
const DARK = Color(0.24, 0.15, 0.07)
const CHEVRONS = 3
const CHEVRON_GAP = 34.0
const FIRST_CHEVRON = 82.0

var origin: Vector2
var finger: Vector2
var player_position: Vector2
var direction = Vector2.ZERO
var blocked = false
var strength = 0.0
var time = 0.0

func _ready():
	z_index = 100
	hide()

# origin and finger are in screen coordinates
func show_drag(p_origin: Vector2, p_finger: Vector2):
	var to_world = get_canvas_transform().affine_inverse()
	origin = to_world * p_origin
	finger = to_world * p_finger
	show()

func show_direction(p_direction: Vector2, p_player_position: Vector2, p_blocked: bool):
	if direction != p_direction:
		strength = 0.0
	direction = p_direction
	player_position = p_player_position
	blocked = p_blocked

func _process(delta):
	if visible:
		time += delta
		strength = move_toward(strength, 1.0, delta * 8.0)
		queue_redraw()

func _draw():
	draw_arc(origin, 34, 0, TAU, 40, Color(DARK, 0.35), 9, true)
	draw_arc(origin, 34, 0, TAU, 40, Color(LIGHT, 0.6), 5, true)
	draw_line(origin, finger, Color(LIGHT, 0.3), 7, true)
	draw_circle(finger, 18, Color(DARK, 0.35))
	draw_circle(finger, 14, Color(LIGHT, 0.75))
	
	if direction == Vector2.ZERO:
		return
	var side = direction.orthogonal()
	# When the way is blocked: a single, faint, motionless arrow
	for i in (1 if blocked else CHEVRONS):
		var wave = 0.35 if blocked else 0.55 + 0.45 * sin(time * 9.0 - i * 1.1)
		var center = player_position + direction * (FIRST_CHEVRON + i * CHEVRON_GAP * strength)
		var points = PackedVector2Array([
			center + side * 24 - direction * 14,
			center + direction * 10,
			center - side * 24 - direction * 14])
		draw_polyline(points, Color(DARK, wave * strength * 0.8), 17, true)
		draw_polyline(points, Color(LIGHT, wave * strength), 10, true)
