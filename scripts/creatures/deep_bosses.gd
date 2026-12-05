extends "res://scripts/creatures/enemy_base.gd"
## Deep Bosses Manager (GDD §16.1–16.2):
## Implements #18 Mandelbrot Leviathan (Tier III+ roaming boss with cardioid-bulb
## breakaway minions & fractal pull) and #19 Voidwhale Matriarch & Pod (Tier V
## neutral pod with blowhole Voidic Gas siphon + enraged light-swallowing boss).

const SPECIES: Array[String] = [
	"mandelbrot_leviathan",
	"voidwhale_matriarch",
]

const VOIDIC_BLUEPRINTS := [
	"void_theorem",
	"voidic_siphon",
	"voidic_reactor",
	"entropic_lance",
]

const LEVIATHAN_SPEED := 175.0
const BULB_SPEED := 265.0
const WHALE_CRUISE_SPEED := 82.0
const MATRIARCH_CHASE_SPEED := 155.0
const PULL_RADIUS := 480.0
const GRAVITY_WELL_R := 72.0

var gravity_wells: Array[Dictionary] = []
var _boss_uid := 1
var _cycle_idx := 0


func enemy_id() -> String:
	return "deep_boss"


func enemy_id_for_entity(e: Dictionary) -> String:
	return str(e.get("species", "mandelbrot_leviathan"))


func is_boss_entity(e: Dictionary) -> bool:
	return str(e.get("species", "")) in ["mandelbrot_leviathan", "voidwhale_matriarch"]


func base_hp() -> float:
	return 380.0


func base_damage() -> float:
	return 26.0


func min_tier() -> int:
	return 3


func max_local_cap() -> int:
	return 10


func ambient_interval() -> float:
	return 55.0


func spawn_dist_range() -> Vector2:
	return Vector2(1050.0, 1550.0)


func hit_radius() -> float:
	return 56.0


func _on_world_reset(tide: int) -> void:
	super._on_world_reset(tide)
	gravity_wells.clear()


func _on_sublevel_changed(t: int, s: int, b: RefCounted) -> void:
	super._on_sublevel_changed(t, s, b)
	gravity_wells.clear()


func spawn_near(center: Vector2, n: int) -> void:
	var t := active_tier()
	var cap := count_cap(t)
	var dist_range := spawn_dist_range()
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.4
	for _i in n:
		if enemies.size() >= cap:
			return
		var pos := _pick_open_spawn(center, dist_range, station_safe_r)
		if t >= 5:
			var sid: String = SPECIES[_cycle_idx % SPECIES.size()]
			_cycle_idx += 1
			if sid == "voidwhale_matriarch":
				spawn_voidwhale_pod(pos, t)
			else:
				enemies.append(_make_leviathan(pos, t))
		else:
			enemies.append(_make_leviathan(pos, t))


func spawn_species(species_id: String, pos: Vector2, tier: int = -1) -> Dictionary:
	var t := active_tier() if tier < 1 else tier
	if species_id == "voidwhale_matriarch":
		return spawn_voidwhale_pod(pos, maxi(5, t))
	var lev := _make_leviathan(pos, t)
	enemies.append(lev)
	return lev


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	if tier >= 5:
		var sid: String = SPECIES[_cycle_idx % SPECIES.size()]
		_cycle_idx += 1
		if sid == "voidwhale_matriarch":
			return _make_voidwhale(pos, tier, true, _boss_uid)
	return _make_leviathan(pos, tier)


