class_name SkillTrees
extends RefCounted
## Skill Trees & Module Mastery math (GDD §11.2, §15, §20):
## 3 trees (weapons, armor, wildcard) x 5 branches x 5 rows + Keystones + NG+ recursive rows (6+).

const MASTERY_PER_LEVEL := 0.02
const MAX_RANK_PER_CYCLE := 5
const RECURSION_STAT_BASE := 1.07

const TREE_DEFS := {
	"weapons": {
		"id": "weapons",
		"name": "WEAPONS",
		"branches": [
			{
				"id": "torpedoes",
				"name": "Torpedoes & Ordnance",
				"core_stat": "torpedo_dmg_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Ordnance Yield", "desc": "+10% torpedo dmg", "keystone": false},
					{"row": 2, "name": "Twin Tubes", "desc": "+1 torpedo in flight / tube (unlocks Medium Weapons)", "keystone": false, "cert": "medium_weapons"},
					{"row": 3, "name": "Sierpinski Cascade", "desc": "Lattice split depth +1", "keystone": false},
					{"row": 4, "name": "Acoustic Seeker", "desc": "Depth charges home weakly (unlocks Heavy Weapons)", "keystone": false, "cert": "heavy_weapons"},
					{"row": 5, "name": "Swarm Doctrine", "desc": "Swarm Doctrine: every 5th torpedo is free and seeks the core", "keystone": true, "keystone_id": "swarm_doctrine"},
				],
			},
			{
				"id": "kinetics",
				"name": "Kinetics",
				"core_stat": "kinetic_dmg_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Hardened Slugs", "desc": "+10% railspike / harpoon dmg", "keystone": false},
					{"row": 2, "name": "Magneto-Accelerator", "desc": "+15% projectile velocity (unlocks Medium Weapons)", "keystone": false, "cert": "medium_weapons"},
					{"row": 3, "name": "Over-Penetration", "desc": "Railspike pierce +1", "keystone": false},
					{"row": 4, "name": "Twin Winch", "desc": "Harpoon tether drags 2 targets (unlocks Heavy Weapons)", "keystone": false, "cert": "heavy_weapons"},
					{"row": 5, "name": "Momentum Transfer", "desc": "Momentum Transfer: kinetic hits at full speed deal +40%", "keystone": true, "keystone_id": "momentum_transfer"},
				],
			},
			{
				"id": "energy",
				"name": "Energy Projection",
				"core_stat": "energy_dmg_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Thermal Focus", "desc": "+10% Thermal dmg", "keystone": false},
					{"row": 2, "name": "Pre-Heated Emitter", "desc": "Plasma ramp time -30% (unlocks Medium Weapons)", "keystone": false, "cert": "medium_weapons"},
					{"row": 3, "name": "Julia Branching", "desc": "Julia +1 base bolt", "keystone": false},
					{"row": 4, "name": "Void Shear", "desc": "Entropy Ray resist-strip +10% (unlocks Heavy Weapons)", "keystone": false, "cert": "heavy_weapons"},
					{"row": 5, "name": "Redline", "desc": "Redline: Desperation Curve exponent 1.5 -> 1.2 (stronger mid-charge)", "keystone": true, "keystone_id": "redline"},
				],
			},
			{
				"id": "resonance",
				"name": "Resonance & Arc",
				"core_stat": "resonance_dmg_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Harmonic Gain", "desc": "+10% Resonance / Ionic dmg", "keystone": false},
					{"row": 2, "name": "Conductive Brine", "desc": "Arc chain +1 (unlocks Medium Weapons)", "keystone": false, "cert": "medium_weapons"},
					{"row": 3, "name": "Wide Aperture", "desc": "Resonance cone +20% width", "keystone": false},
					{"row": 4, "name": "Capacitive Shock", "desc": "Arc stuns drones and minis 0.5 s (unlocks Heavy Weapons)", "keystone": false, "cert": "heavy_weapons"},
					{"row": 5, "name": "Harmonic Cascade", "desc": "Harmonic Cascade: Resonance kills shatter into Arc chains", "keystone": true, "keystone_id": "harmonic_cascade"},
				],
			},
			{
				"id": "gunnery",
				"name": "Gunnery",
				"core_stat": "crit_chance_bonus",
				"recursive_step": 0.01,
				"rows": [
					{"row": 1, "name": "Precision Optics", "desc": "+5% crit chance", "keystone": false},
					{"row": 2, "name": "Predictive Lead", "desc": "+10% tracking (unlocks Medium Weapons)", "keystone": false, "cert": "medium_weapons"},
					{"row": 3, "name": "Thermal Overclock", "desc": "Overdrive weapons +10% more", "keystone": false},
					{"row": 4, "name": "Core Targeting", "desc": "Weak-point (core) hits +25% (unlocks Heavy Weapons)", "keystone": false, "cert": "heavy_weapons"},
					{"row": 5, "name": "Fractal Focus", "desc": "Fractal Focus: consecutive core hits stack +5% dmg (max 10)", "keystone": true, "keystone_id": "fractal_focus"},
				],
			},
		],
	},
	"armor": {
		"id": "armor",
		"name": "ARMOR",
		"branches": [
			{
				"id": "shields",
				"name": "Cavitation Shields",
				"core_stat": "shield_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Dense Bubble", "desc": "+10% shield HP", "keystone": false},
					{"row": 2, "name": "Rapid Cavitation", "desc": "Shield regen +15%", "keystone": false},
					{"row": 3, "name": "Resonant Shell", "desc": "Hardener +5% resist", "keystone": false},
					{"row": 4, "name": "Bubble Burst", "desc": "Shield break triggers a 1 s Bubble Burst knockback", "keystone": false},
					{"row": 5, "name": "Supercavitation Veil", "desc": "Supercavitation Veil: at full shield, +20% speed and -30% signature", "keystone": true, "keystone_id": "supercavitation_veil"},
				],
			},
			{
				"id": "ablative",
				"name": "Ablative Armor",
				"core_stat": "armor_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Layered Alloy", "desc": "+10% armour HP", "keystone": false},
					{"row": 2, "name": "Balanced Trim", "desc": "Plating agility penalty -50%", "keystone": false},
					{"row": 3, "name": "Tempered Lattice", "desc": "+5% all armour resists", "keystone": false},
					{"row": 4, "name": "Hydrostatic Plate", "desc": "Armour absorbs pressure crush damage first", "keystone": false},
					{"row": 5, "name": "Penrose Plating", "desc": "Penrose Plating: aperiodic plates give +3% resist per hit type (stacks to 30%)", "keystone": true, "keystone_id": "penrose_plating"},
				],
			},
			{
				"id": "structure",
				"name": "Structure & Pressure",
				"core_stat": "struct_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Reinforced Ribs", "desc": "+10% structure", "keystone": false},
					{"row": 2, "name": "Corvette Certification", "desc": "Corvette Certification", "keystone": false, "cert": "corvette"},
					{"row": 3, "name": "Frigate Certification", "desc": "Frigate Certification · +1 Pressure headroom", "keystone": false, "cert": "frigate"},
					{"row": 4, "name": "Cruiser Certification", "desc": "Cruiser Certification", "keystone": false, "cert": "cruiser"},
					{"row": 5, "name": "Abyssal Keel", "desc": "Abyssal Keel: immune to +1-tier pressure penalties", "keystone": true, "keystone_id": "abyssal_keel"},
				],
			},
			{
				"id": "repair",
				"name": "Repair Systems",
				"core_stat": "repair_amount_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Efficient Paste", "desc": "Repair amount +10%", "keystone": false},
					{"row": 2, "name": "Low-Draw Cycle", "desc": "Repair cycle -10% EC", "keystone": false},
					{"row": 3, "name": "Symbiotic Cleaning", "desc": "Wrasse drones +25% repair", "keystone": false},
					{"row": 4, "name": "Field Annealing", "desc": "Strain repairs in the field (slowly)", "keystone": false},
					{"row": 5, "name": "Nanoweave Resurrection", "desc": "Nanoweave Resurrection: once per run, at 0 armour, refill 50%", "keystone": true, "keystone_id": "nanoweave_resurrection"},
				],
			},
			{
				"id": "damage_control",
				"name": "Damage Control",
				"core_stat": "strain_buildup_mult",
				"recursive_step": -0.03,
				"rows": [
					{"row": 1, "name": "Heat Sinks", "desc": "-10% Strain buildup", "keystone": false},
					{"row": 2, "name": "Modular Fuse", "desc": "Burnout repair 30% cheaper", "keystone": false},
					{"row": 3, "name": "Memetic Quarantine", "desc": "Mindvirus hits -15% dmg", "keystone": false},
					{"row": 4, "name": "Fast Reboot", "desc": "Neural Firewall cooldown -40%", "keystone": false},
					{"row": 5, "name": "Last Bulkhead", "desc": "Last Bulkhead: the first lethal hit per dock cycle leaves you at 1 structure (separate from Firewall)", "keystone": true, "keystone_id": "last_bulkhead"},
				],
			},
		],
	},
	"wildcard": {
		"id": "wildcard",
		"name": "WILDCARD",
		"branches": [
			{
				"id": "mining",
				"name": "Mining & Refining",
				"core_stat": "mining_yield_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Resonant Bit", "desc": "Phase-Lock band +5%", "keystone": false},
					{"row": 2, "name": "Clean Extraction", "desc": "Yield +15%", "keystone": false},
					{"row": 3, "name": "Lattice Purity", "desc": "Perfect Lock gives +1 extra crystal roll", "keystone": false},
					{"row": 4, "name": "Trained Remoras", "desc": "Remora drones 60% yield", "keystone": false},
					{"row": 5, "name": "Resonant Prospector", "desc": "Resonant Prospector: Phase-Lock patterns show a 0.5 s preview ghost", "keystone": true, "keystone_id": "resonant_prospector"},
				],
			},
			{
				"id": "sonar",
				"name": "Sonar & Survey",
				"core_stat": "sonar_range_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Long Ping", "desc": "Sonar range +15%", "keystone": false},
					{"row": 2, "name": "Rift Echo", "desc": "Sonar reveals artifacts at 2x range", "keystone": false},
					{"row": 3, "name": "Geode Telemetry", "desc": "Atlas shows deposit respawn timers", "keystone": false},
					{"row": 4, "name": "Concussive Ping", "desc": "Sonar ping briefly stuns small fauna", "keystone": false},
					{"row": 5, "name": "Deep Echo", "desc": "Deep Echo: sonar reveals Mindvirus and stealthed enemies through walls", "keystone": true, "keystone_id": "deep_echo"},
				],
			},
			{
				"id": "navigation",
				"name": "Propulsion & Navigation",
				"core_stat": "speed_mult",
				"recursive_step": 0.03,
				"rows": [
					{"row": 1, "name": "Hydrofoil Trim", "desc": "Speed +5%", "keystone": false},
					{"row": 2, "name": "Quick Spool", "desc": "Warp Home spool -30%", "keystone": false},
					{"row": 3, "name": "Exotic Salvage", "desc": "QAD component discount 25%", "keystone": false},
					{"row": 4, "name": "Ballast Purge", "desc": "Burst Ballast cooldown -30%", "keystone": false},
					{"row": 5, "name": "Alcubierre Mastery", "desc": "Alcubierre Mastery: QAD spool 15 s -> 6 s and works in combat", "keystone": true, "keystone_id": "alcubierre_mastery"},
				],
			},
			{
				"id": "drones",
				"name": "Drones",
				"core_stat": "drone_dmg_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Swarm Uplink", "desc": "Drone dmg / HP +10%", "keystone": false},
					{"row": 2, "name": "Parallel Bay", "desc": "+1 drone control", "keystone": false},
					{"row": 3, "name": "Shared Telemetry", "desc": "Drones inherit 25% of your damage mods", "keystone": false},
					{"row": 4, "name": "Mitosis Frame", "desc": "Pilotfish split on death into 2 minis", "keystone": false},
					{"row": 5, "name": "Shoal Mind", "desc": "Shoal Mind: +2 drone control, and drones orbit as a shield (absorb 15% dmg)", "keystone": true, "keystone_id": "shoal_mind"},
				],
			},
			{
				"id": "exotics",
				"name": "Exotics",
				"core_stat": "voidic_siphon_yield_mult",
				"recursive_step": 0.05,
				"rows": [
					{"row": 1, "name": "Dense Suspension", "desc": "Ink / Kelp duration +20%", "keystone": false},
					{"row": 2, "name": "Dual Anchoring", "desc": "Restore Beacon +1 anchor / run", "keystone": false},
					{"row": 3, "name": "Blowhole Resonance", "desc": "Voidic Siphon yield +25%", "keystone": false},
					{"row": 4, "name": "Zero-Point Catalytic", "desc": "Voidic Reactor efficiency +20%", "keystone": false},
					{"row": 5, "name": "Event Horizon", "desc": "Event Horizon: Wormhole Generator +1 charge; nested Restore Beacon preserves parent run progress", "keystone": true, "keystone_id": "event_horizon"},
				],
			},
		],
	},
}


