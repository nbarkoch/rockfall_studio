extends CanvasLayer

# Undo button, teaching hints, and the finger that demonstrates the first swipe.
# The texts live in levels.json: "hint" and "demo" (UP, DOWN, LEFT or RIGHT).

const FADE_SPEED = 4.0
const HINT_MARGIN = 70.0

@onready var roomManager = get_node("/root/RoomManager")
@onready var undo_button = $UndoButton
@onready var hint_panel = $HintPanel
@onready var hint_label = $HintPanel/Label
@onready var demo_finger = $DemoFinger

var time = 0.0
var knows_swipe = false # the demo is only for the very first swipe

func _ready():
	roomManager.on_level_changed.connect(_on_level_changed)

func _on_level_changed(_level_num: int):
	var data = roomManager.get_level_data()
	hint_label.text = data.get("hint", "")
	hint_panel.visible = hint_label.text != ""
	hint_panel.modulate.a = 0.0
	demo_finger.start("" if knows_swipe else data.get("demo", ""))
	# The starting point places the statue when the level enters the tree
	_place_hint.call_deferred()

# Away from the statue, so the text never covers it.
func _place_hint():
	# A label that was never laid out has no width, so it wraps every word to its
	# own line and the panel comes out huge. Give it its real width first.
	var margins = hint_panel.get_theme_stylebox("panel").get_minimum_size().x
	hint_label.size.x = hint_panel.custom_minimum_size.x - margins
	hint_panel.reset_size()
	var screen = get_viewport().get_visible_rect().size
	var statue_y = (roomManager.player.get_global_transform_with_canvas().origin).y
	var top = statue_y > screen.y / 4
	hint_panel.position = Vector2((screen.x - hint_panel.size.x) / 2,
		HINT_MARGIN if top else screen.y - hint_panel.size.y - HINT_MARGIN)

func _process(delta):
	time += delta
	var moved = roomManager.current_num_steps > 0
	var show_hint = not roomManager.level_finished and not moved
	hint_panel.modulate.a = move_toward(hint_panel.modulate.a, 1.0 if show_hint else 0.0, delta * FADE_SPEED)
	
	if moved:
		knows_swipe = true
	if moved or roomManager.dragging:
		demo_finger.stop()
	
	undo_button.disabled = not roomManager.can_undo()
	undo_button.modulate.a = 0.4 if undo_button.disabled else 1.0
	# Nowhere left to go: draw attention to the way out
	var pulse = 0.15 * abs(sin(time * 5.0)) if roomManager.stuck else 0.0
	undo_button.scale = Vector2.ONE * (1.0 + pulse)

func _on_undo_button_pressed():
	roomManager.undo()
