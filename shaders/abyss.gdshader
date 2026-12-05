// Pixel abyss: domain-warped endless fractal reef, crushed to a dithered 6-step biome palette.
// Rendered into a 480x270 SubViewport and upscaled with nearest filtering.
shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/flow.gdshaderinc"

uniform float t = 0.0;
uniform float z_floor = 0.0;
uniform float z_fract = 0.0;
uniform float warp_amt = 0.18;
uniform float ridge_mix = 0.35;
uniform float threshold = 0.565;
uniform vec2 julia_c = vec2(-0.8, 0.156);
uniform vec2 view_size = vec2(480.0, 270.0);
uniform vec2 cam = vec2(0.0);         // camera centre, field units (world)
uniform float map_r = 50.0;           // Abyss Disc radius, field units
uniform float t_reef = 0.0;           // slow reef clock (Depth.reef_time)
uniform sampler2D channel_tex : filter_nearest, repeat_disable;   // ChannelNet distance field (m)
uniform float seed = 0.0;
uniform float tide = 0.0;
uniform vec3 clear_pts[16];           // coves: (x, y, radius) in field units
uniform float clear_amp[16];
uniform int clear_n = 0;
uniform vec2 sonar_pos = vec2(0.0);   // field units
uniform float sonar_r = 0.0;          // field units
uniform float sonar_a = 0.0;

// 6-step biome colour ramp (derived from core Palette, contrast >= 1.8:1).
uniform vec3 col_water = vec3(0.0392, 0.0706, 0.1804);
uniform vec3 col_water_deep = vec3(0.0706, 0.1255, 0.2824);
uniform vec3 col_reef_shadow = vec3(0.2353, 0.1333, 0.3686);
uniform vec3 col_reef = vec3(0.3608, 0.2196, 0.5294);
uniform vec3 col_rim = vec3(0.1765, 0.8863, 0.7686);
uniform vec3 col_highlight = vec3(0.8471, 1.0, 0.9647);

// Biome surface (BiomeDef.surface / julia_amt / caustics). Everything these
// touch is cosmetic: collision only reads `d`, so none of it needs a CPU twin.
// 0 grain · 1 contour · 2 grid · 3 facets · 4 strata
uniform int surface_style = 0;
uniform float julia_amt = 1.0;
uniform float caustics = 0.0;

// Sunlit caustic web: thin bright seams where two warped sine sheets cross zero.
float caustic_web(vec2 p) {
	vec2 w = p * 2.2 + vec2(fd_noise(p * 1.3 + t * 0.12), fd_noise(p * 1.3 - t * 0.1 + 9.0)) * 1.6;
	float a = abs(sin(w.x * 3.1 + t * 0.35));
	float b = abs(sin(w.y * 3.4 - t * 0.28 + w.x * 0.7));
	return pow(1.0 - min(a, b), 7.0);
}

float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

float julia(vec2 z, vec2 c) {
	float it = 0.0;
	for (int i = 0; i < 28; i++) {
		z = vec2(z.x * z.x - z.y * z.y, 2.0 * z.x * z.y) + c;
		if (dot(z, z) > 16.0) {
			break;
		}
		it += 1.0;
	}
	return it / 28.0;
}

// Julia "blooms" scattered across the map: one per 6-unit cell, faded at the
// cell edge. Two layers half a period apart cross-fade with sin^2 weights so
// the filigree zooms forever along with the reef.
float julia_layered(vec2 p) {
	vec2 cell = floor(p / 6.0);
	vec2 local = p - (cell + 0.5) * 6.0;
	float fade = 1.0 - smoothstep(1.4, 2.9, length(local));
	if (fade <= 0.0) {
		return 0.0;
	}
	vec2 c = julia_c + (vec2(fd_hash12(cell), fd_hash12(cell + 7.7)) - 0.5) * 0.06;
	float acc = 0.0;
	for (int j = 0; j < 2; j++) {
		float g = fract(z_fract + float(j) * 0.5);
		float s = 0.55 * exp2(1.0 - g);
		float w = sin(3.14159265 * g);
		float a = t * 0.02 + float(j) * 1.3 + fd_hash12(cell) * 6.28;
		mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		acc += julia(rot * local * s, c) * w * w;
	}
	return acc * fade;
}

vec3 ramp(int i) {
	if (i <= 0) return col_water;
	if (i == 1) return col_water_deep;
	if (i == 2) return col_reef_shadow;
	if (i == 3) return col_reef;
	if (i == 4) return col_rim;
	return col_highlight;
}

