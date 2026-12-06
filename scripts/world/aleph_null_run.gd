class_name AlephNullRun
extends RefCounted
## The Seed 10,000 m Final Boss Arena (GDD §18.1) and Secret Run `ALEPH-NULL`
## 10-Stratum Endgame Gauntlet (GDD §19.4–19.5).
## Uses strict 32-bit integer hashes (WorldLaws.u32_mix) for deterministic layouts.

const AbyssFieldScript := preload("res://scripts/world/abyss_field.gd")
const ArtifactLayoutScript := preload("res://scripts/world/artifact_layout.gd")
const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const SEED_FIGURE_IDS: Array[String] = ["fig_097", "fig_098", "fig_099"]
const FIVE_ORES: Array[String] = ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]
const CYCLE_NAMES: Array[String] = [
	"NULL", "ONE", "TWO", "THREE", "FOUR", "FIVE",
	"SIX", "SEVEN", "EIGHT", "NINE", "TEN",
]

const ALEPH_MODIFIER_POOL: Array[String] = [
	"strange_attractor",
	"entropic_drift",
	"recursive_echo",
	"voidic_storm",
	"overpressure",
	"silent_running",
	"voidic_tide",
]

const TRIAL_SPECS: Array[Dictionary] = [
	{
		"idx": 0,
		"id": "strange_currents",
		"title": "Strange Currents",
		"kind": "currents",
		"family": "Lorenz",
		"topology": "mobius",
	},
	{
		"idx": 1,
		"id": "lightless",
		"title": "Lightless",
		"kind": "blackwater",
		"family": "Julia",
		"topology": "sphere",
	},
	{
		"idx": 2,
		"id": "the_five_ores",
		"title": "The Five Ores",
		"kind": "five_ores",
		"family": "Penrose",
		"topology": "torus",
	},
	{
		"idx": 3,
		"id": "hangar_gate",
		"title": "Hangar Gate",
		"kind": "hangar_gate",
		"family": "Menger",
		"topology": "klein_bottle",
	},
	{
		"idx": 4,
		"id": "redline",
		"title": "Redline",
		"kind": "redline",
		"family": "Dragon",
		"topology": "mobius",
	},
	{
		"idx": 5,
		"id": "ordnance",
		"title": "Ordnance",
		"kind": "ordnance",
		"family": "Koch",
		"topology": "torus",
	},
	{
		"idx": 6,
		"id": "bestiary_echoes",
		"title": "Bestiary Echoes",
		"kind": "bestiary_echoes",
		"family": "Sierpinski",
		"topology": "sphere",
	},
	{
		"idx": 7,
		"id": "the_infection",
		"title": "The Infection",
		"kind": "the_infection",
		"family": "Cantor",
		"topology": "klein_bottle",
	},
	{
		"idx": 8,
		"id": "old_gods",
		"title": "Old Gods",
		"kind": "old_gods",
		"family": "Apollonian",
		"topology": "sphere",
	},
	{
		"idx": 9,
		"id": "the_metafractal_heart",
		"title": "The Metafractal Heart",
		"kind": "aleph_heart",
		"family": "Hilbert",
		"topology": "klein_bottle",
	},
]


## Return the cycle-scaled ALEPH title ("ALEPH-NULL", "ALEPH-ONE", "ALEPH-TWO", ...).
static func aleph_title(ng_cycle: int) -> String:
	var c := maxi(0, ng_cycle)
	if c < CYCLE_NAMES.size():
		return "ALEPH-%s" % CYCLE_NAMES[c]
	return "ALEPH-%s" % WorldLawsScript.roman(c)


## Format deterministic stratum banner: `ALEPH-NULL // STRATUM N — <TITLE>`.
static func format_title_banner(art_or_cycle: Variant, s_idx: int) -> String:
	var prefix := "ALEPH-NULL"
	if art_or_cycle is Dictionary:
		var art := art_or_cycle as Dictionary
		prefix = str(art.get("title", aleph_title(int(art.get("ng_cycle", 0)))))
	elif art_or_cycle is int:
		prefix = aleph_title(int(art_or_cycle))
	var idx := clampi(s_idx, 0, TRIAL_SPECS.size() - 1)
	var spec := TRIAL_SPECS[idx]
	return "%s // STRATUM %d — %s" % [prefix, idx, str(spec["title"]).to_upper()]


