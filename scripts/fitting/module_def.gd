class_name ModuleDef
extends RefCounted
## Ship module definition (GDD §10, §12–13):
## slot type, PG/Logic/Charge budgets, stacking group, and stat modifiers.

const MODULE_SPECS := {
	"drill2": {
		"name": "Lattice Drill Mk II",
		"slot": "high",
		"stack_group": "drill",
		"pg": 6.0,
		"logic": 6.0,
		"charge_cost": 0.0,
		"rating": 1,
		"shield_bonus": 0.0,
		"speed_bonus": 0.0,
		"weapon_dmg_bonus": 0.0,
		"pressure_bonus": 0,
		"charge_bonus": 0.0,
		"desc": "+35% Phase-Lock band width, +45% lock speed.",
	},
	"pulse_laser": {
		"name": "Pulse Laser",
		"slot": "high",
		"stack_group": "energy_weapon",
		"pg": 12.0,
		"logic": 8.0,
		"charge_cost": 8.0,
		"rating": 1,
		"shield_bonus": 0.0,
		"speed_bonus": 0.0,
		"weapon_dmg_bonus": 0.15,
		"pressure_bonus": 0,
		"charge_bonus": 0.0,
		"desc": "Energy weapon driven by Engine Charge and the Desperation Curve.",
	},
	"drone": {
		"name": "Pilotfish Drone",
		"slot": "mid",
		"stack_group": "drone",
		"pg": 8.0,
		"logic": 7.0,
		"charge_cost": 0.0,
		"rating": 1,
		"shield_bonus": 0.0,
		"speed_bonus": 0.0,
		"weapon_dmg_bonus": 0.0,
		"pressure_bonus": 0,
		"charge_bonus": 0.0,
		"desc": "Orbits your hull and intercepts nearby hostiles.",
	},
	"shield_booster": {
		"name": "Cavitation Shield Booster",
		"slot": "mid",
		"stack_group": "shield_booster",
		"pg": 8.0,
		"logic": 5.0,
		"charge_cost": 10.0,
		"rating": 1,
		"shield_bonus": 0.35,
		"speed_bonus": 0.0,
		"weapon_dmg_bonus": 0.0,
		"pressure_bonus": 0,
		"charge_bonus": 0.0,
		"desc": "+35% Cavitation Shield capacity and regeneration.",
	},
	"pressure_bulkhead": {
		"name": "Pressure Bulkhead",
		"slot": "low",
		"stack_group": "pressure_bulkhead",
		"pg": 6.0,
		"logic": 2.0,
		"charge_cost": 0.0,
		"rating": 1,
		"shield_bonus": 0.0,
		"speed_bonus": 0.0,
		"weapon_dmg_bonus": 0.0,
		"pressure_bonus": 1,
		"charge_bonus": 0.0,
		"desc": "+1 Pressure Rating headroom for deeper sublevels.",
	},
	"overdrive_cap": {
		"name": "Overdrive Capacitor",
		"slot": "low",
		"stack_group": "overdrive_cap",
		"pg": 7.0,
		"logic": 4.0,
		"charge_cost": 0.0,
		"rating": 1,
		"shield_bonus": 0.0,
		"speed_bonus": 0.12,
		"weapon_dmg_bonus": 0.15,
		"pressure_bonus": 0,
		"charge_bonus": 0.25,
		"desc": "+25% Engine Charge capacity/regen, +12% speed, +15% weapon damage.",
	},
}

var id: String = ""
var name: String = ""
var slot: String = "low"          # "high", "mid", or "low"
var stack_group: String = ""
var pg: float = 0.0
var logic: float = 0.0
var charge_cost: float = 0.0
var rating: int = 1
var shield_bonus: float = 0.0
var speed_bonus: float = 0.0
var weapon_dmg_bonus: float = 0.0
var pressure_bonus: int = 0
var charge_bonus: float = 0.0
var desc: String = ""


## Construct a ModuleDef from an id in MODULE_SPECS, or null if unknown.
static func get_module(mod_id: String) -> ModuleDef:
	if not MODULE_SPECS.has(mod_id):
		return null
	var d: Dictionary = MODULE_SPECS[mod_id]
	var m := ModuleDef.new()
	m.id = mod_id
	m.name = d.get("name", mod_id)
	m.slot = d.get("slot", "low")
	m.stack_group = d.get("stack_group", mod_id)
	m.pg = float(d.get("pg", 0.0))
	m.logic = float(d.get("logic", 0.0))
	m.charge_cost = float(d.get("charge_cost", 0.0))
	m.rating = int(d.get("rating", 1))
	m.shield_bonus = float(d.get("shield_bonus", 0.0))
	m.speed_bonus = float(d.get("speed_bonus", 0.0))
	m.weapon_dmg_bonus = float(d.get("weapon_dmg_bonus", 0.0))
	m.pressure_bonus = int(d.get("pressure_bonus", 0))
	m.charge_bonus = float(d.get("charge_bonus", 0.0))
	m.desc = d.get("desc", "")
	return m


## Return all registered starter modules.
static func all_modules() -> Array[ModuleDef]:
	var out: Array[ModuleDef] = []
	for k in MODULE_SPECS:
		out.append(get_module(k))
	return out


## Return registered modules matching a given slot ("high", "mid", "low").
static func modules_for_slot(slot_name: String) -> Array[ModuleDef]:
	var out: Array[ModuleDef] = []
	for k in MODULE_SPECS:
		var m := get_module(k)
		if m and m.slot == slot_name:
			out.append(m)
	return out
