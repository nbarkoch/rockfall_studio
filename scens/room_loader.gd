extends Node2D

@onready var roomManager = get_node("/root/RoomManager")
@onready var retryAnimationPlayer = $CanvasLayer/RetryButton/AnimationPlayer
@onready var homeAnimationPlayer = $CanvasLayer/HomeButton/AnimationPlayer


@onready var camera = $Camera2D
@onready var camera_offset = camera.offset

# Set this in the inspector to test a specific level (its place in levels.json).
# 0 is the level picked on the home screen
@export var start_level = 0

const SHAKE_SIZE = 1.5
var shake = 0.0

@onready var title_panel_container = $CanvasLayer/TitlePanelContainer
@onready var title = $CanvasLayer/TitlePanelContainer/Label

# Called when the node enters the scene tree for the first time.
func _ready():
	# These cover the screen, and would swallow every swipe before it reaches the game
	$EnvFrame/Control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_panel_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(preload("res://scens/ui/hud.tscn").instantiate())
	roomManager.connect("on_level_changed", on_level_changed)
	roomManager.connect("impact", on_impact)
	roomManager.load_level(start_level if start_level > 0 else roomManager.current_level_num)


func on_impact(strength: float):
	shake = max(shake, strength)


func _process(delta):
	if shake > 0:
		shake = move_toward(shake, 0, delta * 4.5)
		camera.offset = camera_offset + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * SHAKE_SIZE * shake


func _on_retry_button_pressed():
	retryAnimationPlayer.play("button_click")


func _on_retry_animation_finished(anim_name):
	roomManager.retry_level()

func set_title(text: String):
	title.text = text
	title_panel_container.visible = not text.is_empty()
	
func on_level_changed(level_num: int):
	set_title("LEVEL " + str(level_num))


func _on_home_button_pressed():
	homeAnimationPlayer.play("button_click")


func _on_home_animation_finished(anim_name):
	await Transition.cover(Color(0.45, 0.78, 0.95)) # the sky the home screen starts from
	roomManager.leave_level()
	Transition.open("res://scens/home/home.tscn")
