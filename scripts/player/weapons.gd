extends Node2D
## Player light weapons (GDD §12):
##   - "dart": Dart Torpedo Tube (Kinetic/Explosive, ammo, homing, splash).
##   - "pulse_laser": Light Pulse Laser (Energy, Engine Charge, Desperation Curve).
##   - "sonic_emitter": Sonic Emitter (All Tiers, Engine Charge, AoE stun pulse).
## Press [V] or change Game.equipped_weapon to switch active bow weapon.

const COOLDOWN := 0.35
const SPEED := 950.0
const LIFE := 1.6
const DAMAGE := 8.0
const SPLASH_R := 52.0
const SPLASH_DMG := 4.0
const HOMING_R := 320.0

const LASER_COOLDOWN := 0.25
const LASER_RANGE := 680.0
const LASER_STEP := 20.0
const LASER_HIT_R := 26.0
const LASER_DAMAGE := 11.0
const LASER_CHARGE := 8.0
const BEAM_LIFE := 0.16

var sub: Node2D
var krill: Node2D
var enemy_nodes: Array[Node2D] = []
var npc_divers: Node2D

var _cd := 0.0
var _weapon_mode := "dart"
var _last_game_weapon := ""
var _switch_toast_t := 0.0
var _switch_label := ""
var darts: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var sonic_pulses: Array[Dictionary] = []

const SONIC_PULSE_LIFE := 0.38


func _active_enemies() -> Array[Node2D]:
	var list: Array[Node2D] = []
	if not enemy_nodes.is_empty():
		list.append_array(enemy_nodes)
	elif krill:
		list.append(krill)
	if npc_divers != null and is_instance_valid(npc_divers):
		list.append(npc_divers)
	return list


func _nearest_enemy(at: Vector2, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_dist
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr) or not mgr.has_method("nearest"):
			continue
		var cand: Dictionary = mgr.call("nearest", at, bd)
		if not cand.is_empty() and cand.has("pos"):
			var d := at.distance_to(cand.pos as Vector2)
			if d < bd:
				bd = d
				best = cand
	return best


func _damage_all_enemies(at: Vector2, radius: float, amount: float) -> void:
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr) or not mgr.has_method("damage_area"):
			continue
		mgr.call("damage_area", at, radius, amount)


func _stun_all_enemies(at: Vector2, radius: float, duration: float) -> int:
	var stunned := 0
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr) or not mgr.has_method("stun_area"):
			continue
		stunned += int(mgr.call("stun_area", at, radius, duration))
	return stunned


func _equipped_weapon() -> String:
	var gw: Variant = Game.get("equipped_weapon")
	if gw is String and gw != "":
		if gw != _last_game_weapon:
			_last_game_weapon = gw
			if gw != _weapon_mode:
				_weapon_mode = gw
				_show_switch_toast(gw)
	return _weapon_mode


func _show_switch_toast(mode: String) -> void:
	_switch_label = Game.weapon_label(mode).to_upper()
	_switch_toast_t = 1.4


func _unhandled_input(event: InputEvent) -> void:
	if Game.docked or not sub or bool(Game.get("descent_active")):
		return
	if event.is_action_pressed("toggle_weapon"):
		var nxt := Game.toggle_weapon() if Game.has_method("toggle_weapon") else ("pulse_laser" if _equipped_weapon() == "dart" else "dart")
		_weapon_mode = nxt
		_last_game_weapon = nxt
		_show_switch_toast(nxt)
		get_viewport().set_input_as_handled()


func _fit_damage_mult() -> float:
	if not sub:
		return 1.0
	var fit: Variant = sub.get("fitting")
	if fit != null and fit.get("weapon_damage_mult") != null:
		return float(fit.get("weapon_damage_mult"))
	var m: Variant = sub.get("weapon_damage_mult")
	return float(m) if (m is float or m is int) else 1.0


func _pilot_kin_mult() -> float:
	if sub:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.get("pilot_kin_mult") != null:
			return float(fit.get("pilot_kin_mult"))
	return 1.0


func _pilot_energy_mult() -> float:
	if sub:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.get("pilot_energy_mult") != null:
			return float(fit.get("pilot_energy_mult"))
	return 1.0


func _roll_crit() -> float:
	if sub and sub.has_method("roll_crit_mult"):
		return float(sub.call("roll_crit_mult"))
	return 1.0


func _fire_dart(dir: Vector2) -> void:
	if Game.darts <= 0:
		return
	_cd = COOLDOWN
	Game.darts -= 1
	Game.note("darts_fired")
	darts.append({
		"pos": sub.position + dir * 60.0,
		"vel": dir * SPEED + (sub.get("velocity") as Vector2) * 0.3,
		"life": LIFE,
	})
	_play_sfx("dart_fire", 0.06, -2.0)


