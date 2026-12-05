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
@export var max_shield: float = 0.0
@export var max_armor: float = 0.0
@export var max_struct: float = 0.0
@export var max_speed: float = 0.0
@export_multiline var desc: String = ""

static var _registry: Dictionary = {}   # id -> HullDef, filled on first lookup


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