## Build the 10,000 m Tier V Low II final boss arena ("The Seed", GDD §18.1)
## with obsidian/gold crystalline pillars, Seed Altar center, and 3 perimeter
## Seed Cryptic Figure nodes (`fig_seed_01..03`).
static func build_seed_arena(w_seed: int, ng_cycle: int) -> Dictionary:
	var cycle := maxi(0, ng_cycle)
	var tier := 5 * cycle + 5
	var arena_seed: int = WorldLawsScript.u32_mix(w_seed ^ WorldLawsScript.mul32(cycle + 1, 0x53454544))
	var rng := RandomNumberGenerator.new()
	rng.seed = arena_seed

	var radius_m := 720.0
	var altar_pos_m := Vector2.ZERO
	var entry_pos_m := Vector2(0.0, radius_m * 0.72)

	var biome: BiomeDef = BiomeDefScript.from_id("seedbed", 1, 2, cycle)
	if biome != null:
		biome.id = "the_seed"
		biome.title = "THE SEED"
		biome.radial_amt = 0.78
		biome.enforce_contrast(1.95)

	var pillars: Array[Dictionary] = []
	var obsidian_col := Color("#080a16")
	var gold_col := Color("#ffb000")
	# Outer ring of 8 obsidian/gold crystalline pillars + inner ring of 4.
	for i in 8:
		var base_ang := TAU * float(i) / 8.0 + rng.randf_range(-0.08, 0.08)
		var dist_m := radius_m * rng.randf_range(0.50, 0.60)
		var p_pos := Vector2.RIGHT.rotated(base_ang) * dist_m
		pillars.append({
			"id": "seed_pillar_outer_%02d" % i,
			"ring": "outer",
			"pos_m": p_pos,
			"radius_m": rng.randf_range(18.0, 26.0),
			"height_m": rng.randf_range(40.0, 62.0),
			"facets": 6,
			"obsidian_color": obsidian_col,
			"gold_color": gold_col,
		})
	for j in 4:
		var inner_ang := TAU * float(j) / 4.0 + PI * 0.25 + rng.randf_range(-0.06, 0.06)
		var inner_dist := radius_m * rng.randf_range(0.26, 0.34)
		var p_pos := Vector2.RIGHT.rotated(inner_ang) * inner_dist
		pillars.append({
			"id": "seed_pillar_inner_%02d" % j,
			"ring": "inner",
			"pos_m": p_pos,
			"radius_m": rng.randf_range(14.0, 20.0),
			"height_m": rng.randf_range(28.0, 42.0),
			"facets": 6,
			"obsidian_color": obsidian_col,
			"gold_color": gold_col,
		})

	# 3 Seed Cryptic Figure pickup nodes placed around the perimeter before/during fight.
	var figures: Array[Dictionary] = []
	var fig_base_ang := rng.randf_range(0.0, TAU)
	for k in SEED_FIGURE_IDS.size():
		var ang := fig_base_ang + TAU * float(k) / float(SEED_FIGURE_IDS.size())
		var dist_m := radius_m * rng.randf_range(0.78, 0.88)
		var fpos := Vector2.RIGHT.rotated(ang) * dist_m
		figures.append({
			"id": SEED_FIGURE_IDS[k],
			"name": "Seed Figure 0%d" % (k + 1),
			"pos_m": fpos,
			"available": "before_or_during",
			"collected": false,
			"color": gold_col,
		})

	var required_nodes_m: Array[Vector2] = [altar_pos_m, entry_pos_m]
	for pl in pillars:
		required_nodes_m.append(pl.pos_m as Vector2)
	for fg in figures:
		required_nodes_m.append(fg.pos_m as Vector2)

	return {
		"id": "the_seed",
		"title": "THE SEED",
		"depth_m": 10000.0 * float(cycle + 1),
		"tier": tier,
		"sublevel": 5,
		"ng_cycle": cycle,
		"seed_val": arena_seed,
		"radius_m": radius_m,
		"topology": "sphere",
		"biome": biome,
		"altar_pos_m": altar_pos_m,
		"entry_pos_m": entry_pos_m,
		"boss_pos_m": altar_pos_m,
		"pillars": pillars,
		"cryptic_figures": figures,
		"figure_ids": SEED_FIGURE_IDS.duplicate(),
		"required_nodes_m": required_nodes_m,
	}


