extends "res://scripts/creatures/enemy_base.gd"
## Menger Cube (Bestiary #8 / Wave 1 sentry, Tier II): armored rotating
## nested-square sentinel that blocks reef channels and fires 4-way orthogonal pulses.

const DRIFT_SPEED := 58.0
const PULSE_SPEED := 275.0
const ENGAGE_RANGE := 760.0
const CONTACT_R := 34.0


func enemy_id() -> String:
	return "menger_cube"


func base_hp() -> float:
	return 48.0


func base_damage() -> float:
	return 13.0


func min_tier() -> int:
	# Tier III creature per GDD §16.1 (stubbed off Tier I–II ambient pools).
	return 3


func max_local_cap() -> int:
	return 4


func ambient_interval() -> float:
	return 18.0


func hit_radius() -> float:
	return 24.0


func flow_factor() -> float:
	return 14.0


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	e["rot"] = randf() * TAU
	e["spin"] = 0.55 if randf() < 0.5 else -0.55
	e["state"] = "guard"
	e["state_t"] = randf_range(1.2, 2.2)
	return e


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	e.cd = maxf(0.0, float(e.cd) - delta)
	var spin_mult := 2.1 if e.state == "charge" else 1.0
	e.rot = float(e.rot) + float(e.spin) * spin_mult * delta

	var to_sub: Vector2 = sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)

	# Heavy sentry holds channel lanes, drifting slowly when far from sub.
	var desired := Vector2.ZERO
	if dist > 320.0 and dist < 1100.0:
		desired = dir * DRIFT_SPEED
	elif dist < 180.0:
		desired = -dir * DRIFT_SPEED * 0.45
	e.vel = (e.vel as Vector2).lerp(desired, 1.0 - exp(-2.5 * delta))
	e.pos = _advect_move(e.pos, e.vel, delta, true)

	if dist < CONTACT_R and float(e.cd) <= 0.0:
		e.cd = 0.9
		_damage_sub(scaled_damage(tier))

	e.state_t = float(e.state_t) - delta
	if e.state == "guard":
		if e.state_t <= 0.0 and dist <= ENGAGE_RANGE:
			e.state = "charge"
			e.state_t = 0.55
	elif e.state == "charge":
		if e.state_t <= 0.0:
			_fire_orthogonal_pulses(e.pos, float(e.rot), tier)
			e.state = "guard"
			e.state_t = 2.05

	return true


func _fire_orthogonal_pulses(origin: Vector2, rot: float, tier: int) -> void:
	var dmg := scaled_damage(tier) * 0.85
	var col := Palette.TEAL.lerp(Palette.FOAM, 0.4)
	for k in 4:
		var a := rot + TAU * float(k) / 4.0
		var dir := Vector2.RIGHT.rotated(a)
		_spawn_projectile(origin + dir * 24.0, dir * PULSE_SPEED, dmg, 2.2, 8.0, "pulse_sq", col)


func _draw_square_outline(center: Vector2, half: float, rot: float, col: Color, width: float) -> void:
	var c := cos(rot)
	var s := sin(rot)
	var pts := PackedVector2Array()
	var corners := [
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(half, half),
		Vector2(-half, half),
		Vector2(-half, -half),
	]
	for v in corners:
		pts.append(center + Vector2(v.x * c - v.y * s, v.x * s + v.y * c))
	draw_polyline(pts, col, width, true)


func _draw_entity(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var rot: float = float(e.rot)
	var outer_half := 24.0
	var is_charging: bool = e.state == "charge"
	var armor_col := Palette.VIOLET.lerp(Palette.FOAM, 0.58)
	var trim_col := Palette.TEAL
	if float(e.hit) > 0.0:
		armor_col = Palette.AMBER
		trim_col = Palette.AMBER
	elif is_charging:
		trim_col = Palette.AMBER

	# Outer hull square + inner Menger central void square.
	_draw_square_outline(pos, outer_half, rot, Color(armor_col, 0.92), 1.55)
	_draw_square_outline(pos, outer_half / 3.0, rot, Color(trim_col, 0.88), 1.35)

	# Level-1 Menger carpet cells (8 perimeter squares, leaving central void open).
	var step := outer_half * (2.0 / 3.0)
	var cell_half := outer_half / 3.0
	var sub_half := cell_half / 3.0
	var c := cos(rot)
	var s := sin(rot)
	for gx in [-1, 0, 1]:
		for gy in [-1, 0, 1]:
			if gx == 0 and gy == 0:
				continue
			var local_c := Vector2(float(gx) * step, float(gy) * step)
			var cell_pos := pos + Vector2(local_c.x * c - local_c.y * s, local_c.x * s + local_c.y * c)
			_draw_square_outline(cell_pos, sub_half, rot, Color(trim_col, 0.55), 1.0)

	# Radial struts & 4-way firing port needles outward from the amber core.
	for k in 4:
		var a := rot + TAU * float(k) / 4.0
		var port_dir := Vector2.RIGHT.rotated(a)
		draw_line(pos + port_dir * 7.5, pos + port_dir * (outer_half + 4.0), Color(trim_col, 0.85 if is_charging else 0.45), 1.25, true)
		var diag := Vector2.RIGHT.rotated(a + PI * 0.25)
		draw_line(pos + diag * 5.0, pos + diag * (outer_half * 1.28), Color(armor_col, 0.35), 1.0, true)

	_draw_amber_core(pos, 6.8, float(e.hit), -rot * 1.3)
