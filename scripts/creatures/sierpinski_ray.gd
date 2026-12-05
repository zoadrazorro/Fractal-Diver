extends "res://scripts/creatures/enemy_base.gd"
## Sierpiński Ray (Bestiary #5, Tier II): triangular fractal manta glider
## that swoops in wide arcs, leaves subdividing wireframe afterimages mid-dash,
## and fires darting chevron stings.

const SWOOP_SPEED := 255.0
const DASH_SPEED := 465.0
const ORBIT_R := 310.0
const STING_SPEED := 385.0
const CONTACT_R := 32.0


func enemy_id() -> String:
	return "sierpinski_ray"


func base_hp() -> float:
	return 26.0


func base_damage() -> float:
	return 11.0


func min_tier() -> int:
	return 2


func max_local_cap() -> int:
	return 5


func ambient_interval() -> float:
	return 16.0


func hit_radius() -> float:
	return 20.0


func flow_factor() -> float:
	return 32.0


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	e["state"] = "swoop"
	e["heading"] = (sub.position - pos).angle() if sub else randf() * TAU
	e["swoop_dir"] = 1.0 if randf() < 0.5 else -1.0
	e["fire_t"] = randf_range(1.4, 2.5)
	e["ghost_t"] = 0.0
	e["ghosts"] = []
	return e


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	e.phase = float(e.phase) + delta * 3.0
	e.cd = maxf(0.0, float(e.cd) - delta)

	# Decay dash wireframe afterimages.
	var ghosts: Array = e.ghosts
	for gi in range(ghosts.size() - 1, -1, -1):
		var g: Dictionary = ghosts[gi]
		g.life = float(g.life) - delta
		if g.life <= 0.0:
			ghosts.remove_at(gi)

	var to_sub: Vector2 = sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir_to_sub := to_sub / maxf(dist, 0.001)
	var heading := float(e.heading)
	var speed := SWOOP_SPEED

	match e.state:
		"swoop":
			var radial_err := clampf((dist - ORBIT_R) / 220.0, -0.75, 0.75)
			var tangent := dir_to_sub.orthogonal() * float(e.swoop_dir)
			var desired_dir := (tangent + dir_to_sub * radial_err).normalized()
			heading = rotate_toward(heading, desired_dir.angle(), 2.6 * delta)
			e.fire_t = float(e.fire_t) - delta
			if e.fire_t <= 0.0 and dist < 680.0:
				e.state = "telegraph"
				e.state_t = 0.28
		"telegraph":
			speed = SWOOP_SPEED * 0.45
			heading = rotate_toward(heading, dir_to_sub.angle(), 5.5 * delta)
			e.state_t = float(e.state_t) - delta
			if e.state_t <= 0.0:
				e.state = "dash"
				e.state_t = 0.56
				e.ghost_t = 0.0
				_fire_chevron_volleyball(e.pos, heading, tier)
		"dash":
			speed = DASH_SPEED
			heading = rotate_toward(heading, dir_to_sub.angle(), 0.9 * delta)
			e.state_t = float(e.state_t) - delta
			e.ghost_t = float(e.ghost_t) - delta
			if e.ghost_t <= 0.0:
				e.ghost_t = 0.11
				var verts := _wing_vertices(e.pos, heading, 24.0)
				ghosts.append({"a": verts[0], "b": verts[1], "c": verts[2], "life": 0.65})
			if dist < CONTACT_R and float(e.cd) <= 0.0:
				e.cd = 0.85
				_damage_sub(scaled_damage(tier))
			if e.state_t <= 0.0:
				e.state = "swoop"
				e.fire_t = randf_range(1.9, 3.0)
				e.swoop_dir = -float(e.swoop_dir)

	e.heading = heading
	var desired_vel := Vector2.RIGHT.rotated(heading) * speed
	e.vel = (e.vel as Vector2).lerp(desired_vel, 1.0 - exp(-5.0 * delta))
	e.pos = _advect_move(e.pos, e.vel, delta, true)
	return true


func _fire_chevron_volleyball(origin: Vector2, heading: float, tier: int) -> void:
	var dmg := scaled_damage(tier) * 0.72
	var fwd := Vector2.RIGHT.rotated(heading)
	for s in [-1.0, 1.0]:
		var shot_dir := fwd.rotated(s * 0.16)
		_spawn_projectile(
			origin + fwd * 18.0,
			shot_dir * STING_SPEED,
			dmg,
			1.65,
			8.5,
			"chevron",
			Palette.FOAM.lerp(Palette.TEAL, 0.35)
		)


func _wing_vertices(center: Vector2, heading: float, size_r: float) -> Array[Vector2]:
	var fwd := Vector2.RIGHT.rotated(heading)
	var side := fwd.orthogonal()
	return [
		center + fwd * (size_r * 1.15),
		center - fwd * (size_r * 0.78) + side * (size_r * 1.25),
		center - fwd * (size_r * 0.78) - side * (size_r * 1.25),
	]


func _draw_sierpinski(a: Vector2, b: Vector2, c: Vector2, depth: int, col: Color, width: float) -> void:
	if depth <= 0:
		draw_polyline(PackedVector2Array([a, b, c, a]), col, width, true)
		return
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca := (c + a) * 0.5
	_draw_sierpinski(a, ab, ca, depth - 1, col, width)
	_draw_sierpinski(ab, b, bc, depth - 1, col, width)
	_draw_sierpinski(ca, bc, c, depth - 1, col, width)


func _draw_entity(e: Dictionary) -> void:
	# Wireframe afterimages left during dashes.
	for g in e.ghosts:
		var ga := clampf(float(g.life) / 0.65, 0.0, 1.0)
		_draw_sierpinski(g.a, g.b, g.c, 1, Color(Palette.TEAL, 0.42 * ga), 1.0)

	var pos: Vector2 = e.pos
	var heading: float = float(e.heading)
	var wing_flutter := 1.0 + 0.08 * sin(float(e.phase))
	var verts := _wing_vertices(pos, heading, 24.0 * wing_flutter)

	var col := Palette.TEAL.lerp(Palette.FOAM, 0.45)
	if float(e.hit) > 0.0 or e.state == "telegraph":
		col = Palette.AMBER
	elif e.state == "dash":
		col = Palette.FOAM

	# Thin vector lines radiating from the core to wing vertices.
	for v in verts:
		draw_line(pos, v, Color(col, 0.42), 1.0, true)
	_draw_sierpinski(verts[0], verts[1], verts[2], 2, Color(col, 0.9), 1.25)

	# Trailing tail filament.
	var back := -Vector2.RIGHT.rotated(heading)
	var tail_mid := pos + back * 26.0 + back.orthogonal() * sin(float(e.phase) * 1.4) * 5.0
	var tail_tip := pos + back * 40.0
	draw_polyline(PackedVector2Array([pos, tail_mid, tail_tip]), Color(Palette.TEAL, 0.7), 1.1, true)

	_draw_amber_core(pos, 6.2, float(e.hit), heading)
