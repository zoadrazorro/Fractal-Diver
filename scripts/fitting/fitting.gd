class_name Fitting
extends RefCounted
## Validates PG / Logic / Charge / Slot budgets for a HullDef + ModuleDef array
## and computes effective stat multipliers with GDD §10 stacking penalties,
## Core Bay / Grafts, Set bonuses, Theorems / Uniques, and SkillTrees / Mastery.

const PilotStatsScript := preload("res://scripts/fitting/pilot_stats.gd")
const SkillTreesScript := preload("res://scripts/fitting/skill_trees.gd")

const SET_PIECES := {
	"fibonacci": ["dart_torpedo", "lattice_torpedo", "supercavitation_drive", "spiral_fin_graft", "charge_regulator", "sonar_array"],
	"euler": ["plasma_lance", "arc_tether", "plasma_heatsink", "nanoweave_repairer"],
	"noether": ["resonant_hardener", "resonant_membrane", "pressure_bulkhead"],
	"mandelbrot": ["drone", "wrasse_drone", "remora_drone", "lattice_hull_graft", "biolume_tagger"],
}

var hull: HullDef
var modules: Array[ModuleDef] = []
var pilot_attrs: Dictionary = {"hull": 0, "drive": 0, "sync": 0, "cognition": 0}
var skill_ranks: Dictionary = {}
var module_mastery: Dictionary = {}
var ng_cycle: int = 0

var pg_used: float = 0.0
var logic_used: float = 0.0
var charge_budget_used: float = 0.0
var high_used: int = 0
var mid_used: int = 0
var low_used: int = 0
var core_used: int = 0
var graft_used: int = 0

var valid: bool = true
var errors: Array[String] = []

var shield_mult: float = 1.0
var shield_flat: float = 0.0
var armor_mult: float = 1.0
var armor_flat: float = 0.0
var struct_mult: float = 1.0
var struct_flat: float = 0.0
var speed_mult: float = 1.0
var agility_mult: float = 1.0
var weapon_dmg_mult: float = 1.0
var weapon_damage_mult: float:
	get:
		return weapon_dmg_mult
	set(v):
		weapon_dmg_mult = v
var pressure_bonus: int = 0
var charge_bonus: float = 0.0
var charge_mult: float = 1.0
var aoe_bonus: float = 0.0
var aoe_mult: float = 1.0
var stun_bonus: float = 0.0
var stun_mult: float = 1.0
var sonar_range_mult: float = 1.0
var lock_band_mult: float = 1.0
var pg_mult: float = 1.0
var logic_mult: float = 1.0
var cargo_mult: float = 1.0
var all_resist_bonus: float = 0.0
var crit_chance_bonus: float = 0.0

var torpedo_dmg_mult: float = 1.0
var kinetic_dmg_mult: float = 1.0
var thermal_dmg_mult: float = 1.0
var energy_dmg_mult: float = 1.0
var resonance_dmg_mult: float = 1.0
var ionic_dmg_mult: float = 1.0
var entropic_dmg_mult: float = 1.0
var drone_cap_bonus: int = 0
var drone_dmg_mult: float = 1.0
var drone_hp_mult: float = 1.0

var has_sonic: bool = false
var sonic_tier: int = 1
var sonic_base_radius: float = 0.0
var sonic_base_stun: float = 0.0
var salvage_find: float = 0.0
var qbit_find: float = 0.0

# Core Bay & special module flags (GDD §13.1, §13.4)
var has_qad: bool = false
var has_voidic_reactor: bool = false
var has_wormhole: bool = false
var has_recursion_engine: bool = false
var has_neural_firewall: bool = false
var has_drones: bool = false
var voidic_gated: bool = false

# Desperation & survival hooks
var desperation_max_bonus: float = 0.0
var desperation_exponent: float = 1.5
var mindvirus_dmg_mult: float = 1.0
var firewall_cd_mult: float = 1.0

# Sets, Theorems, Uniques, Skills, Recursion (GDD §14.5-14.7, §15, §20)
var active_sets: Dictionary = {}
var set_fibonacci_pieces: int = 0
var set_fibonacci_spiral: bool = false
var set_euler_pieces: int = 0
var set_euler_chain_all: bool = false
var set_euler_zero_charge: bool = false
var set_noether_pieces: int = 0
var set_noether_symmetry: bool = false
var set_mandelbrot_pieces: int = 0
var set_mandelbrot_split: bool = false

