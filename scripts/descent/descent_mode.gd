class_name DescentMode
extends Node2D
## Dive Trench / Great Trench 3D-in-depth Descent shoot-'em-up controller (GDD §4.6).
## Owns cross-section steering, Q/E speed control, depth-fog blended shelves,
## cryptid combat, sonar gap reveals, and Landing Basin lane selection.

signal descent_finished(target_tier: int, target_sublevel: int, lane: int, survivors: int, clean: bool)
signal descent_aborted

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")
const ShelvesScript := preload("res://scripts/descent/descent_shelves.gd")
const CRYPTIDS_PATH := "res://scripts/creatures/descent_cryptids.gd"

const TRENCH_RADIUS := 340.0
const OUTER_SHROUD_RADIUS := 2200.0
const SUB_MARGIN := 90.0
const LANE_HALF_WIDTH := TRENCH_RADIUS / 3.0
const STEER_SPEED := 460.0
const STEER_ACCEL := 1800.0
const PLUNGE_SPEED_MULT := 1.7
const BRAKE_SPEED_MULT := -0.35
const RETREAT_HOLD_S := 0.85
const BASE_DURATION_S := 38.0
const GREAT_DURATION_S := 98.0

const BOLT_COOLDOWN := 0.22
const BOLT_SPEED := 920.0
const BOLT_DAMAGE := 14.0
const BOLT_RADIUS := 44.0
const BOLT_LIFE := 0.65

const LASER_COOLDOWN := 0.25
const LASER_RANGE := 680.0
const LASER_STEP := 20.0
const LASER_RADIUS := 36.0
const LASER_DAMAGE := 14.0
const LASER_CHARGE := 8.0
const BEAM_LIFE := 0.16
const SONIC_PULSE_LIFE := 0.36

var active := false
var progress := 0.0
var lane := 1
var speed_ratio := 1.0
var clean := true
var is_great_trench := false
var warden_breached := false

var sub: Node2D
var camera: Camera2D
var shelves: ShelvesScript
var cryptids: Node2D:
	set(value):
		if _owned_cryptids and is_instance_valid(_owned_cryptids) and _owned_cryptids != value:
			_owned_cryptids.queue_free()
			_owned_cryptids = null
		cryptids = value

var _owned_cryptids: Node2D
var _origin := Vector2.ZERO
var _entry_pos := Vector2.ZERO
var _sub_local := Vector2.ZERO
var _sub_vel := Vector2.ZERO
var _from_tier := 1
var _from_sublevel := 1
var _target_tier := 1
var _target_sublevel := 2
var _duration_s := BASE_DURATION_S
var _from_biome: BiomeDefScript
var _to_biome: BiomeDefScript
var _blended_biome: BiomeDefScript

var _elapsed := 0.0
var _plunge_time := 0.0
var _retreat_hold := 0.0
var _prev_sub_z := 0
var _cryptid_drag := 0.0
var _cryptid_dmg_accum := 0.0
var _cryptid_dmg_cd := 0.0
var _impact_flash := 0.0
var _fire_cd := 0.0
var _bolts: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _sonic_pulses: Array[Dictionary] = []
var _snow: Array[Dictionary] = []
var _switch_toast_t := 0.0
var _switch_label := ""


func _ready() -> void:
	visible = false
	_ensure_children()


func _ensure_children() -> void:
	if shelves == null:
		shelves = ShelvesScript.new()
		shelves.name = "DescentShelves"
		add_child(shelves)
	if cryptids == null and ResourceLoader.exists(CRYPTIDS_PATH):
		var script := load(CRYPTIDS_PATH) as GDScript
		if script != null:
			var inst := script.new() as Node2D
			if inst != null:
				inst.name = "DescentCryptids"
				add_child(inst)
				_owned_cryptids = inst
				cryptids = inst


