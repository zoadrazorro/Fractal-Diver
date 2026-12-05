class_name Fitting
extends RefCounted
## Validates PG / Logic / Charge / Slot budgets for a HullDef + ModuleDef array
## and computes effective stat multipliers with GDD §10 stacking penalties.

var hull: HullDef
var modules: Array[ModuleDef] = []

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


func _init(p_hull: HullDef = null, p_modules: Array[ModuleDef] = []) -> void:
	hull = p_hull if p_hull else HullDef.get_hull("diver_mk1")
	modules = p_modules.duplicate()
	recompute()


## EVE-style stacking penalty per GDD §10/§13.2: exp(-(i / 2.67)^2).
## 1st = 100%, 2nd = 87%, 3rd = 57%, 4th = 28%.
static func stacking_penalty(index: int) -> float:
	if index <= 0:
		return 1.0
	var x := float(index) / 2.67
	return exp(-(x * x))


## Build and evaluate a Fitting from a HullDef and ModuleDef array.
static func build(hull_def: HullDef, mod_defs: Array[ModuleDef]) -> Fitting:
	return Fitting.new(hull_def, mod_defs)


## Build and evaluate a Fitting from string IDs (ignoring unknown module IDs).
static func from_ids(hull_id: String, module_ids: Array) -> Fitting:
	var h := HullDef.get_hull(hull_id)
	var mods: Array[ModuleDef] = []
	for raw_id in module_ids:
		var m := ModuleDef.get_module(str(raw_id))
		if m:
			mods.append(m)
	return Fitting.new(h, mods)


## Build and evaluate a Fitting from rich item Dictionaries (applying affixes & inserted Lemmas).
static func from_items(hull_id: String, items: Array) -> Fitting:
	var h := HullDef.get_hull(hull_id)
	var mods: Array[ModuleDef] = []
	for raw in items:
		if raw is Dictionary:
			var it := raw as Dictionary
			var m := ModuleDef.get_module(str(it.get("def_id", "")))
			if m:
				var bonus: Variant = it.get("bonus", {})
				if bonus is Dictionary:
					var b := bonus as Dictionary
					m.shield_bonus += float(b.get("shield_bonus", 0.0))
					m.speed_bonus += float(b.get("speed_bonus", 0.0))
					m.weapon_dmg_bonus += float(b.get("weapon_dmg_bonus", 0.0))
					m.charge_bonus += float(b.get("charge_bonus", 0.0))
					m.pressure_bonus += int(b.get("pressure_bonus", 0))
				mods.append(m)
		else:
			var m2 := ModuleDef.get_module(str(raw))
			if m2:
				mods.append(m2)
	return Fitting.new(h, mods)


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

	if pg_used > hull.pg + 1e-5:
		errors.append("Power Grid overloaded (%.1f / %.1f MW)." % [pg_used, hull.pg])
	if logic_used > hull.logic + 1e-5:
		errors.append("Logic overloaded (%.1f / %.1f LU)." % [logic_used, hull.logic])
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
			var sa := absf(a.shield_bonus) + absf(a.speed_bonus) + absf(a.weapon_dmg_bonus) + absf(a.charge_bonus) + float(a.pressure_bonus)
			var sb := absf(b.shield_bonus) + absf(b.speed_bonus) + absf(b.weapon_dmg_bonus) + absf(b.charge_bonus) + float(b.pressure_bonus)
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

	charge_mult = 1.0 + charge_bonus
	pressure_bonus = roundi(pressure_acc)

	var eff_max_charge := hull.max_charge * charge_mult
	if charge_budget_used > eff_max_charge + 1e-5:
		errors.append("Charge budget exceeded (%.1f / %.1f EC)." % [charge_budget_used, eff_max_charge])

	valid = errors.is_empty()


## Test whether adding a module keeps PG, Logic, Charge, and slot budgets valid.
func can_fit(mod: ModuleDef) -> Dictionary:
	if not mod:
		return {"ok": false, "reason": "Null module."}
	var test_mods := modules.duplicate()
	test_mods.append(mod)
	var test_fit := Fitting.new(hull, test_mods)
	return {
		"ok": test_fit.valid,
		"reason": "; ".join(test_fit.errors) if not test_fit.valid else "",
	}


func is_valid() -> bool:
	return valid


func pg_remaining() -> float:
	return (hull.pg - pg_used) if hull else 0.0


func logic_remaining() -> float:
	return (hull.logic - logic_used) if hull else 0.0