## Full static skill tree definition dictionary (3 trees, 5 branches each, rows 1..5 + recursive NG+ metadata).
static func tree_def() -> Dictionary:
	var out: Dictionary = {}
	for tree_id in TREE_DEFS:
		var t: Dictionary = (TREE_DEFS[tree_id] as Dictionary).duplicate(true)
		t["max_base_row"] = MAX_RANK_PER_CYCLE
		t["recursive_rule"] = {
			"starts_at_row": 6,
			"keystone_every": 5,
			"desc": "NG+ Recursive Nodes: rows 6+ repeat the branch core stat scaling and add a Keystone variant every 5 rows.",
		}
		out[tree_id] = t
	return out


## Maximum unlocked row per branch for a given NG+ cycle (5 in Cycle 0, 10 in NG+1, etc.).
static func max_row_for_cycle(ng_cycle: int = 0) -> int:
	return MAX_RANK_PER_CYCLE * (maxi(0, ng_cycle) + 1)


## Return the node definition for any row (1..5 base, 6+ NG+ recursive nodes).
static func recursive_node_def(tree_id: String, branch_id: String, row: int) -> Dictionary:
	if not TREE_DEFS.has(tree_id) or row < 1:
		return {}
	var t: Dictionary = TREE_DEFS[tree_id]
	for b in t["branches"]:
		var bd := b as Dictionary
		if str(bd["id"]) == branch_id:
			var rows: Array = bd["rows"]
			if row <= 5:
				return (rows[row - 1] as Dictionary).duplicate(true)
			var order := ((row - 1) / 5) + 1
			var is_ks := (row % 5) == 0
			var base_row: Dictionary = rows[(row - 1) % 5]
			var step := float(bd.get("recursive_step", 0.05))
			var pct := roundi(absf(step) * 100.0)
			var sign_str := "-" if step < 0.0 else "+"
			return {
				"row": row,
				"name": "%s (Order %d)" % [str(base_row["name"]), order],
				"desc": "Recursive Node: %s%d%% %s%s" % [
					sign_str,
					pct,
					str(bd["core_stat"]),
					(" · Recursive Keystone Variant" if is_ks else ""),
				],
				"keystone": is_ks,
				"recursive": true,
				"order": order,
			}
	return {}


