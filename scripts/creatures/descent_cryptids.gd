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
var warden: Dictionary = {}
var _warden_tier := 1
var _survivors := 0
var _spawn_t := 1.25
var _fog_len := 18.0
var _deep_col := Palette.NAVY_DEEP
var _last_sub_local := Vector2.ZERO
var _pair_uid := 1


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func reset() -> void:
	cryptids.clear()
	warden.clear()
	_survivors = 0
	_spawn_t = 1.25
	queue_redraw()


func pop_survivors() -> int:
	var s := _survivors
	_survivors = 0
	return s


func spawn_cryptid(kind: String, pos: Vector2, z_depth: float, tier: int = 1) -> Dictionary:
	var normalized := kind
	if normalized == "mirror_mites":
		var pid := _pair_uid
		_pair_uid += 1
		var offset_x := 46.0 if absf(pos.x) < 24.0 else 0.0
		var pos_a := Vector2(pos.x - offset_x, pos.y)
		var pos_b := Vector2(-pos.x, pos.y) if offset_x == 0.0 else Vector2(pos.x + offset_x, pos.y)
		var c1 := _spawn_single_cryptid("mirror_mite", pos_a, z_depth, tier, pid, 1.0, false)
		_spawn_single_cryptid("mirror_mite", pos_b, z_depth, tier, pid, -1.0, false)
		return c1
	return _spawn_single_cryptid(normalized, pos, z_depth, tier, 0, 1.0, false)


func _spawn_single_cryptid(kind: String, pos: Vector2, z_depth: float, tier: int, pair_id: int, chirality: float, split_done: bool) -> Dictionary:
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	var normalized := kind
	if normalized not in ["depth_lamprey", "trench_spine", "recursor_fry", "recursor_fry_mini", "fold_ray", "lacuna_eel", "mirror_mite", "null_moth"]:
		normalized = "trench_spine"
	var hp := 18.0 * hp_mult
	var z_spd := 17.5 * SPEED_SCALE
	var dmg := 8.0
	var hit_r := 24.0
	var core_r := 24.0
	var bite_r := 42.0
	match normalized:
		"depth_lamprey":
			hp = 12.0 * hp_mult
			z_spd = 24.0 * SPEED_SCALE
			dmg = 11.0
			hit_r = 20.0
			core_r = 20.0
			bite_r = 38.0
		"recursor_fry":
			hp = 14.0 * hp_mult
			z_spd = 19.5 * SPEED_SCALE
			dmg = 7.0
			hit_r = 22.0
			core_r = 22.0
			bite_r = 34.0
		"recursor_fry_mini":
			hp = 7.5 * hp_mult
			z_spd = 22.5 * SPEED_SCALE
			dmg = 4.5
			hit_r = 14.0
			core_r = 14.0
			bite_r = 26.0
		"fold_ray":
			hp = 22.0 * hp_mult
			z_spd = 14.0 * SPEED_SCALE
			dmg = 12.0
			hit_r = 68.0
			core_r = 24.0
			bite_r = 62.0
		"lacuna_eel":
			hp = 18.0 * hp_mult
			z_spd = 18.0 * SPEED_SCALE
			dmg = 12.0
			hit_r = 22.0
			core_r = 22.0
			bite_r = 38.0
		"mirror_mite":
			hp = 15.0 * hp_mult
			z_spd = 18.5 * SPEED_SCALE
			dmg = 10.0
			hit_r = 19.0
			core_r = 19.0
			bite_r = 34.0
		"null_moth":
			hp = 25.0 * hp_mult
			z_spd = 16.5 * SPEED_SCALE
			dmg = 15.0
			hit_r = 24.0
			core_r = 22.0
			bite_r = 40.0
	var wall_ang := pos.angle() if pos.length_squared() > 1.0 else randf() * TAU
	var c := {
		"kind": normalized,
		"pos": pos,
		"anchor_x": pos.x,
		"z": z_depth,
		"z_speed": z_spd,
		"hp": hp,
		"tier": tier,
		"base_dmg": dmg,
		"hit_r": hit_r,
		"core_r": core_r,
		"bite_r": bite_r,
		"split_done": (normalized == "recursor_fry_mini") or split_done,
		"phase": randf() * TAU,
		"spin": randf_range(-2.4, 2.4),
		"hit": 0.0,
		"stun_t": 0.0,
		"bit": false,
		"latch_t": 0.0,
		"state": "spiral" if normalized == "lacuna_eel" else "rise",
		"state_t": 0.0,
		"wall_ang": wall_ang,
		"chirp_t": 0.0,
		"lunge_dir": Vector2.ZERO,
		"pair_id": pair_id,
		"chirality": chirality,
		"partner_dead_t": -1.0,
		"sonar_outline_t": 0.0,
	}
	cryptids.append(c)
	return c