## Build the secret Tier V+ ALEPH-NULL artifact dictionary (10 strata, 5 modifiers, max_beacons = 1).
static func build_aleph_artifact(ng_cycle: int = 0) -> Dictionary:
	var cycle := maxi(0, ng_cycle)
	var tier := 5 * cycle + 6
	var title := aleph_title(cycle)
	var art_id := title.to_lower().replace("-", "_")
	var seed_val: int = WorldLawsScript.u32_mix(0x414c4550 ^ WorldLawsScript.mul32(cycle + 1, 0x9e3779b9))

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pool: Array[String] = ALEPH_MODIFIER_POOL.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: String = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

	var mods: Array[String] = ["mindvirus_bloom"]
	for cand in pool:
		if mods.size() >= 5:
			break
		if not (cand in mods):
			mods.append(cand)

	var depth_m := 10000 * (cycle + 1)
	var sonar_sum := ArtifactSystemScript.sonar_modifier_summary(mods)
	var art := {
		"id": art_id,
		"title": title,
		"tier": tier,
		"ng_cycle": cycle,
		"rarity": "elite",
		"elite": true,
		"re_diveable": true,
		"is_aleph_null": true,
		"fractal_family": "Cantor",
		"formation": "HEART",
		"topology": "klein_bottle",
		"strata_count": 10,
		"max_beacons": 1,
		"run_depth_m": depth_m,
		"modifiers": mods,
		"seed_val": seed_val,
		"sonar_summary": sonar_sum,
	}
	art["label"] = "[T%s ELITE · RE-DIVEABLE] %s (klein_bottle · 10 strata · %dm) :: %s" % [
		WorldLawsScript.roman(tier), title, depth_m, sonar_sum
	]
	return art