## XP required to advance a module family from mastery level `lv` to `lv + 1`.
static func xp_for_mastery_level(lv: int) -> int:
	var l := maxi(1, lv)
	return maxi(100, roundi(100.0 * pow(float(l), 1.8)))


## Extract branch rank supporting both nested `{tree: {branch: r}}` and flat `{"tree.branch": r}` / `{"branch": r}`.
static func _branch_rank(skill_ranks: Dictionary, tree_id: String, branch_id: String, max_rank: int) -> int:
	var raw := 0
	if skill_ranks.has(tree_id) and skill_ranks[tree_id] is Dictionary:
		var td := skill_ranks[tree_id] as Dictionary
		if td.has(branch_id):
			raw = int(td[branch_id])
	elif skill_ranks.has(tree_id + "." + branch_id):
		raw = int(skill_ranks[tree_id + "." + branch_id])
	elif skill_ranks.has(branch_id):
		raw = int(skill_ranks[branch_id])
	return clampi(raw, 0, max_rank)


## Compute all skill tree multipliers, module mastery multipliers, hull class bonuses,
## certifications, keystones, and NG+ recursion scaling.
static func compute_bonuses(
	skill_ranks: Dictionary,
	module_mastery: Dictionary,
	hull_class: String,
	ng_cycle: int = 0
) -> Dictionary:
	var cycle := maxi(0, ng_cycle)
	var max_r := max_row_for_cycle(cycle)
	var recursion_mult := pow(RECURSION_STAT_BASE, float(cycle))

	# Weapons branches
	var r_torp := _branch_rank(skill_ranks, "weapons", "torpedoes", max_r)
	var r_kin := _branch_rank(skill_ranks, "weapons", "kinetics", max_r)
	var r_eng := _branch_rank(skill_ranks, "weapons", "energy", max_r)
	var r_res := _branch_rank(skill_ranks, "weapons", "resonance", max_r)
	var r_gun := _branch_rank(skill_ranks, "weapons", "gunnery", max_r)

	# Armor branches
	var r_sh := _branch_rank(skill_ranks, "armor", "shields", max_r)
	var r_ab := _branch_rank(skill_ranks, "armor", "ablative", max_r)
	var r_st := _branch_rank(skill_ranks, "armor", "structure", max_r)
	var r_rep := _branch_rank(skill_ranks, "armor", "repair", max_r)
	var r_dc := _branch_rank(skill_ranks, "armor", "damage_control", max_r)

	# Wildcard branches
	var r_min := _branch_rank(skill_ranks, "wildcard", "mining", max_r)
	var r_son := _branch_rank(skill_ranks, "wildcard", "sonar", max_r)
	var r_nav := _branch_rank(skill_ranks, "wildcard", "navigation", max_r)
	var r_dro := _branch_rank(skill_ranks, "wildcard", "drones", max_r)
	var r_exo := _branch_rank(skill_ranks, "wildcard", "exotics", max_r)

	# Weapon multipliers & effects
	var torpedo_dmg_mult := 1.0 + (0.10 if r_torp >= 1 else 0.0) + 0.05 * float(maxi(0, r_torp - 5))
	var torpedoes_in_flight_bonus := 1 if r_torp >= 2 else 0
	var lattice_split_depth_bonus := 1 if r_torp >= 3 else 0
	var depth_charges_home := r_torp >= 4
	var swarm_doctrine := r_torp >= 5

	var kinetic_dmg_mult := 1.0 + (0.10 if r_kin >= 1 else 0.0) + 0.05 * float(maxi(0, r_kin - 5))
	var projectile_vel_mult := 1.0 + (0.15 if r_kin >= 2 else 0.0)
	var railspike_pierce_bonus := 1 if r_kin >= 3 else 0
	var harpoon_targets := 2 if r_kin >= 4 else 1
	var momentum_transfer := r_kin >= 5

	var thermal_dmg_mult := 1.0 + (0.10 if r_eng >= 1 else 0.0) + 0.05 * float(maxi(0, r_eng - 5))
	var energy_dmg_mult := 1.0 + (0.10 if r_eng >= 1 else 0.0) + 0.05 * float(maxi(0, r_eng - 5))
	var plasma_ramp_mult := 0.70 if r_eng >= 2 else 1.0
	var julia_bonus_bolts := 1 if r_eng >= 3 else 0
	var entropy_resist_strip_bonus := 0.10 if r_eng >= 4 else 0.0
	var redline := r_eng >= 5
	var desperation_exponent := 1.2 if redline else 1.5

	var resonance_dmg_mult := 1.0 + (0.10 if r_res >= 1 else 0.0) + 0.05 * float(maxi(0, r_res - 5))
	var ionic_dmg_mult := 1.0 + (0.10 if r_res >= 1 else 0.0) + 0.05 * float(maxi(0, r_res - 5))
	var arc_chain_bonus := 1 if r_res >= 2 else 0
	var resonance_cone_mult := 1.0 + (0.20 if r_res >= 3 else 0.0)
	var arc_stun_s := 0.5 if r_res >= 4 else 0.0
	var harmonic_cascade := r_res >= 5

	var crit_chance_bonus := (0.05 if r_gun >= 1 else 0.0) + 0.01 * float(maxi(0, r_gun - 5))
	var tracking_bonus := 0.10 if r_gun >= 2 else 0.0
	var overdrive_bonus := 0.10 if r_gun >= 3 else 0.0
	var core_hit_dmg_mult := 1.0 + (0.25 if r_gun >= 4 else 0.0)
	var fractal_focus := r_gun >= 5

	var max_weapons_rank := maxi(r_torp, maxi(r_kin, maxi(r_eng, maxi(r_res, r_gun))))
	var cert_medium_weapons := max_weapons_rank >= 2
	var cert_heavy_weapons := max_weapons_rank >= 4

	# Armor multipliers & effects
	var shield_mult := 1.0 + (0.10 if r_sh >= 1 else 0.0) + 0.05 * float(maxi(0, r_sh - 5))
	var shield_regen_mult := 1.0 + (0.15 if r_sh >= 2 else 0.0)
	var shield_hardener_bonus := 0.05 if r_sh >= 3 else 0.0
	var shield_break_burst := r_sh >= 4
	var supercavitation_veil := r_sh >= 5

	var armor_mult := 1.0 + (0.10 if r_ab >= 1 else 0.0) + 0.05 * float(maxi(0, r_ab - 5))
	var plating_agility_penalty_mult := 0.50 if r_ab >= 2 else 1.0
	var armor_resist_bonus := 0.05 if r_ab >= 3 else 0.0
	var armor_absorbs_pressure := r_ab >= 4
	var penrose_plating := r_ab >= 5

	var struct_mult := 1.0 + (0.10 if r_st >= 1 else 0.0) + 0.05 * float(maxi(0, r_st - 5))
	var cert_corvette := r_st >= 2
	var cert_frigate := r_st >= 3
	var pressure_headroom := (1 if r_st >= 3 else 0) + maxi(0, (r_st - 5) / 5)
	var cert_cruiser := r_st >= 4
	var abyssal_keel := r_st >= 5

	var repair_amount_mult := 1.0 + (0.10 if r_rep >= 1 else 0.0) + 0.05 * float(maxi(0, r_rep - 5))
	var repair_ec_mult := 0.90 if r_rep >= 2 else 1.0
	var wrasse_repair_mult := 1.0 + (0.25 if r_rep >= 3 else 0.0)
	var field_strain_repair := r_rep >= 4
	var nanoweave_resurrection := r_rep >= 5

	var strain_buildup_mult := (0.90 if r_dc >= 1 else 1.0) * pow(0.97, float(maxi(0, r_dc - 5)))
	var burnout_cost_mult := 0.70 if r_dc >= 2 else 1.0
	var mindvirus_dmg_mult := 0.85 if r_dc >= 3 else 1.0
	var firewall_cd_mult := 0.60 if r_dc >= 4 else 1.0
	var last_bulkhead := r_dc >= 5

	# Wildcard multipliers & effects
	var lock_band_mult := 1.0 + (0.05 if r_min >= 1 else 0.0)
	var mining_yield_mult := 1.0 + (0.15 if r_min >= 2 else 0.0) + 0.05 * float(maxi(0, r_min - 5))
	var perfect_lock_extra_crystal := 1 if r_min >= 3 else 0
	var remora_yield_rate := 0.60 if r_min >= 4 else 0.40
	var resonant_prospector := r_min >= 5

	var sonar_range_mult := 1.0 + (0.15 if r_son >= 1 else 0.0) + 0.05 * float(maxi(0, r_son - 5))
	var sonar_artifact_range_mult := 2.0 if r_son >= 2 else 1.0
	var atlas_respawn_timers := r_son >= 3
	var sonar_stuns_fauna := r_son >= 4
	var deep_echo := r_son >= 5

	var speed_mult := 1.0 + (0.05 if r_nav >= 1 else 0.0) + 0.03 * float(maxi(0, r_nav - 5))
	var warp_home_spool_mult := 0.70 if r_nav >= 2 else 1.0
	var qad_cost_mult := 0.75 if r_nav >= 3 else 1.0
	var mwd_cd_mult := 0.70 if r_nav >= 4 else 1.0
	var alcubierre_mastery := r_nav >= 5
	var qad_spool_s := 6.0 if alcubierre_mastery else 15.0
	var qad_in_combat := alcubierre_mastery

	var drone_dmg_mult := 1.0 + (0.10 if r_dro >= 1 else 0.0) + 0.05 * float(maxi(0, r_dro - 5))
	var drone_hp_mult := 1.0 + (0.10 if r_dro >= 1 else 0.0) + 0.05 * float(maxi(0, r_dro - 5))
	var drone_cap_bonus := (1 if r_dro >= 2 else 0) + (2 if r_dro >= 5 else 0)
	var drone_inherit_mod_frac := 0.25 if r_dro >= 3 else 0.0
	var pilotfish_split := r_dro >= 4
	var shoal_mind := r_dro >= 5

	var ink_kelp_dur_mult := 1.0 + (0.20 if r_exo >= 1 else 0.0)
	var restore_beacon_bonus_anchors := 1 if r_exo >= 2 else 0
	var voidic_siphon_yield_mult := 1.0 + (0.25 if r_exo >= 3 else 0.0) + 0.05 * float(maxi(0, r_exo - 5))
	var voidic_reactor_eff_mult := 1.0 + (0.20 if r_exo >= 4 else 0.0)
	var event_horizon := r_exo >= 5
	var wormhole_bonus_charges := 1 if event_horizon else 0

	# Hull-class mastery & Role bonuses (GDD §11.2)
	var raw_hm: Variant = module_mastery.get("hull_" + hull_class, module_mastery.get(hull_class, 0))
	var hm_val: int = int((raw_hm as Dictionary).get("level", 0)) if raw_hm is Dictionary else int(raw_hm)
	var hull_mastery_lv := clampi(hm_val, 0, max_r)
	var drill_pg_mult := 1.0
	var desperation_max_bonus := 0.0
	var frigate_free_medium := false
	match hull_class:
		"diver":
			lock_band_mult += 0.06 * float(hull_mastery_lv)
			sonar_range_mult += 0.05 * float(hull_mastery_lv)
			drill_pg_mult = 0.50
		"corvette":
			energy_dmg_mult += 0.05 * float(hull_mastery_lv)
			speed_mult += 0.04 * float(hull_mastery_lv)
			desperation_max_bonus = 0.20
		"frigate":
			torpedo_dmg_mult += 0.05 * float(hull_mastery_lv)
			kinetic_dmg_mult += 0.05 * float(hull_mastery_lv)
			armor_mult += 0.04 * float(hull_mastery_lv)
			frigate_free_medium = true
		"cruiser":
			drone_dmg_mult += 0.08 * float(hull_mastery_lv)
			drone_hp_mult += 0.08 * float(hull_mastery_lv)
			shield_mult += 0.04 * float(hull_mastery_lv)
			warp_home_spool_mult *= 0.50

	# Per-family Module Mastery (+2% per level, capped per cycle)
	var mastery_mults: Dictionary = {}
	for raw_key in module_mastery:
		var fam := str(raw_key)
		var raw_val: Variant = module_mastery[raw_key]
		var val_i: int = int((raw_val as Dictionary).get("level", 0)) if raw_val is Dictionary else int(raw_val)
		var lv := clampi(val_i, 0, max_r)
		mastery_mults[fam] = 1.0 + MASTERY_PER_LEVEL * float(lv)

	var certs := {
		"corvette": cert_corvette,
		"frigate": cert_frigate,
		"cruiser": cert_cruiser,
		"medium_weapons": cert_medium_weapons,
		"heavy_weapons": cert_heavy_weapons,
	}
	var keystones := {
		"swarm_doctrine": swarm_doctrine,
		"momentum_transfer": momentum_transfer,
		"redline": redline,
		"harmonic_cascade": harmonic_cascade,
		"fractal_focus": fractal_focus,
		"supercavitation_veil": supercavitation_veil,
		"penrose_plating": penrose_plating,
		"abyssal_keel": abyssal_keel,
		"nanoweave_resurrection": nanoweave_resurrection,
		"last_bulkhead": last_bulkhead,
		"resonant_prospector": resonant_prospector,
		"deep_echo": deep_echo,
		"alcubierre_mastery": alcubierre_mastery,
		"shoal_mind": shoal_mind,
		"event_horizon": event_horizon,
	}

	return {
		"ng_cycle": cycle,
		"recursion_mult": recursion_mult,
		"hull_class": hull_class,
		"hull_mastery_lv": hull_mastery_lv,
		"mastery_mults": mastery_mults,
		# Weapon groups
		"torpedo_dmg_mult": torpedo_dmg_mult,
		"kinetic_dmg_mult": kinetic_dmg_mult,
		"thermal_dmg_mult": thermal_dmg_mult,
		"energy_dmg_mult": energy_dmg_mult,
		"resonance_dmg_mult": resonance_dmg_mult,
		"ionic_dmg_mult": ionic_dmg_mult,
		"entropic_dmg_mult": 1.0,
		"torpedoes_in_flight_bonus": torpedoes_in_flight_bonus,
		"lattice_split_depth_bonus": lattice_split_depth_bonus,
		"depth_charges_home": depth_charges_home,
		"projectile_vel_mult": projectile_vel_mult,
		"railspike_pierce_bonus": railspike_pierce_bonus,
		"harpoon_targets": harpoon_targets,
		"plasma_ramp_mult": plasma_ramp_mult,
		"julia_bonus_bolts": julia_bonus_bolts,
		"entropy_resist_strip_bonus": entropy_resist_strip_bonus,
		"desperation_exponent": desperation_exponent,
		"desperation_max_bonus": desperation_max_bonus,
		"arc_chain_bonus": arc_chain_bonus,
		"resonance_cone_mult": resonance_cone_mult,
		"arc_stun_s": arc_stun_s,
		# Crit & gunnery
		"crit_chance_bonus": crit_chance_bonus,
		"tracking_bonus": tracking_bonus,
		"overdrive_bonus": overdrive_bonus,
		"core_hit_dmg_mult": core_hit_dmg_mult,
		# Defence layers
		"shield_mult": shield_mult,
		"shield_regen_mult": shield_regen_mult,
		"shield_hardener_bonus": shield_hardener_bonus,
		"shield_break_burst": shield_break_burst,
		"armor_mult": armor_mult,
		"plating_agility_penalty_mult": plating_agility_penalty_mult,
		"armor_resist_bonus": armor_resist_bonus,
		"armor_absorbs_pressure": armor_absorbs_pressure,
		"struct_mult": struct_mult,
		"pressure_headroom": pressure_headroom,
		"repair_amount_mult": repair_amount_mult,
		"repair_ec_mult": repair_ec_mult,
		"wrasse_repair_mult": wrasse_repair_mult,
		"field_strain_repair": field_strain_repair,
		"strain_buildup_mult": strain_buildup_mult,
		"burnout_cost_mult": burnout_cost_mult,
		"mindvirus_dmg_mult": mindvirus_dmg_mult,
		"firewall_cd_mult": firewall_cd_mult,
		# Mobility, Mining, Sonar, QAD, Drones, Exotics
		"speed_mult": speed_mult,
		"lock_band_mult": lock_band_mult,
		"mining_yield_mult": mining_yield_mult,
		"perfect_lock_extra_crystal": perfect_lock_extra_crystal,
		"remora_yield_rate": remora_yield_rate,
		"sonar_range_mult": sonar_range_mult,
		"sonar_artifact_range_mult": sonar_artifact_range_mult,
		"atlas_respawn_timers": atlas_respawn_timers,
		"sonar_stuns_fauna": sonar_stuns_fauna,
		"warp_home_spool_mult": warp_home_spool_mult,
		"qad_cost_mult": qad_cost_mult,
		"qad_spool_s": qad_spool_s,
		"qad_in_combat": qad_in_combat,
		"mwd_cd_mult": mwd_cd_mult,
		"drone_dmg_mult": drone_dmg_mult,
		"drone_hp_mult": drone_hp_mult,
		"drone_cap_bonus": drone_cap_bonus,
		"drone_inherit_mod_frac": drone_inherit_mod_frac,
		"pilotfish_split": pilotfish_split,
		"ink_kelp_dur_mult": ink_kelp_dur_mult,
		"restore_beacon_bonus_anchors": restore_beacon_bonus_anchors,
		"voidic_siphon_yield_mult": voidic_siphon_yield_mult,
		"voidic_reactor_eff_mult": voidic_reactor_eff_mult,
		"wormhole_bonus_charges": wormhole_bonus_charges,
		"drill_pg_mult": drill_pg_mult,
		"frigate_free_medium": frigate_free_medium,
		# Certifications (flat + nested)
		"certifications": certs,
		"cert_corvette": cert_corvette,
		"cert_frigate": cert_frigate,
		"cert_cruiser": cert_cruiser,
		"cert_medium_weapons": cert_medium_weapons,
		"cert_heavy_weapons": cert_heavy_weapons,
		# Keystones (flat + nested)
		"keystones": keystones,
		"swarm_doctrine": swarm_doctrine,
		"momentum_transfer": momentum_transfer,
		"redline": redline,
		"harmonic_cascade": harmonic_cascade,
		"fractal_focus": fractal_focus,
		"supercavitation_veil": supercavitation_veil,
		"penrose_plating": penrose_plating,
		"abyssal_keel": abyssal_keel,
		"nanoweave_resurrection": nanoweave_resurrection,
		"last_bulkhead": last_bulkhead,
		"resonant_prospector": resonant_prospector,
		"deep_echo": deep_echo,
		"alcubierre_mastery": alcubierre_mastery,
		"shoal_mind": shoal_mind,
		"event_horizon": event_horizon,
	}