func _make_leviathan(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	var bid := _boss_uid
	_boss_uid += 1
	e["species"] = "mandelbrot_leviathan"
	e["is_boss"] = true
	e["boss_uid"] = bid
	e["hp"] = 380.0 * hp_mult
	e["max_hp"] = e["hp"]
	e["hit_radius"] = 56.0
	e["heading"] = (sub.position - pos).angle() if sub else randf() * TAU
	e["state"] = "hunt"
	e["bulb_cd"] = 4.2
	e["pull_cd"] = 5.5
	e["pull_t"] = 0.0
	e["anchored_t"] = 0.0
	e["bulbs"] = 6
	var segs: Array[Vector2] = []
	var back := -Vector2.RIGHT.rotated(float(e["heading"]))
	for j in 7:
		segs.append(pos + back * float(j * 36))
	e["segments"] = segs
	return e


func _spawn_mandelbrot_bulb(parent: Dictionary, tier: int) -> void:
	var bulb_cnt := 0
	for other in enemies:
		if str(other.get("species", "")) == "mandelbrot_bulb":
			bulb_cnt += 1
	if bulb_cnt >= 4:
		return
	var ang := randf() * TAU
	var bpos := (parent.pos as Vector2) + Vector2.RIGHT.rotated(ang) * 68.0
	var hp := 28.0 * WorldLawsScript.enemy_hp_mult(tier)
	enemies.append({
		"species": "mandelbrot_bulb",
		"is_minion": true,
		"skip_bestiary": true,
		"parent_uid": int(parent.get("boss_uid", 0)),
		"pos": bpos,
		"vel": Vector2.RIGHT.rotated(ang) * 150.0,
		"hp": hp,
		"max_hp": hp,
		"hit_radius": 18.0,
		"phase": randf() * TAU,
		"hit": 0.0,
		"stun_t": 0.0,
		"cd": 1.0,
		"heading": ang,
		"rarity": "normal",
		"affixes": [],
		"dmg_mult": 1.0,
		"mindvirus": bool(parent.get("mindvirus", false)),
	})


func spawn_voidwhale_pod(center: Vector2, tier: int = 5) -> Dictionary:
	var pid := _boss_uid
	_boss_uid += 1
	var matriarch := _make_voidwhale(center, tier, true, pid)
	enemies.append(matriarch)
	for k in 2:
		var ang := TAU * float(k) / 2.0 + 0.6
		var calf := _make_voidwhale(center + Vector2.RIGHT.rotated(ang) * 145.0, tier, false, pid)
		enemies.append(calf)
	return matriarch


func _make_voidwhale(pos: Vector2, tier: int, is_matriarch: bool, pod_id: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	e["species"] = "voidwhale_matriarch" if is_matriarch else "voidwhale_calf"
	e["is_boss"] = is_matriarch
	e["is_minion"] = not is_matriarch
	e["skip_bestiary"] = not is_matriarch
	e["pod_id"] = pod_id
	e["hostile"] = false
	e["enraged"] = false
	e["hp"] = (540.0 if is_matriarch else 160.0) * hp_mult
	e["max_hp"] = e["hp"]
	e["hit_radius"] = 68.0 if is_matriarch else 36.0
	e["heading"] = randf() * TAU
	e["gas_remaining"] = 4 if is_matriarch else 2
	e["siphon_progress"] = 0.0
	e["siphon_stress"] = 0.0
	e["anchored_t"] = 0.0
	e["well_cd"] = 4.5
	e["boom_cd"] = 2.8
	return e


func _blowhole_world_pos(e: Dictionary) -> Vector2:
	var ang := float(e.get("heading", 0.0))
	var fwd := Vector2.RIGHT.rotated(ang)
	var off := 26.0 if str(e.get("species", "")) == "voidwhale_matriarch" else 14.0
	return (e.pos as Vector2) + fwd * off


## Find nearest Voidwhale blowhole for Voidic Gas siphoning (GDD §16.2 #19).
func nearest_blowhole(at: Vector2, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_dist
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var sid := str(e.get("species", ""))
		if sid != "voidwhale_matriarch" and sid != "voidwhale_calf":
			continue
		var bpos := _blowhole_world_pos(e)
		var d := at.distance_to(bpos)
		if d < bd:
			bd = d
			best = {
				"entity": e,
				"pos": bpos,
				"gas_remaining": int(e.get("gas_remaining", 0)),
				"progress": float(e.get("siphon_progress", 0.0)),
				"stress": float(e.get("siphon_stress", 0.0)),
				"enraged": bool(e.get("enraged", false)),
			}
	return best


## Siphon Voidic Gas from a Voidwhale blowhole. Failing a breath-lock or over-siphoning wakes the Matriarch.
func siphon_blowhole(e: Dictionary, delta: float, steady: bool = true) -> Dictionary:
	var sid := str(e.get("species", ""))
	if sid != "voidwhale_matriarch" and sid != "voidwhale_calf":
		return {"ok": false, "extracted": false, "enraged": false}
	if bool(e.get("enraged", false)):
		return {"ok": false, "extracted": false, "enraged": true}
	var gas := int(e.get("gas_remaining", 0))
	if not steady:
		e["siphon_stress"] = float(e.get("siphon_stress", 0.0)) + delta * 1.35
		if float(e["siphon_stress"]) >= 1.0:
			_enrage_pod(e)
			return {"ok": false, "extracted": false, "enraged": true}
		return {"ok": true, "extracted": false, "enraged": false, "stress": float(e["siphon_stress"])}
	if gas <= 0:
		_enrage_pod(e)
		return {"ok": false, "extracted": false, "enraged": true}

	e["siphon_progress"] = float(e.get("siphon_progress", 0.0)) + delta * 0.65
	e["siphon_stress"] = maxf(0.0, float(e.get("siphon_stress", 0.0)) - delta * 0.3)
	if float(e["siphon_progress"]) >= 1.0:
		e["siphon_progress"] = 0.0
		e["gas_remaining"] = gas - 1
		_grant_voidic_gas(1)
		return {"ok": true, "extracted": true, "voidic_gas": 1, "gas_remaining": gas - 1, "enraged": false}
	return {"ok": true, "extracted": false, "progress": float(e["siphon_progress"]), "enraged": false}


func _enrage_pod(source_whale: Dictionary) -> void:
	var pid := int(source_whale.get("pod_id", 0))
	for e in enemies:
		var sid := str(e.get("species", ""))
		if (sid == "voidwhale_matriarch" or sid == "voidwhale_calf") and int(e.get("pod_id", -1)) == pid:
			e["enraged"] = true
			e["hostile"] = true
			e["state"] = "enraged"


## Lock Mandelbrot Leviathan (stops Dive-Heal) or Voidwhale tether window.
func anchor_lock(at: Vector2, radius: float, duration: float = 4.0) -> int:
	var locked := 0
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		if at.distance_to(e.pos) <= radius + float(e.get("hit_radius", 56.0)):
			e["anchored_t"] = maxf(float(e.get("anchored_t", 0.0)), duration)
			if str(e.get("state", "")) == "dive_heal":
				e["state"] = "hunt"
			e["hit"] = 0.2
			locked += 1
	return locked


func stun_area(at: Vector2, radius: float, duration: float) -> int:
	var count := super.stun_area(at, radius, duration)
	anchor_lock(at, radius, maxf(duration, 3.0))
	return count


func _effective_damage(e: Dictionary, amount: float, dmg_type: String, hit_pos: Vector2) -> float:
	var eff := super._effective_damage(e, amount, dmg_type, hit_pos)
	var sid := str(e.get("species", ""))
	if sid == "mandelbrot_leviathan":
		var core_hit := hit_pos.distance_to(e.pos) <= 26.0
		var anchored := float(e.get("anchored_t", 0.0)) > 0.0
		if core_hit:
			eff *= 1.45
		else:
			eff *= 0.60
		if anchored or dmg_type in ["anchor", "harpoon"]:
			eff *= 1.35
	elif sid == "voidwhale_matriarch" or sid == "voidwhale_calf":
		if dmg_type == "entropic":
			eff *= 0.35
		elif dmg_type == "resonance" or dmg_type in ["anchor", "harpoon"]:
			eff *= 1.55
		if float(e.get("anchored_t", 0.0)) > 0.0:
			eff *= 1.30
	return eff


func _on_damaged(e: Dictionary, _amount: float) -> void:
	var sid := str(e.get("species", ""))
	if sid == "voidwhale_matriarch" or sid == "voidwhale_calf":
		if not bool(e.get("enraged", false)):
			_enrage_pod(e)


func _on_killed(e: Dictionary) -> void:
	if str(e.get("species", "")) == "mandelbrot_bulb":
		var puid := int(e.get("parent_uid", 0))
		for other in enemies:
			if str(other.get("species", "")) == "mandelbrot_leviathan" and int(other.get("boss_uid", -1)) == puid:
				other.hp = float(other.hp) - 22.0
				other.hit = 0.25


func _drop_special_loot(e: Dictionary, tier: int) -> void:
	var sid := str(e.get("species", ""))
	if sid == "mandelbrot_leviathan":
		if loot_drops != null and is_instance_valid(loot_drops):
			loot_drops.call("spawn_crystal", e.pos, clampi(tier, 3, 4), 2)
	elif sid == "voidwhale_matriarch":
		_grant_voidic_gas(4)
		for bp in VOIDIC_BLUEPRINTS:
			if not (bp in Game.bound_blueprints):
				if Game.has_method("bind_blueprint"):
					Game.call("bind_blueprint", bp, 5, 0)
				break
		if loot_drops != null and is_instance_valid(loot_drops) and tier < 5:
			loot_drops.call("spawn_artifact", e.pos + Vector2(24.0, 0.0), 5, true)


func _process(delta: float) -> void:
	super._process(delta)
	if not sub or Game.docked or bool(Game.get("descent_active")):
		return
	_step_gravity_wells(delta)


func _step_gravity_wells(delta: float) -> void:
	for i in range(gravity_wells.size() - 1, -1, -1):
		var w := gravity_wells[i]
		w["life"] = float(w["life"]) - delta
		if float(w["life"]) <= 0.0:
			gravity_wells.remove_at(i)
			continue
		var wpos: Vector2 = w["pos"]
		var to_w := wpos - sub.position
		var dist := to_w.length()
		if dist < 240.0 and dist > 4.0:
			var vel: Variant = sub.get("velocity")
			if vel is Vector2:
				sub.set("velocity", (vel as Vector2) + to_w.normalized() * 195.0 * delta)
		w["tick"] = float(w.get("tick", 0.0)) - delta
		if dist <= GRAVITY_WELL_R and float(w["tick"]) <= 0.0:
			w["tick"] = 0.5
			_damage_sub_resolved(float(w["dmg"]) * 0.45, "krill_bite", bool(w.get("mindvirus", false)), "voidwhale_matriarch")


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	var sid := str(e.get("species", "mandelbrot_leviathan"))
	match sid:
		"mandelbrot_leviathan":
			return _step_leviathan(e, delta, tier)
		"mandelbrot_bulb":
			return _step_bulb(e, delta, tier)
		"voidwhale_matriarch", "voidwhale_calf":
			return _step_voidwhale(e, delta, tier)
	return true


func _step_leviathan(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 1.8
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	e["anchored_t"] = maxf(0.0, float(e.get("anchored_t", 0.0)) - delta)

	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)

	# Attempt Dive-Heal below 35% HP unless anchored.
	if float(e.hp) < float(e.max_hp) * 0.35 and float(e.get("anchored_t", 0.0)) <= 0.0:
		e["state"] = "dive_heal"
	elif str(e.state) == "dive_heal" and (float(e.hp) >= float(e.max_hp) * 0.60 or float(e.get("anchored_t", 0.0)) > 0.0):
		e["state"] = "hunt"

	if str(e.state) == "dive_heal":
		e["hp"] = minf(float(e.max_hp), float(e.hp) + 12.0 * delta)
		e["heading"] = rotate_toward(float(e.get("heading", 0.0)), (-dir).angle(), 2.2 * delta)
		e["vel"] = Vector2.RIGHT.rotated(float(e["heading"])) * (LEVIATHAN_SPEED * 1.15)
	else:
		e["heading"] = rotate_toward(float(e.get("heading", 0.0)), dir.angle(), 1.9 * delta)
		var spd := LEVIATHAN_SPEED if dist > 190.0 else LEVIATHAN_SPEED * 0.5
		e["vel"] = (e.vel as Vector2).lerp(Vector2.RIGHT.rotated(float(e["heading"])) * spd, 1.0 - exp(-2.5 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	# Cardioid-bulb spine tracking.
	var segs: Array = e.get("segments", [])
	if segs.size() >= 2:
		segs[0] = e.pos
		for j in range(1, segs.size()):
			var prev: Vector2 = segs[j - 1]
			var cur: Vector2 = segs[j]
			var diff := cur - prev
			var d := diff.length()
			segs[j] = prev + (diff / maxf(d, 0.001)) * 36.0 if d > 0.001 else prev - Vector2.RIGHT.rotated(float(e["heading"])) * 36.0

	# Fractal pull on sub velocity.
	e["pull_cd"] = float(e.get("pull_cd", 4.0)) - delta
	if float(e["pull_cd"]) <= 0.0 and dist < PULL_RADIUS:
		e["pull_cd"] = 5.5
		e["pull_t"] = 1.6
	if float(e.get("pull_t", 0.0)) > 0.0:
		e["pull_t"] = float(e["pull_t"]) - delta
		if dist < PULL_RADIUS and dist > 48.0:
			var vel: Variant = sub.get("velocity")
			if vel is Vector2:
				sub.set("velocity", (vel as Vector2) - dir * 185.0 * delta)

	# Breakaway cardioid bulbs.
	e["bulb_cd"] = float(e.get("bulb_cd", 3.5)) - delta
	if float(e["bulb_cd"]) <= 0.0 and dist < 960.0:
		e["bulb_cd"] = 4.6
		_spawn_mandelbrot_bulb(e, tier)

	# Resonance + Kinetic attacks.
	if float(e.cd) <= 0.0 and dist < 740.0:
		e["cd"] = 2.4
		_spawn_projectile(e.pos, Vector2.ZERO, scaled_damage(tier) * 0.78, 0.9, 195.0, "ring", Palette.TEAL)
		for off: float in [-0.18, 0.18]:
			_spawn_projectile(e.pos, dir.rotated(off) * 350.0, scaled_damage(tier) * 0.72, 2.4, 10.0, "chevron", Palette.FOAM)

	if dist < 64.0 and float(e.cd) <= 0.0:
		e["cd"] = 0.9
		_damage_sub(scaled_damage(tier))
	return true


func _step_bulb(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 4.0
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	var weave := dir.orthogonal() * sin(float(e.phase)) * 0.45
	e["vel"] = (e.vel as Vector2).lerp((dir + weave).normalized() * BULB_SPEED, 1.0 - exp(-4.0 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)
	if dist < 26.0 and float(e.cd) <= 0.0:
		e["cd"] = 0.9
		_damage_sub(scaled_damage(tier) * 0.35)
	return true


func _step_voidwhale(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 1.2
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	e["anchored_t"] = maxf(0.0, float(e.get("anchored_t", 0.0)) - delta)

	var is_matriarch := str(e.get("species", "")) == "voidwhale_matriarch"
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)

	if not bool(e.get("enraged", false)):
		# Peaceful grazing arc while neutral.
		var turn := sin(float(e.phase) * 0.5) * 0.45
		e["heading"] = float(e.get("heading", 0.0)) + turn * delta
		e["vel"] = Vector2.RIGHT.rotated(float(e["heading"])) * WHALE_CRUISE_SPEED
		e["pos"] = _advect_move(e.pos, e.vel, delta, true)
		return true

	# Enraged Matriarch & Pod combat.
	e["heading"] = rotate_toward(float(e.get("heading", 0.0)), dir.angle(), 1.6 * delta)
	var spd := MATRIARCH_CHASE_SPEED if is_matriarch else MATRIARCH_CHASE_SPEED * 1.2
	e["vel"] = (e.vel as Vector2).lerp(Vector2.RIGHT.rotated(float(e["heading"])) * spd, 1.0 - exp(-2.5 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	if is_matriarch:
		e["boom_cd"] = float(e.get("boom_cd", 2.5)) - delta
		if float(e["boom_cd"]) <= 0.0 and dist < 780.0:
			e["boom_cd"] = 2.8
			_spawn_projectile(e.pos, Vector2.ZERO, scaled_damage(tier) * 0.9, 1.0, 260.0, "ring", Palette.VIOLET)
		e["well_cd"] = float(e.get("well_cd", 4.0)) - delta
		if float(e["well_cd"]) <= 0.0 and dist < 680.0:
			e["well_cd"] = 5.0
			gravity_wells.append({
				"pos": sub.position + Vector2(randf_range(-60.0, 60.0), randf_range(-60.0, 60.0)),
				"life": 4.2,
				"max_life": 4.2,
				"dmg": scaled_damage(tier) * 0.7,
				"tick": 0.25,
				"mindvirus": bool(e.get("mindvirus", false)),
			})
	else:
		if float(e.cd) <= 0.0 and dist < 520.0:
			e["cd"] = 2.4
			_spawn_projectile(e.pos, dir * 320.0, scaled_damage(tier) * 0.55, 2.2, 8.0, "pulse_sq", Palette.VIOLET)

	var hit_r := float(e.get("hit_radius", 68.0))
	if dist < hit_r + SUB_HIT_RADIUS and float(e.cd) <= 0.0:
		e["cd"] = 1.0
		_damage_sub(scaled_damage(tier) * (1.2 if is_matriarch else 0.65))
	return true


func _draw() -> void:
	_draw_gravity_wells()
	super._draw()


func _draw_gravity_wells() -> void:
	for w in gravity_wells:
		var pos: Vector2 = w["pos"]
		var alpha := clampf(float(w["life"]) / maxf(float(w["max_life"]), 0.01), 0.0, 1.0)
		draw_circle(pos, GRAVITY_WELL_R * 0.45, Color(Palette.VIOLET_DEEP, 0.35 * alpha))
		for k in 3:
			var a := Depth.time * (2.5 + float(k)) + float(k) * 2.0
			draw_arc(pos, GRAVITY_WELL_R * (0.4 + 0.25 * float(k)), a, a + PI * 1.2, 16, Color(Palette.VIOLET, 0.8 * alpha), 1.4, true)


func _draw_entity(e: Dictionary) -> void:
	var sid := str(e.get("species", "mandelbrot_leviathan"))
	match sid:
		"mandelbrot_leviathan":
			_draw_leviathan(e)
		"mandelbrot_bulb":
			_draw_bulb(e)
		"voidwhale_matriarch", "voidwhale_calf":
			_draw_voidwhale(e)


func _draw_leviathan(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var ang := float(e.get("heading", 0.0))
	var col := Palette.AMBER if float(e.hit) > 0.0 else Palette.TEAL.lerp(Palette.FOAM, 0.3)
	# Mandelbrot cardioid head silhouette.
	var cardioid := PackedVector2Array()
	for i in 33:
		var t := TAU * float(i % 32) / 32.0
		var r := 34.0 * (1.0 - cos(t))
		var local := Vector2(cos(t) * r * 0.72 + 18.0, sin(t) * r * 0.65).rotated(ang)
		cardioid.append(pos + local)
	draw_polyline(cardioid, Color(col, 0.94), 1.8, true)
	# Trailing period-2..N cardioid bulbs.
	var segs: Array = e.get("segments", [])
	for j in range(1, segs.size()):
		var sp: Vector2 = segs[j]
		var br := maxf(10.0, 34.0 - float(j) * 3.8)
		draw_arc(sp, br, 0.0, TAU, 18, Color(col, 0.82), 1.4, true)
		draw_circle(sp, 3.0, Color(Palette.AMBER, 0.75))
	if float(e.get("pull_t", 0.0)) > 0.0:
		draw_arc(pos, PULL_RADIUS * 0.35, Depth.time * 2.0, Depth.time * 2.0 + PI * 1.4, 24, Color(Palette.TEAL, 0.45), 1.3, true)
	_draw_amber_core(pos, 10.5, float(e.hit), ang)


func _draw_bulb(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var col := Palette.AMBER if float(e.hit) > 0.0 else Palette.TEAL
	draw_arc(pos, 16.0, 0.0, TAU, 16, Color(col, 0.9), 1.35, true)
	_draw_amber_core(pos, 4.8, float(e.hit), float(e.phase))


func _draw_voidwhale(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var ang := float(e.get("heading", 0.0))
	var is_matriarch := str(e.get("species", "")) == "voidwhale_matriarch"
	var enraged := bool(e.get("enraged", false))
	var sc := 1.0 if is_matriarch else 0.56
	var fwd := Vector2.RIGHT.rotated(ang)
	var side := fwd.orthogonal()
	var col := Palette.AMBER if float(e.hit) > 0.0 else (Color("#8f46ff") if enraged else Palette.VIOLET.lerp(Palette.TEAL, 0.45))

	if is_matriarch and enraged:
		draw_circle(pos, 140.0, Color(Palette.VIOLET_DEEP, 0.25))
		draw_arc(pos, 140.0, 0.0, TAU, 28, Color(col, 0.35), 1.2, true)

	var body := PackedVector2Array([
		pos + fwd * (64.0 * sc),
		pos + fwd * (28.0 * sc) + side * (38.0 * sc),
		pos - fwd * (32.0 * sc) + side * (26.0 * sc),
		pos - fwd * (72.0 * sc) + side * (36.0 * sc),
		pos - fwd * (56.0 * sc),
		pos - fwd * (72.0 * sc) - side * (36.0 * sc),
		pos - fwd * (32.0 * sc) - side * (26.0 * sc),
		pos + fwd * (28.0 * sc) - side * (38.0 * sc),
		pos + fwd * (64.0 * sc),
	])
	draw_polyline(body, Color(col, 0.94), 1.8 if is_matriarch else 1.35, true)

	# Dorsal blowhole vent (Voidic Gas siphon point).
	var bpos := _blowhole_world_pos(e)
	var gas := int(e.get("gas_remaining", 0))
	if gas > 0 and not enraged:
		draw_arc(bpos, 10.0 * sc, 0.0, TAU, 14, Color(Palette.FOAM, 0.9), 1.4, true)
		draw_circle(bpos, 3.8 * sc, Palette.TEAL)
	if is_matriarch:
		# Black Julia core rimmed in amber.
		draw_circle(pos, 11.0, Color(0.02, 0.01, 0.04, 0.96))
	_draw_amber_core(pos, 9.0 * sc, float(e.hit), ang)
