extends "res://scripts/creatures/enemy_base.gd"
## Tier III–IV Minibosses Manager (GDD §16.1–16.2):
## Spawns #15 Weierstrass Hammerhead, #16 Peano Hydra, and #17 Collatz Cuttlefish.

const SPECIES: Array[String] = [
	"weierstrass_hammerhead",
	"peano_hydra",
	"collatz_cuttlefish",
]

const HAMMER_DASH_SPEED := 520.0
const HAMMER_LOCK_SPEED := 90.0
const HYDRA_STUMP_REGROW_S := 3.0
const HYDRA_MAX_HEADS := 6
const COLLATZ_STEP_S := 2.6

var _cycle_idx := 0


func enemy_id() -> String:
	return "tier3_4_miniboss"


func enemy_id_for_entity(e: Dictionary) -> String:
	return str(e.get("species", "weierstrass_hammerhead"))


func is_miniboss() -> bool:
	return true


func base_hp() -> float:
	return 160.0


func base_damage() -> float:
	return 21.0


func min_tier() -> int:
	return 3


func max_local_cap() -> int:
	return 3


func ambient_interval() -> float:
	return 38.0


func spawn_dist_range() -> Vector2:
	return Vector2(920.0, 1400.0)


func hit_radius() -> float:
	return 36.0


func spawn_near(center: Vector2, n: int) -> void:
	var t := active_tier()
	var cap := count_cap(t)
	var dist_range := spawn_dist_range()
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.3
	for _i in n:
		if enemies.size() >= cap:
			return
		var pos := _pick_open_spawn(center, dist_range, station_safe_r)
		var sid: String = SPECIES[_cycle_idx % SPECIES.size()]
		_cycle_idx += 1
		enemies.append(_make_entity_for_species(pos, t, sid))


func spawn_species(species_id: String, pos: Vector2, tier: int = -1) -> Dictionary:
	var t := active_tier() if tier < 1 else tier
	var sid := species_id if species_id in SPECIES else SPECIES[0]
	var e := _make_entity_for_species(pos, t, sid)
	enemies.append(e)
	return e


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var sid: String = "weierstrass_hammerhead" if tier < 4 else SPECIES[_cycle_idx % SPECIES.size()]
	_cycle_idx += 1
	return _make_entity_for_species(pos, tier, sid)


func _make_entity_for_species(pos: Vector2, tier: int, sid: String) -> Dictionary:
	var e := super._make_entity(pos, tier)
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	e["species"] = sid
	e["is_miniboss"] = true
	e["heading"] = (sub.position - pos).angle() if sub else randf() * TAU
	match sid:
		"weierstrass_hammerhead":
			e["hp"] = 150.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 34.0
			e["state"] = "prowl"
			e["state_t"] = 1.4
			e["twitch_t"] = 0.0
			e["anchored_t"] = 0.0
			e["anchor_dir"] = Vector2.RIGHT.rotated(float(e["heading"]))
			e["dash_dir"] = Vector2.RIGHT.rotated(float(e["heading"]))
		"peano_hydra":
			e["hp"] = 185.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 40.0
			e["state"] = "combat"
			e["cauterized_count"] = 0
			e["heads"] = _make_hydra_heads(hp_mult)
		"collatz_cuttlefish":
			e["hp"] = 165.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 34.0
			var starts := [6, 7, 10, 11]
			var n0: int = starts[randi() % starts.size()]
			e["collatz_n"] = n0
			e["collatz_t"] = COLLATZ_STEP_S
			e["size_scale"] = 1.0
			_apply_collatz_state(e)
	return e


func _make_hydra_heads(hp_mult: float) -> Array[Dictionary]:
	var heads: Array[Dictionary] = []
	for k in 3:
		var ang := -0.7 + float(k) * 0.7
		var elem := "ionic" if (k % 2 == 0) else "thermal"
		var hhp := 32.0 * hp_mult
		heads.append({
			"angle": ang,
			"hp": hhp,
			"max_hp": hhp,
			"element": elem,
			"state": "alive",
			"regrow_t": 0.0,
			"cd": randf_range(0.6, 1.5),
			"hit": 0.0,
		})
	return heads


