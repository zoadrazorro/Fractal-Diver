extends "res://scripts/creatures/enemy_base.gd"
## Julia Angler (Bestiary #9 / Wave 1 ambusher, Tier II): stealthy drifting
## ambush predator with a bright amber Julia-set lure node and a sudden lunge.

const TRIGGER_R := 295.0
const TELEGRAPH_S := 0.34
const LUNGE_S := 0.62
const RECOVER_S := 1.25
const LUNGE_SPEED := 535.0
const BITE_R := 34.0


func enemy_id() -> String:
	return "julia_angler"


func base_hp() -> float:
	return 34.0


func base_damage() -> float:
	return 18.0


func min_tier() -> int:
	# Tier III ambusher per GDD §16.1 (stubbed off Tier I–II ambient pools).
	return 3


func max_local_cap() -> int:
	return 4


func ambient_interval() -> float:
	return 17.0


func hit_radius() -> float:
	return 18.0


func flow_factor() -> float:
	return 28.0


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	e["state"] = "lurk"
	e["heading"] = (sub.position - pos).angle() if sub else randf() * TAU
	e["lunge_dir"] = Vector2.RIGHT.rotated(float(e.heading))
	e["bit_this_lunge"] = false
	return e


func _on_damaged(e: Dictionary, _amount: float) -> void:
	if e.state == "lurk" and sub:
		e.state = "telegraph"
		e.state_t = TELEGRAPH_S * 0.75
		e.heading = (sub.position - (e.pos as Vector2)).angle()


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	e.phase = float(e.phase) + delta * 2.6
	e.cd = maxf(0.0, float(e.cd) - delta)

	var to_sub: Vector2 = sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	var heading := float(e.heading)

	match e.state:
		"lurk":
			heading = rotate_toward(heading, dir.angle(), 1.2 * delta)
			e.vel = (e.vel as Vector2).lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
			if dist <= TRIGGER_R:
				e.state = "telegraph"
				e.state_t = TELEGRAPH_S
		"telegraph":
			heading = rotate_toward(heading, dir.angle(), 7.0 * delta)
			e.vel = (e.vel as Vector2).lerp(-dir * 45.0, 1.0 - exp(-6.0 * delta))
			e.state_t = float(e.state_t) - delta
			if e.state_t <= 0.0:
				e.state = "lunge"
				e.state_t = LUNGE_S
				e.lunge_dir = Vector2.RIGHT.rotated(heading)
				e.bit_this_lunge = false
		"lunge":
			e.vel = (e.lunge_dir as Vector2) * LUNGE_SPEED
			e.state_t = float(e.state_t) - delta
			if not bool(e.bit_this_lunge) and dist <= BITE_R and float(e.cd) <= 0.0:
				e.bit_this_lunge = true
				e.cd = 0.8
				_damage_sub(scaled_damage(tier))
			if e.state_t <= 0.0:
				e.state = "recover"
				e.state_t = RECOVER_S
		"recover":
			heading = rotate_toward(heading, dir.angle(), 2.2 * delta)
			e.vel = (e.vel as Vector2).lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
			e.state_t = float(e.state_t) - delta
			if e.state_t <= 0.0:
				e.state = "telegraph" if dist <= TRIGGER_R * 0.85 else "lurk"
				e.state_t = TELEGRAPH_S

	e.heading = heading
	e.pos = _advect_move(e.pos, e.vel, delta, true)
	return true


func _draw_entity(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var heading: float = float(e.heading)
	var fwd := Vector2.RIGHT.rotated(heading)
	var side := fwd.orthogonal()

	var is_lurk: bool = e.state == "lurk"
	var body_alpha := 0.24 if (is_lurk and float(e.hit) <= 0.0) else 0.92
	var body_col := Palette.TEAL.lerp(Palette.VIOLET, 0.35)
	if float(e.hit) > 0.0 or e.state == "telegraph":
		body_col = Palette.AMBER
	elif e.state == "lunge":
		body_col = Palette.FOAM

	# Jaws open wider during telegraph/lunge.
	var jaw_spread := 0.42 if is_lurk else (0.78 if e.state == "telegraph" else 0.52)
	for s in [-1.0, 1.0]:
		var jaw_pts := PackedVector2Array([
			pos - fwd * 8.0 + side * s * 6.0,
			pos + fwd * 8.0 + side * s * (16.0 * jaw_spread + 6.0),
			pos + fwd * 22.0 + side * s * (8.0 * jaw_spread),
			pos + fwd * 14.0 + side * s * (3.0 * jaw_spread),
		])
		draw_polyline(jaw_pts, Color(body_col, body_alpha), 1.35, true)
		# Lateral fin rays radiating from the core.
		var fin_pts := PackedVector2Array([
			pos,
			pos - fwd * 14.0 + side * s * 17.0,
			pos - fwd * 26.0 + side * s * 9.0,
		])
		draw_polyline(fin_pts, Color(Palette.TEAL, body_alpha * 0.72), 1.05, true)

	# Tail spine.
	draw_line(pos, pos - fwd * 28.0 + side * sin(float(e.phase) * 1.5) * 6.0, Color(body_col, body_alpha * 0.75), 1.1, true)

	# Esca stalk & bright hypnotic amber Julia-set lure (always luminous even when lurking).
	var lure_ext := 36.0 if is_lurk else 22.0
	var lure_sway := side * sin(float(e.phase)) * (7.5 if is_lurk else 2.5)
	var lure_pos := pos + fwd * lure_ext + lure_sway
	var stalk_mid := pos + fwd * (lure_ext * 0.5) + side * (10.0 if is_lurk else 4.0)
	draw_polyline(PackedVector2Array([pos, stalk_mid, lure_pos]), Color(Palette.TEAL, body_alpha * 0.65), 1.0, true)

	var lure_pulse := 1.0 + 0.22 * sin(Depth.time * 5.2 + float(e.phase))
	draw_circle(lure_pos, 3.6 * lure_pulse, Color(Palette.AMBER, 0.95))
	for k in 3:
		var a := Depth.time * 2.8 + float(e.phase) + TAU * float(k) / 3.0
		var orbit := Vector2.RIGHT.rotated(a) * (7.5 * lure_pulse)
		draw_line(lure_pos - orbit * 0.4, lure_pos + orbit, Color(Palette.AMBER, 0.75), 1.0, true)

	_draw_amber_core(pos, 5.5, float(e.hit), heading)