var active_theorems: Array[String] = []
var active_uniques: Array[String] = []
var theorem_flags: Dictionary = {}
var unique_flags: Dictionary = {}
var skill_bonuses: Dictionary = {}
var recursion_mult: float = 1.0

var pilot_pg_bonus: float = 0.0
var pilot_logic_bonus: float = 0.0
var pilot_charge_flat: float = 0.0
var pilot_armor_bonus: float = 0.0
var pilot_struct_bonus: float = 0.0
var pilot_kin_mult: float = 1.0
var pilot_energy_mult: float = 1.0
var pilot_crit_chance: float = 0.05
var pilot_tracking_bonus: float = 0.0
var pilot_speed_mult: float = 1.0
var pilot_lock_band_mult: float = 1.0


func _init(
	p_hull: HullDef = null,
	p_modules: Array[ModuleDef] = [],
	p_attrs: Dictionary = {},
	p_skill_ranks: Dictionary = {},
	p_module_mastery: Dictionary = {},
	p_ng_cycle: int = 0
) -> void:
	hull = p_hull if p_hull else HullDef.get_hull("diver_mk1")
	modules = p_modules.duplicate()
	pilot_attrs = PilotStatsScript.sanitize_attrs(p_attrs)
	skill_ranks = p_skill_ranks.duplicate(true)
	module_mastery = p_module_mastery.duplicate(true)
	ng_cycle = maxi(0, p_ng_cycle)
	recompute()


## EVE-style stacking penalty per GDD §10/§13.2: exp(-(i / 2.67)^2).
## 1st = 100%, 2nd = 87%, 3rd = 57%, 4th = 28%.
static func stacking_penalty(index: int) -> float:
	if index <= 0:
		return 1.0
	var x := float(index) / 2.67
	return exp(-(x * x))


## Build and evaluate a Fitting from a HullDef and ModuleDef array.
static func build(
	hull_def: HullDef,
	mod_defs: Array[ModuleDef],
	p_attrs: Dictionary = {},
	p_skill_ranks: Dictionary = {},
	p_module_mastery: Dictionary = {},
	p_ng_cycle: int = 0
) -> Fitting:
	return Fitting.new(hull_def, mod_defs, p_attrs, p_skill_ranks, p_module_mastery, p_ng_cycle)


## Build and evaluate a Fitting from string IDs (ignoring unknown module IDs).
static func from_ids(
	hull_id: String,
	module_ids: Array,
	p_attrs: Dictionary = {},
	p_skill_ranks: Dictionary = {},
	p_module_mastery: Dictionary = {},
	p_ng_cycle: int = 0
) -> Fitting:
	var h := HullDef.get_scaled_hull(hull_id, 1)
	var mods: Array[ModuleDef] = []
	for raw_id in module_ids:
		var m := ModuleDef.get_module(str(raw_id))
		if m:
			mods.append(m)
	return Fitting.new(h, mods, p_attrs, p_skill_ranks, p_module_mastery, p_ng_cycle)


## Build and evaluate a Fitting from rich item Dictionaries (applying affixes & inserted Lemmas).
static func from_items(
	hull_id: String,
	items: Array,
	p_attrs: Dictionary = {},
	p_skill_ranks: Dictionary = {},
	p_module_mastery: Dictionary = {},
	p_ng_cycle: int = 0
) -> Fitting:
	var h := HullDef.get_scaled_hull(hull_id, 1)
	var mods: Array[ModuleDef] = []
	for raw in items:
		if raw is Dictionary:
			var it := raw as Dictionary
			var m := ModuleDef.get_module(str(it.get("def_id", "")))
			if m:
				var tier := maxi(1, int(it.get("tier", m.rating)))
				m.rating = maxi(m.rating, tier)
				m.set_meta("item_tier", tier)
				m.set_meta("_base_aoe_radius", m.aoe_radius)
				m.set_meta("_base_stun_duration", m.stun_duration)
				if it.has("set_id"):
					m.set_meta("set_id", str(it.get("set_id", "")))
				if it.has("rarity"):
					m.set_meta("rarity", str(it.get("rarity", "")))
				if it.has("theorem_id"):
					m.set_meta("theorem_id", str(it.get("theorem_id", "")))
				if it.has("unique_id"):
					m.set_meta("unique_id", str(it.get("unique_id", "")))
				var bonus: Variant = it.get("bonus", {})
				if bonus is Dictionary:
					var b := bonus as Dictionary
					m.shield_bonus += float(b.get("shield_bonus", 0.0))
					m.speed_bonus += float(b.get("speed_bonus", 0.0))
					m.weapon_dmg_bonus += float(b.get("weapon_dmg_bonus", 0.0))
					m.charge_bonus += float(b.get("charge_bonus", 0.0))
					m.pressure_bonus += int(b.get("pressure_bonus", 0))
					m.aoe_bonus += float(b.get("aoe_bonus", 0.0))
					m.stun_bonus += float(b.get("stun_bonus", 0.0))
					m.armor_flat += float(b.get("armor_flat", 0.0))
					m.shield_flat += float(b.get("shield_flat", 0.0))
					m.set_meta("salvage_find", float(b.get("salvage_find", 0.0)))
					m.set_meta("qbit_find", float(b.get("qbit_find", 0.0)))
				mods.append(m)
		else:
			var m2 := ModuleDef.get_module(str(raw))
			if m2:
				mods.append(m2)
	return Fitting.new(h, mods, p_attrs, p_skill_ranks, p_module_mastery, p_ng_cycle)