## Outline Null Moths & Lacuna Eels when a sonar ping fires during Descent (GDD §16.3).
func reveal_sonar(duration: float = 3.5) -> int:
	var revealed := 0
	for c in cryptids:
		c["sonar_outline_t"] = maxf(float(c.get("sonar_outline_t", 0.0)), duration)
		if str(c.get("kind", "")) == "lacuna_eel" and str(c.get("state", "")) == "chirp":
			c["stun_t"] = maxf(float(c.get("stun_t", 0.0)), 0.45)
		revealed += 1
	return revealed


## Spawn the Depth Warden miniboss blocking a Great Trench vanishing point (GDD §16.3).
func spawn_depth_warden(tier: int = 1) -> void:
	_warden_tier = maxi(1, tier)
	var hp_mult := WorldLawsScript.enemy_hp_mult(_warden_tier)
	var segs: Array[Dictionary] = []
	for i in 8:
		var seg_hp := 26.0 * hp_mult
		segs.append({
			"ang": TAU * float(i) / 8.0,
			"hp": seg_hp,
			"max_hp": seg_hp,
			"broken": false,
			"hit": 0.0,
			"stun_t": 0.0,
		})
	warden = {
		"active": true,
		"ring_r": 118.0,
		"rot": 0.0,
		"rot_speed": 0.65,
		"pulse_cd": 1.35,
		"breached": false,
		"segments": segs,
		"pulses": [],
	}
	queue_redraw()


func warden_is_active() -> bool:
	return bool(warden.get("active", false))


func warden_broken_count() -> int:
	if not warden_is_active():
		return 0
	var broken := 0
	for s in (warden.get("segments", []) as Array):
		if bool((s as Dictionary).get("broken", false)):
			broken += 1
	return broken


func warden_is_blocking() -> bool:
	return warden_is_active() and warden_broken_count() < 2


func _warden_seg_pos(seg: Dictionary) -> Vector2:
	var ang := float(warden.get("rot", 0.0)) + float(seg.get("ang", 0.0))
	return Vector2.RIGHT.rotated(ang) * float(warden.get("ring_r", 118.0))


func step_warden(delta: float, sub_local: Vector2) -> float:
	if not warden_is_active():
		return 0.0
	var dmg_out := 0.0
	var dmg_mult := WorldLawsScript.enemy_damage_mult(_warden_tier)
	var segs: Array = warden.get("segments", [])
	var max_stun := 0.0
	for s in segs:
		var sd := s as Dictionary
		sd.hit = maxf(0.0, float(sd.get("hit", 0.0)) - delta)
		var st := float(sd.get("stun_t", 0.0))
		if st > 0.0:
			sd.stun_t = maxf(0.0, st - delta)
			max_stun = maxf(max_stun, st)
	var rot_mult := 0.25 if max_stun > 0.0 else 1.0
	warden.rot = float(warden.rot) + float(warden.rot_speed) * rot_mult * delta

	var broken := warden_broken_count()
	if broken >= 2 and not bool(warden.get("breached", false)):
		warden.breached = true
		Game.add_xp(200 * _warden_tier, "warden_breach")

	warden.pulse_cd = float(warden.pulse_cd) - delta
	if float(warden.pulse_cd) <= 0.0 and not bool(warden.get("breached", false)) and max_stun <= 0.0:
		warden.pulse_cd = 1.65
		var pulses: Array = warden.pulses
		for s in segs:
			var sd := s as Dictionary
			if bool(sd.broken):
				continue
			var p_pos := _warden_seg_pos(sd)
			var to_sub := (sub_local - p_pos)
			if to_sub.length_squared() < 1.0:
				to_sub = Vector2.DOWN
			if randf() < 0.45:
				pulses.append({"pos": p_pos, "vel": to_sub.normalized() * 210.0, "life": 2.4})

	var pulses_arr: Array = warden.pulses
	for i in range(pulses_arr.size() - 1, -1, -1):
		var bp: Dictionary = pulses_arr[i]
		bp.life = float(bp.life) - delta
		bp.pos = (bp.pos as Vector2) + (bp.vel as Vector2) * delta
		if (bp.pos as Vector2).distance_to(sub_local) <= 22.0:
			dmg_out += 11.0 * dmg_mult
			pulses_arr.remove_at(i)
		elif float(bp.life) <= 0.0 or (bp.pos as Vector2).length() > 360.0:
			pulses_arr.remove_at(i)

	if sub_local.distance_to(Vector2.ZERO) <= float(warden.ring_r) and not bool(warden.get("breached", false)):
		for s in segs:
			var sd := s as Dictionary
			if not bool(sd.broken) and _warden_seg_pos(sd).distance_to(sub_local) <= 32.0:
				dmg_out += 14.0 * dmg_mult * delta

	return dmg_out


