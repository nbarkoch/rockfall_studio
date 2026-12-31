extends Control

# The first screen: continue where the player stopped, or pick any open level.

const TILES_PER_PAGE = 12
const ART_SIZE = Vector2(400, 800)

# The camera comes down from the sky: how far each layer travels to its place in the
# scene, in art units. The nearer the layer, the longer its way
const WAYS = {"Sky": 280.0, "Clouds": 380.0, "Hills": 450.0, "Trees": 620.0, "Temple": 800.0,
	"TreeLeft": 1100.0, "TreeRight": 1200.0, "Bushes": 1400.0, "Mist": 1100.0}
const DESCENT_TIME = 2.0
const SPAWN_AT = 1.35 # the first buttons pop up while the camera still settles
const SPAWN_GAP = 0.035
const DOOR = Vector2(200, 250) # the doorway of the temple, in art units
# How much each layer grows next to the temple when the camera goes in through the doorway
const DOOR_ZOOMS = {"Hills": 0.5, "Trees": 0.6, "TreeLeft": 1.6, "TreeRight": 1.6, "Bushes": 1.6}
const DOOR_LIGHT = Color(1.0, 0.95, 0.8)
const SCROLL_TIME = 0.45

@onready var roomManager = get_node("/root/RoomManager")
@onready var tiles = $Board/Tiles.get_children()

var open_level = 1
var page = 0
var leaving = false
var intro: Tween
var places = {} # where every layer stands in the end
var scroll: Tween
var old_page: Control = null

func _ready():
	Progress.apply_sound()
	open_level = Progress.get_open_level(roomManager.levels_data)
	page = (open_level - 1) / TILES_PER_PAGE
	$Continue/Level.text = "LEVEL %d" % open_level
	for i in tiles.size():
		tiles[i].pressed.connect(func(): _play(tiles[i], page * TILES_PER_PAGE + i + 1))
	$Continue.pressed.connect(func(): _play($Continue, open_level))
	$Previous.pressed.connect(func(): _turn_page($Previous, -1))
	$Next.pressed.connect(func(): _turn_page($Next, 1))
	$Settings.pressed.connect(func(): _click($Settings); $SettingsLayer.show())
	$SettingsLayer/Dim.pressed.connect($SettingsLayer.hide)
	$SettingsLayer/Sound.pressed.connect(_on_sound_pressed)
	resized.connect(_fit_art)
	_fit_art()
	_show_sound()
	_show_page()
	_play_intro()
	intro.pause()
	# The first frame is slow, and must not swallow the beginning of the descent
	for i in 2:
		await get_tree().process_frame
	intro.play()

# The picture covers every screen shape. The title is part of it, so it stays on its sign.
func _fit_art():
	var zoom = max(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	$Art.scale = Vector2.ONE * zoom
	$Art.position.x = (size.x - ART_SIZE.x * zoom) / 2.0

func _play_intro():
	for art_layer in $Art.get_children():
		places[art_layer] = art_layer.position.y
	_descend(0.0)
	intro = create_tween().set_parallel()
	intro.tween_method(_descend, 0.0, 1.0, DESCENT_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var at = SPAWN_AT
	for group in [[$Continue], [$Panel, $Plaque, $Heading], tiles, [$Previous, $Page, $Next], [$Settings]]:
		for item in group:
			_spawn(item, at)
			if group == tiles:
				at += SPAWN_GAP
		at += SPAWN_GAP * 2

# 0 is up in the sky, 1 is in front of the temple.
func _descend(progress: float):
	for art_layer in $Art.get_children():
		art_layer.position.y = places[art_layer] + WAYS[art_layer.name] * (1.0 - progress)

# Pops up from nothing and overshoots a little, like on a spring.
func _spawn(item: Control, at: float):
	var alpha = item.modulate.a
	item.pivot_offset = item.size / 2.0
	item.scale = Vector2.ONE * 0.4
	item.modulate.a = 0.0
	intro.tween_property(item, "scale", Vector2.ONE, 0.5).set_delay(at).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro.tween_property(item, "modulate:a", alpha, 0.18).set_delay(at)

# A touch while the camera comes down skips to the end. Once the buttons are
# popping up, the same touch also presses them.
func _input(event):
	if event is InputEventMouseButton and event.pressed and intro.is_valid():
		if intro.get_total_elapsed_time() < SPAWN_AT:
			get_viewport().set_input_as_handled()
		intro.custom_step(100.0)

func _show_page():
	var levels = roomManager.levels_data
	var pages = ceili(levels.size() / float(TILES_PER_PAGE))
	for i in tiles.size():
		var num = page * TILES_PER_PAGE + i + 1
		tiles[i].visible = num <= levels.size()
		if tiles[i].visible:
			tiles[i].show_level(num, Progress.get_stars(levels[num - 1]), num <= open_level, num == open_level)
	$Page/Label.text = "%d / %d" % [page + 1, pages]
	_enable($Previous, page > 0)
	_enable($Next, page < pages - 1)

func _enable(button: TextureButton, on: bool):
	button.disabled = not on
	button.modulate.a = 1.0 if on else 0.4

func _turn_page(button: TextureButton, by: int):
	_click(button)
	_end_scroll()
	# A still copy of this page leaves on one side while the next one enters on the other
	old_page = $Board/Tiles.duplicate(0)
	$Board.add_child(old_page)
	page += by
	_show_page()
	var way = $Board.size.x * by
	$Board/Tiles.position.x = way
	scroll = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	scroll.tween_property(old_page, "position:x", -way, SCROLL_TIME)
	scroll.tween_property($Board/Tiles, "position:x", 0.0, SCROLL_TIME)
	scroll.finished.connect(_end_scroll)

func _end_scroll():
	if old_page == null:
		return
	scroll.kill()
	old_page.queue_free()
	old_page = null
	$Board/Tiles.position.x = 0.0

func _click(button: Control) -> Tween:
	var tween = button.create_tween()
	tween.tween_property(button, "scale", Vector2.ONE * 0.9, 0.06)
	tween.tween_property(button, "scale", Vector2.ONE, 0.1)
	return tween

func _play(button: Control, level_num: int):
	if leaving:
		return
	leaving = true
	await _click(button).finished
	roomManager.current_level_num = level_num
	_enter_door()
	await get_tree().create_timer(0.2).timeout
	await Transition.cover(DOOR_LIGHT)
	Transition.open("res://scens/game.tscn")

# The buttons fade away and the camera goes in through the doorway:
# the near leaves rush past, and what lies beyond the temple comes closer slowly.
func _enter_door():
	var tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for item in get_children():
		if item != $Art:
			tween.tween_property(item, "modulate:a", 0.0, 0.15)
	for layer_name in DOOR_ZOOMS:
		var art_layer = $Art.get_node(layer_name)
		art_layer.pivot_offset = DOOR - art_layer.position
		tween.tween_property(art_layer, "scale", Vector2.ONE * DOOR_ZOOMS[layer_name], 0.5)
	tween.tween_property($Art, "scale", $Art.scale * 2.6, 0.5)
	tween.tween_property($Art, "position", $Art.position - DOOR * $Art.scale * 1.6, 0.5)

func _on_sound_pressed():
	Progress.set_sound(not Progress.data["sound"])
	_click($SettingsLayer/Sound)
	_show_sound()

func _show_sound():
	$SettingsLayer/Sound/Label.text = "SOUND ON" if Progress.data["sound"] else "SOUND OFF"