## Re-evaluate slot counts, PG/Logic/Charge budgets, Core/Graft/Set/Theorem/Skill bonuses.
func recompute() -> void:
	pg_used = 0.0
	logic_used = 0.0
	charge_budget_used = 0.0
	high_used = 0
	mid_used = 0
	low_used = 0
	core_used = 0
	graft_used = 0
	errors.clear()

	shield_mult = 1.0
	shield_flat = 0.0
	armor_mult = 1.0
	armor_flat = 0.0
	struct_mult = 1.0
	struct_flat = 0.0
	speed_mult = 1.0
	agility_mult = 1.0
	weapon_dmg_mult = 1.0
	pressure_bonus = 0
	charge_bonus = 0.0
	charge_mult = 1.0
	aoe_bonus = 0.0
	aoe_mult = 1.0
	stun_bonus = 0.0
	stun_mult = 1.0
	sonar_range_mult = 1.0
	lock_band_mult = 1.0
	pg_mult = 1.0
	logic_mult = 1.0
	cargo_mult = 1.0
	all_resist_bonus = 0.0
	crit_chance_bonus = 0.0

	torpedo_dmg_mult = 1.0
	kinetic_dmg_mult = 1.0
	thermal_dmg_mult = 1.0
	energy_dmg_mult = 1.0
	resonance_dmg_mult = 1.0
	ionic_dmg_mult = 1.0
	entropic_dmg_mult = 1.0
	drone_cap_bonus = 0
	drone_dmg_mult = 1.0
	drone_hp_mult = 1.0

	has_sonic = false
	sonic_tier = 1
	sonic_base_radius = 0.0
	sonic_base_stun = 0.0
	salvage_find = 0.0
	qbit_find = 0.0

	has_qad = false
	has_voidic_reactor = false
	has_wormhole = false
	has_recursion_engine = false
	has_neural_firewall = false
	has_drones = false
	voidic_gated = false

	desperation_max_bonus = 0.0
	desperation_exponent = 1.5
	mindvirus_dmg_mult = 1.0
	firewall_cd_mult = 1.0

	active_sets.clear()
	set_fibonacci_pieces = 0
	set_fibonacci_spiral = false
	set_euler_pieces = 0
	set_euler_chain_all = false
	set_euler_zero_charge = false
	set_noether_pieces = 0
	set_noether_symmetry = false
	set_mandelbrot_pieces = 0
	set_mandelbrot_split = false

	active_theorems.clear()
	active_uniques.clear()
	theorem_flags.clear()
	unique_flags.clear()

	var p_bon := PilotStatsScript.compute_bonuses(pilot_attrs)
	pilot_pg_bonus = float(p_bon["pg_bonus"])
	pilot_logic_bonus = float(p_bon["logic_bonus"])
	pilot_charge_flat = float(p_bon["charge_flat_bonus"])
	pilot_armor_bonus = float(p_bon["armor_bonus"])
	pilot_struct_bonus = float(p_bon["struct_bonus"])
	pilot_kin_mult = float(p_bon["kin_dmg_mult"])
	pilot_energy_mult = float(p_bon["energy_dmg_mult"])
	pilot_crit_chance = float(p_bon["crit_chance"])
	pilot_tracking_bonus = float(p_bon["tracking_bonus"])
	pilot_speed_mult = float(p_bon["speed_mult"])
	pilot_lock_band_mult = float(p_bon["lock_band_mult"])

	if not hull:
		valid = false
		errors.append("Missing hull definition.")
		return

	# Check Theorems first so Zorn's Lemma (+1 all skills) can feed SkillTrees if present.
	var zorns_bonus := false
	for m in modules:
		if m and str(m.get_meta("theorem_id", "")) == "zorns_lemma":
			zorns_bonus = true
	var eff_ranks := skill_ranks.duplicate(true)
	if zorns_bonus:
		for tree_id in ["weapons", "armor", "wildcard"]:
			var td: Dictionary = eff_ranks.get(tree_id, {}) as Dictionary
			for b in (SkillTreesScript.TREE_DEFS[tree_id]["branches"] as Array):
				var bid := str((b as Dictionary)["id"])
				td[bid] = int(td.get(bid, 0)) + 1
			eff_ranks[tree_id] = td

	skill_bonuses = SkillTreesScript.compute_bonuses(eff_ranks, module_mastery, hull.hull_class, ng_cycle)
	recursion_mult = float(skill_bonuses.get("recursion_mult", 1.0))

	# Pre-pass: detect Core Bay modules (especially Voidic Reactor for Tier V gating),
	# Neural Firewall, and Drones.
	for m in modules:
		if not m:
			continue
		if m.id == "qad_drive" or m.mod_type == "core_qad":
			has_qad = true
		if m.id == "voidic_reactor" or m.mod_type == "core_voidic_reactor":
			has_voidic_reactor = true
		if m.id == "wormhole_gen" or m.mod_type == "core_wormhole":
			has_wormhole = true
		if m.id == "recursion_engine" or m.mod_type == "core_recursion":
			has_recursion_engine = true
		if m.id == "neural_firewall" or m.stack_group == "neural_firewall":
			has_neural_firewall = true
		if m.mod_type == "drone" or m.id == "drone" or m.id.ends_with("_drone"):
			has_drones = true

	var drill_pg_mult := float(skill_bonuses.get("drill_pg_mult", 1.0))
	var frigate_free_med_used := false
	var groups: Dictionary = {}

	for m in modules:
		if not m:
			continue
		var m_pg := m.pg
		if drill_pg_mult < 1.0 and (m.id.begins_with("drill") or m.mod_type == "harvester" or m.stack_group == "drill"):
			m_pg *= drill_pg_mult
		var m_logic := m.logic
		if m.slot == "high" and m.weapon_size == "medium":
			if hull.hull_class in ["diver", "corvette"]:
				errors.append("Medium weapon %s requires Frigate or Cruiser hull." % m.name)
			elif hull.hull_class == "frigate" and not frigate_free_med_used:
				frigate_free_med_used = true
				m_logic = m.logic / 1.6
		elif m.slot == "high" and m.weapon_size == "heavy":
			if hull.hull_class != "cruiser":
				errors.append("Heavy weapon %s requires Cruiser hull." % m.name)

		pg_used += m_pg
		logic_used += m_logic
		charge_budget_used += m.charge_cost

		match m.slot:
			"high":
				high_used += 1
			"mid":
				mid_used += 1
			"low":
				low_used += 1
			"core":
				core_used += 1
			"graft":
				graft_used += 1
			_:
				errors.append("Unknown slot '%s' on %s." % [m.slot, m.id])

		var g := m.stack_group if not m.stack_group.is_empty() else m.id
		if not groups.has(g):
			groups[g] = []
		(groups[g] as Array).append(m)

		_collect_item_specials(m)

	# Slot budget errors
	if high_used > hull.high_slots:
		errors.append("High slots exceeded (%d / %d)." % [high_used, hull.high_slots])
	if mid_used > hull.mid_slots:
		errors.append("Mid slots exceeded (%d / %d)." % [mid_used, hull.mid_slots])
	if low_used > hull.low_slots:
		errors.append("Low slots exceeded (%d / %d)." % [low_used, hull.low_slots])
	if core_used > hull.core_slots:
		errors.append("Core Bay slots exceeded (%d / %d)." % [core_used, hull.core_slots])
	if graft_used > hull.graft_slots:
		errors.append("Hull Graft slots exceeded (%d / %d)." % [graft_used, hull.graft_slots])

	# Apply stacking penalties per group with Voidic Reactor Tier V gating
	var pressure_acc := 0.0
	var agility_pen_mult := float(skill_bonuses.get("plating_agility_penalty_mult", 1.0))
	var mastery_mults: Dictionary = skill_bonuses.get("mastery_mults", {}) as Dictionary

	for g in groups:
		var arr: Array = groups[g]
		arr.sort_custom(func(a: ModuleDef, b: ModuleDef) -> bool:
			var sa := absf(a.shield_bonus) + absf(a.speed_bonus) + absf(a.weapon_dmg_bonus) + absf(a.charge_bonus) + float(a.pressure_bonus) + absf(a.aoe_bonus) + absf(a.stun_bonus) + absf(a.armor_flat) + absf(a.sonar_bonus)
			var sb := absf(b.shield_bonus) + absf(b.speed_bonus) + absf(b.weapon_dmg_bonus) + absf(b.charge_bonus) + float(b.pressure_bonus) + absf(b.aoe_bonus) + absf(b.stun_bonus) + absf(b.armor_flat) + absf(b.sonar_bonus)
			return sa > sb
		)
		for i in arr.size():
			var m: ModuleDef = arr[i]
			var pen := stacking_penalty(i)
			var raw_tier := int(m.get_meta("item_tier", maxi(1, m.rating)))
			var eff_tier := raw_tier
			var t5_scale := 1.0
			if raw_tier >= 5 and not has_voidic_reactor and m.slot != "core":
				eff_tier = 4
				voidic_gated = true
				t5_scale = pow(1.40, 3.0) / pow(1.40, float(raw_tier - 1))

			var fam_mult := float(mastery_mults.get(m.id, mastery_mults.get(m.stack_group, 1.0)))
			var stat_scale := pen * t5_scale * fam_mult

			shield_mult += m.shield_bonus * stat_scale
			shield_flat += m.shield_flat * t5_scale
			armor_mult += m.armor_bonus * stat_scale
			armor_flat += m.armor_flat * t5_scale
			struct_flat += m.struct_flat * t5_scale
			speed_mult += m.speed_bonus * stat_scale
			var ag_b := m.agility_bonus
			if ag_b < 0.0 and (m.mod_type == "armor_plate" or m.id == "ablative_plating"):
				ag_b *= agility_pen_mult
			agility_mult += ag_b * pen
			weapon_dmg_mult += m.weapon_dmg_bonus * stat_scale
			charge_bonus += m.charge_bonus * stat_scale
			pressure_acc += float(m.pressure_bonus) * pen
			aoe_bonus += m.aoe_bonus * stat_scale
			stun_bonus += m.stun_bonus * stat_scale
			sonar_range_mult += m.sonar_bonus * stat_scale
			lock_band_mult += m.lock_band_bonus * stat_scale
			salvage_find += float(m.get_meta("salvage_find", 0.0))
			qbit_find += float(m.get_meta("qbit_find", 0.0))

			if m.id == "sonic_emitter" or m.aoe_radius > 0.0 or m.stun_duration > 0.0:
				has_sonic = true
				var base_r := float(m.get_meta("_base_aoe_radius", m.aoe_radius))
				var base_st := float(m.get_meta("_base_stun_duration", m.stun_duration))
				if m.has_meta("_base_aoe_radius"):
					base_r *= 1.0 + 0.12 * float(eff_tier - 1)
				if m.has_meta("_base_stun_duration"):
					base_st *= 1.0 + 0.14 * float(eff_tier - 1)
				sonic_base_radius = maxf(sonic_base_radius, base_r)
				sonic_base_stun = maxf(sonic_base_stun, base_st)
				sonic_tier = maxi(sonic_tier, eff_tier)

	# Apply SkillTree & Hull Mastery bonuses (neutral when skill_ranks/module_mastery empty)
	shield_mult *= float(skill_bonuses.get("shield_mult", 1.0))
	armor_mult *= float(skill_bonuses.get("armor_mult", 1.0))
	struct_mult *= float(skill_bonuses.get("struct_mult", 1.0))
	speed_mult *= float(skill_bonuses.get("speed_mult", 1.0))
	sonar_range_mult *= float(skill_bonuses.get("sonar_range_mult", 1.0))
	lock_band_mult *= float(skill_bonuses.get("lock_band_mult", 1.0))
	torpedo_dmg_mult *= float(skill_bonuses.get("torpedo_dmg_mult", 1.0))
	kinetic_dmg_mult *= float(skill_bonuses.get("kinetic_dmg_mult", 1.0))
	thermal_dmg_mult *= float(skill_bonuses.get("thermal_dmg_mult", 1.0))
	energy_dmg_mult *= float(skill_bonuses.get("energy_dmg_mult", 1.0))
	resonance_dmg_mult *= float(skill_bonuses.get("resonance_dmg_mult", 1.0))
	ionic_dmg_mult *= float(skill_bonuses.get("ionic_dmg_mult", 1.0))
	entropic_dmg_mult *= float(skill_bonuses.get("entropic_dmg_mult", 1.0))
	drone_cap_bonus += int(skill_bonuses.get("drone_cap_bonus", 0))
	drone_dmg_mult *= float(skill_bonuses.get("drone_dmg_mult", 1.0))
	drone_hp_mult *= float(skill_bonuses.get("drone_hp_mult", 1.0))
	crit_chance_bonus += float(skill_bonuses.get("crit_chance_bonus", 0.0))
	desperation_max_bonus += float(skill_bonuses.get("desperation_max_bonus", 0.0))
	desperation_exponent = float(skill_bonuses.get("desperation_exponent", 1.5))
	mindvirus_dmg_mult = float(skill_bonuses.get("mindvirus_dmg_mult", 1.0))
	firewall_cd_mult = float(skill_bonuses.get("firewall_cd_mult", 1.0))
	all_resist_bonus += float(skill_bonuses.get("armor_resist_bonus", 0.0))

	# Apply Set, Theorem, and Unique bonuses
	_apply_set_bonuses()
	_apply_theorem_and_unique_bonuses()

	charge_mult = 1.0 + charge_bonus
	aoe_mult = 1.0 + aoe_bonus
	stun_mult = 1.0 + stun_bonus
	pressure_bonus = roundi(pressure_acc)

	var eff_pg_max := hull.pg * pg_mult + pilot_pg_bonus
	var eff_logic_max := hull.logic * logic_mult + pilot_logic_bonus
	var eff_max_charge := (hull.max_charge * charge_mult + pilot_charge_flat) * recursion_mult

	if pg_used > eff_pg_max + 1e-5:
		errors.append("Power Grid overloaded (%.1f / %.1f MW)." % [pg_used, eff_pg_max])
	if logic_used > eff_logic_max + 1e-5:
		errors.append("Logic overloaded (%.1f / %.1f LU)." % [logic_used, eff_logic_max])
	if charge_budget_used > eff_max_charge + 1e-5:
		errors.append("Charge budget exceeded (%.1f / %.1f EC)." % [charge_budget_used, eff_max_charge])

	valid = errors.is_empty()


