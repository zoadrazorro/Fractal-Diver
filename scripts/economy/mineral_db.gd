class_name MineralDB
extends RefCounted
## Static mineral database & §20 runtime price/distribution helpers for Fractal Diver's
## five math-techno ores (GDD §8.1, §20).

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const PaletteScript := preload("res://scripts/autoload/palette.gd")

const IDS: Array[String] = ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]
const MAX_SCALED_TIER := 25

const MINERALS := {
	"primeite": {"tier": 1, "name": "Primeite", "base_value": 8},   # all ores x2 (M2 playtest 2026-12-05)
	"fibonite": {"tier": 2, "name": "Fibonite", "base_value": 22},
	"eulerium": {"tier": 3, "name": "Eulerium", "base_value": 60},
	"mandelbrite": {"tier": 4, "name": "Mandelbrite", "base_value": 160},
	"zetacite": {"tier": 5, "name": "Zetacite", "base_value": 420},
}


## Returns true if `id` is a valid mineral identifier.
static func has_mineral(id: String) -> bool:
	return MINERALS.has(id)


## Returns all mineral IDs ordered by Tier I..V.
static func all_ids() -> Array[String]:
	return IDS.duplicate()


## Signature mineral ID for any global tier T >= 1 (wraps across NG+ cycles).
static func id_for_tier(tier: int) -> String:
	var k: int = WorldLawsScript.tier_in_cycle(tier)
	return IDS[k - 1]


## Base tier (1..5) of a mineral ID; defaults to 1 for unknown IDs.
static func tier_for(id: String) -> int:
	if MINERALS.has(id):
		return int(MINERALS[id].tier)
	return 1


## Display name of a mineral ID; defaults to "Primeite".
static func name_for(id: String) -> String:
	if MINERALS.has(id):
		return String(MINERALS[id].name)
	return "Primeite"


## Unscaled Tier I base value in Qbits.
static func base_value_for(id: String) -> int:
	if MINERALS.has(id):
		return int(MINERALS[id].base_value)
	return 4


## Runtime Qbit value per unit at `global_tier`, using §20 `1.55^(T-1)` scaling
## capped cleanly at MAX_SCALED_TIER to prevent integer overflow.
static func value_for(id: String, global_tier: int = 1) -> int:
	var base := base_value_for(id)
	var t := clampi(global_tier, 1, MAX_SCALED_TIER)
	var mult: float = WorldLawsScript.price_mult(t)
	return maxi(1, int(round(float(base) * mult)))


## Strict Palette-derived vector colour for each mineral tier.
static func color_for(id: String) -> Color:
	match id:
		"primeite":
			return PaletteScript.FOAM.lerp(PaletteScript.TEAL, 0.30)
		"fibonite":
			return PaletteScript.AMBER
		"eulerium":
			return PaletteScript.TEAL
		"mandelbrite":
			return PaletteScript.VIOLET.lerp(PaletteScript.AMBER, 0.35)
		"zetacite":
			return PaletteScript.VIOLET.lerp(PaletteScript.FOAM, 0.55)
		_:
			return PaletteScript.FOAM.lerp(PaletteScript.TEAL, 0.30)


## Picks a mineral ID for `(tier, sublevel)`, strongly biasing the tier's
## signature mineral while mixing in shallower trace ores.
static func pick_for_sublevel(rng: RandomNumberGenerator, tier: int, sublevel: int) -> String:
	var k: int = WorldLawsScript.tier_in_cycle(tier)
	var sig_id: String = IDS[k - 1]
	if rng == null or k <= 1:
		return sig_id
	var n_sub: int = WorldLawsScript.sublevel_count(tier)
	var s := clampi(sublevel, 0, n_sub - 1)
	var depth_frac := float(s) / float(maxi(1, n_sub - 1))
	var sig_w := lerpf(0.62, 0.78, depth_frac)
	var roll := rng.randf()
	if roll < sig_w:
		return sig_id
	if k == 2:
		return IDS[0]
	var rem_w := 1.0 - sig_w
	var prev_w := rem_w * 0.65
	if roll < sig_w + prev_w:
		return IDS[k - 2]
	var trace_idx := rng.randi_range(0, k - 3)
	return IDS[trace_idx]