func step_descent(delta: float, sub_local: Vector2, dive_speed: float, tier: int, fog_len: float, deep_col: Color) -> float:
	_fog_len = maxf(fog_len, MIN_FOG_LEN)
	_deep_col = deep_col
	_last_sub_local = sub_local
	var penalty := 0.0

	if Input.is_action_just_pressed("sonar"):
		reveal_sonar(3.5)

	var cap := mini(MAX_LOCAL_CAP, maxi(3, int(round(float(WorldLawsScript.enemy_count_cap(tier)) * SPAWN_RATE_SCALE))))
	var budget_rate := (WorldLawsScript.spawn_budget_per_min(tier) / 60.0) * clampf(absf(dive_speed), 0.5, 2.2) * SPAWN_RATE_SCALE
	_spawn_t -= delta * maxf(0.27, budget_rate)
	if _spawn_t <= 0.0:
		_spawn_t = randf_range(1.25, 2.35)
		if cryptids.size() < cap:
			var pool := ["trench_spine", "recursor_fry", "fold_ray", "depth_lamprey"]
			if tier >= 2:
				pool.append("lacuna_eel")
			if tier >= 3:
				pool.append("mirror_mites")
			if tier >= 4:
				pool.append("null_moth")
			var kind: String = pool[randi() % pool.size()]
			var spawn_pos := sub_local + Vector2(randf_range(-220.0, 220.0), randf_range(-130.0, 130.0))
			if kind == "lacuna_eel":
				spawn_pos = Vector2.RIGHT.rotated(randf() * TAU) * 245.0
			var spawn_z := -randf_range(46.0, 64.0)
			spawn_cryptid(kind, spawn_pos, spawn_z, tier)

	var dmg_mult := WorldLawsScript.enemy_damage_mult(tier)
	for i in range(cryptids.size() - 1, -1, -1):
		var c: Dictionary = cryptids[i]
		if float(c.hp) <= 0.0:
			Game.note("krill_killed")
			Game.add_xp(14 * maxi(1, int(c.get("tier", tier))), "kill_cryptid")
			_maybe_split_recursor(c)
			_notify_mirror_mite_death(c)
			Audio.play_sfx("krill_pop", 0.08, -3.0)
			cryptids.remove_at(i)
			continue

		c.hit = maxf(0.0, float(c.hit) - delta)
		c["sonar_outline_t"] = maxf(0.0, float(c.get("sonar_outline_t", 0.0)) - delta)
		c["chirp_t"] = maxf(0.0, float(c.get("chirp_t", 0.0)) - delta)

		# Mirror Mite 1 s chiral split countdown when partner died.
		if str(c.kind) == "mirror_mite" and float(c.get("partner_dead_t", -1.0)) >= 0.0:
			c["partner_dead_t"] = float(c["partner_dead_t"]) - delta
			if float(c["partner_dead_t"]) <= 0.0 and not bool(c.get("split_done", false)):
				c["partner_dead_t"] = -1.0
				_split_mirror_mite(c)

		var stun_t := float(c.get("stun_t", 0.0))
		if stun_t > 0.0:
			c["stun_t"] = maxf(0.0, stun_t - delta)
			c.latch_t = 0.0
			c.z = float(c.z) + 6.0 * maxf(0.0, dive_speed) * delta
			if float(c.z) > 26.0:
				_survivors += 1
				cryptids.remove_at(i)
			continue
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
			elif c.kind == "fold_ray":
				var anchor := float(c.get("anchor_x", 0.0))
				var sweep_x := clampf(anchor + cos(float(c.phase) * 0.65) * 125.0, -250.0, 250.0)
				var cur_p := c.pos as Vector2
				cur_p.x = move_toward(cur_p.x, sweep_x, 150.0 * SPEED_SCALE * delta)
				cur_p.y = move_toward(cur_p.y, sub_local.y, 48.0 * SPEED_SCALE * delta)
				c.pos = cur_p
			elif c.kind == "recursor_fry" or c.kind == "recursor_fry_mini":
				var dart := Vector2(sin(float(c.phase) * 1.4), cos(float(c.phase) * 1.1)) * (56.0 * SPEED_SCALE)
				var ch_spd := 98.0 if c.kind == "recursor_fry_mini" else 76.0
				c.pos = (c.pos as Vector2) + (dir * (ch_spd * SPEED_SCALE) + dart) * delta
			elif c.kind == "lacuna_eel":
				_step_lacuna_eel(c, delta, sub_local)
			elif c.kind == "mirror_mite":
				var weave_m := Vector2(cos(float(c.phase) * 1.3), sin(float(c.phase) * 1.3)) * (48.0 * SPEED_SCALE * float(c.get("chirality", 1.0)))
				c.pos = (c.pos as Vector2) + (dir * (82.0 * SPEED_SCALE) + weave_m) * delta
			elif c.kind == "null_moth":
				var flutter := dir.orthogonal() * sin(float(c.phase) * 2.1) * (70.0 * SPEED_SCALE)
				c.pos = (c.pos as Vector2) + (dir * (86.0 * SPEED_SCALE) + flutter) * delta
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


