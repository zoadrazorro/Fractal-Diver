extends Node2D
## Benthic Station PRIMUS: a vector docking ring. [F] within range to dock.

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

signal dock_requested

const DOCK_RANGE := 16.0 * AbyssField.PX_PER_M
const R := 7.0 * AbyssField.PX_PER_M

var sub: Node2D
var lock: Control


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	add_to_group("abyss_light")
	_sync_station()
	Game.disc_built.connect(func(_t: int, _s: int) -> void: _sync_station())


func _sync_station() -> void:
	position = Game.station_pos
	visible = Game.layout == null or Game.layout.has_station


func light_position() -> Vector2:
	return global_position


func light_radius() -> float:
	return 520.0


func light_energy() -> float:
	return 0.5 if visible else 0.0


func in_range() -> bool:
	return visible and sub != null and sub.position.distance_to(position) <= DOCK_RANGE


func prompt() -> String:
	return "[F] DOCK AT %s" % WorldLawsScript.station_name(Game.current_tier) if in_range() and not Game.docked else ""


func _process(_delta: float) -> void:
	if not visible or Game.docked or not sub or bool(Game.get("descent_active")):
		return
	if Time.get_ticks_msec() - Game.undocked_at_ms < 600:
		return
	if in_range() and Input.is_action_just_pressed("interact") and not (lock and lock.get("active")):
		dock_requested.emit()
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var t := Depth.time
	var teal := Color(Palette.TEAL, 0.8)
	var dim := Color(Palette.TEAL, 0.35)
	draw_arc(Vector2.ZERO, R, 0.0, TAU, 64, teal, 2.0, true)
	draw_arc(Vector2.ZERO, R * 0.62, t * 0.3, t * 0.3 + TAU * 0.8, 48, dim, 1.5, true)
	draw_arc(Vector2.ZERO, R * 1.35, -t * 0.2, -t * 0.2 + TAU * 0.6, 64, dim, 1.2, true)
	for i in 6:
		var a := TAU * i / 6.0 + t * 0.05
		var d := Vector2.RIGHT.rotated(a)
		draw_line(d * R * 0.62, d * R * 1.35, dim, 1.2, true)
		draw_circle(d * R * 1.35, 3.0, Color(Palette.AMBER, 0.8))
	# Docking beacon pulse.
	var pulse := fmod(t, 2.0) / 2.0
	draw_arc(Vector2.ZERO, R * (1.4 + pulse * 1.2), 0.0, TAU, 64, Color(Palette.AMBER, 0.35 * (1.0 - pulse)), 1.2, true)
	var font := Palette.mono_font
	draw_string(font, Vector2(-R, -R * 1.55), "BENTHIC STATION %s" % WorldLawsScript.station_name(Game.current_tier), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.FOAM)
	if in_range():
		draw_string(font, Vector2(-R, R * 1.75), "[F] DOCK", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.AMBER)
