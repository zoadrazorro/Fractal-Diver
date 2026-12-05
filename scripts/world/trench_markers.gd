class_name TrenchMarkers
extends Node2D
## Renders fixed disc portals from Game.layout (Dive Trenches, Great Trench,
## Up-currents, Landing Basins) and provides spatial portal queries.

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")

const PX := AbyssField.PX_PER_M
const TRENCH_ENTRY_M := 65.0
const UP_ENTRY_M := 42.0
const CHEVRON_COUNT := 6
const GREAT_RINGS := 6
const UP_SPIRAL_STEPS := 28

var sub: Node2D


func _ready() -> void:
	Game.disc_built.connect(func(_t: int, _s: int) -> void:
		queue_redraw()
	)


func _process(_delta: float) -> void:
	queue_redraw()


func _trench_closest_px(world_pos: Vector2, tr: Dictionary) -> Vector2:
	var mouth_px := (tr.mouth as Vector2) * PX
	var mid_px := (tr.get("mid", tr.mouth) as Vector2) * PX
	var tail_px := (tr.tail as Vector2) * PX
	var p0 := Geometry2D.get_closest_point_to_segment(world_pos, mouth_px, mid_px)
	var p1 := Geometry2D.get_closest_point_to_segment(world_pos, mid_px, tail_px)
	return p0 if world_pos.distance_squared_to(p0) <= world_pos.distance_squared_to(p1) else p1


## Return the nearest portal within entry radius (65 m along trenches, 42 m for up-currents), else {}.
func nearest_portal(world_pos: Vector2) -> Dictionary:
	var layout := Game.layout
	if layout == null:
		return {}
	var best := {}
	var best_dist := INF
	for tr in layout.dive_trenches:
		var closest_px := _trench_closest_px(world_pos, tr)
		var dist_m := world_pos.distance_to(closest_px) / PX
		var mouth_m := world_pos.distance_to((tr.mouth as Vector2) * PX) / PX
		var tail_m := world_pos.distance_to((tr.tail as Vector2) * PX) / PX
		var in_trench := mouth_m <= TRENCH_ENTRY_M or tail_m <= TRENCH_ENTRY_M or dist_m <= TRENCH_ENTRY_M * 0.85
		if in_trench and dist_m < best_dist:
			best_dist = dist_m
			best = {"kind": "dive", "pos": closest_px, "dist_m": dist_m, "data": tr}
	if layout.has_great_trench:
		var gt_px := (layout.great_trench_pos_m as Vector2) * PX
		var dist_m := world_pos.distance_to(gt_px) / PX
		if dist_m <= TRENCH_ENTRY_M and dist_m < best_dist:
			best_dist = dist_m
			best = {"kind": "great", "pos": gt_px, "dist_m": dist_m, "data": {"pos": layout.great_trench_pos_m}}
	for up in layout.up_currents:
		var up_px := (up.pos as Vector2) * PX
		var dist_m := world_pos.distance_to(up_px) / PX
		if dist_m <= UP_ENTRY_M and dist_m < best_dist:
			best_dist = dist_m
			best = {"kind": "up", "pos": up_px, "dist_m": dist_m, "data": up}
	return best


## Return the nearest Dive Trench mouth or Great Trench regardless of distance for HUD pointers.
func nearest_any_trench(world_pos: Vector2) -> Dictionary:
	var layout := Game.layout
	if layout == null:
		return {}
	var best := {}
	var best_dist := INF
	for tr in layout.dive_trenches:
		var mouth_px := (tr.mouth as Vector2) * PX
		var dist_m := world_pos.distance_to(mouth_px) / PX
		if dist_m < best_dist:
			best_dist = dist_m
			best = {"kind": "dive", "pos": mouth_px, "dist_m": dist_m}
	if layout.has_great_trench:
		var gt_px := (layout.great_trench_pos_m as Vector2) * PX
		var dist_m := world_pos.distance_to(gt_px) / PX
		if dist_m < best_dist:
			best_dist = dist_m
			best = {"kind": "great", "pos": gt_px, "dist_m": dist_m}
	return best