## Begin a Descent run from (from_tier, from_sublevel) through `portal`.
func start_descent(portal: Dictionary, from_tier: int, from_sublevel: int) -> void:
	_ensure_children()
	var kind := str(portal.get("kind", "dive"))
	_from_tier = maxi(1, from_tier)
	_from_sublevel = clampi(from_sublevel, 0, WorldLawsScript.sublevel_count(_from_tier) - 1)
	var n_sub: int = WorldLawsScript.sublevel_count(_from_tier)
	if kind == "great" or _from_sublevel + 1 >= n_sub:
		_target_tier = _from_tier + 1
		_target_sublevel = 0
		_duration_s = GREAT_DURATION_S
		is_great_trench = true
	else:
		_target_tier = _from_tier
		_target_sublevel = _from_sublevel + 1
		_duration_s = BASE_DURATION_S
		is_great_trench = false
	warden_breached = false

	_from_biome = BiomeDefScript.for_sublevel(_from_tier, _from_sublevel)
	_to_biome = BiomeDefScript.for_sublevel(_target_tier, _target_sublevel)
	_blended_biome = _from_biome

	var portal_pos: Variant = portal.get("pos", null)
	if portal_pos is Vector2:
		_origin = portal_pos as Vector2
	elif sub != null:
		_origin = sub.position
	else:
		_origin = Vector2.ZERO
	_entry_pos = _origin
	position = _origin
	_sub_local = Vector2.ZERO
	_sub_vel = Vector2.ZERO

	if sub != null:
		_prev_sub_z = sub.z_index
		sub.z_index = 2
		sub.position = _origin
		sub.set("velocity", Vector2.ZERO)
		if camera == null:
			for ch in sub.get_children():
				if ch is Camera2D:
					camera = ch as Camera2D
					break
	z_index = 1
	if camera != null:
		camera.position = Vector2.ZERO

	active = true
	progress = 0.0
	lane = 1
	speed_ratio = 1.0
	clean = true
	_elapsed = 0.0
	_plunge_time = 0.0
	_retreat_hold = 0.0
	_cryptid_drag = 0.0
	_cryptid_dmg_accum = 0.0
	_cryptid_dmg_cd = 0.0
	_impact_flash = 0.0
	_fire_cd = 0.0
	_switch_toast_t = 0.0
	_bolts.clear()
	_beams.clear()
	_bursts.clear()
	_sonic_pulses.clear()
	_init_snow()

	var seed_val := int(Game.disc_seed) ^ (_target_tier * 4099 + _target_sublevel * 131)
	shelves.reset(_from_tier, seed_val, TRENCH_RADIUS)
	if cryptids != null and cryptids.has_method("reset"):
		cryptids.call("reset")

	_set_game_descent_active(true)
	visible = true
	Audio.play_sfx("trench_dive", 0.02, 0.0)
	Audio.set_music_state("descent")
	queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	if Game.docked:
		_cleanup_inactive()
		return

	_elapsed += delta
	_impact_flash = maxf(0.0, _impact_flash - delta * 2.5)

	# 1. Cross-section steering within the 340 px trench shaft.
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var target_vel := move * STEER_SPEED
	var steer_rate := STEER_ACCEL if move != Vector2.ZERO else STEER_ACCEL * 0.45
	_sub_vel = _sub_vel.move_toward(target_vel, steer_rate * delta)
	_sub_local += _sub_vel * delta
	var max_r := TRENCH_RADIUS - SUB_MARGIN
	if _sub_local.length() > max_r:
		var n := _sub_local.normalized()
		_sub_local = n * max_r
		var outward := _sub_vel.dot(n)
		if outward > 0.0:
			_sub_vel -= n * outward

	if _sub_local.x < -LANE_HALF_WIDTH:
		lane = 0
	elif _sub_local.x > LANE_HALF_WIDTH:
		lane = 2
	else:
		lane = 1

	if sub != null:
		sub.position = _origin + _sub_local
		sub.set("velocity", _sub_vel)
		sub.set("thrust", clampf(_sub_vel.length() / STEER_SPEED, 0.0, 1.5))
	if camera != null:
		camera.position = -_sub_local

	# 2. Plunge (Q) / Brake & deliberate climb back out (E).
	var diving := Input.is_action_pressed("dive")
	var braking := Input.is_action_pressed("ascend")
	var target_spd := PLUNGE_SPEED_MULT if diving else (BRAKE_SPEED_MULT if braking else 1.0)
	speed_ratio = move_toward(speed_ratio, target_spd, 3.4 * delta)
	if diving:
		_plunge_time += delta

	_cryptid_drag = maxf(0.0, _cryptid_drag - delta * 1.4)
	var eff_speed := speed_ratio * (1.0 - _cryptid_drag) if speed_ratio > 0.0 else speed_ratio
	progress = clampf(progress + eff_speed * (delta / _duration_s), 0.0, 1.0)

	if braking and progress <= 0.0 and _elapsed > 0.35:
		_retreat_hold += delta
		if _retreat_hold >= RETREAT_HOLD_S:
			_abort_descent()
			return
	else:
		_retreat_hold = 0.0

	# 3. Biome crossfade across the trench length (GDD §4.7).
	_blended_biome = BiomeDefScript.lerp_biomes(_from_biome, _to_biome, progress)

	# 4. Sonar reveals the next two shelf gaps.
	if Input.is_action_just_pressed("sonar"):
		shelves.reveal_next_two()

	# 5. Shelves depth simulation & z ~ 0 ring collision.
	var shelf_res: Dictionary = shelves.step_shelves(delta, _sub_local, eff_speed, progress, _blended_biome)
	if bool(shelf_res.hit):
		clean = false
		progress = maxf(0.0, progress - float(shelf_res.knockback))
		_impact_flash = 1.0
		if sub != null and sub.has_method("take_damage"):
			sub.call("take_damage", float(shelf_res.damage), "shelf")

	# 6. Cryptids rising from the deep + Depth Warden on Great Trenches.
	if cryptids != null and cryptids.has_method("step_descent"):
		var bite := float(cryptids.call(
			"step_descent", delta, _sub_local, eff_speed, _from_tier,
			_blended_biome.fog_len, _blended_biome.deep_water
		))
		if bite > 0.0:
			clean = false
			_cryptid_drag = clampf(maxf(_cryptid_drag, 0.42), 0.0, 0.7)
			_cryptid_dmg_accum += bite
	if is_great_trench and cryptids != null and progress >= 0.78:
		if cryptids.has_method("warden_is_active") and not bool(cryptids.call("warden_is_active")):
			if cryptids.has_method("spawn_depth_warden"):
				cryptids.call("spawn_depth_warden", _from_tier)
		if cryptids.has_method("step_warden"):
			var w_dmg := float(cryptids.call("step_warden", delta, _sub_local))
			if w_dmg > 0.0:
				clean = false
				_cryptid_dmg_accum += w_dmg
		if cryptids.has_method("warden_is_blocking"):
			if bool(cryptids.call("warden_is_blocking")):
				progress = minf(progress, 0.94)
			elif bool(cryptids.call("warden_is_active")):
				warden_breached = true

	_cryptid_dmg_cd = maxf(0.0, _cryptid_dmg_cd - delta)
	if _cryptid_dmg_accum >= 2.0 or (_cryptid_dmg_accum > 0.0 and _cryptid_dmg_cd <= 0.0):
		if sub != null and sub.has_method("take_damage"):
			sub.call("take_damage", _cryptid_dmg_accum, "cryptid")
		_cryptid_dmg_accum = 0.0
		_cryptid_dmg_cd = 0.35

	# 7. Weapons & ambient depth-fog marine snow.
	_step_weapons(delta)
	_step_snow(delta, eff_speed)

	if progress >= 1.0:
		_finish_descent()
		return

	queue_redraw()


