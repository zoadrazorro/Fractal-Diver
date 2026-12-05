extends "res://scripts/creatures/enemy_base.gd"
## Cantor Jelly (Bestiary #2, Tier I): pulsing Cantor-fringe medusa that
## rides ocean currents, sheds short-lived electric shock rings, and splits
## once into smaller Cantor fragments on death.

const PULSE_SPEED := 2.4
const DRIFT_ACCEL := 75.0
const RING_INTERVAL := 2.65
const RING_RANGE := 520.0
const CONTACT_R := 26.0


func enemy_id() -> String:
	return "cantor_jelly"


func base_hp() -> float:
	return 22.0


func base_damage() -> float:
	return 9.0


func min_tier() -> int:
	return 1


func max_local_cap() -> int:
	return 6


func ambient_interval() -> float:
	return 13.0


func hit_radius() -> float:
	return 17.0


func flow_factor() -> float:
	return 72.0


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	e["gen"] = 0
	e["scale_r"] = 1.0
	e["ring_t"] = randf_range(1.1, RING_INTERVAL)
	e["heading"] = -PI * 0.5
	return e


func _on_killed(e: Dictionary) -> void:
	if int(e.get("gen", 0)) >= 1:
		return
	var tier := active_tier()
	var cap := count_cap(tier)
	for s in [-1.0, 1.0]:
		if enemies.size() >= cap + 1:
			break
		var child := _make_entity((e.pos as Vector2) + Vector2(s * 18.0, randf_range(-10.0, 10.0)), tier)
		child["gen"] = 1
		child["scale_r"] = 0.62
		child["hp"] = scaled_hp(tier) * 0.45
		child["max_hp"] = child["hp"]
		child["hit_radius"] = hit_radius() * 0.65
		child["vel"] = Vector2(s * 95.0, randf_range(-45.0, 45.0))
		enemies.append(child)


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	e.phase = float(e.phase) + delta * PULSE_SPEED
	e.cd = maxf(0.0, float(e.cd) - delta)

	var to_sub: Vector2 = sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)

	# Pulse propulsion: bursts forward on bell contraction, drifts with current between beats.
	var beat := maxf(0.0, sin(float(e.phase)))
	var desired := dir * (35.0 + beat * DRIFT_ACCEL) if dist < 950.0 else Vector2.ZERO
	e.vel = (e.vel as Vector2).lerp(desired, 1.0 - exp(-2.2 * delta))
	e.pos = _advect_move(e.pos, e.vel, delta, true)
	if (e.vel as Vector2).length_squared() > 9.0:
		e.heading = rotate_toward(float(e.heading), (e.vel as Vector2).angle(), 2.5 * delta)

	var sr: float = float(e.get("scale_r", 1.0))
	if dist < CONTACT_R * sr and float(e.cd) <= 0.0:
		e.cd = 0.95
		_damage_sub(scaled_damage(tier) * (0.75 if sr < 1.0 else 1.0))

	e.ring_t = float(e.ring_t) - delta
	if e.ring_t <= 0.0:
		e.ring_t = RING_INTERVAL
		if dist <= RING_RANGE:
			_emit_shock_ring(e.pos, tier, sr)

	return true


func _emit_shock_ring(origin: Vector2, tier: int, scale_r: float) -> void:
	var dmg := scaled_damage(tier) * (0.6 if scale_r < 1.0 else 0.85)
	projectiles.append({
		"pos": origin,
		"vel": Vector2.ZERO,
		"dmg": dmg,
		"life": 0.85,
		"max_life": 0.85,
		"radius": 18.0 * scale_r,
		"min_radius": 18.0 * scale_r,
		"max_radius": 115.0 * scale_r,
		"thickness": 12.0,
		"kind": "ring",
		"rot": randf() * TAU,
		"col": Palette.TEAL.lerp(Palette.FOAM, 0.5),
		"hit_done": false,
	})


## Recursive Cantor-dust arc segments across [a0, a1].
func _draw_cantor_arc(center: Vector2, radius: float, a0: float, a1: float, depth: int, col: Color, width: float) -> void:
	if depth <= 0:
		draw_arc(center, radius, a0, a1, 5, col, width, true)
		return
	var third := (a1 - a0) / 3.0
	_draw_cantor_arc(center, radius, a0, a0 + third, depth - 1, col, width)
	_draw_cantor_arc(center, radius, a1 - third, a1, depth - 1, col, width)


func _draw_entity(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var sr: float = float(e.get("scale_r", 1.0))
	var phase: float = float(e.phase)
	var heading: float = float(e.heading)
	var pulse := 1.0 + 0.16 * sin(phase)
	var bell_r := 21.0 * sr * pulse

	var bell_col := Palette.TEAL.lerp(Palette.FOAM, 0.35)
	var ring_telegraph: bool = float(e.ring_t) < 0.38
	if float(e.hit) > 0.0 or ring_telegraph:
		bell_col = Palette.AMBER

	# Outer & inner Cantor-segmented bell domes.
	var arc_span := PI * 1.15
	_draw_cantor_arc(pos, bell_r, heading - arc_span * 0.5, heading + arc_span * 0.5, 2, Color(bell_col, 0.92), 1.45)
	_draw_cantor_arc(pos, bell_r * 0.68, heading - arc_span * 0.42, heading + arc_span * 0.42, 1, Color(Palette.FOAM, 0.55), 1.1)

	# Radial struts & trailing ionic tendrils from the amber core.
	var back := -Vector2.RIGHT.rotated(heading)
	var side := back.orthogonal()
	for k in 5:
		var u := (float(k) - 2.0) / 2.0
		var root := pos + Vector2.RIGHT.rotated(heading + u * 0.85) * (bell_r * 0.55)
		draw_line(pos, root, Color(bell_col, 0.4), 1.0, true)
		var tp := PackedVector2Array([pos])
		for j in range(1, 7):
			var v := float(j) / 6.0
			var wave := sin(phase * 1.8 + float(k) * 0.9 + v * 4.5) * 6.5 * sr * v
			tp.append(pos + back * (v * 34.0 * sr) + side * (u * 10.0 * sr + wave))
		draw_polyline(tp, Color(Palette.TEAL.lerp(Palette.FOAM, 0.45), 0.72), 1.05, true)

	_draw_amber_core(pos, 5.6 * sr, float(e.hit), phase * 0.4)