// Twin of ChannelNet.sample_m / carve_for: manual bilinear on texel centres.
const float CH_N = 512.0;
const float CH_CELL = 3000.0 / 512.0;
const float CH_AMP = 0.75;
float ch_at(ivec2 ij) {
	return texelFetch(channel_tex, clamp(ij, ivec2(0), ivec2(511)), 0).r;
}
float ch_dist(vec2 pm) {
	vec2 uv = (pm + 1500.0) / CH_CELL - 0.5;
	vec2 fl = floor(uv);
	vec2 f = uv - fl;
	ivec2 ij = ivec2(fl);
	float a = ch_at(ij);
	float b = ch_at(ij + ivec2(1, 0));
	float c = ch_at(ij + ivec2(0, 1));
	float d = ch_at(ij + ivec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float ch_carve(vec2 q) {
	const float M = 30.0;   // metres per field unit
	float w = 0.5 * smoothstep(map_r - FD_RIM_BAND, map_r, length(q));
	float c = CH_AMP * (1.0 - smoothstep(13.0, 32.0, ch_dist(q * M)));
	if (w <= 0.0) {
		return c;
	}
	return mix(c, CH_AMP * (1.0 - smoothstep(13.0, 32.0, ch_dist(-q * M))), w);
}

void fragment() {
	vec2 px = floor(UV * view_size);
	vec2 p = cam + (UV - 0.5) * 2.0 * vec2(view_size.x / view_size.y, 1.0);
	vec2 pw = fd_wrap(p, map_r);
	float d = fd_density_disc(p, map_r, t_reef, z_floor, z_fract, warp_amt, ridge_mix, seed, tide);
	d -= ch_carve(pw);
	for (int ci = 0; ci < 16; ci++) {
		if (ci >= clear_n) {
			break;
		}
		d -= fd_clearing(pw, clear_pts[ci], clear_amp[ci]);
	}
	float edge = d - threshold;
	float jl = julia_layered(pw) * julia_amt;

	float sd = abs(length(p - sonar_pos) - sonar_r);
	float ring = (1.0 - smoothstep(0.0, 0.05, sd)) * sonar_a;
	float inside = (1.0 - smoothstep(sonar_r - 0.02, sonar_r + 0.02, length(p - sonar_pos))) * sonar_a;

	float v;
	if (edge > 0.0) {
		// Reef body: shadow/body ramp, rim-lit edge.
		float interior = clamp(edge / 0.1, 0.0, 1.0);
		float rim_w = surface_style == 2 ? 0.008 : (surface_style == 3 ? 0.035 : 0.018);
		float rim = 1.0 - smoothstep(0.0, rim_w, edge);
		float grain = fd_noise(pw * 34.0 + vec2(t * 0.15, z_fract * 7.0));
		float tex = (grain - 0.5) * 0.08;
		if (surface_style == 1) {
			// Bathymetric contours: glowing iso-lines of reef thickness.
			float band = 0.5 + 0.5 * sin(edge * 160.0 - t * 0.4);
			tex = smoothstep(0.78, 0.94, band) * 0.22 * interior + (grain - 0.5) * 0.02;
		} else if (surface_style == 2) {
			// Masonry / circuit grid: crisp architectural tile lines.
			vec2 g = fract(pw * 6.0);
			float line = step(0.92, max(g.x, g.y));
			float node = step(0.92, g.x) * step(0.92, g.y);
			tex = line * 0.11 + node * 0.08 + (grain - 0.5) * 0.02;
		} else if (surface_style == 3) {
			// Crystalline facets: flat-shaded shards keyed to a coarse lattice.
			vec2 fc = floor(pw * 9.0 + vec2(floor(pw.y * 9.0) * 0.5, 0.0));
			tex = (fd_ihash(ivec2(fc)) - 0.5) * 0.1;
		} else if (surface_style == 4) {
			// Strata: sheared horizontal layers, warped a little by the grain.
			float s = 0.5 + 0.5 * sin(pw.y * 28.0 + grain * 2.2 + pw.x * 1.5);
			tex = (step(0.68, s) * 0.09 - step(s, 0.18) * 0.03) + (grain - 0.5) * 0.03;
		}
		// Interior stays in ramp 2-3 at every thickness so a reef can never
		// dither down to open-water colour (no invisible walls).
		v = mix(0.64, 0.52, interior) + tex + rim * (0.33 + inside * 0.25);
		v = max(v, 0.47);
		v += ring * 0.45;
	} else {
		// Open water: deep-water ramp, faint glow near reefs, Julia filigree.
		float glow = exp(edge * 22.0);
		float fil = clamp(jl * (1.0 - jl) * 4.0, 0.0, 1.0);
		float core = step(0.97, jl);
		v = 0.03 + glow * 0.12 + fil * fil * 0.3 + core * 0.06;   // open water stays ramp 0-1

		v += ring * 0.22 + inside * glow * 0.15;
	}

	// The seam: a faint dotted ring where the disc glues to its antipode.
	float seam = 1.0 - smoothstep(0.0, 0.025, abs(length(p) - map_r));
	v += seam * 0.25 * step(0.5, fract(atan(p.y, p.x) * map_r * 0.5));

	float b = bayer4(px);
	if (surface_style == 3 && edge > 0.0) {
		// Facets: a diagonal hatch instead of the Bayer matrix, for a stark,
		// frozen, stepped ramp.
		b = (mod(px.x + px.y, 4.0) + 0.5) / 4.0;
	}
	int idx = int(floor(clamp(v, 0.0, 1.0) * 5.0 + b - 0.25));
	vec3 col = ramp(clamp(idx, 0, 5));
	if (caustics > 0.0 && edge <= 0.0) {
		// Sunlit caustics: a faint rim-coloured shimmer laid over open water.
		// Kept off the dither ramp so open water never lands on reef steps.
		// Patchy pools of light drifting slowly, never a full-screen mesh, so
		// thin vector creatures stay the brightest lines in open water.
		float pool = smoothstep(0.48, 0.78, fd_noise(pw * 0.55 + vec2(t * 0.025, -t * 0.018) + 40.0));
		float web = caustic_web(pw) * caustics * pool * (1.0 - exp(edge * 22.0) * 0.7);
		col = mix(col, col_rim, clamp(web * 0.17, 0.0, 0.17));
	}

	// Highlight sparks: deep Julia interior hugging the reef edge. Never amber:
	// amber stays reserved for interactables.
	float spark = smoothstep(0.96, 1.0, jl) * (1.0 - smoothstep(0.0, 0.02, abs(edge))) * 0.5;
	if (spark > b) {
		col = col_highlight;
	}
	COLOR = vec4(col, 1.0);
}
