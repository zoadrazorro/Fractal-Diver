class_name AbyssField
extends RefCounted
## CPU twin of shaders/flow.gdshaderinc. Keep the two in sync.
## World space is pixels with the origin at the map centre ("the Eye").
## Field space: 1 unit = UNIT pixels = 30 m (half the screen height).

const PX_PER_M := 18.0
const UNIT := 540.0
const MAP_RADIUS_M := 1500.0                            # 3,000 m diameter
const MAP_RADIUS_PX := MAP_RADIUS_M * PX_PER_M
const R_UNITS := MAP_RADIUS_PX / UNIT                    # 50 field units
const RIM_BAND := 2.0
const OCTAVES := 6
const BASE_FREQ := 1.3
const PERSIST := 0.68
const MACRO_GAIN := 0.16


static func _fract(x: float) -> float:
	return x - floor(x)


static func hash12(p: Vector2) -> float:
	var a := _fract(p.x * 0.1031)
	var b := _fract(p.y * 0.1031)
	var c := a
	var d := a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33)
	a += d
	b += d
	c += d
	return _fract((a + b) * c)


const _M32 := 0xFFFFFFFF


## Integer lattice hash: bit-identical twin of fd_ihash in the shader.
static func ihash(x: int, y: int) -> float:
	x &= _M32
	y &= _M32
	var hx := (x * 0xb343 + (((x * 0x8da6) & 0xFFFF) << 16)) & _M32
	var hy := (y * 0x3841 + (((y * 0xd816) & 0xFFFF) << 16)) & _M32
	var h := hx ^ hy
	h ^= h >> 13
	h = (h * 0xca6b + (((h * 0x85eb) & 0xFFFF) << 16)) & _M32
	h ^= h >> 16
	return float(h >> 8) / 16777215.0


static func noise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	var u := Vector2(f.x * f.x * (3.0 - 2.0 * f.x), f.y * f.y * (3.0 - 2.0 * f.y))
	var ix := int(i.x)
	var iy := int(i.y)
	var a := ihash(ix, iy)
	var b := ihash(ix + 1, iy)
	var c := ihash(ix, iy + 1)
	var d := ihash(ix + 1, iy + 1)
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


static func potential(p: Vector2, t: float) -> float:
	return noise(p * 0.9 + Vector2(t * 0.05, t * 0.03)) \
		+ 0.5 * noise(p * 1.7 - Vector2(t * 0.04, -t * 0.02) + Vector2(17.0, 5.0))


static func flow(p: Vector2, t: float) -> Vector2:
	var e := 0.01
	var c := potential(p, t)
	var dx := (potential(p + Vector2(e, 0.0), t) - c) / e
	var dy := (potential(p + Vector2(0.0, e), t) - c) / e
	return Vector2(dy, -dx)