## Interaction prompt string for a submarine at world_pos, or "".
func prompt(world_pos: Vector2) -> String:
	var portal := nearest_portal(world_pos)
	if portal.is_empty():
		return ""
	match portal.kind:
		"dive":
			return "[Q] DIVE TRENCH"
		"great":
			return "[Q] GREAT TRENCH"
		"up":
			return "[E] RIDE UP-CURRENT"
	return ""


func _draw() -> void:
	var layout := Game.layout
	if layout == null:
		return
	var t := Depth.time
	var font := Palette.mono_font
	var next_b := Depth.next_biome()
	var next_rim := next_b.rim if next_b else Palette.TEAL
	var next_reef := next_b.reef if next_b else Palette.VIOLET
	var next_water := next_b.water if next_b else Palette.NAVY
	var view := Depth.view_rect().grow(900.0 * PX)

	for lb in layout.landing_basins:
		var pos := (lb.pos as Vector2) * PX
		if view.has_point(pos):
			_draw_landing_basin(pos, float(lb.get("radius", 34.0)) * PX, font)

	for up in layout.up_currents:
		var pos := (up.pos as Vector2) * PX
		if view.has_point(pos):
			_draw_up_current(pos, float(up.get("radius", 36.0)) * PX, t, font)

	for tr in layout.dive_trenches:
		var mouth := (tr.mouth as Vector2) * PX
		var tail := (tr.tail as Vector2) * PX
		if view.has_point(mouth) or view.has_point(tail) or view.has_point(0.5 * (mouth + tail)):
			_draw_dive_trench(tr, t, font, next_rim, next_reef, next_water)

	if layout.has_great_trench:
		var gt_pos := (layout.great_trench_pos_m as Vector2) * PX
		if view.has_point(gt_pos):
			_draw_great_trench(gt_pos, t, font, next_rim, next_reef, next_water)


