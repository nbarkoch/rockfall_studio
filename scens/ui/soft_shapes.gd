extends RefCounted

# Shapes whose edges fade out over about one screen pixel, so they stay smooth
# at any zoom without outlines or multisampling.

const TOP = Color(1.0, 0.995, 0.975)
const SIDE = Color(0.80, 0.70, 0.57)
const SHADOW = Color(0.17, 0.10, 0.12) # as in soft_shadows.gdshader

# One screen pixel, in the local units of the item
static func pixel(item: CanvasItem) -> float:
	var to_screen = item.get_viewport().get_final_transform() * item.get_global_transform_with_canvas()
	return 1.0 / max(to_screen.get_scale().x, 0.001)

static func circle(radius: float, segments = 48) -> PackedVector2Array:
	var points = PackedVector2Array()
	for i in segments:
		points.append(Vector2.from_angle(TAU * i / segments) * radius)
	return points

# The given outline, grown by "radius" so that all its corners are round
static func rounded(outline, radius: float) -> PackedVector2Array:
	# Worked out enlarged: the engine rounds corners with a fixed, coarse precision
	const DETAIL = 20.0
	const MIN_STEP = 0.2
	var points = PackedVector2Array()
	for point in outline:
		points.append(point * DETAIL)
	var result = PackedVector2Array()
	for point in Geometry2D.offset_polygon(points, radius * DETAIL, Geometry2D.JOIN_ROUND)[0]:
		# Points that almost touch would make the soft edge fold over itself
		if result.is_empty() or result[-1].distance_to(point / DETAIL) > MIN_STEP:
			result.append(point / DETAIL)
	if result[0].distance_to(result[-1]) <= MIN_STEP:
		result.remove_at(result.size() - 1)
	return result

static func draw(item: CanvasItem, shape: PackedVector2Array, place: Transform2D, color: Color, blur = 0.0):
	if color.a <= 0.0:
		return
	var points = place * shape
	var count = points.size()
	var outward = -1.0 if Geometry2D.is_polygon_clockwise(points) else 1.0
	var half = max(pixel(item) * 0.75, blur)
	var inner = PackedVector2Array()
	var outer = PackedVector2Array()
	for i in count:
		var along = (points[(i + 1) % count] - points[i - 1]).normalized()
		var normal = Vector2(along.y, -along.x) * outward * half
		inner.append(points[i] - normal)
		outer.append(points[i] + normal)
	item.draw_colored_polygon(inner, color)
	var clear = Color(color, 0.0)
	var colors = PackedColorArray([color, color, clear, clear])
	for i in count:
		var next = (i + 1) % count
		item.draw_primitive(PackedVector2Array([inner[i], inner[next], outer[next], outer[i]]),
			colors, PackedVector2Array())

# The shape as a slab of white stone, lit like the rest of the board: it has a thickness
# below it and throws a shadow to the lower right. "unit" scales the depth.
static func draw_slab(item: CanvasItem, shape: PackedVector2Array, place: Transform2D, unit: float, alpha: float,
		top = TOP, side = SIDE):
	draw(item, shape, place.translated(Vector2(7, 11) * unit), Color(SHADOW, 0.5 * alpha), 2.5 * unit)
	for depth in [6.0, 4.0, 2.0]:
		draw(item, shape, place.translated(Vector2(0, depth) * unit), Color(side, alpha))
	draw(item, shape, place, Color(top, alpha))

# A streak that swells and brightens from nothing at "from" to a round head at "to"
static func draw_trail(item: CanvasItem, from: Vector2, to: Vector2, radius: float, color: Color):
	const STEPS = 16
	const CAP_STEPS = 8
	var length = from.distance_to(to)
	if length < 1.0 or color.a <= 0.0:
		return
	var along = from.direction_to(to)
	var side = along.orthogonal()
	var soft = pixel(item) * 0.75
	var centers = []
	var widths = []
	var colors = []
	for i in STEPS + 1:
		var s = float(i) / STEPS
		centers.append(from + along * length * s)
		widths.append(radius * sqrt(s))
		colors.append(Color(color, color.a * s))
	for i in range(1, CAP_STEPS + 1):
		var angle = PI / 2 * i / CAP_STEPS
		centers.append(to + along * radius * sin(angle))
		widths.append(radius * cos(angle))
		colors.append(color)
	for i in centers.size() - 1:
		var a = side * max(widths[i] - soft, 0.0)
		var b = side * max(widths[i + 1] - soft, 0.0)
		var a_out = side * (widths[i] + soft)
		var b_out = side * (widths[i + 1] + soft)
		var clear_a = Color(colors[i], 0.0)
		var clear_b = Color(colors[i + 1], 0.0)
		item.draw_primitive(PackedVector2Array([centers[i] + a, centers[i + 1] + b, centers[i + 1] - b, centers[i] - a]),
			PackedColorArray([colors[i], colors[i + 1], colors[i + 1], colors[i]]), PackedVector2Array())
		for s in [1.0, -1.0]:
			item.draw_primitive(PackedVector2Array([centers[i] + a * s, centers[i + 1] + b * s,
				centers[i + 1] + b_out * s, centers[i] + a_out * s]),
				PackedColorArray([colors[i], colors[i + 1], clear_b, clear_a]), PackedVector2Array())