func _collect_item_specials(m: ModuleDef) -> void:
	var set_id := str(m.get_meta("set_id", ""))
	if set_id == "" and str(m.get_meta("rarity", "")) == "set":
		for sid in SET_PIECES:
			if m.id in (SET_PIECES[sid] as Array):
				set_id = str(sid)
				break
	if set_id != "":
		active_sets[set_id] = int(active_sets.get(set_id, 0)) + 1

	var th_id := str(m.get_meta("theorem_id", ""))
	if th_id != "" and not active_theorems.has(th_id):
		active_theorems.append(th_id)

	var uq_id := str(m.get_meta("unique_id", ""))
	if uq_id != "" and not active_uniques.has(uq_id):
		active_uniques.append(uq_id)


func _apply_set_bonuses() -> void:
	set_fibonacci_pieces = int(active_sets.get("fibonacci", 0))
	if set_fibonacci_pieces >= 2:
		var k := float(set_fibonacci_pieces)
		speed_mult += 0.01 * k
		crit_chance_bonus += 0.01 * k
		pg_mult += 0.02 * k
		charge_bonus += 0.03 * k
		sonar_range_mult += 0.05 * k
	if set_fibonacci_pieces >= 5:
		set_fibonacci_spiral = true

	set_euler_pieces = int(active_sets.get("euler", 0))
	if set_euler_pieces >= 2:
		energy_dmg_mult += 0.15
	if set_euler_pieces >= 3:
		set_euler_chain_all = true
	if set_euler_pieces >= 4:
		set_euler_zero_charge = true

	set_noether_pieces = int(active_sets.get("noether", 0))
	if set_noether_pieces >= 2:
		all_resist_bonus += 0.10
	if set_noether_pieces >= 3:
		set_noether_symmetry = true

	set_mandelbrot_pieces = int(active_sets.get("mandelbrot", 0))
	if set_mandelbrot_pieces >= 3:
		drone_cap_bonus += 2
	if set_mandelbrot_pieces >= 5:
		set_mandelbrot_split = true