func _draw_dive_trench(tr: Dictionary, t: float, font: Font, next_rim: Color, next_reef: Color, next_water: Color) -> void:
	var mouth := (tr.mouth as Vector2) * PX
	var mid := (tr.mid as Vector2) * PX
	var tail := (tr.tail as Vector2) * PX
	var hw := float(tr.get("half_width", 60.0)) * PX

	var dir0 := (mid - mouth).normalized()
	if dir0 == Vector2.ZERO:
		dir0 = Vector2.RIGHT
	var dir1 := (tail - mid).normalized()
	if dir1 == Vector2.ZERO:
		dir1 = dir0
	var perp0 := dir0.orthogonal()
	var perp1 := dir1.orthogonal()
	var perp_mid := (perp0 + perp1).normalized()
	if perp_mid == Vector2.ZERO:
		perp_mid = perp0

	var hw_mid := hw * 0.78
	var hw_tail := hw * 0.28
	var l0 := mouth - perp0 * hw
	var l1 := mid - perp_mid * hw_mid
	var l2 := tail - perp1 * hw_tail
	var r0 := mouth + perp0 * hw
	var r1 := mid + perp_mid * hw_mid
	var r2 := tail + perp1 * hw_tail

	# Next sublevel's biome colour bleeding along the trench walls.
	draw_polyline(PackedVector2Array([l0, l1, l2]), Color(next_reef, 0.42), 16.0, true)
	draw_polyline(PackedVector2Array([r0, r1, r2]), Color(next_reef, 0.42), 16.0, true)
	draw_polyline(PackedVector2Array([l0, l1, l2]), Color(next_rim, 0.85), 2.4, true)
	draw_polyline(PackedVector2Array([r0, r1, r2]), Color(next_rim, 0.85), 2.4, true)

	# Wall bleed striations showing downward biome transition.
	for i in 7:
		var u := (float(i) + 0.5) / 7.0
		var pt_l := _eval_trench_pt(l0, l1, l2, u)
		var pt_r := _eval_trench_pt(r0, r1, r2, u)
		var n := perp0.lerp(perp1, u).normalized()
		var bleed_len := (14.0 + 10.0 * sin(t * 1.4 + float(i))) * PX * 0.14
		draw_line(pt_l, pt_l - n * bleed_len, Color(next_rim, 0.35), 1.4, true)
		draw_line(pt_r, pt_r + n * bleed_len, Color(next_rim, 0.35), 1.4, true)

	# Wide 120 m mouth threshold arc & entry highlight.
	var in_entry := sub != null and (
		sub.position.distance_to(mouth) <= TRENCH_ENTRY_M * PX
		or sub.position.distance_to(tail) <= TRENCH_ENTRY_M * PX
		or sub.position.distance_to(_trench_closest_px(sub.position, tr)) <= TRENCH_ENTRY_M * 0.85 * PX
	)
	var mouth_col := Palette.AMBER if in_entry else Color(Palette.TEAL, 0.55)
	draw_line(l0, r0, Color(mouth_col, 0.35), 1.4, true)
	draw_arc(mouth, hw, dir0.angle() + PI * 0.5, dir0.angle() + PI * 1.5, 28, mouth_col, 2.0, true)

	# Dark vanishing point at tail.
	draw_circle(tail, hw_tail * 1.55, Color(next_water, 0.92))
	draw_circle(tail, hw_tail * 0.92, Color(Palette.NAVY, 0.98))
	var sink_pulse := fmod(t * 0.75, 1.0)
	var sink_col := Palette.AMBER if in_entry else next_rim
	draw_arc(tail, hw_tail * (1.5 - sink_pulse * 1.1), 0.0, TAU, 36, Color(sink_col, 0.65 * (1.0 - sink_pulse)), 1.6, true)
	draw_arc(tail, hw_tail * 0.95, 0.0, TAU, 32, Color(sink_col, 0.75 if in_entry else 0.55), 1.4, true)

	# Inward flowing chevrons (mouth -> tail).
	for i in CHEVRON_COUNT:
		var u := fmod(float(i) / float(CHEVRON_COUNT) + t * 0.32, 1.0)
		var pos := _eval_trench_pt(mouth, mid, tail, u)
		var fwd := dir0 if u < 0.5 else dir1
		var side := fwd.orthogonal()
		var span := lerpf(hw * 0.52, hw_tail * 0.45, u)
		var back := fwd * (span * 0.55)
		var alpha := sin(u * PI) * 0.85
		var col := Color(next_rim, alpha)
		draw_polyline(PackedVector2Array([pos - back - side * span, pos + fwd * (span * 0.25), pos - back + side * span]), col, 2.0, true)

	# Amber entry beacons on both mouth shoulders.
	var pulse := fmod(t * 1.2, 1.0)
	for beacon in [l0, r0]:
		draw_circle(beacon, 5.5, Color(Palette.AMBER, 0.95))
		draw_arc(beacon, 8.0 + pulse * 18.0, 0.0, TAU, 24, Color(Palette.AMBER, 0.7 * (1.0 - pulse)), 1.4, true)

	_draw_centered_label(font, mouth - dir0 * (22.0 * PX), "DIVE TRENCH", Palette.AMBER if in_entry else Palette.FOAM, 17)