func _fire_pulse_laser(dir: Vector2, fit_mult: float) -> void:
	if sub.has_method("consume_charge"):
		if not bool(sub.call("consume_charge", LASER_CHARGE)):
			return
	_cd = LASER_COOLDOWN
	var desp := 1.0
	if sub.has_method("desperation_mult"):
		desp = float(sub.call("desperation_mult"))
	var crit := _roll_crit()
	var dmg := LASER_DAMAGE * desp * fit_mult * _pilot_energy_mult() * crit
	var muzzle: Vector2 = sub.position + dir * 60.0
	var end_pos: Vector2 = muzzle + dir * LASER_RANGE
	var hit_kind := ""
	var steps := int(LASER_RANGE / LASER_STEP)
	for s in range(1, steps + 1):
		var p: Vector2 = muzzle + dir * (float(s) * LASER_STEP)
		if Depth.density_at(p) > Depth.reef_threshold:
			end_pos = p
			hit_kind = "reef"
			break
		var target := _nearest_enemy(p, LASER_HIT_R)
		if not target.is_empty():
			end_pos = target.pos as Vector2
			hit_kind = "enemy"
			_damage_all_enemies(end_pos, LASER_HIT_R, dmg)
			break
	beams.append({
		"from": muzzle,
		"to": end_pos,
		"t": 0.0,
		"desp": desp,
		"hit": hit_kind != "",
	})
	if hit_kind != "":
		bursts.append({"pos": end_pos, "t": 0.0, "color": Palette.FOAM, "radius": 24.0})
	Game.note("laser_shots_fired")
	_play_sfx("laser_pulse", 0.05, -2.0)


func _sonic_stats(fit_mult: float) -> Dictionary:
	if sub:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.has_method("sonic_stats"):
			return fit.call("sonic_stats") as Dictionary
	return {
		"active": false,
		"tier": 1,
		"radius": 230.0,
		"stun_s": 0.90,
		"cooldown_s": 1.02,
		"damage": 7.5 * fit_mult,
		"charge_cost": 11.0,
	}


func _fire_sonic_pulse(fit_mult: float) -> void:
	var st := _sonic_stats(fit_mult)
	var charge_cost := float(st.get("charge_cost", 11.0))
	if sub.has_method("consume_charge"):
		if not bool(sub.call("consume_charge", charge_cost)):
			return
	_cd = float(st.get("cooldown_s", 1.02))
	var desp := 1.0
	if sub.has_method("desperation_mult"):
		desp = float(sub.call("desperation_mult"))
	var radius := float(st.get("radius", 230.0))
	var stun_s := float(st.get("stun_s", 0.90)) * (1.0 + 0.25 * maxf(0.0, desp - 1.0))
	var crit := _roll_crit()
	var dmg := float(st.get("damage", 7.5)) * desp * _pilot_energy_mult() * crit
	_damage_all_enemies(sub.position, radius, dmg)
	_stun_all_enemies(sub.position, radius, stun_s)
	sonic_pulses.append({
		"pos": sub.position,
		"t": 0.0,
		"radius": radius,
		"desp": desp,
	})
	Game.note("sonic_pulses_fired")
	_play_sfx("sonic_pulse", 0.05, -1.5)


