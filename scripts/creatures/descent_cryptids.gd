extends Node2D
## Descent Cryptids (GDD §16.3, M3 Contract D): trench-only vector fauna
## swimming upward from negative z toward z = 0 during a Descent.
## On-screen scale never changes with depth; distance reads purely via
## exponential depth fog exp(-absf(z) / fog_len).

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const MIN_FOG_LEN := 18.0
const MAX_LOCAL_CAP := 8
const SPAWN_RATE_SCALE := 0.60       # -40% spawn frequency
const SPEED_SCALE := 0.67            # -33% enemy speed

var cryptids: Array[Dictionary] = []
var _survivors := 0
var _spawn_t := 1.25
var _fog_len := 18.0
var _deep_col := Palette.NAVY_DEEP


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func reset() -> void:
	cryptids.clear()
	_survivors = 0
	_spawn_t = 1.25
	queue_redraw()


func pop_survivors() -> int:
	var s := _survivors
	_survivors = 0
	return s


func spawn_cryptid(kind: String, pos: Vector2, z_depth: float, tier: int = 1) -> Dictionary:
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	var is_lamprey := kind == "depth_lamprey"
	var c := {
		"kind": "depth_lamprey" if is_lamprey else "trench_spine",
		"pos": pos,
		"z": z_depth,
		"z_speed": (24.0 if is_lamprey else 17.5) * SPEED_SCALE,
		"hp": (12.0 if is_lamprey else 18.0) * hp_mult,
		"base_dmg": 11.0 if is_lamprey else 8.0,
		"hit_r": 20.0 if is_lamprey else 24.0,
		"bite_r": 38.0 if is_lamprey else 42.0,
		"phase": randf() * TAU,
		"spin": randf_range(-2.4, 2.4),
		"hit": 0.0,
		"bit": false,
		"latch_t": 0.0,
	}
	cryptids.append(c)
	return c


func step_descent(delta: float, sub_local: Vector2, dive_speed: float, tier: int, fog_len: float, deep_col: Color) -> float:
	_fog_len = maxf(fog_len, MIN_FOG_LEN)
	_deep_col = deep_col
	var penalty := 0.0

	var cap := mini(MAX_LOCAL_CAP, maxi(3, int(round(float(WorldLawsScript.enemy_count_cap(tier)) * SPAWN_RATE_SCALE))))
	var budget_rate := (WorldLawsScript.spawn_budget_per_min(tier) / 60.0) * clampf(absf(dive_speed), 0.5, 2.2) * SPAWN_RATE_SCALE
	_spawn_t -= delta * maxf(0.27, budget_rate)
	if _spawn_t <= 0.0:
		_spawn_t = randf_range(1.25, 2.35)
		if cryptids.size() < cap:
			var kind := "depth_lamprey" if randf() < 0.45 else "trench_spine"
			var spawn_pos := sub_local + Vector2(randf_range(-220.0, 220.0), randf_range(-130.0, 130.0))
			var spawn_z := -randf_range(46.0, 64.0)
			spawn_cryptid(kind, spawn_pos, spawn_z, tier)

	var dmg_mult := WorldLawsScript.enemy_damage_mult(tier)
	for i in range(cryptids.size() - 1, -1, -1):
		var c: Dictionary = cryptids[i]
		if float(c.hp) <= 0.0:
			Game.note("krill_killed")
			Audio.play_sfx("krill_pop", 0.08, -3.0)
			cryptids.remove_at(i)
			continue

		c.hit = maxf(0.0, float(c.hit) - delta)
		c.phase = float(c.phase) + delta * (4.2 if c.kind == "depth_lamprey" else 3.0)
		var prev_z := float(c.z)

		if float(c.latch_t) > 0.0:
			c.latch_t = float(c.latch_t) - delta
			c.z = clampf(float(c.z), -16.0, 16.0)
			var orbit := Vector2.RIGHT.rotated(float(c.phase) * 1.8) * 18.0
			c.pos = (c.pos as Vector2).lerp(sub_local + orbit, 1.0 - exp(-10.0 * delta))
			penalty += 5.0 * dmg_mult * delta
			if float(c.latch_t) <= 0.0:
				c.z = 22.0
		else:
			c.z = float(c.z) + (10.0 * maxf(0.0, dive_speed) + float(c.z_speed)) * delta
			var to_sub := sub_local - (c.pos as Vector2)
			var dist := to_sub.length()
			var dir := to_sub / maxf(dist, 0.001)
			if c.kind == "depth_lamprey":
				var urgency := clampf(1.0 - absf(float(c.z)) / 50.0, 0.25, 1.0)
				c.pos = (c.pos as Vector2) + dir * (135.0 * SPEED_SCALE * urgency) * delta
			else:
				var weave := Vector2(cos(float(c.phase)), sin(float(c.phase) * 0.7)) * (42.0 * SPEED_SCALE)
				c.pos = (c.pos as Vector2) + (dir * (52.0 * SPEED_SCALE) + weave) * delta

			var crossed_plane := prev_z < 0.0 and float(c.z) >= 0.0
			if not bool(c.bit) and (crossed_plane or absf(float(c.z)) <= 12.0):
				if (c.pos as Vector2).distance_to(sub_local) <= float(c.bite_r):
					c.bit = true
					penalty += float(c.base_dmg) * dmg_mult
					if c.kind == "depth_lamprey":
						c.latch_t = 0.45
					Audio.play_sfx("krill_bite", 0.06, -1.0)

		if float(c.z) > 26.0 and float(c.latch_t) <= 0.0:
			_survivors += 1
			cryptids.remove_at(i)

	queue_redraw()
	return penalty