func _draw_great_trench(pos: Vector2, t: float, font: Font, next_rim: Color, next_reef: Color, next_water: Color) -> void:
	var outer_r := 78.0 * PX
	var in_entry := sub != null and sub.position.distance_to(pos) <= TRENCH_ENTRY_M * PX

	# Abyssal sink core at the Eye.
	draw_circle(pos, 34.0 * PX, Color(next_water, 0.94))
	draw_circle(pos, 18.0 * PX, Color(Palette.NAVY, 0.98))

	# Concentric descending vortex rings with next tier's biome rim glow.
	for i in GREAT_RINGS:
		var u := fmod(float(i) / float(GREAT_RINGS) + t * 0.22, 1.0)
		var r := lerpf(outer_r, 14.0 * PX, u)
		var spin := t * (0.45 + float(i) * 0.12) * (1.0 if i % 2 == 0 else -1.0)
		var alpha := sin(u * PI) * 0.85
		draw_arc(pos, r, 0.0, TAU, 64, Color(next_reef, alpha * 0.45), 6.0, true)
		draw_arc(pos, r, spin, spin + TAU * 0.78, 56, Color(next_rim, alpha), 2.2, true)

	# Outer entry boundary & cardinal amber beacons.
	draw_arc(pos, outer_r, 0.0, TAU, 64, Palette.AMBER if in_entry else Color(next_rim, 0.5), 1.8, true)
	for i in 4:
		var a := TAU * float(i) / 4.0 + t * 0.15
		var p := pos + Vector2.RIGHT.rotated(a) * outer_r
		draw_circle(p, 5.0, Color(Palette.AMBER, 0.9))

	_draw_centered_label(font, pos + Vector2(0.0, -outer_r - 24.0), "GREAT TRENCH", Palette.AMBER if in_entry else Palette.FOAM, 18)


func _draw_up_current(pos: Vector2, r: float, t: float, font: Font) -> void:
	var in_entry := sub != null and sub.position.distance_to(pos) <= UP_ENTRY_M * PX
	var ring_col := Palette.AMBER if in_entry else Color(Palette.TEAL, 0.72)
	draw_arc(pos, r, 0.0, TAU, 48, ring_col, 2.0, true)

	# Outward expanding buoyant pulse.
	var pulse := fmod(t * 0.75, 1.0)
	draw_arc(pos, r * (0.35 + pulse * 0.65), 0.0, TAU, 36, Color(Palette.FOAM, 0.55 * (1.0 - pulse)), 1.5, true)

	# Dual rising spiral arms in teal -> foam.
	for arm in 2:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var base_a := float(arm) * PI - t * 1.9
		for s in UP_SPIRAL_STEPS:
			var u := float(s) / float(UP_SPIRAL_STEPS - 1)
			var ang := base_a + u * TAU * 1.4
			var rad := lerpf(r * 0.14, r * 0.92, u)
			pts.append(pos + Vector2.RIGHT.rotated(ang) * rad)
			var col := Palette.TEAL.lerp(Palette.FOAM, u)
			cols.append(Color(col, (1.0 - u * 0.35) * 0.85))
		draw_polyline_colors(pts, cols, 2.0, true)

	_draw_centered_label(font, pos + Vector2(0.0, -r - 20.0), "UP-CURRENT [E]", Palette.AMBER if in_entry else Palette.FOAM, 16)


func _draw_landing_basin(pos: Vector2, r: float, font: Font) -> void:
	draw_arc(pos, r, 0.0, TAU, 40, Color(Palette.TEAL, 0.28), 1.4, true)
	draw_arc(pos, r * 0.58, 0.0, TAU, 32, Color(Palette.FOAM, 0.18), 1.0, true)
	for i in 4:
		var d := Vector2.RIGHT.rotated(TAU * float(i) / 4.0)
		draw_line(pos + d * (r * 0.82), pos + d * (r * 1.08), Color(Palette.TEAL, 0.32), 1.2, true)
	_draw_centered_label(font, pos + Vector2(0.0, -r - 14.0), "BASIN", Color(Palette.FOAM, 0.45), 14)


func _eval_trench_pt(a: Vector2, b: Vector2, c: Vector2, u: float) -> Vector2:
	if u < 0.5:
		return a.lerp(b, u * 2.0)
	return b.lerp(c, (u - 0.5) * 2.0)


func _draw_centered_label(font: Font, pos: Vector2, text: String, col: Color, size: int) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, pos + Vector2(-w * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
