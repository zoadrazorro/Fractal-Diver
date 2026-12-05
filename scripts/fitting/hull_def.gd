class_name HullDef
extends RefCounted
## Submarine hull class definition (GDD §10–11):
## power grid, logic, engine charge pool, pressure rating, and slot layout.

const HULL_SPECS := {
	"diver_mk1": {
		"name": "Diver Mk I",
		"hull_class": "diver",
		"pg": 40.0,
		"logic": 25.0,
		"max_charge": 100.0,
		"charge_regen": 16.0,
		"rating": 1,
		"high_slots": 2,
		"mid_slots": 2,
		"low_slots": 2,
		"max_shield": 150.0,
		"max_armor": 200.0,
		"max_struct": 200.0,
		"max_speed": 560.0,
		"desc": "Nimble scout and miner. Built for Tier I lattice reefs.",
	},
	"diver_mk2": {
		"name": "Diver Mk II",
		"hull_class": "diver",
		"pg": 52.0,
		"logic": 33.0,
		"max_charge": 130.0,
		"charge_regen": 20.0,
		"rating": 2,
		"high_slots": 2,
		"mid_slots": 2,
		"low_slots": 2,
		"max_shield": 207.0,
		"max_armor": 276.0,
		"max_struct": 276.0,
		"max_speed": 580.0,
		"desc": "Reinforced Diver hull rated for Tier II Twilight depths.",
	},
}

var id: String = "diver_mk1"
var name: String = "Diver Mk I"
var hull_class: String = "diver"
var pg: float = 40.0
var logic: float = 25.0
var max_charge: float = 100.0
var charge_regen: float = 16.0
var rating: int = 1
var high_slots: int = 2
var mid_slots: int = 2
var low_slots: int = 2
var max_shield: float = 150.0
var max_armor: float = 200.0
var max_struct: float = 200.0
var max_speed: float = 560.0
var desc: String = ""


## Return slot capacity for "high", "mid", or "low".
func slot_count(slot_type: String) -> int:
	match slot_type:
		"high":
			return high_slots
		"mid":
			return mid_slots
		"low":
			return low_slots
	return 0


## Construct a HullDef from an id in HULL_SPECS (defaults to diver_mk1).
static func get_hull(hull_id: String) -> HullDef:
	var key := hull_id if HULL_SPECS.has(hull_id) else "diver_mk1"
	var d: Dictionary = HULL_SPECS[key]
	var h := HullDef.new()
	h.id = key
	h.name = d.get("name", key)
	h.hull_class = d.get("hull_class", "diver")
	h.pg = float(d.get("pg", 40.0))
	h.logic = float(d.get("logic", 25.0))
	h.max_charge = float(d.get("max_charge", 100.0))
	h.charge_regen = float(d.get("charge_regen", 16.0))
	h.rating = int(d.get("rating", 1))
	h.high_slots = int(d.get("high_slots", 2))
	h.mid_slots = int(d.get("mid_slots", 2))
	h.low_slots = int(d.get("low_slots", 2))
	h.max_shield = float(d.get("max_shield", 150.0))
	h.max_armor = float(d.get("max_armor", 200.0))
	h.max_struct = float(d.get("max_struct", 200.0))
	h.max_speed = float(d.get("max_speed", 560.0))
	h.desc = d.get("desc", "")
	return h


## Return all registered hull definitions.
static func all_hulls() -> Array[HullDef]:
	var out: Array[HullDef] = []
	for k in HULL_SPECS:
		out.append(get_hull(k))
	return out