func _step_lacuna_eel(c: Dictionary, delta: float, sub_local: Vector2) -> void:
	var st := str(c.get("state", "spiral"))
	match st:
		"spiral":
			c["wall_ang"] = float(c.get("wall_ang", 0.0)) + 2.1 * delta
			var wall_pos := Vector2.RIGHT.rotated(float(c["wall_ang"])) * 245.0
			c.pos = (c.pos as Vector2).lerp(wall_pos, 1.0 - exp(-6.0 * delta))
			if float(c.z) >= -30.0:
				c["state"] = "chirp"
				c["state_t"] = 0.65
				c["chirp_t"] = 0.65
				var ldir := (sub_local - (c.pos as Vector2))
				c["lunge_dir"] = ldir.normalized() if ldir.length_squared() > 1.0 else Vector2.LEFT
				Audio.play_sfx("sonar_ping", 0.05, 4.0)
		"chirp":
			c["state_t"] = float(c.get("state_t", 0.0)) - delta
			if float(c["state_t"]) <= 0.0:
				c["state"] = "lunge"
				c["state_t"] = 0.85
		"lunge":
			c["state_t"] = float(c.get("state_t", 0.0)) - delta
			var ldir: Vector2 = c.get("lunge_dir", Vector2.LEFT)
			c.pos = (c.pos as Vector2) + ldir * (410.0 * SPEED_SCALE) * delta
			if float(c["state_t"]) <= 0.0:
				c["state"] = "recover"
				c["state_t"] = 1.0
		"recover":
			c["state_t"] = float(c.get("state_t", 0.0)) - delta
			var ldir2: Vector2 = c.get("lunge_dir", Vector2.LEFT)
			c.pos = (c.pos as Vector2) + ldir2 * (75.0 * SPEED_SCALE) * delta


func _notify_mirror_mite_death(dead: Dictionary) -> void:
	if str(dead.get("kind", "")) != "mirror_mite":
		return
	var pid := int(dead.get("pair_id", 0))
	if pid == 0:
		return
	for other in cryptids:
		if other == dead or float(other.get("hp", 0.0)) <= 0.0:
			continue
		if str(other.get("kind", "")) == "mirror_mite" and int(other.get("pair_id", 0)) == pid:
			if not bool(other.get("split_done", false)) and float(other.get("partner_dead_t", -1.0)) < 0.0:
				other["partner_dead_t"] = 1.0


func _split_mirror_mite(c: Dictionary) -> void:
	c["split_done"] = true
	c["pair_id"] = 0
	var p := c.pos as Vector2
	var z_val := float(c.get("z", -10.0))
	var t := int(c.get("tier", 3))
	_spawn_single_cryptid("mirror_mite", p + Vector2(28.0, 14.0), z_val - 2.0, t, 0, -float(c.get("chirality", 1.0)), true)