func _hydra_head_pos(e: Dictionary, h: Dictionary) -> Vector2:
	var heading := float(e.get("heading", 0.0))
	var ang := heading + float(h.get("angle", 0.0))
	return (e.pos as Vector2) + Vector2.RIGHT.rotated(ang) * 44.0


func _apply_collatz_state(e: Dictionary) -> void:
	var n := maxi(1, int(e.get("collatz_n", 7)))
	if n == 1:
		e["collatz_mode"] = "vulnerable"
		e["size_scale"] = 0.85
		e["hit_radius"] = 28.0
		e["stealthed"] = false
	elif n % 2 == 1:
		e["collatz_mode"] = "odd"
		e["size_scale"] = 1.65
		e["hit_radius"] = 48.0
		e["stealthed"] = false
	else:
		e["collatz_mode"] = "even"
		e["size_scale"] = 0.72
		e["hit_radius"] = 24.0
		e["stealthed"] = true


func step_collatz(e: Dictionary) -> int:
	if str(e.get("species", "")) != "collatz_cuttlefish":
		return 0
	var n := maxi(1, int(e.get("collatz_n", 7)))
	if n == 1:
		var restarts := [7, 10, 11]
		n = restarts[randi() % restarts.size()]
	elif n % 2 == 1:
		n = 3 * n + 1
	else:
		n = n / 2
	e["collatz_n"] = n
	_apply_collatz_state(e)
	return n


## Lock a Weierstrass Hammerhead into a straight line (Anchor Hook / harpoon window).
func anchor_lock(at: Vector2, radius: float, duration: float = 3.5) -> int:
	var locked := 0
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		if str(e.get("species", "")) != "weierstrass_hammerhead":
			continue
		if at.distance_to(e.pos) <= radius + float(e.get("hit_radius", 34.0)):
			e["anchored_t"] = maxf(float(e.get("anchored_t", 0.0)), duration)
			e["state"] = "anchored"
			var dir := Vector2.RIGHT.rotated(float(e.get("heading", 0.0)))
			if sub != null:
				var from_sub := (e.pos as Vector2) - sub.position
				if from_sub.length_squared() > 1.0:
					dir = from_sub.normalized()
			e["anchor_dir"] = dir
			e["hit"] = 0.2
			locked += 1
	return locked


func stun_area(at: Vector2, radius: float, duration: float) -> int:
	var count := super.stun_area(at, radius, duration)
	anchor_lock(at, radius, maxf(duration, 2.5))
	return count


func cauterize_stump(e: Dictionary, head_idx: int) -> bool:
	var heads: Array = e.get("heads", [])
	if head_idx < 0 or head_idx >= heads.size():
		return false
	var h := heads[head_idx] as Dictionary
	if str(h.get("state", "")) != "stump":
		return false
	h["state"] = "cauterized"
	h["regrow_t"] = 0.0
	h["hit"] = 0.25
	e["cauterized_count"] = int(e.get("cauterized_count", 0)) + 1
	return true


func damage_area_typed(at: Vector2, radius: float, amount: float, dmg_type: String = "") -> int:
	var kills := 0
	var resolved := _infer_damage_type(radius, dmg_type)
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var sid := str(e.get("species", ""))
		if sid == "weierstrass_hammerhead" and resolved in ["anchor", "harpoon"]:
			if at.distance_to(e.pos) <= radius + float(e.get("hit_radius", 34.0)):
				e["anchored_t"] = maxf(float(e.get("anchored_t", 0.0)), 3.5)
				e["state"] = "anchored"
		if sid == "peano_hydra":
			var h_hit := _damage_hydra(e, at, radius, amount, resolved)
			if h_hit and float(e.hp) <= 0.0:
				kills += 1
			continue
		var eff_r := radius + float(e.get("hit_radius", hit_radius()))
		if at.distance_to(e.pos) <= eff_r:
			var eff_dmg := _effective_damage(e, amount, resolved, at)
			e.hp -= eff_dmg
			e.hit = 0.18
			_on_damaged(e, eff_dmg)
			if e.hp <= 0.0:
				kills += 1
	return kills