func _equipped_weapon() -> String:
	var gw: Variant = Game.get("equipped_weapon")
	if gw is String and gw in ["dart", "pulse_laser", "sonic_emitter"]:
		return gw
	return "dart"


func _fit_damage_mult() -> float:
	if sub == null:
		return 1.0
	var fit: Variant = sub.get("fitting")
	if fit != null and fit.get("weapon_damage_mult") != null:
		return float(fit.get("weapon_damage_mult"))
	var m: Variant = sub.get("weapon_damage_mult")
	return float(m) if (m is float or m is int) else 1.0


func _unhandled_input(event: InputEvent) -> void:
	if not active or Game.docked or sub == null:
		return
	if event.is_action_pressed("toggle_weapon"):
		var nxt := Game.toggle_weapon() if Game.has_method("toggle_weapon") else ("pulse_laser" if _equipped_weapon() == "dart" else "dart")
		_switch_label = Game.weapon_label(nxt).to_upper()
		_switch_toast_t = 1.4
		get_viewport().set_input_as_handled()


func _step_weapons(delta: float) -> void:
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_switch_toast_t = maxf(0.0, _switch_toast_t - delta)
	var mode := _equipped_weapon()
	var fit_mult := _fit_damage_mult()
	var desp := 1.0
	if sub != null and sub.has_method("desperation_mult"):
		desp = float(sub.call("desperation_mult"))

	if Input.is_action_pressed("fire") and _fire_cd <= 0.0:
		var dir := Vector2.RIGHT
		if sub != null and "aim_dir" in sub:
			var a: Variant = sub.get("aim_dir")
			if a is Vector2 and (a as Vector2).length_squared() > 0.01:
				dir = (a as Vector2).normalized()
		if mode == "pulse_laser":
			_fire_descent_laser(dir, desp * fit_mult, desp)
		elif mode == "sonic_emitter":
			_fire_descent_sonic(desp, fit_mult)
		else:
			_fire_cd = BOLT_COOLDOWN
			_bolts.append({
				"pos": _sub_local + dir * 48.0,
				"vel": dir * BOLT_SPEED,
				"life": BOLT_LIFE,
			})
			Audio.play_sfx("dart_fire", 0.06, -3.0)

	for i in range(_bolts.size() - 1, -1, -1):
		var b := _bolts[i]
		b.life = float(b.life) - delta
		var prev_pos: Vector2 = b.pos
		var pos: Vector2 = prev_pos + (b.vel as Vector2) * delta
		b.pos = pos
		var dmg := BOLT_DAMAGE * desp * fit_mult
		var hit_count := 0
		if cryptids != null and cryptids.has_method("damage_local"):
			hit_count = int(cryptids.call("damage_local", prev_pos.lerp(pos, 0.5), BOLT_RADIUS, dmg))
			if hit_count == 0:
				hit_count = int(cryptids.call("damage_local", pos, BOLT_RADIUS, dmg))
		if hit_count > 0 or pos.length() > TRENCH_RADIUS + 40.0 or float(b.life) <= 0.0:
			if hit_count > 0:
				_bursts.append({"pos": pos, "t": 0.0, "color": Palette.AMBER})
				Audio.play_sfx("dart_hit", 0.08, -2.0)
			_bolts.remove_at(i)

	for i in range(_beams.size() - 1, -1, -1):
		_beams[i].t = float(_beams[i].t) + delta
		if float(_beams[i].t) > BEAM_LIFE:
			_beams.remove_at(i)

	for i in range(_bursts.size() - 1, -1, -1):
		_bursts[i].t = float(_bursts[i].t) + delta
		if float(_bursts[i].t) > 0.3:
			_bursts.remove_at(i)

	for i in range(_sonic_pulses.size() - 1, -1, -1):
		_sonic_pulses[i].t = float(_sonic_pulses[i].t) + delta
		if float(_sonic_pulses[i].t) > SONIC_PULSE_LIFE:
			_sonic_pulses.remove_at(i)


