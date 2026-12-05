class_name Fitting
extends RefCounted
## Validates PG / Logic / Charge / Slot budgets for a HullDef + ModuleDef array
## and computes effective stat multipliers with GDD §10 stacking penalties.

const PilotStatsScript := preload("res://scripts/fitting/pilot_stats.gd")

var hull: HullDef
var modules: Array[ModuleDef] = []
var pilot_attrs: Dictionary = {"hull": 0, "drive": 0, "sync": 0, "cognition": 0}

var pg_used: float = 0.0
var logic_used: float = 0.0
var charge_budget_used: float = 0.0
var high_used: int = 0
var mid_used: int = 0
var low_used: int = 0

var valid: bool = true
var errors: Array[String] = []

var shield_mult: float = 1.0
var speed_mult: float = 1.0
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
var has_sonic: bool = false
var sonic_tier: int = 1
var sonic_base_radius: float = 0.0
var sonic_base_stun: float = 0.0
var salvage_find: float = 0.0
var qbit_find: float = 0.0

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


func _init(p_hull: HullDef = null, p_modules: Array[ModuleDef] = [], p_attrs: Dictionary = {}) -> void:
	hull = p_hull if p_hull else HullDef.get_hull("diver_mk1")
	modules = p_modules.duplicate()
	pilot_attrs = PilotStatsScript.sanitize_attrs(p_attrs)
	recompute()


## EVE-style stacking penalty per GDD §10/§13.2: exp(-(i / 2.67)^2).
## 1st = 100%, 2nd = 87%, 3rd = 57%, 4th = 28%.
static func stacking_penalty(index: int) -> float:
	if index <= 0:
		return 1.0
	var x := float(index) / 2.67
	return exp(-(x * x))


## Build and evaluate a Fitting from a HullDef and ModuleDef array.
static func build(hull_def: HullDef, mod_defs: Array[ModuleDef], p_attrs: Dictionary = {}) -> Fitting:
	return Fitting.new(hull_def, mod_defs, p_attrs)


## Build and evaluate a Fitting from string IDs (ignoring unknown module IDs).
static func from_ids(hull_id: String, module_ids: Array, p_attrs: Dictionary = {}) -> Fitting:
	var h := HullDef.get_hull(hull_id)
	var mods: Array[ModuleDef] = []
	for raw_id in module_ids:
		var m := ModuleDef.get_module(str(raw_id))
		if m:
			mods.append(m)
	return Fitting.new(h, mods, p_attrs)


## Build and evaluate a Fitting from rich item Dictionaries (applying affixes & inserted Lemmas).
static func from_items(hull_id: String, items: Array, p_attrs: Dictionary = {}) -> Fitting:
	var h := HullDef.get_hull(hull_id)
	var mods: Array[ModuleDef] = []
	for raw in items:
		if raw is Dictionary:
			var it := raw as Dictionary
			var m := ModuleDef.get_module(str(it.get("def_id", "")))
			if m:
				var tier := maxi(1, int(it.get("tier", m.rating)))
				m.rating = maxi(m.rating, tier)
				m.set_meta("item_tier", tier)
				if m.aoe_radius > 0.0 or m.stun_duration > 0.0:
					m.aoe_radius *= 1.0 + 0.12 * float(tier - 1)
					m.stun_duration *= 1.0 + 0.14 * float(tier - 1)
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
					m.set_meta("salvage_find", float(b.get("salvage_find", 0.0)))
					m.set_meta("qbit_find", float(b.get("qbit_find", 0.0)))
				mods.append(m)
		else:
			var m2 := ModuleDef.get_module(str(raw))
			if m2:
				mods.append(m2)
	return Fitting.new(h, mods, p_attrs)