func _damage_hydra(e: Dictionary, at: Vector2, radius: float, amount: float, dmg_type: String) -> bool:
	var hit_any := false
	var heads: Array = e.get("heads", [])
	var can_sear := (dmg_type in ["thermal", "aoe"]) or amount >= 25.0
	for idx in heads.size():
		var h := heads[idx] as Dictionary
		var hpos := _hydra_head_pos(e, h)
		if at.distance_to(hpos) > radius + 12.0:
			continue
		hit_any = true
		if str(h.get("state", "")) == "stump":
			if can_sear:
				cauterize_stump(e, idx)
				e.hit = 0.18
		elif str(h.get("state", "")) == "alive":
			var hdmg := amount * (0.60 if dmg_type == "ionic" else (1.35 if dmg_type == "thermal" else 1.0))
			h["hp"] = float(h["hp"]) - hdmg
			h["hit"] = 0.18
			if float(h["hp"]) <= 0.0:
				h["state"] = "stump"
				h["regrow_t"] = HYDRA_STUMP_REGROW_S
				e.hp -= hdmg * 0.35

	var core_r := radius + float(e.get("hit_radius", 40.0))
	if at.distance_to(e.pos) <= core_r:
		hit_any = true
		var caut := int(e.get("cauterized_count", 0))
		var core_mult := 1.50 if caut >= 3 else 0.25
		if dmg_type == "ionic":
			core_mult *= 0.55
		elif dmg_type == "thermal" and caut >= 3:
			core_mult *= 1.35
		var aff: Array = e.get("affixes", [])
		if "Shell-Plated" in aff:
			core_mult *= 0.75
		var bdmg := amount * core_mult
		e.hp -= bdmg
		e.hit = 0.18
		_on_damaged(e, bdmg)
	return hit_any


func _effective_damage(e: Dictionary, amount: float, dmg_type: String, hit_pos: Vector2) -> float:
	var eff := super._effective_damage(e, amount, dmg_type, hit_pos)
	var sid := str(e.get("species", ""))
	match sid:
		"weierstrass_hammerhead":
			var anchored := float(e.get("anchored_t", 0.0)) > 0.0
			var mid_dash := str(e.get("state", "")) == "dash"
			if anchored:
				eff *= 1.60
			elif mid_dash:
				eff *= 1.05
			else:
				eff *= 0.45
			if dmg_type == "thermal":
				eff *= 0.60
			elif dmg_type in ["kinetic", "anchor", "harpoon"]:
				eff *= 1.30
		"collatz_cuttlefish":
			var mode := str(e.get("collatz_mode", "odd"))
			if mode == "vulnerable":
				eff *= 2.0
			elif mode == "odd":
				if dmg_type in ["kinetic", "thermal"]:
					eff *= 0.45
				elif dmg_type in ["ionic", "resonance"]:
					eff *= 1.50
			else:
				if dmg_type in ["ionic", "resonance"]:
					eff *= 0.45
				elif dmg_type in ["kinetic", "thermal"]:
					eff *= 1.50
	return eff


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	var sid := str(e.get("species", "weierstrass_hammerhead"))
	match sid:
		"weierstrass_hammerhead":
			return _step_hammerhead(e, delta, tier)
		"peano_hydra":
			return _step_hydra(e, delta, tier)
		"collatz_cuttlefish":
			return _step_cuttlefish(e, delta, tier)
	return true


