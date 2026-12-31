shader_type canvas_item;

// Warm light that passes over a stone when the wave, "front" units from "center", gets to it.
uniform vec2 center;
uniform float front = -1000.0;
uniform float strength = 1.0;
uniform float dim = 1.0;         // how dark the room is now; the light must not get darker with it
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.25);
uniform float eyes = 0.0;        // only on the main statue
uniform float foot_y = 1000000.0; // below this line the stone is inside the floor

const vec2 LEFT_EYE = vec2(0.304, 0.464);
const vec2 RIGHT_EYE = vec2(0.687, 0.464);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float eye(vec2 uv, vec2 at, vec2 size) {
	return length((uv - at) * size);
}

void fragment() {
	vec4 stone = texture(TEXTURE, UV);
	float behind = front - distance(world, center);
	float lit = smoothstep(0.0, 120.0, behind);
	float crest = exp(-pow(behind / (behind > 0.0 ? 90.0 : 25.0), 2.0));
	// Multiplied, so it is the stone itself that gets brighter and nothing is drawn on it
	vec3 glow = stone.rgb * gold * (crest * 0.75 + lit * 0.12) * strength;

	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	float d = min(eye(UV, LEFT_EYE, size), eye(UV, RIGHT_EYE, size));
	glow += eyes * (vec3(1.0, 0.85, 0.5) * smoothstep(20.0, 12.0, d) * 1.3 + gold * exp(-d * d / 1100.0) * 0.8);

	COLOR = vec4(stone.rgb + glow / dim, stone.a * step(world.y, foot_y));
}
