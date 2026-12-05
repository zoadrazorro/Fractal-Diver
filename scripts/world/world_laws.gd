class_name WorldLaws
extends RefCounted
## Rock-solid mathematical laws for Fractal Diver's infinite Abyss hierarchy:
##   - Global Tier T >= 1 -> NG+ cycle c = floor((T-1)/5), tier-in-cycle k in 1..5
##   - Sublevels per tier S(k) = 3 (k <= 3) or 6 (k >= 4)
##   - Closed-form depth intervals: B(k) = 250 * (k - 1) * (k + 2)
##   - Deterministic 32-bit integer seed hierarchy -> small [0, 10) shader keys
##   - Scaling laws from GDD §20 (enemy cap, budget, yield, pressure, Mindvirus)

const METERS_PER_CYCLE := 10000.0
const STATION_NAMES := ["PRIMUS", "FIBONACCI", "EULER", "MANDEL", "RIEMANN"]
const STATION_DEPTHS_K := [400.0, 1600.0, 3300.0, 5600.0, 8200.0]
const SUBLEVEL_NAMES_3 := ["High", "Mid", "Low"]
const SUBLEVEL_NAMES_6 := ["High I", "High II", "Mid I", "Mid II", "Low I", "Low II"]
const _M32 := 0xFFFFFFFF


## Unsigned 32-bit multiply mod 2^32 without int64 overflow.
static func mul32(a: int, b: int) -> int:
	a &= _M32
	b &= _M32
	return (a * (b & 0xFFFF) + (((a * (b >> 16)) & 0xFFFF) << 16)) & _M32


## Murmur3 32-bit avalanche mixer (exact unsigned 32-bit domain).
static func u32_mix(x: int) -> int:
	var h := x & _M32
	h ^= h >> 16
	h = mul32(h, 0x85ebca6b)
	h ^= h >> 13
	h = mul32(h, 0xc2b2ae35)
	h ^= h >> 16
	return h & _M32


## NG+ cycle c >= 0 for global tier T >= 1.
static func tier_cycle(tier: int) -> int:
	return maxi(0, (maxi(1, tier) - 1) / 5)


## Tier-in-cycle k in 1..5 for global tier T >= 1.
static func tier_in_cycle(tier: int) -> int:
	return ((maxi(1, tier) - 1) % 5) + 1


## Number of sublevels in tier T: 3 for k=1..3, 6 for k=4..5.
static func sublevel_count(tier: int) -> int:
	return 6 if tier_in_cycle(tier) >= 4 else 3


## Sublevel index hosting the Benthic Station (first Mid sublevel: 1 or 2).
static func station_sublevel(tier: int) -> int:
	return 2 if sublevel_count(tier) == 6 else 1


## Human-readable sublevel name.
static func sublevel_name(tier: int, sublevel: int) -> String:
	var n := sublevel_count(tier)
	var s := clampi(sublevel, 0, n - 1)
	return SUBLEVEL_NAMES_6[s] if n == 6 else SUBLEVEL_NAMES_3[s]


## Human-readable Benthic Station name for global tier T.
static func station_name(tier: int) -> String:
	var c := tier_cycle(tier)
	var k := tier_in_cycle(tier)
	var base: String = STATION_NAMES[k - 1]
	return base if c == 0 else "%s %s" % [base, roman(c + 1)]


