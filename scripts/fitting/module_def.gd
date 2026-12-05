class_name ModuleDef
extends Resource
## Ship module definition (GDD §10, §12–13):
## slot type, PG/Logic/Charge budgets, stacking group, and stat modifiers.
##
## Data lives in `res://data/modules/<id>.tres`, one file per module. Values are
## the Tier I base; tier scaling is applied at runtime (§20), never baked in here.
## Script defaults are neutral (0 / ""), so every value lives in the .tres.
## Defs returned by `get_module` are copies, so callers may not edit the registry.

const DATA_DIR := "res://data/modules/"

@export var id: String = ""
@export var name: String = ""
@export_enum("high", "mid", "low", "core", "graft") var slot: String = ""
@export var stack_group: String = ""
@export var weapon_size: String = "light"
@export var tree: String = ""
@export var mod_type: String = ""
@export var pg: float = 0.0
@export var logic: float = 0.0
@export var charge_cost: float = 0.0
@export var rating: int = 0
@export var shield_bonus: float = 0.0
@export var shield_flat: float = 0.0
@export var armor_bonus: float = 0.0
@export var armor_flat: float = 0.0
@export var struct_flat: float = 0.0
@export var speed_bonus: float = 0.0
@export var agility_bonus: float = 0.0
@export var weapon_dmg_bonus: float = 0.0
@export var pressure_bonus: int = 0
@export var charge_bonus: float = 0.0
@export var sonar_bonus: float = 0.0
@export var lock_band_bonus: float = 0.0
@export var aoe_radius: float = 0.0
@export var stun_duration: float = 0.0
@export var aoe_bonus: float = 0.0
@export var stun_bonus: float = 0.0
@export var dps: float = 0.0
@export var weapon_range: float = 0.0
@export var damage_type: String = ""
@export_multiline var desc: String = ""

static var _registry: Dictionary = {}   # id -> ModuleDef, filled on first lookup


## Every module resource in DATA_DIR, keyed by its `id`.
static func registry() -> Dictionary:
	if _registry.is_empty():
		for f in ResourceLoader.list_directory(DATA_DIR):
			if f.ends_with(".tres") or f.ends_with(".res"):
				var m := load(DATA_DIR + f) as ModuleDef
				if m != null:
					if m.stack_group == "":
						m.stack_group = m.id
					_registry[m.id] = m
	return _registry


## A copy of the module with this id, or null if unknown.
static func get_module(mod_id: String) -> ModuleDef:
	var reg := registry()
	if not reg.has(mod_id):
		return null
	return (reg[mod_id] as ModuleDef).duplicate() as ModuleDef


## True if a module resource exists for this id.
static func has_module(mod_id: String) -> bool:
	return registry().has(mod_id)


## Return all registered modules, sorted by id.
static func all_modules() -> Array[ModuleDef]:
	var ids: Array = registry().keys()
	ids.sort()
	var out: Array[ModuleDef] = []
	for k in ids:
		out.append(get_module(str(k)))
	return out


## Return registered modules matching a given slot ("high", "mid", "low", "core", "graft").
static func modules_for_slot(slot_name: String) -> Array[ModuleDef]:
	var out: Array[ModuleDef] = []
	for m in all_modules():
		if m.slot == slot_name:
			out.append(m)
	return out