## Build deterministic trial stratum layout for ALEPH-NULL stratum `s_idx` in 0..9.
static func build_trial_stratum(art: Dictionary, s_idx: int) -> Dictionary:
	var idx := clampi(s_idx, 0, 9)
	var spec := TRIAL_SPECS[idx]
	var cycle := maxi(0, int(art.get("ng_cycle", 0)))
	var tier := maxi(6, int(art.get("tier", 5 * cycle + 6)))
	var base_seed := int(art.get("seed_val", 0x414c4550))
	var stratum_seed: int = WorldLawsScript.u32_mix(base_seed ^ WorldLawsScript.mul32(idx + 1, 0x85ebca6b))
	var rng := RandomNumberGenerator.new()
	rng.seed = stratum_seed

	var family := str(spec["family"])
	var topology := str(spec["topology"])
	var kind := str(spec["kind"])
	var radius_m := 860.0 if idx >= 8 else 780.0
	var entry_pos_m := Vector2.ZERO
	var avoid: Array[Vector2] = [entry_pos_m]

	var biome: BiomeDef = ArtifactLayoutScript.biome_for_family(family, tier, idx)
	var is_boss_stratum := (idx == 9)
	var requires_boss_clear := (idx == 8 or idx == 9)

	var stratum_gate_pos_m: Variant = null
	var final_jump_gate_pos_m: Variant = null
	var boss_pos_m: Variant = null
	var secondary_boss_pos_m: Variant = null

	if not is_boss_stratum:
		stratum_gate_pos_m = _pick_spot_m(rng, radius_m, 0.58, 0.78, avoid, 160.0)
		avoid.append(stratum_gate_pos_m as Vector2)
	else:
		boss_pos_m = Vector2(220.0, 0.0)
		avoid.append(boss_pos_m as Vector2)
		final_jump_gate_pos_m = Vector2(-240.0, 0.0)
		avoid.append(final_jump_gate_pos_m as Vector2)

	var substations: Array[Dictionary] = []
	var deposits: Array[Dictionary] = []
	var current_rings: Array[Dictionary] = []
	var turret_rings: Array[Dictionary] = []
	var echo_waves: Array[String] = []
	var destructible_gate: Dictionary = {}
	var dual_bosses: Array[String] = []

	var locks_required := 0
	var lock_k := 0
	var require_perfect_locks := false
	var vis_mult_override := 1.0
	var stealth_predators := false
	var all_mindvirus := false
	var volatile_krill := false
	var energy_only_trial := false
	var ammo_only_trial := false
	var firewall_stress_test := false
	var mindvirus_density := 1.0
	var blackwater := false

	match idx:
		0:
			# 0 — Strange Currents: high swirl current ring ("currents")
			biome.current_mode = "gyre"
			biome.current_amt = 1.25
			biome.flow_mult *= 1.85
			biome.spiral_amt = maxf(biome.spiral_amt, 0.72)
			current_rings = [
				{"radius_m": 240.0, "angular_speed": 1.65, "pull": 0.40},
				{"radius_m": 460.0, "angular_speed": -1.85, "pull": 0.55},
			]
			var sub_pos := _pick_spot_m(rng, radius_m, 0.34, 0.62, avoid, 140.0)
			avoid.append(sub_pos)
			substations.append(_make_trial_substation(0, sub_pos, tier, stratum_seed))
		1:
			# 1 — Lightless: black water ("blackwater"), ambient visibility crushed, stealth predators
			blackwater = true
			vis_mult_override = 0.25
			stealth_predators = true
			biome.water = Color("#010206")
			biome.deep_water = Color("#02040a")
			biome.reef_shadow = Color("#18102b")
			biome.reef = Color("#2d224f")
			biome.fog_len = 5.0
			biome.caustics = 0.0
			biome.enforce_contrast(1.95)
		2:
			# 2 — The Five Ores: 5 mineral seams requiring perfect phase-lock at k = 5
			locks_required = 5
			lock_k = 5
			require_perfect_locks = true
			for m_i in FIVE_ORES.size():
				var m_id := FIVE_ORES[m_i]
				var ang := TAU * float(m_i) / float(FIVE_ORES.size()) + 0.3
				var d_pos := Vector2.RIGHT.rotated(ang) * (radius_m * 0.44)
				avoid.append(d_pos)
				deposits.append({
					"id": "five_ores_%s" % m_id,
					"kind": "mineral",
					"mineral": m_id,
					"mineral_id": m_id,
					"tier": 5,
					"k": 5,
					"amount": 15,
					"pos_m": d_pos,
					"yield_mult": 1.5,
					"rare": true,
					"revealed": true,
					"hidden": false,
				})
		3:
			# 3 — Hangar Gate: no Substation, must break in with onboard weapons/hull
			substations = []
			var gate_pos := stratum_gate_pos_m as Vector2
			var gate_hp := 240.0 * pow(1.25, float(mini(tier - 1, 8)))
			destructible_gate = {
				"id": "hangar_break_in_gate",
				"label": "HANGAR BULKHEAD GATE",
				"pos_m": gate_pos,
				"hp": gate_hp,
				"max_hp": gate_hp,
				"radius_px": 56.0,
				"broken": false,
			}
		4:
			# 4 — Redline: all enemies Mindvirus-infected + volatile krill swarms
			all_mindvirus = true
			volatile_krill = true
			energy_only_trial = true
			mindvirus_density = 2.5
			var sub_pos4 := _pick_spot_m(rng, radius_m, 0.34, 0.62, avoid, 140.0)
			avoid.append(sub_pos4)
			substations.append(_make_trial_substation(4, sub_pos4, tier, stratum_seed))
		5:
			# 5 — Ordnance: turret rings firing fractal barrage patterns
			ammo_only_trial = true
			var ring_radii := [220.0, 420.0]
			var patterns := ["spiral", "koch_ring"]
			for r_i in ring_radii.size():
				var count := 4 if r_i == 0 else 6
				var ring_r: float = ring_radii[r_i]
				for t_i in count:
					var ang := TAU * float(t_i) / float(count) + float(r_i) * 0.4
					var t_pos := Vector2.RIGHT.rotated(ang) * ring_r
					var thp := 95.0 * pow(1.2, float(mini(tier - 1, 8)))
					turret_rings.append({
						"id": "ordnance_turret_%d_%d" % [r_i, t_i],
						"ring": r_i,
						"pos_m": t_pos,
						"pattern": patterns[r_i % patterns.size()],
						"hp": thp,
						"max_hp": thp,
						"cd": 1.2 + 0.35 * float(t_i),
						"phase": ang,
						"destroyed": false,
					})
		6:
			# 6 — Bestiary Echoes: elite variants of Tier I–IV fauna
			echo_waves = [
				"cantor_jelly",
				"sierpinski_ray",
				"menger_cube",
				"julia_angler",
				"hilbert_eel",
				"bayesian_barracuda",
				"tier3_fauna",
				"tier4_fauna",
			]
			var sub_pos6 := _pick_spot_m(rng, radius_m, 0.34, 0.62, avoid, 140.0)
			avoid.append(sub_pos6)
			substations.append(_make_trial_substation(6, sub_pos6, tier, stratum_seed))
		7:
			# 7 — The Infection: dense Mindvirus Bloom, Firewall stress test
			all_mindvirus = true
			firewall_stress_test = true
			mindvirus_density = 3.0
			biome.water = Color("#08020d")
			biome.deep_water = Color("#12041c")
			biome.reef_shadow = Color("#3b0e44")
			biome.reef = Color("#5e1766")
			biome.rim = Color("#ff5ea8")
			biome.enforce_contrast(1.95)
		8:
			# 8 — Old Gods: Mandelbrot Leviathan + Voidwhale Matriarch dual boss arena
			dual_bosses = ["mandelbrot_leviathan", "voidwhale_matriarch"]
			boss_pos_m = Vector2(210.0, -90.0)
			secondary_boss_pos_m = Vector2(-210.0, 90.0)
			avoid.append(boss_pos_m as Vector2)
			avoid.append(secondary_boss_pos_m as Vector2)
		9:
			# 9 — The Metafractal Heart: ALEPH living fractal boss arena
			pass

	if biome != null:
		biome.enforce_contrast(1.95)

	if deposits.is_empty() and idx < 8:
		for d_i in 3:
			var m_id := FIVE_ORES[(idx + d_i) % FIVE_ORES.size()]
			var d_pos := _pick_spot_m(rng, radius_m, 0.25, 0.78, avoid, 85.0)
			avoid.append(d_pos)
			deposits.append({
				"id": "aleph_dep_s%d_%d" % [idx, d_i],
				"kind": "mineral",
				"mineral": m_id,
				"mineral_id": m_id,
				"tier": tier,
				"amount": 12,
				"pos_m": d_pos,
				"yield_mult": 1.5,
				"rare": (d_i == 0),
				"revealed": false,
				"hidden": false,
			})

	var required_nodes_m: Array[Vector2] = [entry_pos_m]
	if stratum_gate_pos_m != null:
		required_nodes_m.append(stratum_gate_pos_m as Vector2)
	if final_jump_gate_pos_m != null:
		required_nodes_m.append(final_jump_gate_pos_m as Vector2)
	if boss_pos_m != null:
		required_nodes_m.append(boss_pos_m as Vector2)
	if secondary_boss_pos_m != null:
		required_nodes_m.append(secondary_boss_pos_m as Vector2)
	for st in substations:
		required_nodes_m.append(st.pos_m as Vector2)
	for dep in deposits:
		required_nodes_m.append(dep.pos_m as Vector2)

	return {
		"tier": tier,
		"ng_cycle": cycle,
		"stratum_idx": idx,
		"strata_count": 10,
		"is_aleph_null": true,
		"is_boss_stratum": is_boss_stratum,
		"requires_boss_clear": requires_boss_clear,
		"max_beacons": int(art.get("max_beacons", 1)),
		"trial_id": str(spec["id"]),
		"trial_title": str(spec["title"]),
		"trial_kind": kind,
		"title_banner": format_title_banner(art, idx),
		"radius_m": radius_m,
		"topology": topology,
		"fractal_family": family,
		"biome": biome,
		"entry_pos_m": entry_pos_m,
		"substations": substations,
		"stratum_gate_pos_m": stratum_gate_pos_m,
		"early_jump_gate_pos_m": null,
		"final_jump_gate_pos_m": final_jump_gate_pos_m,
		"boss_pos_m": boss_pos_m,
		"secondary_boss_pos_m": secondary_boss_pos_m,
		"dual_bosses": dual_bosses,
		"is_aleph_heart": (idx == 9),
		"nested_seeds": [],
		"deposits": deposits,
		"locks_required": locks_required,
		"lock_k": lock_k,
		"require_perfect_locks": require_perfect_locks,
		"destructible_gate": destructible_gate,
		"current_rings": current_rings,
		"turret_rings": turret_rings,
		"echo_waves": echo_waves,
		"blackwater": blackwater,
		"vis_mult_override": vis_mult_override,
		"stealth_predators": stealth_predators,
		"all_mindvirus": all_mindvirus,
		"volatile_krill": volatile_krill,
		"energy_only_trial": energy_only_trial,
		"ammo_only_trial": ammo_only_trial,
		"firewall_stress_test": firewall_stress_test,
		"mindvirus_density": mindvirus_density,
		"required_nodes_m": required_nodes_m,
		"stratum_seed": stratum_seed,
	}


static func _make_trial_substation(s_idx: int, pos_m: Vector2, tier: int, sub_seed: int) -> Dictionary:
	return {
		"id": "aleph_sub_s%d" % s_idx,
		"name": "REFUGE SUBSTATION %d" % s_idx,
		"pos_m": pos_m,
		"services": ArtifactSystemScript.roll_substation_services(mini(5, tier), sub_seed, []),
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