func _maybe_split_recursor(c: Dictionary) -> void:
	if str(c.get("kind", "")) != "recursor_fry" or bool(c.get("split_done", false)):
		return
	if float(c.get("stun_t", 0.0)) > 0.0:
		return
	c["split_done"] = true
	var p := c.pos as Vector2
	var z_val := float(c.get("z", -12.0))
	var t := int(c.get("tier", 1))
	for dx: float in [-22.0, 22.0]:
		spawn_cryptid("recursor_fry_mini", p + Vector2(dx, randf_range(-10.0, 10.0)), z_val - 4.0, t)


## Damage any visible cryptid near `pos`; returns total cryptids/warden segments hit.
func damage_local(pos: Vector2, radius: float, amount: float) -> int:
	var hits := 0
	for i in range(cryptids.size() - 1, -1, -1):
		var c: Dictionary = cryptids[i]
		if float(c.hp) <= 0.0:
			continue
		var z_val := float(c.z)
		if z_val < -72.0 or z_val > 18.0:
			continue
		var dist := pos.distance_to(c.pos as Vector2)
		if dist <= radius + float(c.hit_r):
			var eff_dmg := amount
			if str(c.kind) == "fold_ray" and dist > radius + float(c.get("core_r", 24.0)):
				eff_dmg *= 0.18   # outer ray wing deflects; aim for amber core
			c.hp = float(c.hp) - eff_dmg
			c.hit = 0.18
			hits += 1
			if float(c.hp) <= 0.0:
				Game.note("krill_killed")
				Game.add_xp(14 * maxi(1, int(c.get("tier", 1))), "kill_cryptid")
				_maybe_split_recursor(c)
				_notify_mirror_mite_death(c)
				Audio.play_sfx("krill_pop", 0.08, -3.0)
				cryptids.remove_at(i)
	if warden_is_active():
		for s in (warden.get("segments", []) as Array):
			var sd := s as Dictionary
			if bool(sd.broken):
				continue
			if pos.distance_to(_warden_seg_pos(sd)) <= radius + 24.0:
				sd.hp = float(sd.hp) - amount
				sd.hit = 0.18
				hits += 1
				if float(sd.hp) <= 0.0:
					sd.broken = true
					Game.add_xp(40 * _warden_tier, "warden_segment")
					Audio.play_sfx("krill_pop", 0.06, -1.5)
	return hits


## Stun visible cryptids & warden segments near `pos` and shake off latched lampreys; returns count stunned.
func stun_local(pos: Vector2, radius: float, duration: float) -> int:
	if duration <= 0.0:
		return 0
	var count := 0
	for c in cryptids:
		if float(c.hp) <= 0.0:
			continue
		var z_val := float(c.z)
		if z_val < -72.0 or z_val > 18.0:
			continue
		if pos.distance_to(c.pos as Vector2) <= radius + float(c.hit_r):
			c["stun_t"] = maxf(float(c.get("stun_t", 0.0)), duration)
			c.latch_t = 0.0
			c.hit = maxf(float(c.hit), 0.16)
			count += 1
	if warden_is_active():
		for s in (warden.get("segments", []) as Array):
			var sd := s as Dictionary
			if not bool(sd.broken) and pos.distance_to(_warden_seg_pos(sd)) <= radius + 24.0:
				sd.stun_t = maxf(float(sd.get("stun_t", 0.0)), duration)
				sd.hit = maxf(float(sd.hit), 0.16)
				count += 1
	return count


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
		elif c.kind == "recursor_fry" or c.kind == "recursor_fry_mini":
			_draw_recursor_fry(pos, phase, c.kind == "recursor_fry_mini", line_col, core_col)
		elif c.kind == "fold_ray":
			_draw_fold_ray(pos, phase, line_col, core_col)
		elif c.kind == "lacuna_eel":
			_draw_lacuna_eel(c, pos, phase, line_col, core_col)
		elif c.kind == "mirror_mite":
			_draw_mirror_mite(c, pos, phase, line_col, core_col)
		elif c.kind == "null_moth":
			_draw_null_moth(c, pos, phase, z_val, line_col, core_col)
		else:
			_draw_depth_lamprey(pos, phase, line_col, core_col)
		if float(c.get("stun_t", 0.0)) > 0.0:
			draw_arc(pos, float(c.hit_r) + 6.0, Depth.time * 4.0, Depth.time * 4.0 + PI, 8, Color(Palette.FOAM, line_col.a), 1.4, true)
	if warden_is_active():
		_draw_depth_warden()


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