func _process(delta: float) -> void:
	if not sub or Game.docked or bool(Game.get("descent_active")):
		return
	var mode := _equipped_weapon()
	var fit_mult := _fit_damage_mult()
	_cd = maxf(0.0, _cd - delta)
	_switch_toast_t = maxf(0.0, _switch_toast_t - delta)

	if Input.is_action_pressed("fire") and _cd <= 0.0:
		var dir: Vector2 = sub.get("aim_dir")
		if mode == "pulse_laser":
			_fire_pulse_laser(dir, fit_mult)
		elif mode == "sonic_emitter":
			_fire_sonic_pulse(fit_mult)
		else:
			_fire_dart(dir)

	for i in range(darts.size() - 1, -1, -1):
		var d := darts[i]
		d.life -= delta
		var target := _nearest_enemy(d.pos, HOMING_R)
		if not target.is_empty():
			var want: Vector2 = (target.pos - d.pos).normalized() * SPEED
			d.vel = (d.vel as Vector2).lerp(want, 1.0 - exp(-4.0 * delta))
		var prev_pos: Vector2 = d.pos
		d.pos += d.vel * delta + Depth.flow_at(d.pos) * 35.0 * delta
		var hit := false
		var kin_mult := fit_mult * _pilot_kin_mult()
		if not target.is_empty() and d.pos.distance_to(target.pos) < 20.0:
			var crit := _roll_crit()
			target.hp -= DAMAGE * kin_mult * crit
			target.hit = 0.15
			hit = true
		else:
			var mid_pos := prev_pos.lerp(d.pos, 0.5)
			if Depth.density_at(mid_pos) > Depth.reef_threshold:
				d.pos = mid_pos
				hit = true   # detonates on the reef
			elif Depth.density_at(d.pos) > Depth.reef_threshold:
				hit = true   # detonates on the reef
		if hit or d.life <= 0.0:
			_damage_all_enemies(d.pos, SPLASH_R, SPLASH_DMG * kin_mult)
			bursts.append({"pos": d.pos, "t": 0.0, "color": Palette.AMBER, "radius": SPLASH_R})
			if hit:
				_play_sfx("dart_hit", 0.08, -2.0)
			darts.remove_at(i)

	for i in range(beams.size() - 1, -1, -1):
		beams[i].t += delta
		if float(beams[i].t) > BEAM_LIFE:
			beams.remove_at(i)

	for i in range(sonic_pulses.size() - 1, -1, -1):
		var sp := sonic_pulses[i]
		sp.t = float(sp.t) + delta
		sp.pos = (sp.pos as Vector2) + Depth.flow_at(sp.pos as Vector2) * 20.0 * delta
		if float(sp.t) > SONIC_PULSE_LIFE:
			sonic_pulses.remove_at(i)

	for i in range(bursts.size() - 1, -1, -1):
		var b := bursts[i]
		b.t += delta
		b.pos = (b.pos as Vector2) + Depth.flow_at(b.pos as Vector2) * 20.0 * delta
		if float(b.t) > 0.35:
			bursts.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var font := Palette.mono_font
	for b in beams:
		var k: float = clampf(float(b.t) / BEAM_LIFE, 0.0, 1.0)
		var alpha := 1.0 - k
		var desp_w := clampf((float(b.desp) - 1.0) * 2.5, 0.0, 2.5)
		draw_line(b.from, b.to, Color(Palette.TEAL, 0.45 * alpha), (5.0 + desp_w) * alpha, true)
		draw_line(b.from, b.to, Color(Palette.FOAM, 0.95 * alpha), (2.0 + desp_w * 0.4) * alpha, true)
		if b.hit:
			draw_circle(b.to, (7.0 + desp_w) * alpha, Color(Palette.FOAM, 0.65 * alpha))

	for d in darts:
		var v: Vector2 = d.vel
		draw_set_transform(d.pos, v.angle(), Vector2.ONE)
		draw_string(font, Vector2(-14, 6), "=>", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.AMBER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for sp in sonic_pulses:
		var k_s: float = clampf(float(sp.t) / SONIC_PULSE_LIFE, 0.0, 1.0)
		var a_s := 1.0 - k_s
		var max_r: float = float(sp.radius)
		var r_outer := max_r * (1.0 - pow(1.0 - k_s, 2.0))
		var r_inner := r_outer * 0.68
		var center: Vector2 = sp.pos
		draw_arc(center, r_outer, 0.0, TAU, 48, Color(Palette.FOAM, 0.85 * a_s), 2.4 * a_s + 0.6, true)
		draw_arc(center, r_inner, 0.0, TAU, 36, Color(Palette.TEAL, 0.65 * a_s), 1.6 * a_s + 0.4, true)
		for j in 12:
			var ang := TAU * float(j) / 12.0 + k_s * 0.6
			var gp := center + Vector2.RIGHT.rotated(ang) * r_outer
			draw_string(font, gp + Vector2(-5, 5), "~", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.TEAL, 0.9 * a_s))

	for b in bursts:
		var k: float = float(b.t) / 0.35
		var bcol: Color = b.get("color", Palette.AMBER)
		var brad: float = float(b.get("radius", SPLASH_R))
		var n := 8
		for j in n:
			var p: Vector2 = (b.pos as Vector2) + Vector2.RIGHT.rotated(TAU * j / n) * brad * k
			draw_string(font, p + Vector2(-5, 6), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(bcol, 1.0 - k))

	if _switch_toast_t > 0.0 and sub:
		var k_t := clampf(_switch_toast_t / 1.4, 0.0, 1.0)
		draw_string(font, sub.position + Vector2(-56, -54), "[V] %s" % _switch_label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Palette.TEAL, k_t))


func _play_sfx(id: String, pitch_jitter: float, vol_db: float) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.call("play_sfx", id, pitch_jitter, vol_db)