func _fire_descent_laser(dir: Vector2, dmg_mult: float, desp: float) -> void:
	if sub != null and sub.has_method("consume_charge"):
		if not bool(sub.call("consume_charge", LASER_CHARGE)):
			return
	_fire_cd = LASER_COOLDOWN
	var dmg := LASER_DAMAGE * dmg_mult
	var muzzle := _sub_local + dir * 48.0
	var end_pos := muzzle + dir * LASER_RANGE
	var hit_kind := ""
	var steps := int(LASER_RANGE / LASER_STEP)
	for s in range(1, steps + 1):
		var p := muzzle + dir * (float(s) * LASER_STEP)
		if p.length() > TRENCH_RADIUS + 16.0:
			end_pos = p
			hit_kind = "wall"
			break
		if cryptids != null and cryptids.has_method("damage_local"):
			var hits := int(cryptids.call("damage_local", p, LASER_RADIUS, dmg))
			if hits > 0:
				end_pos = p
				hit_kind = "enemy"
				break
	_beams.append({
		"from": muzzle,
		"to": end_pos,
		"t": 0.0,
		"desp": desp,
		"hit": hit_kind != "",
	})
	if hit_kind != "":
		_bursts.append({"pos": end_pos, "t": 0.0, "color": Palette.FOAM})
	Game.note("laser_shots_fired")
	Audio.play_sfx("laser_pulse", 0.05, -2.0)


