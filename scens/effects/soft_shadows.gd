extends Node2D

# All shadows of the board in one small picture, stretched over the floor. Stretching
# softens the edges, and adding shapes together means overlaps never get darker.
# The ShadowSprite2D nodes of the stones are not drawn any more; on a moving stone their
# "visible" still says whether it casts a shadow. Strength and tint are in the shader.

const RESOLUTION = 0.5       # picture pixels per board unit
const CAST = Vector2(26, 24) # where the shadow falls, and how far
const CONTACT = 5.0          # width of the dark rim right around a stone
# Half the width of what stands on the floor
const WALL_HALF = 52.0
const BLOCK_HALF = 50.0
const STATUE_HALF = 46.0
const SHADER = preload("res://scens/effects/soft_shadows.gdshader")

var viewport: SubViewport
var painter: Node2D
var picture: Sprite2D
var map: TileMap = null
var walls = []
var stones = []

func _ready():
	# The next level loads while the finish dialog still holds the game paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	viewport = SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.disable_3d = true
	viewport.transparent_bg = true
	add_child(viewport)
	painter = Node2D.new()
	var add = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	painter.material = add
	painter.draw.connect(_paint)
	viewport.add_child(painter)
	picture = Sprite2D.new()
	picture.centered = false
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.scale = Vector2.ONE / RESOLUTION
	picture.texture = viewport.get_texture()
	picture.material = ShaderMaterial.new()
	picture.material.shader = SHADER
	add_child(picture)

# The old shadow is gone before it can be drawn even once.
func _on_node_added(node: Node):
	if node is Sprite2D and node.name == &"ShadowSprite2D":
		node.self_modulate.a = 0.0

# The stones appear once the level is in the tree, so they are collected on the next frame.
func set_map(new_map: TileMap):
	map = new_map
	walls.clear()
	picture.hide()

func _collect_walls():
	var used = map.get_used_rect()
	var origin = Vector2(used.position) * 104.0
	picture.global_position = map.to_global(origin)
	picture.show()
	viewport.size = Vector2i(Vector2(used.size) * 104.0 * RESOLUTION)
	painter.transform = Transform2D(0.0, Vector2.ONE * RESOLUTION, 0.0, -origin * RESOLUTION)
	for node in map.find_children("*", "StaticBody2D", true, false):
		var shadow = node.get_node_or_null("ShadowSprite2D")
		if shadow:
			shadow.hide()
			walls.append(map.to_local(node.global_position))

func _process(_delta):
	if not is_instance_valid(map):
		return
	var changed = walls.is_empty()
	if changed:
		_collect_walls()
	var now = []
	for block in get_tree().get_nodes_in_group(MovingBlock.GROUP):
		if map.is_ancestor_of(block):
			block.shadowSprite.self_modulate.a = 0.0
			if block.visible and block.shadowSprite.visible:
				now.append([block.position + block.visuals.glide, STATUE_HALF if block is Statue else BLOCK_HALF])
	if changed or now != stones:
		stones = now
		painter.queue_redraw()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _paint():
	for wall in walls:
		_paint_stone(wall, WALL_HALF)
	for stone in stones:
		_paint_stone(stone[0], stone[1])

# Red: the cast shadow. Green: the rim where stone meets floor.
func _paint_stone(p: Vector2, half: float):
	var a = p + Vector2(-half, -half)
	var b = p + Vector2(half, half)
	painter.draw_colored_polygon(PackedVector2Array([
		a, Vector2(b.x, a.y), Vector2(b.x, a.y) + CAST, b + CAST,
		Vector2(a.x, b.y) + CAST, Vector2(a.x, b.y)]), Color(1, 0, 0))
	painter.draw_rect(Rect2(a, b - a).grow(CONTACT), Color(0, 1, 0))