## Constant-scale Recursor Fry: nested recursive vector chevron that splits once on death.
func _draw_recursor_fry(pos: Vector2, phase: float, mini: bool, line_col: Color, core_col: Color) -> void:
	var r := 9.0 if mini else 16.0
	var wob := sin(phase * 1.6) * 0.25
	var pts := PackedVector2Array([
		pos + Vector2(0.0, -r).rotated(wob),
		pos + Vector2(r * 0.85, r * 0.65).rotated(wob),
		pos + Vector2(0.0, r * 0.25).rotated(wob),
		pos + Vector2(-r * 0.85, r * 0.65).rotated(wob),
		pos + Vector2(0.0, -r).rotated(wob),
	])
	draw_polyline(pts, line_col, 1.25, true)
	if not mini:
		var inner := PackedVector2Array([
			pos + Vector2(0.0, -r * 0.5).rotated(wob),
			pos + Vector2(r * 0.4, r * 0.3).rotated(wob),
			pos + Vector2(-r * 0.4, r * 0.3).rotated(wob),
			pos + Vector2(0.0, -r * 0.5).rotated(wob),
		])
		draw_polyline(inner, Color(line_col, line_col.a * 0.7), 1.0, true)
	draw_circle(pos, 2.4 if mini else 3.4, core_col)


## Constant-scale Fold Ray: sweeping armored wings shielding an exposed amber core.
func _draw_fold_ray(pos: Vector2, phase: float, line_col: Color, core_col: Color) -> void:
	var flap := sin(phase * 1.2) * 10.0
	var wing := 64.0
	var poly := PackedVector2Array([
		pos + Vector2(-wing, -8.0 + flap),
		pos + Vector2(-24.0, -18.0),
		pos + Vector2(0.0, -10.0),
		pos + Vector2(24.0, -18.0),
		pos + Vector2(wing, -8.0 + flap),
		pos + Vector2(28.0, 12.0),
		pos + Vector2(0.0, 22.0),
		pos + Vector2(-28.0, 12.0),
		pos + Vector2(-wing, -8.0 + flap),
	])
	draw_polyline(poly, line_col, 1.5, true)
	draw_line(pos + Vector2(-wing * 0.65, flap * 0.6), pos + Vector2(wing * 0.65, flap * 0.6), Color(line_col, line_col.a * 0.55), 1.0, true)
	draw_circle(pos, 5.2, core_col)
	draw_arc(pos, 18.0, 0.0, TAU, 16, Color(core_col, core_col.a * 0.6), 1.1, true)


## Depth Warden Miniboss: 8-segment rotating ring sealing the Great Trench vanishing point.
func _draw_depth_warden() -> void:
	var segs: Array = warden.get("segments", [])
	var r := float(warden.get("ring_r", 118.0))
	var rot := float(warden.get("rot", 0.0))
	var breached := bool(warden.get("breached", false))
	draw_arc(Vector2.ZERO, r * 0.45, 0.0, TAU, 24, Color(Palette.TEAL if breached else Palette.AMBER, 0.35), 1.4, true)
	var n := segs.size()
	for i in n:
		var sd := segs[i] as Dictionary
		var a0 := rot + float(sd.ang) - (TAU / float(n)) * 0.40
		var a1 := rot + float(sd.ang) + (TAU / float(n)) * 0.40
		if bool(sd.broken):
			draw_arc(Vector2.ZERO, r, a0, a1, 6, Color(Palette.TEAL, 0.35), 1.2, true)
			continue
		var c := Palette.AMBER if float(sd.hit) > 0.0 else Palette.FOAM
		draw_arc(Vector2.ZERO, r, a0, a1, 8, c, 3.0, true)
		var mid_p := _warden_seg_pos(sd)
		draw_circle(mid_p, 4.2, Palette.AMBER)
		if float(sd.get("stun_t", 0.0)) > 0.0:
			draw_arc(mid_p, 16.0, 0.0, TAU, 12, Color(Palette.FOAM, 0.85), 1.3, true)
	for bp in (warden.get("pulses", []) as Array):
		var bpos := (bp as Dictionary).pos as Vector2
		draw_circle(bpos, 4.5, Palette.AMBER)
		draw_arc(bpos, 8.0, 0.0, TAU, 10, Color(Palette.FOAM, 0.7), 1.1, true)