func _fire_descent_sonic(desp: float, fit_mult: float) -> void:
	var st := {"radius": 230.0, "stun_s": 0.90, "cooldown_s": 1.02, "damage": 7.5 * fit_mult, "charge_cost": 11.0}
	if sub != null:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.has_method("sonic_stats"):
			st = fit.call("sonic_stats") as Dictionary
	if sub != null and sub.has_method("consume_charge"):
		if not bool(sub.call("consume_charge", float(st.get("charge_cost", 11.0)))):
			return
	_fire_cd = float(st.get("cooldown_s", 1.02))
	var radius := float(st.get("radius", 230.0))
	var stun_s := float(st.get("stun_s", 0.90)) * (1.0 + 0.25 * maxf(0.0, desp - 1.0))
	var dmg := float(st.get("damage", 7.5)) * desp
	if cryptids != null:
		if cryptids.has_method("damage_local"):
			cryptids.call("damage_local", _sub_local, radius, dmg)
		if cryptids.has_method("stun_local"):
			cryptids.call("stun_local", _sub_local, radius, stun_s)
	_sonic_pulses.append({"pos": _sub_local, "t": 0.0, "radius": radius})
	Game.note("sonic_pulses_fired")
	Audio.play_sfx("sonic_pulse", 0.05, -1.5)


func _init_snow() -> void:
	_snow.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.disc_seed) ^ 0x91e10da5
	for _i in 32:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(24.0, TRENCH_RADIUS - 12.0)
		_snow.append({
			"pos": Vector2.RIGHT.rotated(ang) * rad,
			"z": rng.randf_range(-62.0, 22.0),
		})


func _step_snow(delta: float, eff_speed: float) -> void:
	var dz := ShelvesScript.BASE_Z_SPEED * eff_speed * delta
	for p in _snow:
		p.z = float(p.z) + dz
		if float(p.z) > 26.0:
			p.z = -62.0
		elif float(p.z) < -64.0:
			p.z = 24.0


func _finish_descent() -> void:
	var survivors := 0
	if cryptids != null and cryptids.has_method("pop_survivors"):
		survivors = int(cryptids.call("pop_survivors"))
	var out_tier := _target_tier
	var out_sub := _target_sublevel
	var out_lane := lane
	var out_clean := clean
	_cleanup_inactive()
	Audio.set_music_state("explore")
	descent_finished.emit(out_tier, out_sub, out_lane, survivors, out_clean)


func _abort_descent() -> void:
	if sub != null:
		sub.position = _entry_pos
		sub.set("velocity", Vector2.ZERO)
	_cleanup_inactive()
	Audio.play_sfx("up_current", 0.03, 0.0)
	Audio.set_music_state("explore")
	descent_aborted.emit()


