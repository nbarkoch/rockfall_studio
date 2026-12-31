extends Node2D

# The moment a level is solved: the statue locks into the floor like a key, its eyes
# light up, and a wave of warm light brings the whole temple back from the dusk.

signal finished

const STONE_SHADER = preload("res://scens/effects/awaken.gdshader")
const RING_SHADER = preload("res://scens/effects/awaken_ring.gdshader")
const LOCK_SOUND = preload("res://sounds/finish_lock.wav")
const SUCCESS_SOUND = preload("res://sounds/finish_success.wav")

# The light of the room; white is the art as drawn
const DUSK = Color(0.82, 0.79, 0.82)
const AWAKE = Color(1.2, 1.16, 1.06)
# Behind the score window. Light at full strength turns green when the window darkens it
const BEHIND_SCORE = Color(1.0, 0.92, 0.82)
const SINK = 7.0
# Seconds. The success sound is made to fit a wave that starts 0.3 after it
const ARRIVE = 0.05
const SUCCESS_AT = 0.08
const EYES_AT = 0.15
const WAVE_AT = 0.38
const WAVE_TIME = 0.8
const END_AT = WAVE_AT + WAVE_TIME * 0.5 # the score comes while the wave is half way

var perfect = false
var time = 0.0
var done = false
var locked = false
var player: Player
var room_light: CanvasModulate
var stone_material: ShaderMaterial
var statue_material: ShaderMaterial
var ring_material: ShaderMaterial
var motes: CPUParticles2D
var reach = 0.0
var sprite_y = 0.0

func start(map: TileMap, p_player: Player, p_perfect: bool):
	# The wave goes on behind the score window, which pauses the game
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = p_player
	perfect = p_perfect
	room_light = CanvasModulate.new()
	add_child(room_light)
	var center = player.global_position
	var used = map.get_used_rect()
	for corner in [Vector2i.ZERO, Vector2i(used.size.x, 0), Vector2i(0, used.size.y), used.size]:
		reach = max(reach, center.distance_to(map.to_global(Vector2(used.position + corner) * 104.0)))

	stone_material = _create_material(STONE_SHADER)
	stone_material.set_shader_parameter("center", center)
	statue_material = stone_material.duplicate()
	for sprite in map.find_children("*", "AnimatedSprite2D", true, false):
		if sprite.material == null and sprite.get_parent() is PhysicsBody2D and sprite.get_parent().name != &"FloorStaticBody2D":
			sprite.material = stone_material
	player.visuals.sprite.material = statue_material
	sprite_y = player.visuals.sprite_base.y

	ring_material = _create_material(RING_SHADER)
	ring_material.set_shader_parameter("half_size", reach)
	var ring = ColorRect.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.material = ring_material
	ring.size = Vector2.ONE * reach * 2.0
	ring.position = center - ring.size / 2.0
	add_child(ring)

	motes = player.visuals._create_dust(40 if perfect else 24, 1.6)
	motes.process_mode = Node.PROCESS_MODE_ALWAYS
	motes.color_ramp = null
	motes.color = Color(1.6, 1.15, 0.45, 0.9)
	motes.one_shot = true
	motes.explosiveness = 0.6
	motes.emission_rect_extents = Vector2(50, 30)
	motes.direction = Vector2.UP
	motes.spread = 60.0
	motes.initial_velocity_min = 60.0
	motes.initial_velocity_max = 230.0
	motes.scale_amount_min = 0.12
	motes.scale_amount_max = 0.35

# Rings out on its own: neither the pause of the score window nor the next level cuts it.
func _play(sound: AudioStream):
	var audio = AudioStreamPlayer.new()
	audio.process_mode = Node.PROCESS_MODE_ALWAYS
	audio.stream = sound
	audio.finished.connect(audio.queue_free)
	get_parent().add_child(audio)
	audio.play()

func _create_material(shader: Shader) -> ShaderMaterial:
	var material = ShaderMaterial.new()
	material.shader = shader
	return material

func _lock():
	locked = true
	_play(LOCK_SOUND)
	player.visuals.impact(Vector2.DOWN, 1.0)

func _process(delta):
	if not is_instance_valid(player):
		return
	var before = time
	time += delta
	var t = time - ARRIVE
	if t < 0.0:
		return
	if not locked:
		_lock()
	if before - ARRIVE < WAVE_AT and t >= WAVE_AT:
		motes.restart()
	if before - ARRIVE < SUCCESS_AT and t >= SUCCESS_AT:
		_play(SUCCESS_SOUND)

	# Falls into place fast and stops dead, as stone does
	player.visuals.sprite_base.y = sprite_y + SINK * pow(clamp(t / 0.09, 0.0, 1.0), 2.0)
	var score = smoothstep(END_AT, END_AT + 0.2, t)
	room_light.color = Color.WHITE.lerp(DUSK, smoothstep(0.0, 0.2, t)).lerp(
		AWAKE, smoothstep(WAVE_AT, WAVE_AT + WAVE_TIME, t)).lerp(BEHIND_SCORE, score)
	var wave = clamp((t - WAVE_AT) / WAVE_TIME, 0.0, 1.0)
	var front = -1000.0 if t < WAVE_AT else (reach + 200.0) * pow(wave, 1.3)
	for material in [stone_material, statue_material, ring_material]:
		material.set_shader_parameter("front", front)
		material.set_shader_parameter("strength", (1.25 if perfect else 0.9) * (1.0 - 0.6 * score))
		material.set_shader_parameter("dim", room_light.color.g)
	statue_material.set_shader_parameter("eyes", smoothstep(EYES_AT, EYES_AT + 0.18, t))
	statue_material.set_shader_parameter("foot_y", player.global_position.y + sprite_y + player.visuals.half_height)

	if t >= END_AT and not done:
		done = true
		finished.emit()
