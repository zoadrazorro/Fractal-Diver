extends Node2D
## Scattered Habitation Pods across every Abyss sublevel disc:
## safe micro-mooring bays where pilots can dock [F] mid-traversal to refit hulls & modules.

signal dock_requested(pod: Dictionary)

const DOCK_RANGE := 12.0 * AbyssField.PX_PER_M
const R := 4.4 * AbyssField.PX_PER_M

var sub: Node2D
var lock: Control


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	add_to_group("abyss_light")
	Game.disc_built.connect(func(_t: int, _s: int) -> void: queue_redraw())


func pods() -> Array:
	if Game.layout == null or Game.layout.get("habitation_pods") == null:
		return []
	return Game.layout.habitation_pods


func nearest_pod(world_pos: Vector2) -> Dictionary:
	var best := {}
	var best_d := INF
	for hp in pods():
		var p_px := (hp.pos as Vector2) * AbyssField.PX_PER_M
		var d := world_pos.distance_to(p_px)
		if d < best_d:
			best_d = d
			best = {
				"pod": hp,
				"pos": p_px,
				"dist": d,
			}
	return best


func in_range() -> bool:
	if not visible or sub == null:
		return false
	var np := nearest_pod(sub.position)
	return not np.is_empty() and float(np.dist) <= DOCK_RANGE


func prompt() -> String:
	if not visible or Game.docked or sub == null:
		return ""
	var np := nearest_pod(sub.position)
	if np.is_empty() or float(np.dist) > DOCK_RANGE:
		return ""
	var pname := str((np.pod as Dictionary).get("name", "HABITATION POD"))
	return "[F] DOCK AT %s (REFIT)" % pname


func light_position() -> Vector2:
	if sub == null:
		var list := pods()
		if not list.is_empty():
			return ((list[0] as Dictionary).pos as Vector2) * AbyssField.PX_PER_M
		return global_position
	var np := nearest_pod(sub.position)
	return np.pos as Vector2 if not np.is_empty() else global_position


func light_radius() -> float:
	return 380.0


func light_energy() -> float:
	return 0.42 if (visible and not pods().is_empty()) else 0.0


func _process(_delta: float) -> void:
	if not visible or Game.docked or not sub or bool(Game.get("descent_active")):
		return
	if Time.get_ticks_msec() - Game.undocked_at_ms < 600:
		return
	var np := nearest_pod(sub.position)
	if not np.is_empty() and float(np.dist) <= DOCK_RANGE:
		if Input.is_action_just_pressed("interact") and not (lock and lock.get("active")):
			dock_requested.emit(np.pod as Dictionary)
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var list := pods()
	if list.is_empty():
		return
	var font := Palette.mono_font
	var t := Depth.time
	var teal := Color(Palette.TEAL, 0.8)
	var dim := Color(Palette.TEAL, 0.35)
	var foam := Color(Palette.FOAM, 0.78)
	for hp in list:
		var c := (hp.pos as Vector2) * AbyssField.PX_PER_M
		var close := sub != null and sub.position.distance_to(c) <= DOCK_RANGE
		# Octagonal habitat shell + cylindrical docking collar + rotating clamps
		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		for i in 9:
			var a := TAU * float(i % 8) / 8.0 + 0.196
			var d := Vector2.RIGHT.rotated(a)
			outer_pts.append(c + d * R)
			inner_pts.append(c + d * (R * 0.54))
		draw_polyline(outer_pts, teal, 1.8, true)
		draw_polyline(inner_pts, dim, 1.2, true)
		for i in 4:
			var a := TAU * float(i) / 4.0 + t * 0.08
			var d := Vector2.RIGHT.rotated(a)
			draw_line(c + d * (R * 0.54), c + d * (R * 1.18), dim, 1.2, true)
			draw_circle(c + d * (R * 1.18), 2.8, Color(Palette.AMBER if close else Palette.TEAL, 0.85))
		# Core pressure viewport
		draw_arc(c, R * 0.25, 0.0, TAU, 24, Palette.AMBER if close else teal, 1.5, true)
		var pulse := fmod(t + float(hp.get("id", 0)) * 0.45, 2.2) / 2.2
		draw_arc(c, R * (1.15 + pulse * 0.85), 0.0, TAU, 40, Color(Palette.TEAL, 0.28 * (1.0 - pulse)), 1.0, true)

		var pname := str(hp.get("name", "HAB POD"))
		draw_string(font, c + Vector2(-R * 0.9, -R * 1.32), "%s · REFIT" % pname,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, foam)
		if close:
			draw_string(font, c + Vector2(-R * 0.7, R * 1.52), "[F] DOCK & REFIT",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.AMBER)
