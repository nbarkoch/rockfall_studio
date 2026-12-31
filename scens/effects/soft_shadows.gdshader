shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.17, 0.10, 0.12, 1.0);
uniform float cast_strength = 0.62;
uniform float contact_strength = 0.30;
// 0.1 is a sharp edge, 0.5 a soft one
uniform float softness : hint_range(0.05, 0.5) = 0.25;

void fragment() {
	vec2 p = TEXTURE_PIXEL_SIZE * 1.5;
	vec2 s = texture(TEXTURE, UV + vec2(p.x, p.y)).rg;
	s += texture(TEXTURE, UV + vec2(-p.x, p.y)).rg;
	s += texture(TEXTURE, UV + vec2(p.x, -p.y)).rg;
	s += texture(TEXTURE, UV + vec2(-p.x, -p.y)).rg;
	s = smoothstep(0.5 - softness, 0.5 + softness, s * 0.25);
	COLOR = vec4(tint.rgb, 1.0 - (1.0 - s.r * cast_strength) * (1.0 - s.g * contact_strength));
}
