class_name ZoneTitles
extends RefCounted
## Title banners keyed by zone id. Artifact fractals (M4) add their own entries
## here and reuse the same TitleCard.

const TITLES := {
	"oceanic_abyss": {
		"title": "OCEANIC FRACTAL ABYSS",
		"subtitle": "~ the deeper you dive, the harder it bites ~",
	},
	# Example of an artifact entry for later milestones:
	"artifact_example": {
		"title": "KOCH TRENCH",
		"subtitle": "~ artifact fractal :: level I ~",
	},
}


static func get_title(zone_id: String) -> Dictionary:
	return TITLES.get(zone_id, {"title": zone_id.to_upper(), "subtitle": ""})