## Roman numeral formatter (for Tiers and Orders).
static func roman(n: int) -> String:
	if n <= 0:
		return "0"
	var vals := [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
	var syms := ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
	var out := ""
	var rem := n
	for i in vals.size():
		while rem >= vals[i]:
			out += syms[i]
			rem -= vals[i]
	return out


## Base depth floor within a cycle for tier-in-cycle k in 1..6:
##   B(k) = 250 * (k - 1) * (k + 2) -> [0, 1000, 2500, 4500, 7000, 10000] m.
static func cycle_floor_m(k: int) -> float:
	return 250.0 * float((k - 1) * (k + 2))


## Thickness of tier-in-cycle k: Delta(k) = 500 * (k + 1) -> [1000..3000] m.
static func tier_span_m(k: int) -> float:
	return 500.0 * float(k + 1)


## Global depth interval [min_m, max_m] for tier T >= 1.
static func tier_depth_bounds(tier: int) -> Vector2:
	var c := tier_cycle(tier)
	var k := tier_in_cycle(tier)
	var base := float(c) * METERS_PER_CYCLE + cycle_floor_m(k)
	return Vector2(base, base + tier_span_m(k))


## Global depth interval [min_m, max_m] for (tier, sublevel).
static func sublevel_depth_bounds(tier: int, sublevel: int) -> Vector2:
	var n := sublevel_count(tier)
	var s := clampi(sublevel, 0, n - 1)
	var tb := tier_depth_bounds(tier)
	var step := (tb.y - tb.x) / float(n)
	return Vector2(tb.x + step * float(s), tb.x + step * float(s + 1))


## Midpoint depth (m) for (tier, sublevel).
static func sublevel_mid_depth(tier: int, sublevel: int) -> float:
	var b := sublevel_depth_bounds(tier, sublevel)
	return 0.5 * (b.x + b.y)


## Nominal Benthic Station depth (m) for global tier T.
static func station_depth_m(tier: int) -> float:
	var c := tier_cycle(tier)
	var k := tier_in_cycle(tier)
	return float(c) * METERS_PER_CYCLE + STATION_DEPTHS_K[k - 1]


## Inverse mapping: given a depth in metres, return {tier, sublevel, depth_m}.
static func location_at_depth(depth_m: float) -> Dictionary:
	var d := maxf(0.0, depth_m)
	var c := int(floor(d / METERS_PER_CYCLE))
	var local_d := d - float(c) * METERS_PER_CYCLE
	var k := 1
	while k < 5 and local_d >= cycle_floor_m(k + 1):
		k += 1
	var t := c * 5 + k
	var n := sublevel_count(t)
	var tb := tier_depth_bounds(t)
	var frac := clampf((d - tb.x) / maxf(tb.y - tb.x, 1.0), 0.0, 0.999999)
	var s := clampi(int(floor(frac * float(n))), 0, n - 1)
	return {"tier": t, "sublevel": s, "cycle": c, "k": k, "depth_m": d}


## Deterministic 31-bit positive integer seed for disc (world_seed, tier, sublevel).
static func disc_seed(world_seed: int, tier: int, sublevel: int) -> int:
	var h := u32_mix(world_seed ^ 0x517cc1b7)
	h = u32_mix(h ^ mul32(maxi(1, tier), 0x9e3779b9))
	h = u32_mix(h ^ mul32(maxi(0, sublevel) + 1, 0x85ebca6b))
	return (h & 0x7FFFFFFF) | 1


## Small float key in [0, 10) for reef noise offsets (keeps 32-bit GPU floats exact).
static func seed_key_from_disc(d_seed: int) -> float:
	var h := u32_mix(d_seed ^ 0x9e3779b9)
	return float(h & 0xFFFFFF) / 16777216.0 * 10.0


## Small float key in [0, 10) for Tide micro-reef offsets.
static func tide_key_from_disc(d_seed: int, tide: int) -> float:
	var h := u32_mix(d_seed ^ u32_mix(tide + 0x243f6a88))
	return float(h & 0xFFFFFF) / 16777216.0 * 10.0


# ── GDD §20 Scaling laws ───────────────────────────────────────────────────────

static func enemy_hp_mult(tier: int) -> float:
	return pow(1.42, float(maxi(1, tier) - 1))


static func enemy_damage_mult(tier: int) -> float:
	return pow(1.36, float(maxi(1, tier) - 1))


static func enemy_count_cap(tier: int) -> int:
	return 3 + 3 * tier_in_cycle(tier) + tier_cycle(tier)


static func spawn_budget_per_min(tier: int) -> float:
	var c := tier_cycle(tier)
	var k := tier_in_cycle(tier)
	return 20.0 * pow(float(k), 1.5) * pow(1.1, float(c))


static func mineral_yield_mult(tier: int) -> float:
	return pow(1.25, float(maxi(1, tier) - 1))


static func price_mult(tier: int) -> float:
	return pow(1.55, float(maxi(1, tier) - 1))


static func mindvirus_chance(tier: int) -> float:
	var c := tier_cycle(tier)
	var k := tier_in_cycle(tier)
	return minf(0.20, maxf(0.0, 0.03 * float(k - 2 + c)))