## Tier II Lacuna Eel: wall-spiraling segmented eel with sonar-chirp telegraph ring.
func _draw_lacuna_eel(c: Dictionary, pos: Vector2, phase: float, line_col: Color, core_col: Color) -> void:
	var heading := float(c.get("wall_ang", 0.0)) + PI * 0.5
	if str(c.get("state", "")) == "lunge" or str(c.get("state", "")) == "chirp":
		var ld: Vector2 = c.get("lunge_dir", Vector2.RIGHT)
		if ld.length_squared() > 0.01:
			heading = ld.angle()
	var fwd := Vector2.RIGHT.rotated(heading)
	var side := fwd.orthogonal()
	var spine := PackedVector2Array()
	for k in 6:
		var back := pos - fwd * float(k * 7) + side * sin(phase * 1.4 + float(k) * 0.9) * 5.0
		spine.append(back)
	draw_polyline(spine, line_col, 1.4, true)
	if float(c.get("chirp_t", 0.0)) > 0.0:
		var r := 18.0 + (1.0 - float(c["chirp_t"]) / 0.65) * 28.0
		draw_arc(pos, r, -0.7, 0.7, 10, Color(Palette.AMBER, line_col.a), 1.4, true)
		draw_arc(pos, r, PI - 0.7, PI + 0.7, 10, Color(Palette.AMBER, line_col.a), 1.4, true)
	draw_circle(pos, 3.6, core_col)


## Tier III Mirror Mite: chiral pair diamond-chevron; warns with split ring when partner falls.
func _draw_mirror_mite(c: Dictionary, pos: Vector2, phase: float, line_col: Color, core_col: Color) -> void:
	var chi := float(c.get("chirality", 1.0))
	var tilt := sin(phase) * 0.2 * chi
	var pts := PackedVector2Array([
		pos + Vector2(0.0, -14.0).rotated(tilt),
		pos + Vector2(14.0 * chi, 2.0).rotated(tilt),
		pos + Vector2(4.0 * chi, 14.0).rotated(tilt),
		pos + Vector2(-8.0 * chi, 4.0).rotated(tilt),
		pos + Vector2(0.0, -14.0).rotated(tilt),
	])
	draw_polyline(pts, line_col, 1.35, true)
	var pdead := float(c.get("partner_dead_t", -1.0))
	if pdead >= 0.0:
		draw_arc(pos, 22.0, 0.0, TAU * clampf(pdead, 0.0, 1.0), 14, Color(Palette.AMBER, 0.9), 1.6, true)
	draw_circle(pos, 3.2, core_col)


## Tier IV Null Moth: shrouded in depth fog until lamp-lit or sonar-outlined.
func _draw_null_moth(c: Dictionary, pos: Vector2, phase: float, z_val: float, line_col: Color, core_col: Color) -> void:
	var dist := pos.distance_to(_last_sub_local)
	var lamp_r := 145.0
	var fitted: Variant = Game.get("fitted_modules")
	if fitted is Array:
		var fa := fitted as Array
		if "deep_echo" in fa or "fog_lamp" in fa or "sonar_array" in fa:
			lamp_r = 240.0
	var lamp_lit := (dist <= lamp_r and absf(z_val) <= 22.0)
	var sonar_lit := float(c.get("sonar_outline_t", 0.0)) > 0.0
	var hit_lit := float(c.get("hit", 0.0)) > 0.0
	var vis := 1.0 if (lamp_lit or hit_lit) else (0.72 if sonar_lit else 0.04)
	var wing_col := Color(Palette.TEAL if sonar_lit and not lamp_lit else line_col, line_col.a * vis)
	var c_col := Color(core_col, core_col.a * vis)
	var flap := cos(phase * 1.8) * 5.0
	var wings := PackedVector2Array([
		pos + Vector2(0.0, -14.0),
		pos + Vector2(22.0, -6.0 + flap),
		pos + Vector2(14.0, 14.0),
		pos + Vector2(0.0, 6.0),
		pos + Vector2(-14.0, 14.0),
		pos + Vector2(-22.0, -6.0 + flap),
		pos + Vector2(0.0, -14.0),
	])
	draw_polyline(wings, wing_col, 1.35, true)
	if sonar_lit and not lamp_lit:
		draw_arc(pos, 26.0, 0.0, TAU, 16, Color(Palette.FOAM, 0.78), 1.2, true)
	draw_circle(pos, 3.4, c_col)
