extends Control

# A finger that repeats a swipe until the player tries it.

const LIGHT = Color(1.0, 0.95, 0.82)
const DARK = Color(0.24, 0.15, 0.07)
const DIRECTIONS = {
	"UP": Vector2.UP,
	"DOWN": Vector2.DOWN,
	"LEFT": Vector2.LEFT,
	"RIGHT": Vector2.RIGHT,
}
const LENGTH = 150.0
const DURATION = 1.8

var direction = Vector2.ZERO
var time = 0.0

func start(direction_name: String):
	direction = DIRECTIONS.get(direction_name, Vector2.ZERO)
	time = 0.0
	visible = direction != Vector2.ZERO

func stop():
	hide()

func _process(delta):
	if visible:
		time = fmod(time + delta, DURATION)
		queue_redraw()

func _draw():
	var t = time / DURATION
	var travel = smoothstep(0.2, 0.7, t)
	var alpha = smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.75, 0.95, t))
	var from = size / 2 - direction * LENGTH / 2
	var finger = from + direction * LENGTH * travel
	draw_arc(from, 22, 0, TAU, 40, Color(DARK, 0.5 * alpha), 7, true)
	draw_arc(from, 22, 0, TAU, 40, Color(LIGHT, 0.8 * alpha), 4, true)
	draw_line(from, finger, Color(LIGHT, 0.5 * alpha), 7, true)
	draw_circle(finger, 19, Color(DARK, 0.6 * alpha))
	draw_circle(finger, 15, Color(LIGHT, alpha))
