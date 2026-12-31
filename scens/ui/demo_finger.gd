extends Control

# A hand that presses and swipes until the player tries it. While it swipes, the statue
# reacts just as it will to a real swipe.

const SoftShapes = preload("res://scens/ui/soft_shapes.gd")

const DIRECTIONS = {
	"UP": Vector2.UP,
	"DOWN": Vector2.DOWN,
	"LEFT": Vector2.LEFT,
	"RIGHT": Vector2.RIGHT,
}
const LENGTH = 150.0
const DURATION = 2.2
const TILT = -0.25
const HAND_SCALE = 0.8
const TRAIL_RADIUS = 11.0

@onready var roomManager = get_node("/root/RoomManager")

# The tip of the pointing finger is at zero
var hand = _make_hand()
var spot = SoftShapes.circle(22.0)
var direction = Vector2.ZERO
var time = 0.0
var previewing = false

func start(direction_name: String):
	direction = DIRECTIONS.get(direction_name, Vector2.ZERO)
	time = 0.0
	previewing = false
	visible = direction != Vector2.ZERO

func stop():
	if previewing and not roomManager.dragging:
		roomManager.cancel_drag()
	previewing = false
	hide()

func _process(delta):
	if not visible:
		return
	time = fmod(time + delta, DURATION)
	var t = time / DURATION
	var preview = t > 0.33 and t < 0.78 and is_instance_valid(roomManager.player)
	if preview:
		roomManager.indicator.show()
		roomManager._update_preview(direction)
	elif previewing:
		roomManager.cancel_drag()
	previewing = preview
	queue_redraw()

func _draw():
	var t = time / DURATION
	var alpha = smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.82, 0.95, t))
	var travel = smoothstep(0.27, 0.62, t)
	var lifted = 1.0 - smoothstep(0.1, 0.2, t) + smoothstep(0.74, 0.84, t)
	var from = size / 2 - direction * LENGTH / 2
	var tip = from + direction * LENGTH * travel
	
	# The trail follows the finger and is drawn into it when the finger stops
	var tail = from + direction * LENGTH * smoothstep(0.52, 0.82, t)
	SoftShapes.draw_trail(self, tail + Vector2(3, 5), tip + Vector2(3, 5), TRAIL_RADIUS, Color(SoftShapes.SHADOW, 0.35 * alpha))
	SoftShapes.draw_trail(self, tail, tip, TRAIL_RADIUS, Color(SoftShapes.TOP, 0.95 * alpha))
	
	# The press: a soft spot that spreads and fades
	var spread = smoothstep(0.17, 0.4, t)
	if t > 0.17:
		SoftShapes.draw(self, spot, Transform2D(0.0, Vector2.ONE * (0.4 + spread), 0.0, from),
			Color(SoftShapes.TOP, 0.55 * (1.0 - spread)))
	
	var unit = HAND_SCALE * (1.0 + 0.12 * lifted)
	var place = Transform2D(TILT, Vector2.ONE * unit, 0.0, tip + Vector2(4, -10) * lifted)
	SoftShapes.draw_slab(self, hand, place, unit * 0.6, alpha)
	for top in [Vector2(7.5, 33), Vector2(20, 35), Vector2(32.5, 38)]:
		draw_line(place * top, place * (top + Vector2(0, 12)), Color(SoftShapes.SIDE, alpha), 1.8, true)

static func _make_hand() -> PackedVector2Array:
	# Bezier curves: two control points and an end point each, starting left of the finger tip
	var at = Vector2(-7, 7)
	var outline = PackedVector2Array()
	for curve in [
			[Vector2(-7, -2.5), Vector2(7, -2.5), Vector2(7, 7)], # finger tip
			[Vector2(7, 15), Vector2(7, 23), Vector2(7.5, 31)],
			[Vector2(9, 25.5), Vector2(18.5, 26), Vector2(20, 33)], # the three folded fingers
			[Vector2(22, 28), Vector2(31, 29), Vector2(32.5, 36)],
			[Vector2(35, 32), Vector2(44, 33.5), Vector2(44, 43)],
			[Vector2(44, 58), Vector2(43, 80), Vector2(20, 80)], # palm
			[Vector2(4, 80), Vector2(-1, 71), Vector2(-7, 63)],
			[Vector2(-11, 58), Vector2(-15, 54), Vector2(-19, 50)], # thumb
			[Vector2(-24, 44), Vector2(-17, 37.5), Vector2(-11, 41)],
			[Vector2(-9, 42.5), Vector2(-8, 44), Vector2(-7, 45)],
			[Vector2(-7, 32), Vector2(-7, 20), Vector2(-7, 7)]]:
		for i in 16:
			outline.append(at.bezier_interpolate(curve[0], curve[1], curve[2], i / 16.0))
		at = curve[2]
	# Growing and shrinking back softens the creases between the fingers
	return SoftShapes.rounded(SoftShapes.rounded(outline, 1.5), -1.5)
