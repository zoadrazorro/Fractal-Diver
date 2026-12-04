// Boiling, pixelated fractal eye for vector creatures.
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float pulse = 0.0;
uniform float seed = 0.0;

const vec3 C_AMBER = vec3(1.0, 0.69, 0.0);
const vec3 C_VIOLET = vec3(0.231, 0.122, 0.361);
const vec3 C_FOAM = vec3(0.847, 1.0, 0.965);

void fragment() {
	vec2 uv = (floor(UV * 18.0) + 0.5) / 18.0;
	vec2 z = (uv - 0.5) * 3.0;
	float tt = TIME + seed * 10.0;
	vec2 c = vec2(-0.75 + 0.12 * sin(tt * 1.3), 0.12 + 0.12 * cos(tt * 0.9));
	float it = 0.0;
	for (int i = 0; i < 24; i++) {
		z = vec2(z.x * z.x - z.y * z.y, 2.0 * z.x * z.y) + c;
		if (dot(z, z) > 4.0) {
			break;
		}
		it += 1.0;
	}
	float f = it / 24.0;
	vec3 col = mix(C_VIOLET, C_AMBER, smoothstep(0.15, 0.7, f));
	col = mix(col, C_FOAM, smoothstep(0.9, 1.0, f) * 0.6);
	float r = length(uv - 0.5);
	float a = (1.0 - smoothstep(0.36, 0.5, r)) * (0.35 + f) * (1.0 + pulse);
	COLOR = vec4(col * clamp(a, 0.0, 1.5), 1.0);
}
