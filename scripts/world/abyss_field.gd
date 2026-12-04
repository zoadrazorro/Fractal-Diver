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
	# p3 += dot(p3, p3.yzx + 33.33)
	var d := a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33)
	a += d
	b += d
	c += d
	return _fract((a + b) * c)


const _M32 := 0xFFFFFFFF


## 32-bit unsigned multiply (mod 2^32) without 64-bit overflow.
static func _mul32(a: int, b: int) -> int:
	return (a * (b & 0xFFFF) + (((a * (b >> 16)) & 0xFFFF) << 16)) & _M32


## Integer lattice hash: bit-identical twin of fd_ihash in the shader.
## The 32-bit multiplies are written out (split into 16-bit halves so they
## never overflow int64) because function calls are slow in GDScript.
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


static func density(p: Vector2, t: float, zoom_log: float, warp_amt: float, ridge_mix: float, seed := 0.0, tide := 0.0) -> float:
	var q := p + flow(p, t) * warp_amt
	var z_floor := floorf(zoom_log)
	var z_fract := zoom_log - z_floor
	var sum := 0.0
	var wsum := 0.0
	for i in range(OCTAVES + 1):
		var n := z_floor + i
		var k := i - z_fract
		var w := smoothstep(-1.0, 0.0, k) * (1.0 - smoothstep(OCTAVES - 1.0, float(OCTAVES), k))
		var amp := pow(PERSIST, k) * w
		var freq := BASE_FREQ * pow(2.0, k)
		var off := octave_offset(n, k, seed, tide)
		var v := noise(q * freq + off)
		v = lerpf(v, 0.86 - absf(2.0 * v - 1.0), ridge_mix)
		sum += v * amp
		wsum += amp
	var macro := noise(p / 12.0 + Vector2(seed * 0.71, seed * 0.39)) * 0.65 \
			+ noise(p / 5.0 + Vector2(seed * 0.23, 3.0 + seed * 0.53)) * 0.35
	return sum / maxf(wsum, 1e-4) + (macro - 0.5) * MACRO_GAIN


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


static func density_disc(p: Vector2, t: float, zoom_log: float, warp_amt: float, ridge_mix: float, seed := 0.0, tide := 0.0) -> float:
	var q := wrap_disc(p, R_UNITS)
	var w := 0.5 * smoothstep(R_UNITS - RIM_BAND, R_UNITS, q.length())
	var a := density(q, t, zoom_log, warp_amt, ridge_mix, seed, tide)
	if w <= 0.0:
		return a
	return lerpf(a, density(-q, t, zoom_log, warp_amt, ridge_mix, seed, tide), w)


static func flow_disc(p: Vector2, t: float) -> Vector2:
	var q := wrap_disc(p, R_UNITS)
	return flow(q, t) * (1.0 - smoothstep(R_UNITS - RIM_BAND, R_UNITS, q.length()))


## Scale a world point about `center` by the zoom factor of this frame.
static func zoom_point(pt: Vector2, center: Vector2, factor: float) -> Vector2:
	return center + (pt - center) * factor
