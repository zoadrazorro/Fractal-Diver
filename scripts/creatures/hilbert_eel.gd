extends "res://scripts/creatures/enemy_base.gd"
## Hilbert Eel (Bestiary #6, Tier II): articulated space-filling serpentine
## swimmer with a multi-segment trailing vector body that coils and constricts.

const SEG_COUNT := 12
const SEG_LEN := 14.0
const WEAVE_SPEED := 240.0
const COIL_SPEED := 310.0
const COIL_TRIGGER_R := 210.0
const BITE_R := 42.0


func enemy_id() -> String:
	return "hilbert_eel"


func base_hp() -> float:
	return 40.0


func base_damage() -> float:
	return 14.0


func min_tier() -> int:
	return 2


func max_local_cap() -> int:
	return 4


func ambient_interval() -> float:
	return 17.5


func hit_radius() -> float:
	return 18.0


func flow_factor() -> float:
	return 36.0


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	var heading := (sub.position - pos).angle() if sub else randf() * TAU
	var back := -Vector2.RIGHT.rotated(heading)
	var segs: Array[Vector2] = []
	for j in SEG_COUNT:
		segs.append(pos + back * (float(j) * SEG_LEN))
	e["state"] = "weave"
	e["heading"] = heading
	e["coil_dir"] = 1.0 if randf() < 0.5 else -1.0
	e["segments"] = segs
	return e


func damage_area(at: Vector2, radius: float, amount: float) -> int:
	var kills := 0
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var hit_head := at.distance_to(e.pos) <= radius + float(e.get("hit_radius", hit_radius()))
		var hit_body := false
		if not hit_head:
			var segs: Array = e.get("segments", [])
			for j in range(1, segs.size()):
				if at.distance_to(segs[j] as Vector2) <= radius + 10.0:
					hit_body = true
					break
		if hit_head or hit_body:
			var dmg := amount if hit_head else amount * 0.75
			e.hp -= dmg
			e.hit = 0.16
			if e.hp <= 0.0:
				kills += 1
	return kills


func stun_area(at: Vector2, radius: float, duration: float) -> int:
	if duration <= 0.0:
		return 0
	var count := 0
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var hit_head := at.distance_to(e.pos) <= radius + float(e.get("hit_radius", hit_radius()))
		var hit_body := false
		if not hit_head:
			var segs: Array = e.get("segments", [])
			for j in range(1, segs.size()):
				if at.distance_to(segs[j] as Vector2) <= radius + 10.0:
					hit_body = true
					break
		if hit_head or hit_body:
			e["stun_t"] = maxf(float(e.get("stun_t", 0.0)), duration)
			e["hit"] = maxf(float(e.get("hit", 0.0)), 0.14)
			count += 1
	return count


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	e.phase = float(e.phase) + delta * 5.2
	e.cd = maxf(0.0, float(e.cd) - delta)

	var to_sub: Vector2 = sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	var tangent := dir.orthogonal() * float(e.coil_dir)
	var heading := float(e.heading)
	var speed := WEAVE_SPEED

	match e.state:
		"weave":
			var slither := dir.orthogonal() * sin(float(e.phase)) * 0.65
			var desired_dir := (dir + slither).normalized()
			heading = rotate_toward(heading, desired_dir.angle(), 4.0 * delta)
			if dist < COIL_TRIGGER_R:
				e.state = "coil"
				e.state_t = 2.1
		"coil":
			speed = COIL_SPEED
			var tighten := clampf((dist - 48.0) / 140.0, -0.2, 0.9)
			var spiral_dir := (tangent * 0.85 + dir * tighten).normalized()
			heading = rotate_toward(heading, spiral_dir.angle(), 5.6 * delta)
			e.state_t = float(e.state_t) - delta
			if dist <= BITE_R and float(e.cd) <= 0.0:
				e.cd = 1.05
				_damage_sub(scaled_damage(tier))
				e.state = "recover"
				e.state_t = 0.85
			elif e.state_t <= 0.0 or dist > COIL_TRIGGER_R * 1.65:
				e.state = "weave"
		"recover":
			speed = WEAVE_SPEED * 1.1
			var away_dir := (-dir + tangent * 0.7).normalized()
			heading = rotate_toward(heading, away_dir.angle(), 4.5 * delta)
			e.state_t = float(e.state_t) - delta
			if e.state_t <= 0.0:
				e.state = "weave"
				e.coil_dir = -float(e.coil_dir)

	e.heading = heading
	var desired_vel := Vector2.RIGHT.rotated(heading) * speed
	e.vel = (e.vel as Vector2).lerp(desired_vel, 1.0 - exp(-6.0 * delta))
	e.pos = _advect_move(e.pos, e.vel, delta, true)

	# Articulated follow-the-leader spine constraint.
	var segs: Array = e.segments
	segs[0] = e.pos
	for j in range(1, segs.size()):
		var prev: Vector2 = segs[j - 1]
		var cur: Vector2 = segs[j] + Depth.flow_at(segs[j]) * 10.0 * delta
		var diff := cur - prev
		var d := diff.length()
		if d > 0.001:
			segs[j] = prev + (diff / d) * SEG_LEN
		else:
			segs[j] = prev - Vector2.RIGHT.rotated(heading) * SEG_LEN

	return true


func _draw_entity(e: Dictionary) -> void:
	var segs: Array = e.segments
	if segs.size() < 2:
		return

	var pos: Vector2 = e.pos
	var heading: float = float(e.heading)
	var body_col := Palette.TEAL.lerp(Palette.FOAM, 0.32)
	if float(e.hit) > 0.0:
		body_col = Palette.AMBER
	elif e.state == "coil":
		body_col = Palette.FOAM.lerp(Palette.AMBER, 0.35)

	# Continuous spine centerline.
	var spine := PackedVector2Array()
	for s in segs:
		spine.append(s as Vector2)
	draw_polyline(spine, Color(body_col, 0.88), 1.4, true)

	# Hilbert-motif U-brackets along the articulated segments, tapering toward tail.
	for j in range(1, segs.size() - 1):
		var p_prev: Vector2 = segs[j - 1]
		var p_cur: Vector2 = segs[j]
		var p_next: Vector2 = segs[j + 1]
		var tan_v := (p_prev - p_next)
		if tan_v.length_squared() < 1e-4:
			continue
		var fwd_s := tan_v.normalized()
		var side_s := fwd_s.orthogonal()
		var taper := 1.0 - float(j) / float(segs.size())
		var w := 11.5 * taper + 2.5
		var flip := 1.0 if (j % 2 == 0) else -1.0
		var bracket := PackedVector2Array([
			p_cur - fwd_s * 4.5 + side_s * (w * flip),
			p_cur + fwd_s * 4.5 + side_s * (w * flip),
			p_cur + fwd_s * 4.5 - side_s * (w * 0.55 * flip),
		])
		draw_polyline(bracket, Color(Palette.TEAL, 0.52 * taper + 0.2), 1.05, true)

	# Twin mandibles radiating outward from the head core.
	var fwd := Vector2.RIGHT.rotated(heading)
	var side := fwd.orthogonal()
	for s in [-1.0, 1.0]:
		var jaw := PackedVector2Array([
			pos + side * s * 4.0,
			pos + fwd * 12.0 + side * s * 9.0,
			pos + fwd * 18.0 + side * s * 3.0,
		])
		draw_polyline(jaw, Color(body_col, 0.9), 1.25, true)

	_draw_amber_core(pos, 6.0, float(e.hit), heading)