func _step_hammerhead(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 4.5
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)

	var anch_t := float(e.get("anchored_t", 0.0))
	if anch_t > 0.0:
		e["anchored_t"] = maxf(0.0, anch_t - delta)
		e["state"] = "anchored"
		var adir: Vector2 = e.get("anchor_dir", dir)
		e["heading"] = adir.angle()
		e["vel"] = adir * HAMMER_LOCK_SPEED
		e["pos"] = _advect_move(e.pos, e.vel, delta, true)
		if float(e["anchored_t"]) <= 0.0:
			e["state"] = "prowl"
			e["state_t"] = 1.2
		return true

	e["state_t"] = float(e.state_t) - delta
	if str(e.state) == "prowl":
		# Nowhere-differentiable Weierstrass twitching path.
		e["twitch_t"] = float(e.get("twitch_t", 0.0)) - delta
		if float(e["twitch_t"]) <= 0.0:
			e["twitch_t"] = 0.14
			var t_val := Depth.time * 5.0 + float(e.phase)
			var w_sum := 0.0
			for k in 4:
				w_sum += pow(0.55, float(k)) * cos(pow(3.0, float(k)) * t_val)
			var jagged_ang := dir.angle() + w_sum * 1.15
			e["heading"] = jagged_ang
			e["vel"] = Vector2.RIGHT.rotated(jagged_ang) * 285.0
		e["pos"] = _advect_move(e.pos, e.vel, delta, true)
		if float(e.state_t) <= 0.0 and dist < 440.0:
			e["state"] = "dash"
			e["state_t"] = 0.72
			e["dash_dir"] = dir
			e["heading"] = dir.angle()
	elif str(e.state) == "dash":
		var ddir: Vector2 = e.get("dash_dir", dir)
		# Jagged discontinuous micro-kinks during dash unless anchored.
		var kink := sin(Depth.time * 38.0) * 0.28
		e["vel"] = ddir.rotated(kink) * HAMMER_DASH_SPEED
		e["heading"] = (e["vel"] as Vector2).angle()
		e["pos"] = _advect_move(e.pos, e.vel, delta, true)
		if dist < 46.0 and float(e.cd) <= 0.0:
			e["cd"] = 0.85
			_damage_sub(scaled_damage(tier) * 1.15)
		if float(e.state_t) <= 0.0:
			e["state"] = "prowl"
			e["state_t"] = 1.5
	return true


