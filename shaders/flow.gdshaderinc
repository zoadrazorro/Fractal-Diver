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

// Endless-zoom reef density. Octaves are indexed by absolute number n so that
// when z_fract wraps 1 -> 0 every octave hands its content to its neighbour:
// the zoom is seamless and never runs out of float precision.
//
// Seed vs Tide: coarse octaves take their offsets from the world SEED (fixed,
// learnable); finer octaves blend toward offsets from the TIDE index, which
// re-rolls on every dock. The blend is a function of the octave's scale k, so
// the zoom stays seamless. A very coarse macro layer (seed only) gives the
// map recognisable continents and basins.
float fd_density(vec2 p, float t, float z_floor, float z_fract, float warp_amt, float ridge_mix, float seed, float tide) {
	vec2 q = p + fd_flow(p, t) * warp_amt;
	float sum = 0.0;
	float wsum = 0.0;
	for (int i = 0; i <= FD_OCTAVES; i++) {
		float fi = float(i);
		float n = z_floor + fi;
		float k = fi - z_fract;
		float w = smoothstep(-1.0, 0.0, k) * (1.0 - smoothstep(float(FD_OCTAVES) - 1.0, float(FD_OCTAVES), k));
		float amp = pow(FD_PERSIST, k) * w;
		float freq = FD_BASE_FREQ * exp2(k);
		vec2 off = fd_oct_off[i];
		float v = fd_noise(q * freq + off);
		v = mix(v, 0.86 - abs(2.0 * v - 1.0), ridge_mix);
		sum += v * amp;
		wsum += amp;
	}
	float macro = fd_noise(p / 12.0 + vec2(seed * 0.71, seed * 0.39)) * 0.65
			+ fd_noise(p / 5.0 + vec2(seed * 0.23, 3.0 + seed * 0.53)) * 0.35;
	return sum / max(wsum, 1e-4) + (macro - 0.5) * FD_MACRO_GAIN;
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
