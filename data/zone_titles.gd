class_name ZoneTitles
extends RefCounted
## Title banners keyed by zone id. Artifact fractals (M4) add their own entries
## here and reuse the same TitleCard.

const TITLES := {
	"oceanic_abyss": {
		"title": "OCEANIC FRACTAL ABYSS",
		"subtitle": "~ the deeper you dive, the harder it bites ~",
	},
	"sunlit_lattice": {
		"title": "SUNLIT LATTICE SHELF",
		"subtitle": "~ tier I :: prime reefs and shallow currents ~",
	},
	"cantor_drop": {
		"title": "CANTOR DROP",
		"subtitle": "~ tier I low :: fractured dust and swift channels ~",
	},
	"twilight_spiral": {
		"title": "TWILIGHT SPIRAL REEFS",
		"subtitle": "~ tier II :: fibonacci currents tighten the dark ~",
	},
	"midnight_julia": {
		"title": "MIDNIGHT JULIA GARDENS",
		"subtitle": "~ tier III :: branched crystals in black water ~",
	},
	"leviathan_rift": {
		"title": "LEVIATHAN RIFT",
		"subtitle": "~ tier III low :: canyon walls and deep pressure ~",
	},
	"menger_halls": {
		"title": "MENGER HALLS",
		"subtitle": "~ tier IV :: recursive architecture without horizon ~",
	},
	"koch_glacier": {
		"title": "KOCH GLACIER",
		"subtitle": "~ tier IV :: hex-frosted silence under heavy weight ~",
	},
	"hilbert_labyrinth": {
		"title": "HILBERT LABYRINTH",
		"subtitle": "~ tier IV low :: space-filling turns, no straight home ~",
	},
	"hadal_void": {
		"title": "HADAL VOID",
		"subtitle": "~ tier V :: sparse islands over crushing abyss ~",
	},
	"voidwhale_commons": {
		"title": "VOIDWHALE COMMONS",
		"subtitle": "~ tier V :: living islands drift through violet mist ~",
	},
	"seedbed": {
		"title": "THE SEEDBED",
		"subtitle": "~ tier V low :: radial symmetry around the root ~",
	},
	# Example of an artifact entry for later milestones:
	"artifact_example": {
		"title": "KOCH TRENCH",
		"subtitle": "~ artifact fractal :: level I ~",
	},
}

static var _dynamic_titles: Dictionary = {}


## Register a runtime title banner for an artifact dive or procedural zone.
static func register_artifact_title(zone_id: String, title: String, subtitle: String) -> void:
	if zone_id.is_empty():
		return
	_dynamic_titles[zone_id] = {
		"title": title,
		"subtitle": subtitle,
	}


static func get_title(zone_id: String) -> Dictionary:
	if _dynamic_titles.has(zone_id):
		return _dynamic_titles[zone_id]
	return TITLES.get(zone_id, {"title": zone_id.to_upper(), "subtitle": ""})