func _cleanup_inactive() -> void:
	active = false
	visible = false
	z_index = 0
	if sub != null:
		sub.z_index = _prev_sub_z
	if camera != null:
		camera.position = Vector2.ZERO
	_retreat_hold = 0.0
	_switch_toast_t = 0.0
	_bolts.clear()
	_beams.clear()
	_bursts.clear()
	_sonic_pulses.clear()
	_set_game_descent_active(false)


func _set_game_descent_active(val: bool) -> void:
	if "descent_active" in Game:
		Game.set("descent_active", val)


func _draw() -> void:
	if not active:
		return
	var b: BiomeDefScript = _blended_biome if _blended_biome != null else Depth.biome
	var fog_len := maxf(1.0, b.fog_len)
	var font := Palette.mono_font

	# Opaque trench shroud sealing off the surrounding disc zone + shaft backdrop.
	var shroud_col := Color(b.deep_water, 0.96)
	var wall_segs := 64
	for seg_i in wall_segs:
		var a0 := TAU * float(seg_i) / float(wall_segs)
		var a1 := TAU * float(seg_i + 1) / float(wall_segs)
		var d0 := Vector2.RIGHT.rotated(a0)
		var d1 := Vector2.RIGHT.rotated(a1)
		draw_colored_polygon(PackedVector2Array([
			d0 * TRENCH_RADIUS,
			d1 * TRENCH_RADIUS,
			d1 * OUTER_SHROUD_RADIUS,
			d0 * OUTER_SHROUD_RADIUS,
		]), shroud_col)
	draw_circle(Vector2.ZERO, TRENCH_RADIUS, Color(b.deep_water, 0.68))
	draw_arc(Vector2.ZERO, TRENCH_RADIUS, 0.0, TAU, 64, Color(b.rim, 0.78), 3.0)
	draw_arc(Vector2.ZERO, TRENCH_RADIUS - SUB_MARGIN + 86.0, 0.0, TAU, 64, Color(b.rim, 0.16), 1.0)
	draw_arc(Vector2.ZERO, TRENCH_RADIUS * 0.55, 0.0, TAU, 48, Color(b.rim, 0.14), 1.0)

	# Three Landing Basin lane guides (0=left, 1=center, 2=right).
	var chord_y := sqrt(maxf(0.0, TRENCH_RADIUS * TRENCH_RADIUS - LANE_HALF_WIDTH * LANE_HALF_WIDTH))
	draw_line(Vector2(-LANE_HALF_WIDTH, -chord_y), Vector2(-LANE_HALF_WIDTH, chord_y), Color(b.rim, 0.24), 1.5)
	draw_line(Vector2(LANE_HALF_WIDTH, -chord_y), Vector2(LANE_HALF_WIDTH, chord_y), Color(b.rim, 0.24), 1.5)
	var lane_names := ["[L BASIN]", "[C BASIN]", "[R BASIN]"]
	var lane_xs := [-LANE_HALF_WIDTH * 1.9, 0.0, LANE_HALF_WIDTH * 1.9]
	for idx in 3:
		var col := Color(Palette.TEAL, 0.85) if idx == lane else Color(b.rim, 0.35)
		draw_string(font, Vector2(lane_xs[idx] - 42.0, TRENCH_RADIUS - 14.0), lane_names[idx],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)

	# Marine snow particles obeying the same depth-fog law (constant size).
	for p in _snow:
		var pz := float(p.z)
		var col := ShelvesScript.depth_fog_color(b.snow, pz, fog_len, b.deep_water)
		if col.a > 0.02:
			draw_string(font, (p.pos as Vector2) + Vector2(-3, 5), "·",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)

	# Descent shots, pulse beams & impact bursts.
	for beam in _beams:
		var k_b: float = clampf(float(beam.t) / BEAM_LIFE, 0.0, 1.0)
		var alpha := 1.0 - k_b
		var desp_w := clampf((float(beam.desp) - 1.0) * 2.5, 0.0, 2.5)
		draw_line(beam.from, beam.to, Color(Palette.TEAL, 0.45 * alpha), (5.0 + desp_w) * alpha, true)
		draw_line(beam.from, beam.to, Color(Palette.FOAM, 0.95 * alpha), (2.0 + desp_w * 0.4) * alpha, true)
		if beam.hit:
			draw_circle(beam.to, (7.0 + desp_w) * alpha, Color(Palette.FOAM, 0.65 * alpha))

	for bolt in _bolts:
		var v: Vector2 = bolt.vel
		draw_set_transform(bolt.pos, v.angle(), Vector2.ONE)
		draw_string(font, Vector2(-12, 6), "=>", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.AMBER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for sp in _sonic_pulses:
		var k_s := clampf(float(sp.t) / SONIC_PULSE_LIFE, 0.0, 1.0)
		var a_s := 1.0 - k_s
		var r_outer := float(sp.radius) * (1.0 - pow(1.0 - k_s, 2.0))
		draw_arc(sp.pos, r_outer, 0.0, TAU, 44, Color(Palette.FOAM, 0.85 * a_s), 2.2 * a_s + 0.5, true)
		draw_arc(sp.pos, r_outer * 0.68, 0.0, TAU, 32, Color(Palette.TEAL, 0.65 * a_s), 1.4 * a_s + 0.4, true)

	for burst in _bursts:
		var k := float(burst.t) / 0.3
		var bcol: Color = burst.get("color", Palette.AMBER)
		for j in 8:
			var bp: Vector2 = (burst.pos as Vector2) + Vector2.RIGHT.rotated(TAU * float(j) / 8.0) * 34.0 * k
			draw_string(font, bp + Vector2(-5, 6), "*",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(bcol, 1.0 - k))

	if _switch_toast_t > 0.0:
		var k_t := clampf(_switch_toast_t / 1.4, 0.0, 1.0)
		draw_string(font, _sub_local + Vector2(-56, -54), "[V] %s" % _switch_label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Palette.TEAL, k_t))

	# Impact vignette ring.
	if _impact_flash > 0.0:
		draw_arc(Vector2.ZERO, TRENCH_RADIUS - 4.0, 0.0, TAU, 64, Color(Palette.AMBER, _impact_flash * 0.7), 6.0)

	# Compact Descent telemetry strip at top of shaft.
	var pct := int(round(progress * 100.0))
	var tag := "CLEAN" if clean else "HIT"
	var wpn := Game.weapon_short_label(_equipped_weapon())
	var spd_str := "%.1fx" % speed_ratio
	var hud := "DESCENT %d%%  SPD:%s  WPN:%s  LANE:%s  [%s]  [Q]PLUNGE [E]BRAKE [V]WPN" % [
		pct, spd_str, wpn, ["LEFT", "CENTER", "RIGHT"][lane], tag
	]
	if is_great_trench and cryptids != null and cryptids.has_method("warden_is_active") and bool(cryptids.call("warden_is_active")):
		var br := int(cryptids.call("warden_broken_count")) if cryptids.has_method("warden_broken_count") else 0
		if br < 2:
			hud = "DEPTH WARDEN SEAL (%d/2 SEGMENTS BROKEN) — SHOOT AMBER RING TO BREACH!" % br
		else:
			hud = "BREACH OPEN (%d SEGMENTS) — PLUNGE [Q] INTO TIER %s!" % [br, WorldLawsScript.roman(_target_tier)]
	draw_string(font, Vector2(-340.0, -TRENCH_RADIUS - 16.0), hud,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AMBER if is_great_trench else Palette.FOAM)
	if _retreat_hold > 0.0:
		var rk := int(round(clampf(_retreat_hold / RETREAT_HOLD_S, 0.0, 1.0) * 100.0))
		draw_string(font, Vector2(-130.0, -TRENCH_RADIUS + 26.0), "CLIMBING OUT... %d%%" % rk,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AMBER)
