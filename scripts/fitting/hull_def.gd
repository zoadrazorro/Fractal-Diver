class_name HullDef
extends Resource
## Submarine hull class definition (GDD §10–11):
## power grid, logic, engine charge pool, pressure rating, and slot layout.
##
## Data lives in `res://data/hulls/<id>.tres`, one file per hull. Values are the
## Tier I base; tier scaling is applied at runtime (§20), never baked in here.
## Script defaults are neutral (0 / ""), so every value lives in the .tres.
## Defs returned by `get_hull` are copies, so callers may not edit the registry.

const DATA_DIR := "res://data/hulls/"
const DEFAULT_ID := "diver_mk1"

@export var id: String = ""
@export var name: String = ""
@export var hull_class: String = ""
@export var pg: float = 0.0
@export var logic: float = 0.0
@export var max_charge: float = 0.0
@export var charge_regen: float = 0.0
@export var rating: int = 0
@export var high_slots: int = 0
@export var mid_slots: int = 0
@export var low_slots: int = 0
@export var core_slots: int = 1
@export var graft_slots: int = 1
@export var drone_capacity: int = 0
@export var agility: float = 1.0
@export var cargo_cap: float = 120.0
@export var max_shield: float = 0.0
@export var max_armor: float = 0.0
@export var max_struct: float = 0.0
@export var max_speed: float = 0.0
@export_multiline var desc: String = ""

static var _registry: Dictionary = {}   # id -> HullDef, filled on first lookup


## Return slot capacity for "high", "mid", "low", "core", or "graft".
func slot_count(slot_type: String) -> int:
	match slot_type:
		"high":
			return high_slots
		"mid":
			return mid_slots
		"low":
			return low_slots
		"core":
			return core_slots
		"graft":
			return graft_slots
	return 0


## Every hull resource in DATA_DIR, keyed by its `id`.
static func registry() -> Dictionary:
	if _registry.is_empty():
		for f in ResourceLoader.list_directory(DATA_DIR):
			if f.ends_with(".tres") or f.ends_with(".res"):
				var h := load(DATA_DIR + f) as HullDef
				if h != null:
					_registry[h.id] = h
	return _registry


## A copy of the hull with this id (falls back to DEFAULT_ID).
static func get_hull(hull_id: String) -> HullDef:
	var reg := registry()
	var key := hull_id if reg.has(hull_id) else DEFAULT_ID
	return (reg[key] as HullDef).duplicate() as HullDef


## True if a hull resource exists for this id.
static func has_hull(hull_id: String) -> bool:
	return registry().has(hull_id)


## Return all registered hull definitions, sorted by id.
static func all_hulls() -> Array[HullDef]:
	var ids: Array = registry().keys()
	ids.sort()
	var out: Array[HullDef] = []
	for k in ids:
		out.append(get_hull(str(k)))
	return out


## Return a Mk-scaled copy of a hull per GDD §11 / §20:
## HP layers scale by 1.38^(mk-1); PG, Logic, and Engine Charge scale by 1.30^(mk-1).
static func get_scaled_hull(hull_id: String, mk: int = 1) -> HullDef:
	var reg := registry()
	var resolved := hull_id
	if not reg.has(resolved) and reg.has(hull_id + "_mk1"):
		resolved = hull_id + "_mk1"
	var h := get_hull(resolved)
	var eff_mk := maxi(1, mk)
	if eff_mk > 1:
		var hp_mult := pow(1.38, float(eff_mk - 1))
		var sys_mult := pow(1.30, float(eff_mk - 1))
		h.max_shield *= hp_mult
		h.max_armor *= hp_mult
		h.max_struct *= hp_mult
		h.pg *= sys_mult
		h.logic *= sys_mult
		h.max_charge *= sys_mult
		h.charge_regen *= sys_mult
		h.rating = maxi(h.rating, eff_mk)
		if h.name.ends_with("Mk I"):
			h.name = h.name.substr(0, h.name.length() - 1) + _roman_mk(eff_mk)
	return h


static func _roman_mk(n: int) -> String:
	const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
	if n >= 1 and n < ROMAN.size():
		return ROMAN[n]
	return str(n)
