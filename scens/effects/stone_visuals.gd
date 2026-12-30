extends Node2D

# Purely cosmetic: makes a MovingBlock look and sound like heavy stone.
# It only touches the sprites, never the physics body.

const GLIDE_SPEED = 1500.0
const LEAN_STIFFNESS = 420.0
const LEAN_DAMPING = 32.0
const SLIDE_LEAN = 0.02
const DRAG_LEAN = 0.015
const RUMBLE = 0.4
const DUST_COLOR = Color(0.86, 0.78, 0.63, 0.75)
const PIT_EDGE = preload("res://scens/effects/pit_edge.gdshader")
const DRAG_SOUND = preload("res://sounds/drag.ogg")

static var dust_texture: GradientTexture2D

var body: MovingBlock
var sprite: AnimatedSprite2D
var shadow: Sprite2D
var drag_audio: AudioStreamPlayer
var trail: CPUParticles2D
var burst: CPUParticles2D
var volume_tween: Tween

var sprite_base: Vector2
var shadow_base: Vector2
var half_height: float

var glide = Vector2.ZERO        # where the sprite still is, relative to the body
var lean = 0.0                  # sideways, in radians
var lean_velocity = 0.0
var strain = Vector2.ZERO       # direction the player is being dragged
var drop = 0.0                  # how far it has fallen into a pit so far
var time = 0.0

func setup(p_body: MovingBlock, p_sprite, p_shadow, p_audio):
	body = p_body
	sprite = p_sprite
	shadow = p_shadow
	drag_audio = p_audio
	sprite_base = sprite.position
	shadow_base = shadow.position
	var texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	half_height = texture.get_height() * sprite.scale.y / 2.0
	
	show_behind_parent = true
	drag_audio.stream = DRAG_SOUND
	trail = _create_dust(20, 0.45)
	burst = _create_dust(16, 0.5)
	burst.one_shot = true
	burst.explosiveness = 0.95

func _create_dust(amount: int, lifetime: float) -> CPUParticles2D:
	if dust_texture == null:
		var gradient = Gradient.new()
		gradient.set_color(0, Color.WHITE)
		gradient.set_color(1, Color(1, 1, 1, 0))
		dust_texture = GradientTexture2D.new()
		dust_texture.gradient = gradient
		dust_texture.width = 32
		dust_texture.height = 32
		dust_texture.fill = GradientTexture2D.FILL_RADIAL
		dust_texture.fill_from = Vector2(0.5, 0.5)
		dust_texture.fill_to = Vector2(1.0, 0.5)
	var fade = Gradient.new()
	fade.set_color(0, DUST_COLOR)
	fade.set_color(1, Color(DUST_COLOR, 0))
	var dust = CPUParticles2D.new()
	dust.emitting = false
	dust.amount = amount
	dust.lifetime = lifetime
	dust.local_coords = false
	dust.texture = dust_texture
	dust.color_ramp = fade
	dust.gravity = Vector2(0, -50)
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.3
	dust.damping_min = 120.0
	dust.damping_max = 220.0
	add_child(dust)
	return dust

func start_slide():
	strain = Vector2.ZERO
	var direction = body.current_direction
	trail.position = -direction * 42 + Vector2(0, 18)
	trail.direction = -direction
	trail.spread = 40.0
	trail.emission_rect_extents = Vector2(6, 26) if direction.x != 0 else Vector2(40, 6)
	trail.initial_velocity_min = 30.0
	trail.initial_velocity_max = 110.0
	trail.emitting = true
	_fade_drag_sound(0.0, 0.05)
	drag_audio.pitch_scale = randf_range(0.9, 1.05)
	drag_audio.play()

func stop_slide():
	trail.emitting = false
	if drag_audio.playing:
		_fade_drag_sound(-40.0, 0.12)
		volume_tween.tween_callback(drag_audio.stop)

func _fade_drag_sound(volume: float, duration: float):
	if volume_tween:
		volume_tween.kill()
	volume_tween = create_tween()
	volume_tween.tween_property(drag_audio, "volume_db", volume, duration)

# The statue hits something: it rocks slightly, kicks dust and nudges the room.
func impact(direction: Vector2, strength: float):
	lean_velocity += direction.x * 0.8 * strength
	burst.position = direction * 46 + Vector2(0, 18)
	burst.direction = -direction
	burst.spread = 80.0
	burst.emission_rect_extents = Vector2(4, 40) if direction.x != 0 else Vector2(44, 4)
	burst.initial_velocity_min = 60.0
	burst.initial_velocity_max = 220.0 * strength + 60.0
	burst.restart()
	body.roomManager.impact.emit(strength)

# The way is blocked: strain against it without moving.
func refuse(direction: Vector2):
	glide += direction * 5

func absorb_jump(distance: Vector2):
	glide += distance

func start_drop(edge_y: float):
	var pit_edge = ShaderMaterial.new()
	pit_edge.shader = PIT_EDGE
	pit_edge.set_shader_parameter("edge_y", edge_y)
	sprite.material = pit_edge

func finish_drop(depth: float):
	drop = 0.0
	sprite.material = null
	sprite_base.y += depth
	_apply()

func get_top() -> float:
	return sprite.global_position.y - half_height

func _process(delta):
	delta = min(delta, 1.0 / 30.0)
	time += delta
	var sliding = body.current_speed != 0
	glide = glide.move_toward(Vector2.ZERO, max(GLIDE_SPEED, body.current_speed) * delta)
	
	var target = 0.0
	if sliding:
		# The top lags behind the base, mostly while still gaining speed
		var effort = 1.0 - body.current_speed / body.target_speed
		target = -body.current_direction.x * SLIDE_LEAN * (0.3 + effort)
	else:
		target = strain.x * DRAG_LEAN
	lean_velocity += ((target - lean) * LEAN_STIFFNESS - lean_velocity * LEAN_DAMPING) * delta
	lean += lean_velocity * delta
	_apply(sliding)

func _apply(sliding = false):
	var shift = glide
	if sliding:
		shift += Vector2(sin(time * 97.0), sin(time * 131.0)) * RUMBLE
	# Lean around the foot of the statue so the base stays planted on the floor
	var foot = sprite_base + Vector2(0, half_height + drop)
	sprite.rotation = lean
	sprite.position = foot + Vector2(0, -half_height).rotated(lean) + shift
	shadow.position = shadow_base + shift