static func density(
	p: Vector2, t: float, zoom_log: float, warp_amt: float, ridge_mix: float,
	seed := 0.0, tide := 0.0,
	persist := PERSIST, macro_gain := MACRO_GAIN, aniso := Vector2.ONE,
	rect_mix := 0.0, hex_mix := 0.0, cantor_mix := 0.0,
	spiral_amt := 0.0, radial_amt := 0.0, density_bias := 0.0, cell_mix := 0.0
) -> float:
	var q := p + flow(p, t) * warp_amt
	if spiral_amt > 0.001:
		var r := p.length()
		var sw_ang := spiral_amt * (1.25 / (1.0 + 0.14 * r) + 0.35 * (potential(p * 0.4, t) - 0.75))
		var cs := cos(sw_ang)
		var sn := sin(sw_ang)
		q = Vector2(q.x * cs - q.y * sn, q.x * sn + q.y * cs)
	q = Vector2(q.x * aniso.x, q.y * aniso.y)

	var z_floor := floorf(zoom_log)
	var z_fract := zoom_log - z_floor
	var sum := 0.0
	var wsum := 0.0
	var p_clamp := maxf(persist, 0.1)
	for i in range(OCTAVES + 1):
		var n := z_floor + i
		var k := i - z_fract
		var w := smoothstep(-1.0, 0.0, k) * (1.0 - smoothstep(OCTAVES - 1.0, float(OCTAVES), k))
		var amp := pow(p_clamp, k) * w
		var freq := BASE_FREQ * pow(2.0, k)
		var off := octave_offset(n, k, seed, tide)
		var u := q * freq + off
		var v_fbm := noise(u)
		var v := lerpf(v_fbm, clampf(0.86 - absf(2.0 * v_fbm - 1.0), 0.0, 1.0), ridge_mix)
		# Coarse octaves (k <~ 2) carry the big shapes: let the geometric modes
		# dominate there, with less FBM softening, so corridors stay crisp.
		var coarse := 1.0 - smoothstep(1.5, 3.0, k)
		if rect_mix > 0.001:
			var cu := Vector2(_fract(u.x * 0.5), _fract(u.y * 0.5))
			var mbox := maxf(absf(cu.x - 0.5), absf(cu.y - 0.5)) * 2.0
			var v_rect := smoothstep(0.28, 0.44, mbox) * lerpf(0.62 + 0.38 * v_fbm, 1.0, 0.6 * coarse)
			v = lerpf(v, v_rect, clampf(rect_mix * (1.0 + 0.45 * coarse), 0.0, 1.0))
		if hex_mix > 0.001:
			var h1 := absf(_fract(u.x * 0.65) - 0.5) * 2.0
			var h2 := absf(_fract((u.x * 0.5 + u.y * 0.8660254) * 0.65) - 0.5) * 2.0
			var h3 := absf(_fract((-u.x * 0.5 + u.y * 0.8660254) * 0.65) - 0.5) * 2.0
			var v_hex := clampf(1.0 - minf(minf(h1, h2), h3) * 1.35, 0.0, 1.0) * lerpf(0.55 + 0.45 * v_fbm, 1.0, 0.6 * coarse)
			v = lerpf(v, v_hex, clampf(hex_mix * (1.0 + 0.45 * coarse), 0.0, 1.0))
		var cw := cell_mix * coarse
		if cw > 0.001:
			var v_cell := clampf(cell_f1(u * 0.5) * 1.45, 0.0, 1.0) * (0.6 + 0.4 * v_fbm)
			v = lerpf(v, v_cell, cw)
		if cantor_mix > 0.001:
			var notch := smoothstep(0.18, 0.42, absf(2.0 * v_fbm - 1.0))
			var v_can := pow(maxf(v_fbm, 1e-4), 1.45) * (0.35 + 0.65 * notch)
			v = lerpf(v, v_can, cantor_mix)
		sum += v * amp
		wsum += amp

	var macro := noise(p / 12.0 + Vector2(seed * 0.71, seed * 0.39)) * 0.65 \
			+ noise(p / 5.0 + Vector2(seed * 0.23, 3.0 + seed * 0.53)) * 0.35
	var d := sum / maxf(wsum, 1e-4) + (macro - 0.5) * macro_gain + density_bias
	if radial_amt > 0.001:
		var rp := p.length()
		var ang := atan2(p.y, p.x) if rp > 1e-4 else 0.0
		var spokes := 0.5 + 0.5 * cos(ang * 12.0 + sin(rp * 0.4) * 0.8)
		var rings := 0.5 + 0.5 * cos(rp * 1.25)
		var rad_wave := (spokes * 0.6 + rings * 0.4 - 0.5) * smoothstep(0.0, 0.4, rp)
		d += radial_amt * 0.24 * rad_wave
	return clampf(d, 0.0, 1.0)


## Worley F1: distance to the nearest jittered lattice feature point.
## Feature points come from the integer hash, so the GPU twin (fd_cell_f1)
## matches. Low inside a cell (open basins), high on cell borders (reef walls).
static func cell_f1(p: Vector2) -> float:
	var fl := p.floor()
	var ix := int(fl.x)
	var iy := int(fl.y)
	var f := p - fl
	var best := 8.0
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var fx := ox + 0.1 + 0.8 * ihash(ix + ox, iy + oy)
			var fy := oy + 0.1 + 0.8 * ihash(ix + ox + 127, iy + oy + 311)
			best = minf(best, Vector2(fx - f.x, fy - f.y).length())
	return best