func _apply_theorem_and_unique_bonuses() -> void:
	for th_id in active_theorems:
		theorem_flags[th_id] = true
		match th_id:
			"pythagorean":
				all_resist_bonus += 0.25
				armor_mult += 0.15
			"golden_section":
				speed_mult += 0.382
				agility_mult += 0.618
			"fundamental_theorem":
				theorem_flags["charge_refund_frac"] = 0.30
			"eulers_identity":
				thermal_dmg_mult += 1.20
				theorem_flags["desperation_at_full"] = true
				theorem_flags["arc_nova_on_crit"] = true
			"cantors_theorem":
				theorem_flags["true_dmg_frac"] = 0.40
			"fermats_last":
				theorem_flags["pierce_all"] = true
			"zorns_lemma":
				salvage_find += 20.0
			"omega_point":
				entropic_dmg_mult += 2.00
				theorem_flags["gravity_well_on_kill"] = true

	for uq_id in active_uniques:
		unique_flags[uq_id] = true
		match uq_id:
			"hilberts_hotel":
				cargo_mult += 1.0
			"planck_lance":
				energy_dmg_mult += 2.0
			"zenos_last_step":
				torpedo_dmg_mult += 2.50
			"mobius_plating":
				unique_flags["reflect_frac"] = 0.20
			"klein_bubble":
				unique_flags["aoe_shield_double"] = true
			"banach_tarski_cut":
				unique_flags["duplicate_ore_chance"] = 0.12
			"ouroboros_coil":
				unique_flags["low_charge_dmg_convert"] = true


