class_name ArtifactLayout
extends RefCounted
## Procedural geometry, self-gluing topology wrapping, fractal-family biomes,
## and seeded multi-stratum layouts for M4 Artifact Dives (GDD §4.5, §5.2–5.5, §6.2).

const AbyssFieldScript := preload("res://scripts/world/abyss_field.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const ArtifactStubScript := preload("res://scripts/world/artifact_dive_stub.gd")
const MineralDBScript := preload("res://scripts/economy/mineral_db.gd")

const FRACTAL_FAMILIES: Array[String] = [
	"Koch", "Julia", "Menger", "Sierpinski", "Dragon",
	"Apollonian", "Hilbert", "Lorenz", "Penrose", "Cantor",
]

const TOPOLOGIES: Array[String] = [
	"torus", "klein_bottle", "mobius", "sphere",
]

const FORMATIONS: Array[String] = [
	"CATACOMB", "GROTTO", "TRENCH", "SHOALS", "HALL", "LABYRINTH",
]

const SUBSTATION_TAGS: Array[String] = [
	"ALPHA", "BETA", "GAMMA", "DELTA", "EPSILON", "ZETA",
]

const DEFAULT_FAMILY_TOPOLOGY := {
	"Koch": "torus",
	"Julia": "sphere",
	"Menger": "klein_bottle",
	"Sierpinski": "torus",
	"Dragon": "mobius",
	"Apollonian": "sphere",
	"Hilbert": "klein_bottle",
	"Lorenz": "mobius",
	"Penrose": "torus",
	"Cantor": "klein_bottle",
}

const FALLBACK_SERVICES := [
	{"id": "repair_dock", "name": "Repair Dock", "weight": 3, "min_tier": 1},
	{"id": "trading_post", "name": "Trading Post", "weight": 3, "min_tier": 1},
	{"id": "munitions_depot", "name": "Munitions Depot", "weight": 3, "min_tier": 1},
	{"id": "upgrade_bench", "name": "Upgrade Bench", "weight": 2, "min_tier": 1},
	{"id": "charge_well", "name": "Charge Well", "weight": 2, "min_tier": 1},
	{"id": "beacon_shrine", "name": "Beacon Shrine", "weight": 2, "min_tier": 1},
	{"id": "blueprint_archive", "name": "Blueprint Archive", "weight": 1, "min_tier": 1},
	{"id": "black_market", "name": "Black Market", "weight": 1, "min_tier": 3},
	{"id": "refit_cradle", "name": "Refit Cradle", "weight": 1, "min_tier": 1},
]

const FAMILY_SPECS := {
	"Koch": {
		"warp": 0.10, "ridge": 0.45, "thr": 0.545, "persist": 0.74, "macro": 0.14,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.78, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.15, "bias": 0.0, "flow_mult": 1.20, "fog_len": 15.0,
		"water": Color("#07132b"), "deep_water": Color("#0e2247"),
		"reef_shadow": Color("#2b456e"), "reef": Color("#496d9e"),
		"rim": Color("#8ef2eb"), "highlight": Color("#ffffff"),
		"deposit_tint": Color("#8ef2eb"), "snow": Color("#e6fbff"),
		"cell": 0.0, "surface": "facets", "julia": 0.25, "current": "", "current_amt": 0.0, "caustics": 0.15,
		"julia_c": Vector2(-0.54, 0.54),
	},
	"Julia": {
		"warp": 0.32, "ridge": 0.68, "thr": 0.520, "persist": 0.72, "macro": 0.16,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.18,
		"spiral": 0.28, "radial": 0.0, "bias": 0.0, "flow_mult": 1.35, "fog_len": 12.0,
		"water": Color("#040714"), "deep_water": Color("#0a1029"),
		"reef_shadow": Color("#391a5e"), "reef": Color("#592b8f"),
		"rim": Color("#2de2c4"), "highlight": Color("#d8fff6"),
		"deposit_tint": Color("#2de2c4"), "snow": Color("#7ff5e3"),
		"cell": 0.0, "surface": "grain", "julia": 1.0, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(0.285, 0.01),
	},
	"Menger": {
		"warp": 0.06, "ridge": 0.22, "thr": 0.635, "persist": 0.68, "macro": 0.12,
		"aniso": Vector2(1.0, 1.0), "rect": 0.78, "hex": 0.0, "cantor": 0.25,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.15, "fog_len": 13.0,
		"water": Color("#0d1020"), "deep_water": Color("#161a30"),
		"reef_shadow": Color("#333d45"), "reef": Color("#4f5d66"),
		"rim": Color("#7fd8ff"), "highlight": Color("#e6f7ff"),
		"deposit_tint": Color("#70e8ff"), "snow": Color("#cce8ff"),
		"cell": 0.0, "surface": "grid", "julia": 0.45, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(0.355, 0.355),
	},
	"Sierpinski": {
		"warp": 0.14, "ridge": 0.62, "thr": 0.550, "persist": 0.71, "macro": 0.14,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.48, "cantor": 0.30,
		"spiral": 0.0, "radial": 0.35, "bias": 0.0, "flow_mult": 1.30, "fog_len": 14.0,
		"water": Color("#09081e"), "deep_water": Color("#131138"),
		"reef_shadow": Color("#4a2559"), "reef": Color("#783d8a"),
		"rim": Color("#ffd27d"), "highlight": Color("#fff2cc"),
		"deposit_tint": Color("#ffb000"), "snow": Color("#ffe8b3"),
		"cell": 0.0, "surface": "facets", "julia": 0.55, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(-0.72, 0.22),
	},
	"Dragon": {
		"warp": 0.26, "ridge": 0.82, "thr": 0.545, "persist": 0.69, "macro": 0.18,
		"aniso": Vector2(1.55, 0.65), "rect": 0.32, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.34, "radial": 0.0, "bias": 0.0, "flow_mult": 1.50, "fog_len": 11.5,
		"water": Color("#0b060a"), "deep_water": Color("#160b14"),
		"reef_shadow": Color("#401222"), "reef": Color("#72223d"),
		"rim": Color("#f2b8b5"), "highlight": Color("#ffe3dc"),
		"deposit_tint": Color("#ffb000"), "snow": Color("#d8b6b4"),
		"cell": 0.0, "surface": "strata", "julia": 0.50, "current": "shear", "current_amt": 0.55, "caustics": 0.0,
		"julia_c": Vector2(-0.835, -0.2321),
	},
	"Apollonian": {
		"warp": 0.18, "ridge": 0.40, "thr": 0.565, "persist": 0.68, "macro": 0.16,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.12, "radial": 0.42, "bias": 0.0, "flow_mult": 1.25, "fog_len": 16.0,
		"water": Color("#061b24"), "deep_water": Color("#0b2b38"),
		"reef_shadow": Color("#184d59"), "reef": Color("#287482"),
		"rim": Color("#9ff0d8"), "highlight": Color("#e6fff6"),
		"deposit_tint": Color("#2de2c4"), "snow": Color("#d8fff6"),
		"cell": 0.72, "surface": "contour", "julia": 0.40, "current": "", "current_amt": 0.0, "caustics": 0.35,
		"julia_c": Vector2(-0.8, 0.156),
	},
	"Hilbert": {
		"warp": 0.04, "ridge": 0.84, "thr": 0.615, "persist": 0.70, "macro": 0.10,
		"aniso": Vector2(1.0, 1.0), "rect": 0.66, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.45, "fog_len": 10.5,
		"water": Color("#041417"), "deep_water": Color("#082429"),
		"reef_shadow": Color("#154a52"), "reef": Color("#236e78"),
		"rim": Color("#9cf5c2"), "highlight": Color("#d8fff6"),
		"deposit_tint": Color("#5dff7a"), "snow": Color("#a8f7e6"),
		"cell": 0.0, "surface": "grid", "julia": 0.50, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(-0.1, 0.651),
	},
	"Lorenz": {
		"warp": 0.38, "ridge": 0.54, "thr": 0.555, "persist": 0.70, "macro": 0.17,
		"aniso": Vector2(1.25, 0.82), "rect": 0.0, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.68, "radial": 0.18, "bias": 0.0, "flow_mult": 1.60, "fog_len": 12.5,
		"water": Color("#090a26"), "deep_water": Color("#11133d"),
		"reef_shadow": Color("#461c5c"), "reef": Color("#74318e"),
		"rim": Color("#ffd9a8"), "highlight": Color("#ffe29a"),
		"deposit_tint": Color("#ffb000"), "snow": Color("#ffe8b3"),
		"cell": 0.0, "surface": "contour", "julia": 0.75, "current": "gyre", "current_amt": 0.65, "caustics": 0.0,
		"julia_c": Vector2(-0.4, 0.6),
	},
	"Penrose": {
		"warp": 0.12, "ridge": 0.70, "thr": 0.558, "persist": 0.72, "macro": 0.13,
		"aniso": Vector2(1.0, 1.0), "rect": 0.28, "hex": 0.38, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.58, "bias": 0.0, "flow_mult": 1.28, "fog_len": 14.5,
		"water": Color("#060b1f"), "deep_water": Color("#0d1636"),
		"reef_shadow": Color("#383a5c"), "reef": Color("#5d6294"),
		"rim": Color("#ffd380"), "highlight": Color("#d8fff6"),
		"deposit_tint": Color("#ffb000"), "snow": Color("#d8fff6"),
		"cell": 0.0, "surface": "facets", "julia": 0.60, "current": "", "current_amt": 0.0, "caustics": 0.10,
		"julia_c": Vector2(-0.618, 0.382),
	},
	"Cantor": {
		"warp": 0.22, "ridge": 0.48, "thr": 0.435, "persist": 0.76, "macro": 0.14,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.78,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.35, "fog_len": 14.5,
		"water": Color("#07090f"), "deep_water": Color("#0e121c"),
		"reef_shadow": Color("#2c2a3a"), "reef": Color("#4a4660"),
		"rim": Color("#f0f0ea"), "highlight": Color("#ffffff"),
		"deposit_tint": Color("#2de2c4"), "snow": Color("#c9ccd6"),
		"cell": 0.0, "surface": "strata", "julia": 0.60, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(-0.70176, -0.3842),
	},
}


## Normalize a fractal family name to one of the 10 canonical FRACTAL_FAMILIES.
static func normalize_family(family: String) -> String:
	var key := family.strip_edges().to_lower()
	for fam in FRACTAL_FAMILIES:
		if fam.to_lower() == key:
			return fam
	return "Menger"


## Normalize a self-gluing topology name to one of the 4 supported topologies.
static func normalize_topology(topology: String, family: String = "Menger") -> String:
	var key := topology.strip_edges().to_lower()
	if TOPOLOGIES.has(key):
		return key
	var norm_fam := normalize_family(family)
	return String(DEFAULT_FAMILY_TOPOLOGY.get(norm_fam, "sphere"))


## Wrap position and velocity across one of the 4 self-gluing artifact topologies:
##   - torus: opposite point wrap keeping velocity direction (-pos_clamped, no chirality flip)
##   - klein_bottle: wrap reversing lateral axis + chirality flip when absf(pos.y) >= absf(pos.x)
##   - mobius: horizontal strip inversion (pos.x wraps, pos.y = -pos.y, vel.y = -vel.y, flips chirality)
##   - sphere: AbyssField.wrap_disc-compatible antipodal wrap + mirrored velocity + chirality flip
static func wrap_topology(pos: Vector2, radius_px: float, topology: String, vel: Vector2 = Vector2.ZERO) -> Dictionary:
	var r_max := maxf(radius_px, 1.0)
	var r := pos.length()
	var topo := topology.strip_edges().to_lower()

	if topo == "mobius":
		if r <= r_max and absf(pos.x) <= r_max:
			return {"pos": pos, "vel": vel, "wrapped": false, "chirality_flip": false}
		if absf(pos.x) >= absf(pos.y) or absf(pos.x) > r_max:
			var eff_r := maxf(r, absf(pos.x))
			var rr := minf(eff_r, 2.0 * r_max - 0.001)
			var scale := (2.0 * r_max - rr) / maxf(eff_r, 1e-4)
			var clamped := pos * scale
			return {
				"pos": Vector2(-clamped.x, -clamped.y),
				"vel": Vector2(vel.x, -vel.y),
				"wrapped": true,
				"chirality_flip": true,
			}
		var rim_pos := pos / maxf(r, 1e-4) * (r_max - 0.001)
		var out_vel := Vector2(vel.x, -vel.y) if vel.y * pos.y > 0.0 else vel
		return {
			"pos": rim_pos,
			"vel": out_vel,
			"wrapped": false,
			"chirality_flip": false,
		}

	if r <= r_max:
		return {"pos": pos, "vel": vel, "wrapped": false, "chirality_flip": false}

	var wrapped_disc: Vector2 = AbyssFieldScript.wrap_disc(pos, r_max)
	var clamped_pos := -wrapped_disc
	match topo:
		"torus":
			return {
				"pos": wrapped_disc,
				"vel": vel,
				"wrapped": true,
				"chirality_flip": false,
			}
		"klein_bottle":
			if absf(pos.y) >= absf(pos.x):
				return {
					"pos": wrapped_disc,
					"vel": Vector2(-vel.x, vel.y),
					"wrapped": true,
					"chirality_flip": true,
				}
			return {
				"pos": Vector2(-clamped_pos.x, clamped_pos.y),
				"vel": vel,
				"wrapped": true,
				"chirality_flip": false,
			}
		"sphere", _:
			return {
				"pos": wrapped_disc,
				"vel": AbyssFieldScript.mirror_velocity(vel, pos),
				"wrapped": true,
				"chirality_flip": true,
			}


## Build a tuned BiomeDef for a fractal family, tier, and stratum index.
## Enforces darker water per deeper stratum and WCAG reef-vs-water contrast >= 1.8:1.
static func biome_for_family(family: String, tier: int, stratum_idx: int) -> BiomeDef:
	var norm_fam := normalize_family(family)
	var sp: Dictionary = FAMILY_SPECS[norm_fam]
	var t := maxi(1, tier)
	var s := maxi(0, stratum_idx)

	var b := BiomeDefScript.new()
	b.id = "artifact_%s" % norm_fam.to_lower()
	b.title = norm_fam.to_upper()
	b.sub_idx = s
	b.span = 3 + clampi(t, 1, 5)
	b.cycle = WorldLawsScript.tier_cycle(t)

	b.warp_amt = float(sp.warp)
	b.ridge_mix = float(sp.ridge)
	b.reef_threshold = float(sp.thr)
	b.persist = float(sp.persist)
	b.macro_gain = float(sp.macro)
	b.aniso = sp.aniso as Vector2
	b.rect_mix = float(sp.rect)
	b.hex_mix = float(sp.hex)
	b.cantor_mix = float(sp.cantor)
	b.spiral_amt = float(sp.spiral)
	b.radial_amt = float(sp.radial)
	b.density_bias = float(sp.bias)
	b.flow_mult = float(sp.flow_mult) * (1.0 + 0.05 * float(mini(t - 1, 10)))
	b.fog_len = maxf(7.5, float(sp.fog_len) - 0.35 * float(s))
	b.julia_c = sp.julia_c as Vector2
	b.cell_mix = float(sp.get("cell", 0.0))
	b.current_mode = String(sp.get("current", ""))
	b.current_amt = float(sp.get("current_amt", 0.0))
	b.surface = String(sp.get("surface", "grain"))
	b.julia_amt = float(sp.get("julia", 0.6))
	b.caustics = float(sp.get("caustics", 0.0))

	b.water = sp.water as Color
	b.deep_water = sp.deep_water as Color
	b.reef_shadow = sp.reef_shadow as Color
	b.reef = sp.reef as Color
	b.rim = sp.rim as Color
	b.highlight = sp.highlight as Color
	b.deposit_tint = sp.deposit_tint as Color
	b.snow = sp.snow as Color

	if s > 0:
		var dark_factor := pow(0.92, float(s))
		b.water = Color(b.water.r * dark_factor, b.water.g * dark_factor, b.water.b * dark_factor, 1.0)
		b.deep_water = Color(b.deep_water.r * dark_factor, b.deep_water.g * dark_factor, b.deep_water.b * dark_factor, 1.0)
		var cool := Color(0.75, 0.90, 1.10)
		var cool_t := minf(0.18, 0.06 * float(s))
		b.reef = b.reef.lerp(Color(b.reef.r * cool.r, b.reef.g * cool.g, minf(1.0, b.reef.b * cool.b)), cool_t)
		b.reef_shadow = b.reef_shadow.lerp(Color(b.reef_shadow.r * cool.r, b.reef_shadow.g * cool.g, minf(1.0, b.reef_shadow.b * cool.b)), cool_t)
		b.caustics *= pow(0.65, float(s))

	b.enforce_contrast(1.8)
	return b


## Deterministic seeded layout for stratum `stratum_idx` of an Artifact dive.
static func build_stratum(artifact: Dictionary, stratum_idx: int) -> Dictionary:
	var tier := maxi(1, int(artifact.get("tier", 1)))
	var family := normalize_family(String(artifact.get("fractal_family", artifact.get("family", "Menger"))))
	var topology := normalize_topology(String(artifact.get("topology", "")), family)
	var base_seed := int(artifact.get("seed_val", artifact.get("seed", 4099)))
	var default_strata := 3 + clampi(tier, 1, 5)
	var strata_count := maxi(1, int(artifact.get("strata_count", default_strata)))
	var s_idx := clampi(stratum_idx, 0, strata_count - 1)
	var is_boss := (s_idx == strata_count - 1)
	var radius_m := clampf(520.0 + float(tier) * 120.0, 520.0, 1100.0)
	var art_id := String(artifact.get("id", "art_t%d_%d" % [tier, abs(base_seed) % 1000]))
	var raw_mods: Variant = artifact.get("modifiers", [])
	var modifiers: Array[String] = []
	if raw_mods is Array:
		for m in raw_mods:
			modifiers.append(String(m))

	var run_hash: int = WorldLawsScript.u32_mix(base_seed ^ WorldLawsScript.mul32(tier, 0x9e3779b1))
	var stratum_seed: int = WorldLawsScript.u32_mix(run_hash ^ WorldLawsScript.mul32(s_idx + 1, 0x85ebca6b))
	var rng := RandomNumberGenerator.new()
	rng.seed = stratum_seed

	var entry_pos_m := Vector2.ZERO
	var avoid: Array[Vector2] = [entry_pos_m]

	var biome := biome_for_family(family, tier, s_idx)
	if modifiers.has("kelp_labyrinth"):
		biome.density_bias = clampf(biome.density_bias + 0.04, -0.2, 0.2)

	# Gate placement: descend portal on non-boss strata, final jump gate on boss stratum.
	var stratum_gate_pos_m: Variant = null
	var final_jump_gate_pos_m: Variant = null
	var boss_pos_m: Variant = null
	if not is_boss:
		stratum_gate_pos_m = _pick_spot_m(rng, radius_m, 0.56, 0.80, avoid, 140.0)
		avoid.append(stratum_gate_pos_m as Vector2)
	else:
		boss_pos_m = _pick_spot_m(rng, radius_m, 0.34, 0.54, avoid, 150.0)
		avoid.append(boss_pos_m as Vector2)
		final_jump_gate_pos_m = _pick_spot_m(rng, radius_m, 0.52, 0.76, avoid, 140.0)
		avoid.append(final_jump_gate_pos_m as Vector2)

	# Early Jump Gate: ~40% of mid strata (never stratum 0, never boss stratum).
	var early_jump_gate_pos_m: Variant = null
	if not is_boss and s_idx > 0:
		var gate_hash: int = WorldLawsScript.u32_mix(stratum_seed ^ 0x47415445)
		if (gate_hash % 100) < 40:
			early_jump_gate_pos_m = _pick_spot_m(rng, radius_m, 0.42, 0.76, avoid, 120.0)
			avoid.append(early_jump_gate_pos_m as Vector2)

	# Substations: 1-2 total at Tier I up to 2-4 at Tier V spread across non-boss strata.
	var substations := _build_substations_for_stratum(
		run_hash, stratum_seed, tier, s_idx, strata_count, is_boss, radius_m, modifiers, avoid
	)
	for sub_info in substations:
		avoid.append(sub_info.pos_m as Vector2)

	# Recursive nested child artifact seeds (Tier IV ~10% -> 1 seed; Tier V -> 2-3 seeds).
	var nested_seeds := _build_nested_seeds_for_stratum(
		art_id, run_hash, stratum_seed, tier, s_idx, strata_count, is_boss, radius_m, avoid
	)
	for ns in nested_seeds:
		avoid.append(ns.pos_m as Vector2)

	# Mineral deposits and hidden cache nodes along navigable channels.
	var deposits := _build_deposits_for_stratum(
		rng, stratum_seed, tier, s_idx, is_boss, radius_m, modifiers, avoid
	)

	var required_nodes_m: Array[Vector2] = [entry_pos_m]
	if stratum_gate_pos_m != null:
		required_nodes_m.append(stratum_gate_pos_m as Vector2)
	if early_jump_gate_pos_m != null:
		required_nodes_m.append(early_jump_gate_pos_m as Vector2)
	if boss_pos_m != null:
		required_nodes_m.append(boss_pos_m as Vector2)
	if final_jump_gate_pos_m != null:
		required_nodes_m.append(final_jump_gate_pos_m as Vector2)
	for sub_info in substations:
		required_nodes_m.append(sub_info.pos_m as Vector2)
	for ns in nested_seeds:
		required_nodes_m.append(ns.pos_m as Vector2)
	for dep in deposits:
		required_nodes_m.append(dep.pos_m as Vector2)

	return {
		"tier": tier,
		"stratum_idx": s_idx,
		"strata_count": strata_count,
		"is_boss_stratum": is_boss,
		"radius_m": radius_m,
		"topology": topology,
		"fractal_family": family,
		"biome": biome,
		"entry_pos_m": entry_pos_m,
		"substations": substations,
		"stratum_gate_pos_m": stratum_gate_pos_m,
		"early_jump_gate_pos_m": early_jump_gate_pos_m,
		"final_jump_gate_pos_m": final_jump_gate_pos_m,
		"boss_pos_m": boss_pos_m,
		"nested_seeds": nested_seeds,
		"deposits": deposits,
		"required_nodes_m": required_nodes_m,
		"stratum_seed": stratum_seed,
	}


static func _pick_spot_m(
	rng: RandomNumberGenerator, radius_m: float, min_frac: float, max_frac: float,
	avoid: Array[Vector2], min_sep_m: float
) -> Vector2:
	var min_r := radius_m * min_frac
	var max_r := radius_m * max_frac
	var best := Vector2.RIGHT.rotated(rng.randf_range(0.0, TAU)) * rng.randf_range(min_r, max_r)
	var best_clearance := -1.0
	for _attempt in 48:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(min_r, max_r)
		var cand := Vector2.RIGHT.rotated(ang) * rad
		var min_d := INF
		for other in avoid:
			min_d = minf(min_d, cand.distance_to(other))
		if min_d >= min_sep_m:
			return cand
		if min_d > best_clearance:
			best_clearance = min_d
			best = cand
	return best


static func _substation_total_for_run(run_hash: int, tier: int) -> int:
	var h: int = WorldLawsScript.u32_mix(run_hash ^ 0x53554254)
	var k := clampi(tier, 1, 5)
	match k:
		1:
			return 1 + (h % 2)       # 1-2 total
		2:
			return 1 + (h % 2)       # 1-2 total
		3:
			return 2 + (h % 2)       # 2-3 total
		4:
			return 2 + (h % 2)       # 2-3 total
		_:
			return 2 + (h % 3)       # 2-4 total


static func _build_substations_for_stratum(
	run_hash: int, stratum_seed: int, tier: int, s_idx: int, strata_count: int,
	is_boss: bool, radius_m: float, modifiers: Array[String], avoid: Array[Vector2]
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_boss or strata_count <= 1:
		return out

	var non_boss_count := strata_count - 1
	var total := _substation_total_for_run(run_hash, tier)

	# Deterministically assign each substation slot across non-boss strata [0..non_boss_count-1].
	var slots: Array[int] = []
	for idx in non_boss_count:
		slots.append(idx)
	var slot_rng := RandomNumberGenerator.new()
	slot_rng.seed = WorldLawsScript.u32_mix(run_hash ^ 0x51a70001)
	for i in range(slots.size() - 1, 0, -1):
		var j := slot_rng.randi() % (i + 1)
		var tmp := slots[i]
		slots[i] = slots[j]
		slots[j] = tmp

	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = WorldLawsScript.u32_mix(stratum_seed ^ 0x51a7b002)
	var local_avoid := avoid.duplicate()
	var local_idx := 0
	for k in total:
		var assigned_stratum := slots[k % slots.size()]
		if assigned_stratum != s_idx:
			continue
		var pos_m := _pick_spot_m(local_rng, radius_m, 0.28, 0.72, local_avoid, 115.0)
		local_avoid.append(pos_m)
		var sub_seed: int = WorldLawsScript.u32_mix(stratum_seed ^ WorldLawsScript.mul32(k + 1, 0xc2b2ae35))
		var tag := SUBSTATION_TAGS[k % SUBSTATION_TAGS.size()]
		out.append({
			"id": "sub_s%d_%d" % [s_idx, local_idx],
			"name": "SUBSTATION %s-%d" % [tag, k + 1],
			"pos_m": pos_m,
			"services": _roll_substation_services(tier, sub_seed, modifiers),
		})
		local_idx += 1
	return out


static func _roll_substation_services(tier: int, sub_seed: int, modifiers: Array[String] = []) -> Array[Dictionary]:
	# Use ArtifactSystem if another module provides it at runtime; otherwise weighted fallback.
	for sys_path in ["res://scripts/systems/artifact_system.gd", "res://scripts/world/artifact_system.gd"]:
		if ResourceLoader.exists(sys_path):
			var sys_script := load(sys_path) as GDScript
			if sys_script and sys_script.has_method("roll_substation_services"):
				var res: Variant = sys_script.call("roll_substation_services", tier, sub_seed, modifiers)
				if res is Array:
					var typed: Array[Dictionary] = []
					for item in res:
						if item is Dictionary:
							typed.append(item)
					if not typed.is_empty():
						return typed

	var has_temporal_fray := modifiers.has("temporal_fray")
	var source_pool: Array = ArtifactStubScript.SUBSTATION_SERVICES if not ArtifactStubScript.SUBSTATION_SERVICES.is_empty() else FALLBACK_SERVICES
	var pool: Array[Dictionary] = []
	for svc in source_pool:
		if int(svc.min_tier) <= tier:
			var copy: Dictionary = svc.duplicate()
			if String(copy.get("id", "")) == "beacon_shrine" and has_temporal_fray:
				copy["weight"] = int(copy.get("weight", 2)) * 4
				copy["free"] = true
			pool.append(copy)

	var rng := RandomNumberGenerator.new()
	rng.seed = WorldLawsScript.u32_mix(sub_seed ^ 0x51a7b001)
	var count := 2 + (rng.randi() % 2)
	var out: Array[Dictionary] = []
	while out.size() < count and not pool.is_empty():
		var total_w := 0
		for svc in pool:
			total_w += maxi(1, int(svc.weight))
		var roll := rng.randi() % maxi(1, total_w)
		var acc := 0
		var chosen_idx := 0
		for i in pool.size():
			acc += maxi(1, int(pool[i].weight))
			if roll < acc:
				chosen_idx = i
				break
		out.append(pool[chosen_idx])
		pool.remove_at(chosen_idx)
	return out


static func _build_nested_seeds_for_stratum(
	art_id: String, run_hash: int, stratum_seed: int, tier: int, s_idx: int, strata_count: int,
	is_boss: bool, radius_m: float, avoid: Array[Vector2]
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if tier < 4 or is_boss or strata_count <= 1:
		return out

	var nest_hash: int = WorldLawsScript.u32_mix(run_hash ^ 0x4e455354)
	var total_nested := 0
	if tier == 4:
		if (nest_hash % 100) < 10:
			total_nested = 1
	else:
		total_nested = 2 + (nest_hash % 2) # 2-3 child seeds for Tier V+

	if total_nested == 0:
		return out

	var candidate_strata: Array[int] = []
	for idx in range(1, strata_count - 1):
		candidate_strata.append(idx)
	if candidate_strata.is_empty():
		candidate_strata.append(0)

	var slot_rng := RandomNumberGenerator.new()
	slot_rng.seed = WorldLawsScript.u32_mix(run_hash ^ 0x4e455301)
	for i in range(candidate_strata.size() - 1, 0, -1):
		var j := slot_rng.randi() % (i + 1)
		var tmp := candidate_strata[i]
		candidate_strata[i] = candidate_strata[j]
		candidate_strata[j] = tmp

	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = WorldLawsScript.u32_mix(stratum_seed ^ 0x4e455302)
	var local_avoid := avoid.duplicate()
	for k in total_nested:
		var assigned_stratum := candidate_strata[k % candidate_strata.size()]
		if assigned_stratum != s_idx:
			continue
		var child_seed: int = WorldLawsScript.u32_mix(run_hash ^ WorldLawsScript.mul32(k + 1, 0x7f4a7c15))
		var child_fam := FRACTAL_FAMILIES[abs(child_seed) % FRACTAL_FAMILIES.size()]
		var child_form := FORMATIONS[abs(WorldLawsScript.u32_mix(child_seed ^ 0x1357)) % FORMATIONS.size()]
		var child_topo := TOPOLOGIES[abs(WorldLawsScript.u32_mix(child_seed ^ 0x2468)) % TOPOLOGIES.size()]
		var child_tier := tier + 1
		var pos_m := _pick_spot_m(local_rng, radius_m, 0.35, 0.78, local_avoid, 95.0)
		local_avoid.append(pos_m)
		out.append({
			"id": "%s_nest_%d" % [art_id, k],
			"title": "%s %s" % [child_fam.to_upper(), child_form],
			"tier": child_tier,
			"fractal_family": child_fam,
			"topology": child_topo,
			"seed_val": child_seed,
			"strata_count": 3 + clampi(child_tier, 1, 5),
			"pos_m": pos_m,
			"parent_id": art_id,
		})
	return out


static func _build_deposits_for_stratum(
	rng: RandomNumberGenerator, stratum_seed: int, tier: int, s_idx: int,
	is_boss: bool, radius_m: float, modifiers: Array[String], avoid: Array[Vector2]
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var local_avoid := avoid.duplicate()
	var yield_mult := 2.0 if modifiers.has("prime_vein") else 1.0
	if modifiers.has("brittle_lattice"):
		yield_mult *= 1.25

	var mineral_count := 3 if is_boss else (4 + mini(4, tier))
	var cache_count := 1 if is_boss else (1 + mini(2, s_idx / 2))
	if modifiers.has("siren_song"):
		cache_count *= 3
	if modifiers.has("kelp_labyrinth"):
		cache_count += 2

	var primary_mineral := MineralDBScript.id_for_tier(tier)
	var all_minerals: Array[String] = MineralDBScript.IDS
	var primary_idx := all_minerals.find(primary_mineral)
	if primary_idx < 0:
		primary_idx = 0

	var dep_rng := RandomNumberGenerator.new()
	dep_rng.seed = WorldLawsScript.u32_mix(stratum_seed ^ 0x44455053)
	for i in mineral_count:
		var pos_m := _pick_spot_m(dep_rng, radius_m, 0.20, 0.84, local_avoid, 68.0)
		local_avoid.append(pos_m)
		var m_id := primary_mineral
		if s_idx > 0 and primary_idx < all_minerals.size() - 1 and (dep_rng.randi() % 100) < 22:
			m_id = all_minerals[primary_idx + 1]
		out.append({
			"id": "dep_s%d_%d" % [s_idx, i],
			"kind": "mineral",
			"mineral_id": m_id,
			"tier": tier,
			"pos_m": pos_m,
			"yield_mult": yield_mult,
			"hidden": false,
		})

	for j in cache_count:
		var pos_m := _pick_spot_m(rng, radius_m, 0.26, 0.86, local_avoid, 72.0)
		local_avoid.append(pos_m)
		out.append({
			"id": "cache_s%d_%d" % [s_idx, j],
			"kind": "cache",
			"mineral_id": primary_mineral,
			"tier": tier,
			"pos_m": pos_m,
			"yield_mult": yield_mult * 1.5,
			"hidden": true,
		})

	return out
