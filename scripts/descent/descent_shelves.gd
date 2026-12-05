class_name DescentShelves
extends Node2D

const BiomeDefScript := preload("res://scripts/world/biome_def.gd")
## Reef shelf rings for Descent mode (GDD §4.6).
## Shelves spawn far below (z < 0), rise toward the player plane (z = 0),
## and fade rapidly once passed (z > 0). Visuals follow the strict depth-fog
## law without ever changing on-screen scale.

const TRENCH_RADIUS := 340.0
const OUTER_WALL_PAD := 75.0
const SPAWN_Z := -66.0
const DESPAWN_Z := 32.0
const Z_SPACING := 42.0
const BASE_Z_SPEED := 16.5
const COLLISION_Z := 12.0
const IMPACT_DAMAGE := 18.0
const IMPACT_KNOCKBACK := 0.045
const RING_SEGMENTS := 32
const REVEAL_DURATION := 4.2

signal shelf_impact(damage: float)

var shelves: Array[Dictionary] = []

var _trench_radius := TRENCH_RADIUS
var _tier := 1
var _next_id := 0
var _rng := RandomNumberGenerator.new()
var _last_gap_pos := Vector2.ZERO
var _fog_len := 18.0
var _deep_water := Palette.NAVY_DEEP
var _reef_shadow := Palette.VIOLET_DEEP
var _reef := Palette.VIOLET
var _rim := Palette.TEAL
var _highlight := Palette.FOAM


## Reset shelf stream for a new Descent run.
func reset(tier: int = 1, seed_val: int = 1337, trench_radius: float = TRENCH_RADIUS) -> void:
	shelves.clear()
	_tier = maxi(1, tier)
	_trench_radius = maxf(200.0, trench_radius)
	_next_id = 0
	_last_gap_pos = Vector2.ZERO
	_rng.seed = seed_val ^ 0x6c8e9cf5
	# Spawn an initial shelf below the player so depth motion reads immediately.
	_spawn_shelf(-52.0)
	queue_redraw()


## Advance shelf depths, spawn upcoming rings, and evaluate z ~ 0 collisions.
## Returns {damage: float, knockback: float, hit: bool}.
func step_shelves(delta: float, sub_local: Vector2, speed_ratio: float, progress: float, biome: BiomeDefScript) -> Dictionary:
	if biome != null:
		_fog_len = maxf(1.0, biome.fog_len)
		_deep_water = biome.deep_water
		_reef_shadow = biome.reef_shadow
		_reef = biome.reef
		_rim = biome.rim
		_highlight = biome.highlight

	var dz := BASE_Z_SPEED * speed_ratio * delta
	var total_dmg := 0.0
	var total_kb := 0.0
	var any_hit := false

	for i in range(shelves.size() - 1, -1, -1):
		var s := shelves[i]
		s.z = float(s.z) + dz
		if float(s.reveal_t) > 0.0:
			s.reveal_t = maxf(0.0, float(s.reveal_t) - delta)
		if float(s.hit_flash) > 0.0:
			s.hit_flash = maxf(0.0, float(s.hit_flash) - delta * 2.8)

		var z_val := float(s.z)
		if absf(z_val) < COLLISION_Z and not bool(s.hit):
			var gap_pos: Vector2 = s.gap_pos
			var gap_r := float(s.gap_r)
			if sub_local.distance_to(gap_pos) > gap_r + 10.0:
				s.hit = true
				s.hit_flash = 1.0
				total_dmg += IMPACT_DAMAGE
				total_kb += IMPACT_KNOCKBACK
				any_hit = true
				shelf_impact.emit(IMPACT_DAMAGE)

		if z_val > DESPAWN_Z or (speed_ratio < 0.0 and z_val < SPAWN_Z - 18.0):
			shelves.remove_at(i)

	if speed_ratio >= 0.0 and progress < 0.88:
		var min_z := 999.0
		for s in shelves:
			min_z = minf(min_z, float(s.z))
		if shelves.is_empty() or min_z > SPAWN_Z + Z_SPACING:
			_spawn_shelf(SPAWN_Z)

	queue_redraw()
	return {"damage": total_dmg, "knockback": total_kb, "hit": any_hit}


## Highlight the gaps of the next two upcoming shelves (called on sonar ping).
func reveal_next_two() -> int:
	var upcoming: Array[Dictionary] = []
	for s in shelves:
		if float(s.z) <= COLLISION_Z:
			upcoming.append(s)
	upcoming.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.z) > float(b.z)
	)
	var count := mini(2, upcoming.size())
	for i in count:
		upcoming[i].reveal_t = REVEAL_DURATION
	queue_redraw()
	return count


## Strict depth-fog opacity law (GDD §4.6): longer fog below, rapid fade once passed.
static func depth_fog_alpha(z: float, fog_len: float) -> float:
	var fl := maxf(1.0, fog_len) * (0.4 if z > 0.0 else 1.0)
	return clampf(exp(-absf(z) / fl), 0.0, 1.0)


