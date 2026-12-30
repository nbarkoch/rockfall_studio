shader_type canvas_item;

// Hides whatever is below edge_y: a stone sinking into a pit disappears behind the
// floor (or the stone) in front of it.
uniform float edge_y = 100000.0;
varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	if (world_y > edge_y) {
		discard;
	}
}