## Biome current layered on the curl flow (GDD §4.7). Gameplay only: it
## pushes the sub, creatures and ribbons, and never warps the reef, so the
## shader needs no twin. Both modes are divergence-free.
##   "gyre":  tangential swirl around the Eye.
##   "shear": alternating horizontal jet streams.
static func biome_current(p: Vector2, mode: String, amt: float) -> Vector2:
	if amt <= 0.0:
		return Vector2.ZERO
	match mode:
		"gyre":
			return Vector2(-p.y, p.x) / (1.0 + p.length()) * amt
		"shear":
			return Vector2(sin(p.y * 0.8), 0.0) * amt
	return Vector2.ZERO


## Noise offset for absolute octave n at scale k. Coarse octaves (small k) use
## the SEED offset; finer ones blend to the TIDE offset. The shader receives
## these precomputed (octave_offsets) so CPU and GPU reefs are identical.
static func octave_offset(n: float, k: float, seed: float, tide: float) -> Vector2:
	var off_s := Vector2(hash12(Vector2(n, 1.7 + seed)) * 97.0, hash12(Vector2(n, 9.3 + seed)) * 89.0)
	var off_t := Vector2(hash12(Vector2(n + 0.5, 3.1 + seed + tide)) * 97.0,
			hash12(Vector2(n + 0.5, 5.7 + seed + tide)) * 89.0)
	return off_s.lerp(off_t, smoothstep(1.5, 3.0, k))


static func octave_offsets(zoom_log: float, seed: float, tide: float) -> PackedVector2Array:
	var z_floor := floorf(zoom_log)
	var z_fract := zoom_log - z_floor
	var out := PackedVector2Array()
	for i in range(OCTAVES + 1):
		out.append(octave_offset(z_floor + i, i - z_fract, seed, tide))
	return out


## Cove: carve open water around c = (x, y, radius) in field units.
static func clearing(p: Vector2, c: Vector3, amp: float) -> float:
	return amp * (1.0 - smoothstep(c.z * 0.45, c.z, p.distance_to(Vector2(c.x, c.y))))


# ── Abyss Disc topology (real projective plane) ──────────────────────────────

## Map a point beyond the rim to its glued point inside the disc.
## Works in any units as long as `r_max` is in the same units.
static func wrap_disc(p: Vector2, r_max: float) -> Vector2:
	var r := p.length()
	if r <= r_max:
		return p
	var rr := minf(r, 2.0 * r_max - 0.001)
	return -p / r * (2.0 * r_max - rr)


## Velocity after crossing the rim at `p`: keep the radial part, flip the
## tangential part (the seam reverses orientation, so you come back mirrored).
static func mirror_velocity(v: Vector2, p: Vector2) -> Vector2:
	var rhat := p.normalized()
	var radial := rhat * v.dot(rhat)
	return radial - (v - radial)


static func density_disc(
	p: Vector2, t: float, zoom_log: float, warp_amt: float, ridge_mix: float,
	seed := 0.0, tide := 0.0,
	persist := PERSIST, macro_gain := MACRO_GAIN, aniso := Vector2.ONE,
	rect_mix := 0.0, hex_mix := 0.0, cantor_mix := 0.0,
	spiral_amt := 0.0, radial_amt := 0.0, density_bias := 0.0, cell_mix := 0.0
) -> float:
	var q := wrap_disc(p, R_UNITS)
	var w := 0.5 * smoothstep(R_UNITS - RIM_BAND, R_UNITS, q.length())
	var a := density(q, t, zoom_log, warp_amt, ridge_mix, seed, tide,
		persist, macro_gain, aniso, rect_mix, hex_mix, cantor_mix, spiral_amt, radial_amt, density_bias, cell_mix)
	if w <= 0.0:
		return a
	var b := density(-q, t, zoom_log, warp_amt, ridge_mix, seed, tide,
		persist, macro_gain, aniso, rect_mix, hex_mix, cantor_mix, spiral_amt, radial_amt, density_bias, cell_mix)
	return lerpf(a, b, w)


static func flow_disc(p: Vector2, t: float, mode := "", amt := 0.0) -> Vector2:
	var q := wrap_disc(p, R_UNITS)
	return (flow(q, t) + biome_current(q, mode, amt)) * (1.0 - smoothstep(R_UNITS - RIM_BAND, R_UNITS, q.length()))


## Scale a world point about `center` by the zoom factor of this frame.
static func zoom_point(pt: Vector2, center: Vector2, factor: float) -> Vector2:
	return center + (pt - center) * factor