## Re-evaluate slot counts, PG/Logic/Charge budgets, and stacked stat multipliers.
func recompute() -> void:
	pg_used = 0.0
	logic_used = 0.0
	charge_budget_used = 0.0
	high_used = 0
	mid_used = 0
	low_used = 0
	errors.clear()

	shield_mult = 1.0
	speed_mult = 1.0
	weapon_dmg_mult = 1.0
	pressure_bonus = 0
	charge_bonus = 0.0
	charge_mult = 1.0
	aoe_bonus = 0.0
	aoe_mult = 1.0
	stun_bonus = 0.0
	stun_mult = 1.0
	has_sonic = false
	sonic_tier = 1
	sonic_base_radius = 0.0
	sonic_base_stun = 0.0
	salvage_find = 0.0
	qbit_find = 0.0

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

	var groups: Dictionary = {}
	for m in modules:
		if not m:
			continue
		pg_used += m.pg
		logic_used += m.logic
		charge_budget_used += m.charge_cost
		match m.slot:
			"high":
				high_used += 1
			"mid":
				mid_used += 1
			"low":
				low_used += 1
			_:
				errors.append("Unknown slot '%s' on %s." % [m.slot, m.id])
		var g := m.stack_group if not m.stack_group.is_empty() else m.id
		if not groups.has(g):
			groups[g] = []
		(groups[g] as Array).append(m)

	if pg_used > hull.pg + pilot_pg_bonus + 1e-5:
		errors.append("Power Grid overloaded (%.1f / %.1f MW)." % [pg_used, hull.pg + pilot_pg_bonus])
	if logic_used > hull.logic + pilot_logic_bonus + 1e-5:
		errors.append("Logic overloaded (%.1f / %.1f LU)." % [logic_used, hull.logic + pilot_logic_bonus])
	if charge_budget_used > hull.max_charge * (1.0 + charge_bonus) + 1e-5:
		pass   # checked after charge_bonus below
	if high_used > hull.high_slots:
		errors.append("High slots exceeded (%d / %d)." % [high_used, hull.high_slots])
	if mid_used > hull.mid_slots:
		errors.append("Mid slots exceeded (%d / %d)." % [mid_used, hull.mid_slots])
	if low_used > hull.low_slots:
		errors.append("Low slots exceeded (%d / %d)." % [low_used, hull.low_slots])

	var pressure_acc := 0.0
	for g in groups:
		var arr: Array = groups[g]
		# Apply strongest modules first so stacking order is deterministic.
		arr.sort_custom(func(a: ModuleDef, b: ModuleDef) -> bool:
			var sa := absf(a.shield_bonus) + absf(a.speed_bonus) + absf(a.weapon_dmg_bonus) + absf(a.charge_bonus) + float(a.pressure_bonus) + absf(a.aoe_bonus) + absf(a.stun_bonus)
			var sb := absf(b.shield_bonus) + absf(b.speed_bonus) + absf(b.weapon_dmg_bonus) + absf(b.charge_bonus) + float(b.pressure_bonus) + absf(b.aoe_bonus) + absf(b.stun_bonus)
			return sa > sb
		)
		for i in arr.size():
			var m: ModuleDef = arr[i]
			var pen := stacking_penalty(i)
			shield_mult += m.shield_bonus * pen
			speed_mult += m.speed_bonus * pen
			weapon_dmg_mult += m.weapon_dmg_bonus * pen
			charge_bonus += m.charge_bonus * pen
			pressure_acc += float(m.pressure_bonus) * pen
			aoe_bonus += m.aoe_bonus * pen
			stun_bonus += m.stun_bonus * pen
			salvage_find += float(m.get_meta("salvage_find", 0.0))
			qbit_find += float(m.get_meta("qbit_find", 0.0))
			if m.id == "sonic_emitter" or m.aoe_radius > 0.0 or m.stun_duration > 0.0:
				has_sonic = true
				sonic_base_radius = maxf(sonic_base_radius, m.aoe_radius)
				sonic_base_stun = maxf(sonic_base_stun, m.stun_duration)
				var it_t := int(m.get_meta("item_tier", maxi(1, m.rating)))
				sonic_tier = maxi(sonic_tier, it_t)

	charge_mult = 1.0 + charge_bonus
	aoe_mult = 1.0 + aoe_bonus
	stun_mult = 1.0 + stun_bonus
	pressure_bonus = roundi(pressure_acc)

	var eff_max_charge := hull.max_charge * charge_mult + pilot_charge_flat
	if charge_budget_used > eff_max_charge + 1e-5:
		errors.append("Charge budget exceeded (%.1f / %.1f EC)." % [charge_budget_used, eff_max_charge])

	valid = errors.is_empty()


## Test whether adding a module keeps PG, Logic, Charge, and slot budgets valid.
func can_fit(mod: ModuleDef) -> Dictionary:
	if not mod:
		return {"ok": false, "reason": "Null module."}
	var test_mods := modules.duplicate()
	test_mods.append(mod)
	var test_fit := Fitting.new(hull, test_mods, pilot_attrs)
	return {
		"ok": test_fit.valid,
		"reason": "; ".join(test_fit.errors) if not test_fit.valid else "",
	}


func is_valid() -> bool:
	return valid


func pg_remaining() -> float:
	return (hull.pg + pilot_pg_bonus - pg_used) if hull else 0.0


func logic_remaining() -> float:
	return (hull.logic + pilot_logic_bonus - logic_used) if hull else 0.0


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
	var damage := 7.5 * tier_dmg_mult * weapon_dmg_mult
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
