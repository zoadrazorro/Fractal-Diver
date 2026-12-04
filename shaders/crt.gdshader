// Unifying post pass: curvature, chromatic aberration, bloom, scanlines, vignette.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float curvature = 0.05;
uniform float scanline = 0.2;
uniform float aberration = 1.4;
uniform float bloom = 0.6;
uniform float vignette = 0.4;

void fragment() {
	vec2 cc = SCREEN_UV - 0.5;
	float r2 = dot(cc, cc);
	vec2 uv = 0.5 + cc * (1.0 + curvature * r2);
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);

	vec2 off = vec2(SCREEN_PIXEL_SIZE.x * aberration * (0.5 + r2 * 4.0), 0.0);
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;

	vec3 bl = textureLod(screen_tex, uv, 2.5).rgb * 0.5 + textureLod(screen_tex, uv, 4.5).rgb * 0.5;
	col += max(bl - 0.22, vec3(0.0)) * bloom;

	float line = 0.5 + 0.5 * sin(uv.y / SCREEN_PIXEL_SIZE.y * 3.14159265 * 0.5);
	col *= 1.0 - scanline * (1.0 - line);
	col *= 1.0 - vignette * r2 * 2.2;
	COLOR = vec4(col * inside, 1.0);
}
