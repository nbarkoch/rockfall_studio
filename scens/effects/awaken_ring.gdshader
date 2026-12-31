shader_type canvas_item;
render_mode blend_add;

// The same wave as in awaken.gdshader, on the floor.
uniform float front = -1000.0;
uniform float half_size = 1000.0;
uniform float strength = 1.0;
uniform float dim = 1.0;
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.25);

void fragment() {
	float d = distance(UV, vec2(0.5)) * 2.0 * half_size;
	float behind = front - d;
	float ring = exp(-pow(behind / (behind > 0.0 ? 70.0 : 18.0), 2.0)) * 0.55;
	float pool = exp(-d * d / 26000.0) * smoothstep(0.0, 200.0, front) * 0.45;
	COLOR = vec4(gold * (ring + pool) * strength / dim, 1.0);
}
