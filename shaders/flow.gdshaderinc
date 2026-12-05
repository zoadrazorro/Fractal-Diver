// Shared abyss math. MUST stay in sync with scripts/world/abyss_field.gd (CPU twin
// used for collision and current advection).
//
// Field space "p": origin at screen centre, 1 unit = half the screen height.

float fd_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Integer lattice hash: bit-identical on the GPU and in GDScript, so the drawn
// reef and the collision reef can't drift apart (a float hash in 32-bit
// precision did, wherever density hovers near the threshold).
float fd_ihash(ivec2 c) {
	uint h = uint(c.x) * 0x8da6b343u ^ uint(c.y) * 0xd8163841u;
	h = (h ^ (h >> 13u)) * 0x85ebca6bu;
	h ^= h >> 16u;
	return float(h >> 8u) / 16777215.0;
}

float fd_noise(vec2 p) {
	vec2 fl = floor(p);
	ivec2 i = ivec2(fl);
	vec2 f = p - fl;
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = fd_ihash(i);
	float b = fd_ihash(i + ivec2(1, 0));
	float c = fd_ihash(i + ivec2(0, 1));
	float d = fd_ihash(i + ivec2(1, 1));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Scalar potential whose curl is the ocean current.
float fd_potential(vec2 p, float t) {
	return fd_noise(p * 0.9 + vec2(t * 0.05, t * 0.03))
		+ 0.5 * fd_noise(p * 1.7 - vec2(t * 0.04, -t * 0.02) + vec2(17.0, 5.0));
}

// Divergence-free (curl) flow field.
vec2 fd_flow(vec2 p, float t) {
	float e = 0.01;
	float c = fd_potential(p, t);
	float dx = (fd_potential(p + vec2(e, 0.0), t) - c) / e;
	float dy = (fd_potential(p + vec2(0.0, e), t) - c) / e;
	return vec2(dy, -dx);
}

const int FD_OCTAVES = 6;
const float FD_BASE_FREQ = 1.3;
const float FD_PERSIST = 0.68;
const float FD_MACRO_GAIN = 0.16;   // seed "geography": reef continents vs open basins

// Per-octave noise offsets, computed on the CPU (AbyssField.octave_offsets)
// and uploaded every frame. Hashing them here in 32-bit floats and scaling by
// ~97 shifted the drawn reef metres away from the collision reef.
uniform vec2 fd_oct_off[7];

// Biome morphology parameters (twin of BiomeDef / AbyssField.density).
uniform float fd_persist = 0.68;
uniform float fd_macro_gain = 0.16;
uniform vec2 fd_aniso = vec2(1.0, 1.0);
uniform float fd_rect_mix = 0.0;
uniform float fd_hex_mix = 0.0;
uniform float fd_cantor_mix = 0.0;
uniform float fd_spiral_amt = 0.0;
uniform float fd_radial_amt = 0.0;
uniform float fd_density_bias = 0.0;
uniform float fd_cell_mix = 0.0;

// Worley F1 (twin of AbyssField.cell_f1): integer-hashed feature points.
float fd_cell_f1(vec2 p) {
	vec2 fl = floor(p);
	ivec2 i = ivec2(fl);
	vec2 f = p - fl;
	float best = 8.0;
	for (int oy = -1; oy <= 1; oy++) {
		for (int ox = -1; ox <= 1; ox++) {
			ivec2 c = i + ivec2(ox, oy);
			float fx = float(ox) + 0.1 + 0.8 * fd_ihash(c);
			float fy = float(oy) + 0.1 + 0.8 * fd_ihash(c + ivec2(127, 311));
			best = min(best, length(vec2(fx, fy) - f));
		}
	}
	return best;
}

// Endless-zoom reef density. Octaves are indexed by absolute number n so that
// when z_fract wraps 1 -> 0 every octave hands its content to its neighbour:
// the zoom is seamless and never runs out of float precision.
// Output is bounded to [0.0, 1.0] before channel/cove carving so ChannelNet
// (AMP = 0.75) mathematically guarantees open water in every channel core.
float fd_density(vec2 p, float t, float z_floor, float z_fract, float warp_amt, float ridge_mix, float seed, float tide) {
	vec2 q = p + fd_flow(p, t) * warp_amt;
	if (fd_spiral_amt > 0.001) {
		float r = length(p);
		float sw_ang = fd_spiral_amt * (1.25 / (1.0 + 0.14 * r) + 0.35 * (fd_potential(p * 0.4, t) - 0.75));
		float cs = cos(sw_ang);
		float sn = sin(sw_ang);
		q = vec2(q.x * cs - q.y * sn, q.x * sn + q.y * cs);
	}
	q = vec2(q.x * fd_aniso.x, q.y * fd_aniso.y);

	float sum = 0.0;
	float wsum = 0.0;
	float p_clamp = max(fd_persist, 0.1);
	for (int i = 0; i <= FD_OCTAVES; i++) {
		float fi = float(i);
		float n = z_floor + fi;
		float k = fi - z_fract;
		float w = smoothstep(-1.0, 0.0, k) * (1.0 - smoothstep(float(FD_OCTAVES) - 1.0, float(FD_OCTAVES), k));
		float amp = pow(p_clamp, k) * w;
		float freq = FD_BASE_FREQ * exp2(k);
		vec2 off = fd_oct_off[i];
		vec2 u = q * freq + off;
		float v_fbm = fd_noise(u);
		float v = mix(v_fbm, clamp(0.86 - abs(2.0 * v_fbm - 1.0), 0.0, 1.0), ridge_mix);
		// Coarse octaves carry the big shapes: geometric modes dominate there.
		float coarse = 1.0 - smoothstep(1.5, 3.0, k);
		if (fd_rect_mix > 0.001) {
			vec2 cu = fract(u * 0.5);
			float mbox = max(abs(cu.x - 0.5), abs(cu.y - 0.5)) * 2.0;
			float v_rect = smoothstep(0.28, 0.44, mbox) * mix(0.62 + 0.38 * v_fbm, 1.0, 0.6 * coarse);
			v = mix(v, v_rect, clamp(fd_rect_mix * (1.0 + 0.45 * coarse), 0.0, 1.0));
		}
		if (fd_hex_mix > 0.001) {
			float h1 = abs(fract(u.x * 0.65) - 0.5) * 2.0;
			float h2 = abs(fract((u.x * 0.5 + u.y * 0.8660254) * 0.65) - 0.5) * 2.0;
			float h3 = abs(fract((-u.x * 0.5 + u.y * 0.8660254) * 0.65) - 0.5) * 2.0;
			float v_hex = clamp(1.0 - min(min(h1, h2), h3) * 1.35, 0.0, 1.0) * mix(0.55 + 0.45 * v_fbm, 1.0, 0.6 * coarse);
			v = mix(v, v_hex, clamp(fd_hex_mix * (1.0 + 0.45 * coarse), 0.0, 1.0));
		}
		float cw = fd_cell_mix * coarse;
		if (cw > 0.001) {
			float v_cell = clamp(fd_cell_f1(u * 0.5) * 1.45, 0.0, 1.0) * (0.6 + 0.4 * v_fbm);
			v = mix(v, v_cell, cw);
		}
		if (fd_cantor_mix > 0.001) {
			float notch = smoothstep(0.18, 0.42, abs(2.0 * v_fbm - 1.0));
			float v_can = pow(max(v_fbm, 1e-4), 1.45) * (0.35 + 0.65 * notch);
			v = mix(v, v_can, fd_cantor_mix);
		}
		sum += v * amp;
		wsum += amp;
	}
	float macro = fd_noise(p / 12.0 + vec2(seed * 0.71, seed * 0.39)) * 0.65
			+ fd_noise(p / 5.0 + vec2(seed * 0.23, 3.0 + seed * 0.53)) * 0.35;
	float d = sum / max(wsum, 1e-4) + (macro - 0.5) * fd_macro_gain + fd_density_bias;
	if (fd_radial_amt > 0.001) {
		float rp = length(p);
		float ang = (rp > 1e-4) ? atan(p.y, p.x) : 0.0;
		float spokes = 0.5 + 0.5 * cos(ang * 12.0 + sin(rp * 0.4) * 0.8);
		float rings = 0.5 + 0.5 * cos(rp * 1.25);
		float rad_wave = (spokes * 0.6 + rings * 0.4 - 0.5) * smoothstep(0.0, 0.4, rp);
		d += fd_radial_amt * 0.24 * rad_wave;
	}
	return clamp(d, 0.0, 1.0);
}

// Coves: carve open water around a point (x, y, radius) — keeps the station
// and deposits reachable whatever the Tide does.
float fd_clearing(vec2 p, vec3 c, float amp) {
	return amp * (1.0 - smoothstep(c.z * 0.45, c.z, length(p - c.xy)));
}

// ── Abyss Disc topology ────────────────────────────────────────────────────
// Each depth is a disc of radius R (field units) whose rim is glued to its
// antipode: the real projective plane. A point at radius r > R maps to radius
// 2R - r on the opposite side (orientation reverses: you come back mirrored).
const float FD_RIM_BAND = 2.0;

vec2 fd_wrap(vec2 p, float R) {
	float r = length(p);
	if (r <= R) {
		return p;
	}
	float rr = min(r, 2.0 * R - 0.001);
	return -p / r * (2.0 * R - rr);
}

// Density that is antipodally symmetric at the rim, so the seam is invisible.
float fd_density_disc(vec2 p, float R, float t, float z_floor, float z_fract, float warp_amt, float ridge_mix, float seed, float tide) {
	vec2 q = fd_wrap(p, R);
	float w = 0.5 * smoothstep(R - FD_RIM_BAND, R, length(q));
	float a = fd_density(q, t, z_floor, z_fract, warp_amt, ridge_mix, seed, tide);
	if (w <= 0.0) {
		return a;
	}
	return mix(a, fd_density(-q, t, z_floor, z_fract, warp_amt, ridge_mix, seed, tide), w);
}

// Currents fade to slack water at the rim (a curl field can't survive the
// orientation flip of the seam).
vec2 fd_flow_disc(vec2 p, float R, float t) {
	vec2 q = fd_wrap(p, R);
	return fd_flow(q, t) * (1.0 - smoothstep(R - FD_RIM_BAND, R, length(q)));
}