## Strict depth-fog color lerp toward biome deep_water.
static func depth_fog_color(base_col: Color, z: float, fog_len: float, deep_water: Color) -> Color:
	var a := depth_fog_alpha(z, fog_len)
	var c := deep_water.lerp(base_col, a)
	c.a = base_col.a * a
	return c


func _spawn_shelf(at_z: float) -> void:
	_next_id += 1
	var gap_r := clampf(178.0 - float(_tier - 1) * 6.0 + _rng.randf_range(-10.0, 10.0), 138.0, 192.0)
	var max_offset := maxf(30.0, _trench_radius - gap_r - 24.0)
	var step := Vector2.RIGHT.rotated(_rng.randf_range(0.0, TAU)) * _rng.randf_range(60.0, 165.0)
	var gap_pos := _last_gap_pos + step
	if gap_pos.length() > max_offset:
		gap_pos = gap_pos.normalized() * max_offset
	_last_gap_pos = gap_pos
	shelves.append({
		"id": _next_id,
		"z": at_z,
		"gap_pos": gap_pos,
		"gap_r": gap_r,
		"hit": false,
		"hit_flash": 0.0,
		"reveal_t": 0.0,
		"seed": _rng.randi(),
	})


func _draw() -> void:
	if shelves.is_empty():
		return
	var ordered := shelves.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.z) < float(b.z)
	)
	var r_out := _trench_radius + OUTER_WALL_PAD
	var font := Palette.mono_font

	for s in ordered:
		var z_val := float(s.z)
		var fog_a := depth_fog_alpha(z_val, _fog_len)
		var reveal_t := float(s.reveal_t)
		var hit_flash := float(s.hit_flash)
		if fog_a < 0.015 and reveal_t <= 0.0 and hit_flash <= 0.0:
			continue

		var gap_pos: Vector2 = s.gap_pos
		var gap_r := float(s.gap_r)

		if fog_a >= 0.015:
			var fill_col := depth_fog_color(_reef_shadow, z_val, _fog_len, _deep_water)
			fill_col.a *= 0.78
			var mid_col := depth_fog_color(_reef, z_val, _fog_len, _deep_water)
			mid_col.a *= 0.85
			var rim_col := depth_fog_color(_rim, z_val, _fog_len, _deep_water)
			var hi_col := depth_fog_color(_highlight, z_val, _fog_len, _deep_water)

			var prev_in := Vector2.ZERO
			var prev_out := Vector2.ZERO
			var prev_mid := Vector2.ZERO
			for i in RING_SEGMENTS + 1:
				var a := TAU * float(i) / float(RING_SEGMENTS)
				var dir := Vector2.RIGHT.rotated(a)
				var b_dot := gap_pos.dot(dir)
				var c_val := gap_pos.length_squared() - r_out * r_out
				var t_out := -b_dot + sqrt(maxf(0.0, b_dot * b_dot - c_val))
				var jagged := 1.0 + 0.08 * sin(a * 5.0 + float(int(s.seed) & 255))
				var t_mid := lerpf(gap_r, t_out, clampf(0.45 * jagged, 0.2, 0.8))
				var p_in := gap_pos + dir * gap_r
				var p_mid := gap_pos + dir * t_mid
				var p_out := gap_pos + dir * t_out
				if i > 0:
					draw_polygon(PackedVector2Array([prev_in, prev_mid, p_mid, p_in]), PackedColorArray([mid_col, mid_col, mid_col, mid_col]))
					draw_polygon(PackedVector2Array([prev_mid, prev_out, p_out, p_mid]), PackedColorArray([fill_col, fill_col, fill_col, fill_col]))
					if i % 4 == 0:
						draw_line(p_in, p_out, Color(rim_col, rim_col.a * 0.4), 1.5)
				prev_in = p_in
				prev_mid = p_mid
				prev_out = p_out

			var rim_width := 3.0 if absf(z_val) < COLLISION_Z else 2.0
			draw_arc(gap_pos, gap_r, 0.0, TAU, 36, rim_col, rim_width)
			if absf(z_val) < COLLISION_Z:
				draw_arc(gap_pos, gap_r + 4.0, 0.0, TAU, 36, Color(hi_col, hi_col.a * 0.65), 1.5)

		if reveal_t > 0.0:
			var ra := clampf(reveal_t / 0.85, 0.0, 1.0)
			var vis_a := maxf(fog_a, 0.82 * ra)
			var sonar_col := Palette.TEAL.lerp(Palette.FOAM, 0.4)
			sonar_col.a = vis_a
			for seg in 12:
				var a0 := TAU * float(seg) / 12.0 + 0.06
				var a1 := TAU * float(seg + 1) / 12.0 - 0.06
				draw_arc(gap_pos, gap_r + 7.0, a0, a1, 4, sonar_col, 2.2)
			draw_string(font, gap_pos + Vector2(-18, 6), "(  )", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, sonar_col)

		if hit_flash > 0.0:
			var flash_col := Color(Palette.AMBER, hit_flash * 0.9)
			draw_arc(gap_pos, gap_r, 0.0, TAU, 36, flash_col, 5.0)
			draw_arc(Vector2.ZERO, _trench_radius, 0.0, TAU, 48, flash_col, 4.0)