## Damage any visible cryptid near `pos`; returns total cryptids hit (kills are
## processed immediately on the next step or inline so bolts register every hit).
func damage_local(pos: Vector2, radius: float, amount: float) -> int:
	var hits := 0
	for i in range(cryptids.size() - 1, -1, -1):
		var c: Dictionary = cryptids[i]
		if float(c.hp) <= 0.0:
			continue
		var z_val := float(c.z)
		if z_val < -72.0 or z_val > 18.0:
			continue
		if pos.distance_to(c.pos as Vector2) <= radius + float(c.hit_r):
			c.hp = float(c.hp) - amount
			c.hit = 0.18
			hits += 1
			if float(c.hp) <= 0.0:
				Game.note("krill_killed")
				Audio.play_sfx("krill_pop", 0.08, -3.0)
				cryptids.remove_at(i)
	return hits


func _draw() -> void:
	for c in cryptids:
		var z_val := float(c.z)
		var fog := exp(-absf(z_val) / maxf(_fog_len, MIN_FOG_LEN))
		if fog < 0.02:
			continue
		var pos: Vector2 = c.pos
		var phase: float = float(c.phase)
		var hit_t: float = float(c.hit)
		var near_plane: bool = absf(z_val) < 42.0

		var base_col := Palette.FOAM.lerp(Palette.TEAL, 0.38) if c.kind == "trench_spine" else Palette.TEAL.lerp(Palette.VIOLET, 0.25)
		if hit_t > 0.0 or float(c.latch_t) > 0.0:
			base_col = Palette.AMBER
		elif near_plane:
			base_col = base_col.lerp(Palette.AMBER, 0.3)

		var line_col := base_col.lerp(_deep_col, clampf(1.0 - fog, 0.0, 0.85))
		line_col.a = clampf(fog * 0.95, 0.03, 0.95)
		var core_col := Palette.AMBER.lerp(_deep_col, clampf((1.0 - fog) * 0.65, 0.0, 0.65))
		core_col.a = clampf(fog, 0.05, 1.0)

		if c.kind == "trench_spine":
			_draw_trench_spine(pos, phase, line_col, core_col)
		else:
			_draw_depth_lamprey(pos, phase, line_col, core_col)


## Constant-scale Trench Spine: axial vector spine with branching fractal ribs.
func _draw_trench_spine(pos: Vector2, phase: float, line_col: Color, core_col: Color) -> void:
	var tilt := sin(phase * 0.8) * 0.25
	var axis := Vector2.UP.rotated(tilt)
	var side := axis.orthogonal()
	draw_line(pos - axis * 20.0, pos + axis * 20.0, line_col, 1.35, true)
	for r_idx in range(-2, 3):
		var u := float(r_idx) * 7.5
		var span := 17.0 - absf(float(r_idx)) * 3.5
		var root := pos + axis * u
		var flex := sin(phase + float(r_idx) * 0.7) * 3.0
		for s: float in [-1.0, 1.0]:
			var tip: Vector2 = root + side * (s * span) - axis * (4.0 + flex)
			draw_line(root, tip, line_col, 1.1, true)
			var fork: Vector2 = tip - axis * 5.0 + side * (s * 4.5)
			draw_line(tip, fork, Color(line_col, line_col.a * 0.65), 0.95, true)
	# Always-amber fractal core.
	draw_circle(pos, 3.2, core_col)
	draw_line(pos + Vector2(-5.5, 0.0), pos + Vector2(5.5, 0.0), core_col, 1.0, true)
	draw_line(pos + Vector2(0.0, -5.5), pos + Vector2(0.0, 5.5), core_col, 1.0, true)


## Constant-scale Depth Lamprey: spiral-toothed ring mouth and undulating tail vectors.
func _draw_depth_lamprey(pos: Vector2, phase: float, line_col: Color, core_col: Color) -> void:
	var ring_r := 12.5
	var segs := 10
	var ring := PackedVector2Array()
	for i in segs + 1:
		var a := phase * 0.6 + TAU * float(i % segs) / float(segs)
		ring.append(pos + Vector2.RIGHT.rotated(a) * ring_r)
	draw_polyline(ring, line_col, 1.3, true)
	# Inward lamprey teeth radiating around the amber core.
	for i in 6:
		var a := -phase * 0.9 + TAU * float(i) / 6.0
		var dir := Vector2.RIGHT.rotated(a)
		draw_line(pos + dir * ring_r, pos + dir * 5.2, line_col, 1.1, true)
	# Trailing vector tendrils.
	for k in 3:
		var base_a := PI * 0.5 + (float(k) - 1.0) * 0.38
		var p1 := pos + Vector2.RIGHT.rotated(base_a) * 16.0 + Vector2(sin(phase + float(k)) * 4.0, 4.0)
		var p2 := pos + Vector2.RIGHT.rotated(base_a) * 28.0 + Vector2(cos(phase * 1.3 + float(k)) * 6.0, 8.0)
		draw_polyline(PackedVector2Array([pos + Vector2.RIGHT.rotated(base_a) * 8.0, p1, p2]), Color(line_col, line_col.a * 0.72), 1.0, true)
	draw_circle(pos, 3.4, core_col)
	draw_arc(pos, 5.6, phase, phase + PI * 1.4, 8, core_col, 1.0, true)