func _step_hydra(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 2.2
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	e["heading"] = rotate_toward(float(e.get("heading", 0.0)), dir.angle(), 1.8 * delta)
	var want := dir * 110.0 if dist > 230.0 else dir.orthogonal() * 85.0
	e["vel"] = (e.vel as Vector2).lerp(want, 1.0 - exp(-2.5 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	var heads: Array = e.get("heads", [])
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	var regrow_queue: Array[Dictionary] = []
	for h in heads:
		var hd := h as Dictionary
		hd["hit"] = maxf(0.0, float(hd.get("hit", 0.0)) - delta)
		if str(hd.get("state", "")) == "stump":
			hd["regrow_t"] = float(hd.get("regrow_t", 0.0)) - delta
			if float(hd["regrow_t"]) <= 0.0:
				# Stump regrows into 2 heads unless cauterized within 3 s!
				hd["state"] = "alive"
				hd["hp"] = 30.0 * hp_mult
				hd["max_hp"] = hd["hp"]
				if heads.size() + regrow_queue.size() < HYDRA_MAX_HEADS:
					regrow_queue.append({
						"angle": float(hd.get("angle", 0.0)) + randf_range(-0.35, 0.35),
						"hp": 30.0 * hp_mult,
						"max_hp": 30.0 * hp_mult,
						"element": "thermal" if str(hd.get("element", "ionic")) == "ionic" else "ionic",
						"state": "alive",
						"regrow_t": 0.0,
						"cd": 0.9,
						"hit": 0.0,
					})
		elif str(hd.get("state", "")) == "alive":
			hd["cd"] = float(hd.get("cd", 1.0)) - delta
			if float(hd["cd"]) <= 0.0 and dist < 640.0:
				hd["cd"] = 2.1
				var hpos := _hydra_head_pos(e, hd)
				var aim := (sub.position - hpos).normalized()
				var elem := str(hd.get("element", "ionic"))
				var bcol := Palette.TEAL if elem == "ionic" else Palette.AMBER
				_spawn_projectile(hpos, aim * 330.0, scaled_damage(tier) * 0.65, 2.2, 8.0, "chevron", bcol)
	for nh in regrow_queue:
		heads.append(nh)
	if dist < 48.0 and float(e.cd) <= 0.0:
		e["cd"] = 1.0
		_damage_sub(scaled_damage(tier))
	return true


func _step_cuttlefish(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 3.0
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	e["collatz_t"] = float(e.get("collatz_t", COLLATZ_STEP_S)) - delta
	if float(e["collatz_t"]) <= 0.0:
		e["collatz_t"] = COLLATZ_STEP_S
		step_collatz(e)

	var mode := str(e.get("collatz_mode", "odd"))
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	e["heading"] = rotate_toward(float(e.get("heading", 0.0)), dir.angle(), 3.2 * delta)

	var spd := 270.0 if mode == "odd" else (140.0 if mode == "even" else 75.0)
	var desired := dir * spd if mode == "odd" else ((-dir * spd * 0.6 + dir.orthogonal() * spd * 0.8) if dist < 290.0 else dir * spd * 0.6)
	e["vel"] = (e.vel as Vector2).lerp(desired, 1.0 - exp(-3.5 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	if float(e.cd) <= 0.0 and dist < 620.0:
		if mode == "odd":
			e["cd"] = 1.25
			for off: float in [-0.22, 0.0, 0.22]:
				_spawn_projectile(e.pos, dir.rotated(off) * 340.0, scaled_damage(tier) * 0.75, 2.0, 8.0, "pulse_sq", Palette.AMBER)
		elif mode == "even":
			e["cd"] = 2.1
			_spawn_projectile(e.pos, dir * 390.0, scaled_damage(tier) * 0.65, 2.2, 7.0, "chevron", Palette.TEAL)

	var hit_r := float(e.get("hit_radius", 34.0))
	if dist < hit_r + SUB_HIT_RADIUS and float(e.cd) <= 0.0:
		e["cd"] = 0.9
		_damage_sub(scaled_damage(tier) * (1.3 if mode == "odd" else 0.75))
	return true


func _draw_entity(e: Dictionary) -> void:
	var sid := str(e.get("species", "weierstrass_hammerhead"))
	match sid:
		"weierstrass_hammerhead":
			_draw_hammerhead(e)
		"peano_hydra":
			_draw_hydra(e)
		"collatz_cuttlefish":
			_draw_cuttlefish(e)


func _draw_hammerhead(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var ang := float(e.get("heading", 0.0))
	var fwd := Vector2.RIGHT.rotated(ang)
	var side := fwd.orthogonal()
	var anchored := float(e.get("anchored_t", 0.0)) > 0.0
	var col := Palette.AMBER if (float(e.hit) > 0.0 or anchored) else Palette.FOAM.lerp(Palette.TEAL, 0.25)
	# Hammerhead T-cephalofoil + jagged Weierstrass dorsal spine.
	var hammer := PackedVector2Array([
		pos + fwd * 20.0 + side * 28.0,
		pos + fwd * 26.0 + side * 12.0,
		pos + fwd * 26.0 - side * 12.0,
		pos + fwd * 20.0 - side * 28.0,
		pos + fwd * 8.0 - side * 10.0,
		pos - fwd * 30.0,
		pos + fwd * 8.0 + side * 10.0,
		pos + fwd * 20.0 + side * 28.0,
	])
	draw_polyline(hammer, Color(col, 0.94), 1.6, true)
	if anchored:
		draw_arc(pos, 42.0, 0.0, TAU, 18, Color(Palette.AMBER, 0.85), 1.5, true)
		var font := Palette.mono_font
		if font != null:
			draw_string(font, pos + Vector2(-34.0, -48.0), "ANCHORED", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Palette.AMBER)
	_draw_amber_core(pos + fwd * 14.0, 7.0, float(e.hit), ang)


func _draw_hydra(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var ang := float(e.get("heading", 0.0))
	var col := Palette.AMBER if float(e.hit) > 0.0 else Palette.TEAL.lerp(Palette.VIOLET, 0.35)
	# Space-filling Peano meander coil body.
	var coil := PackedVector2Array()
	for i in 12:
		var a := ang + float(i) * 0.55
		var rr := 12.0 + float(i % 3) * 8.0
		coil.append(pos + Vector2.RIGHT.rotated(a) * rr)
	draw_polyline(coil, Color(col, 0.9), 1.5, true)

	var heads: Array = e.get("heads", [])
	for h in heads:
		var hd := h as Dictionary
		var hpos := _hydra_head_pos(e, hd)
		var st := str(hd.get("state", "alive"))
		var elem := str(hd.get("element", "ionic"))
		var hcol := Palette.TEAL if elem == "ionic" else Palette.AMBER
		if st == "cauterized":
			draw_line(pos, hpos, Color(Palette.VIOLET, 0.45), 1.2, true)
			draw_line(hpos + Vector2(-6, -6), hpos + Vector2(6, 6), Palette.AMBER, 1.5, true)
			draw_line(hpos + Vector2(-6, 6), hpos + Vector2(6, -6), Palette.AMBER, 1.5, true)
		elif st == "stump":
			draw_line(pos, hpos, Color(Palette.AMBER, 0.7), 1.4, true)
			var frac := clampf(float(hd.get("regrow_t", 0.0)) / HYDRA_STUMP_REGROW_S, 0.0, 1.0)
			draw_arc(hpos, 10.0, 0.0, TAU * frac, 12, Palette.AMBER, 1.6, true)
		else:
			draw_line(pos, hpos, Color(hcol, 0.85), 1.45, true)
			draw_circle(hpos, 7.0, Color(hcol, 0.92))
			draw_circle(hpos, 2.8, Palette.AMBER)
	var caut := int(e.get("cauterized_count", 0))
	if caut < 3:
		draw_arc(pos, 26.0, 0.0, TAU, 16, Color(Palette.FOAM, 0.55), 1.4, true)
	_draw_amber_core(pos, 8.2, float(e.hit), ang)


func _draw_cuttlefish(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var ang := float(e.get("heading", 0.0))
	var sc := float(e.get("size_scale", 1.0))
	var mode := str(e.get("collatz_mode", "odd"))
	var alpha := 0.30 if mode == "even" and float(e.hit) <= 0.0 else 0.94
	var col := Palette.AMBER if (float(e.hit) > 0.0 or mode == "vulnerable") else (Palette.VIOLET.lerp(Palette.FOAM, 0.4) if mode == "odd" else Palette.TEAL)
	var fwd := Vector2.RIGHT.rotated(ang)
	var side := fwd.orthogonal()
	var r := 24.0 * sc
	var body := PackedVector2Array([
		pos - fwd * (r * 1.1),
		pos + side * (r * 0.75),
		pos + fwd * (r * 0.95),
		pos - side * (r * 0.75),
		pos - fwd * (r * 1.1),
	])
	draw_polyline(body, Color(col, alpha), 1.55, true)
	for k in 4:
		var off := (float(k) - 1.5) * (r * 0.3)
		draw_line(pos + fwd * (r * 0.8) + side * off, pos + fwd * (r * 1.35) + side * (off * 1.2), Color(col, alpha * 0.8), 1.15, true)
	_draw_amber_core(pos, 6.8 * clampf(sc, 0.7, 1.3), float(e.hit), ang)
	var font := Palette.mono_font
	if font != null:
		var lbl := "n=%d [%s]" % [int(e.get("collatz_n", 1)), mode.to_upper()]
		var lcol := Palette.AMBER if mode == "vulnerable" else Color(col, 0.95)
		draw_string(font, pos + Vector2(-36.0, -r - 10.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, lcol)