## Test whether adding a module keeps PG, Logic, Charge, and slot budgets valid.
func can_fit(mod: ModuleDef) -> Dictionary:
	if not mod:
		return {"ok": false, "reason": "Null module."}
	var test_mods := modules.duplicate()
	test_mods.append(mod)
	var test_fit := Fitting.new(hull, test_mods, pilot_attrs, skill_ranks, module_mastery, ng_cycle)
	return {
		"ok": test_fit.valid,
		"reason": "; ".join(test_fit.errors) if not test_fit.valid else "",
	}


func is_valid() -> bool:
	return valid


func pg_remaining() -> float:
	return (hull.pg * pg_mult + pilot_pg_bonus - pg_used) if hull else 0.0


func logic_remaining() -> float:
	return (hull.logic * logic_mult + pilot_logic_bonus - logic_used) if hull else 0.0


## Effective Sonic Weapon pulse parameters derived from fitted module tier, stats, and affixes.
func sonic_stats() -> Dictionary:
	var base_r := sonic_base_radius if sonic_base_radius > 0.0 else 230.0
	var base_stun := sonic_base_stun if sonic_base_stun > 0.0 else 0.90
	var tier_dmg_mult := pow(1.30, float(maxi(0, sonic_tier - 1)))
	var dmg_boost := maxf(0.0, weapon_dmg_mult - 1.0)
	var charge_boost := maxf(0.0, charge_mult - 1.0)
	var stun_boost := maxf(0.0, stun_mult - 1.0)
	var radius := base_r * aoe_mult * (1.0 + 0.25 * dmg_boost)
	var stun_s := base_stun * stun_mult * (1.0 + 0.65 * dmg_boost)
	var cooldown_s := clampf(1.02 / (1.0 + 0.45 * charge_boost + 0.20 * stun_boost), 0.48, 1.08)
	var damage := 7.5 * tier_dmg_mult * weapon_dmg_mult * resonance_dmg_mult * recursion_mult
	return {
		"active": has_sonic,
		"tier": sonic_tier,
		"radius": radius,
		"stun_s": stun_s,
		"cooldown_s": cooldown_s,
		"damage": damage,
		"charge_cost": 11.0,
		"stunlock_capable": stun_s >= cooldown_s,
	}
