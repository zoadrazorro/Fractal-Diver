extends "res://scripts/creatures/enemy_base.gd"
## #20 The Diver Below — The Seed Final Boss (GDD §18.1, §16.1–16.2, §20):
## 10,000 m Tier V Low_II encounter. Mirrors the player's fitted hull geometry
## and glyph template at 2.4x scale in inverted Mindvirus/gold chromatic vector
## outlines across three phases:
##   - Phase I   (100% -> 66% HP): Echo — mirrors movement, answers player sonar
##     pings (`on_player_sonar_ping`) with expanding counter-sonar attack rings.
##   - Phase II  (66% -> 33% HP): Mirror — copies fitted weapons & Desperation,
##     firing sonic bursts, arc tethers, torpedo salvos, and 2 mirror drones.
##   - Phase III (33% -> 0% HP): Recursion — camera/zoom compression cue
##     (`recursion_zoom_req` metadata + "RECURSION DETECTED" banner), 1/2-scale
##     mini-clone Fractals, inward spiral toward sub-pixel threshold, Seed Relic
##     drop + `seed_boss_defeated` on defeat.

signal phase_changed(phase: int, label: String)
signal seed_boss_defeated

const SubScript := preload("res://scripts/player/ascii_sub.gd")

const BOSS_SCALE := 2.4
const CLONE_SCALE := 1.2
const PHASE_LABELS := {
	1: "Echo",
	2: "Mirror",
	3: "Recursion",
}
const CRUISE_SPEED := 195.0
const SPIRAL_SPEED := 230.0
const DRONE_ORBIT_R := 128.0
const SONAR_REPLY_COOLDOWN := 0.85
const MAX_MINI_CLONES := 3

var arena_center := Vector2.ZERO
var mirror_tethers: Array[Dictionary] = []
var relics: Array[Dictionary] = []
var last_defeat_summary: Dictionary = {}

var _boss_uid := 1
var _sonar_sweep_cd := 0.0
var _banner_text := ""
var _banner_t := 0.0


func enemy_id() -> String:
	return "the_diver_below"


func enemy_id_for_entity(e: Dictionary) -> String:
	var sid := str(e.get("species", "the_diver_below"))
	if sid == "":
		return "the_diver_below"
	return sid


func is_boss() -> bool:
	return true


func is_boss_entity(e: Dictionary) -> bool:
	return str(e.get("species", "the_diver_below")) == "the_diver_below"


func base_hp() -> float:
	return 720.0


func base_damage() -> float:
	return 30.0


func min_tier() -> int:
	return 5


func max_local_cap() -> int:
	return 12


func ambient_interval() -> float:
	return 90.0


func ambient_spawns() -> bool:
	return false


func spawn_dist_range() -> Vector2:
	return Vector2(480.0, 760.0)


func hit_radius() -> float:
	return 58.0


func _on_world_reset(tide: int) -> void:
	super._on_world_reset(tide)
	_clear_boss_fx()


func _on_sublevel_changed(t: int, s: int, b: RefCounted) -> void:
	super._on_sublevel_changed(t, s, b)
	_clear_boss_fx()


func _clear_boss_fx() -> void:
	mirror_tethers.clear()
	relics.clear()
	_banner_text = ""
	_banner_t = 0.0
	_sonar_sweep_cd = 0.0
	_clear_recursion_zoom_meta()


func _clear_recursion_zoom_meta() -> void:
	var payload := {"active": false, "target_zoom": 1.0, "banner": ""}
	set_meta("recursion_zoom_req", payload)
	if Game != null:
		Game.set_meta("recursion_zoom_req", payload)


## Contract D convenience helpers alongside EnemyBase's nearest/damage_area/stun_area.
func target_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in enemies:
		if float(e.get("hp", 0.0)) > 0.0:
			out.append(e)
	return out


func try_hit(at: Vector2, radius: float, amount: float, dmg_type: String = "") -> int:
	return damage_area_typed(at, radius, amount, dmg_type)


func take_damage(amount: float, dmg_type: String = "") -> int:
	var boss := _active_boss()
	if boss.is_empty():
		return 0
	return damage_area_typed(boss.get("pos", Vector2.ZERO) as Vector2, 0.0, amount, dmg_type)


func has_active_seed() -> bool:
	return not _active_boss().is_empty()


func _active_boss() -> Dictionary:
	for e in enemies:
		if str(e.get("species", "")) == "the_diver_below" and float(e.get("hp", 0.0)) > 0.0:
			return e
	return {}


func spawn_near(center: Vector2, n: int) -> void:
	if n <= 0 or has_active_seed():
		return
	var t := maxi(5, active_tier())
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.4
	var pos := _pick_open_spawn(center, spawn_dist_range(), station_safe_r)
	spawn_seed_boss(pos, t)


## Spawn #20 The Diver Below at the Seed arena center.
func spawn_seed_boss(arena_center_px: Vector2, tier_override: int = -1) -> Dictionary:
	var existing := _active_boss()
	if not existing.is_empty():
		return existing
	arena_center = arena_center_px
	var t := maxi(5, active_tier()) if tier_override < 1 else maxi(1, tier_override)
	var pos := arena_center_px
	if sub != null and sub.position.distance_to(arena_center_px) < 120.0:
		pos = _pick_open_spawn(arena_center_px, Vector2(260.0, 420.0), 0.0)
	var boss := _make_seed_boss(pos, t)
	enemies.append(boss)
	_clear_recursion_zoom_meta()
	phase_changed.emit(1, PHASE_LABELS[1])
	return boss


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	return _make_seed_boss(pos, maxi(5, tier))


func _make_seed_boss(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	var bid := _boss_uid
	_boss_uid += 1
	var hull_cls := _player_hull_class()
	var hull_rows := _player_hull_rows(hull_cls)
	var mhp := base_hp() * hp_mult
	e["species"] = "the_diver_below"
	e["is_boss"] = true
	e["boss_uid"] = bid
	e["tier"] = tier
	e["hp"] = mhp
	e["max_hp"] = mhp
	e["hit_radius"] = _hull_hit_radius(hull_cls, BOSS_SCALE)
	e["boss_phase"] = 1
	e["phase_label"] = PHASE_LABELS[1]
	e["scale_mult"] = BOSS_SCALE
	e["hull_class"] = hull_cls
	e["hull_rows"] = hull_rows
	e["facing"] = -1.0
	e["tilt"] = 0.0
	e["heading"] = (sub.position - pos).angle() if sub != null else PI
	e["spiral_ang"] = 0.0
	e["spiral_r"] = 360.0
	e["drones_launched"] = false
	e["clones_cd"] = 0.0
	e["weapon_cd"] = 1.25
	e["radial_cd"] = 2.6
	e["mirror_cycle"] = 0
	e["recursion_zoom_req"] = false
	e["mindvirus"] = false
	return e


func _hull_hit_radius(hull_cls: String, scale_mult: float) -> float:
	var base_r := 24.0
	match hull_cls:
		"corvette":
			base_r = 30.0
		"frigate":
			base_r = 36.0
		"cruiser":
			base_r = 44.0
	return base_r * (scale_mult / BOSS_SCALE) * 2.4


func _player_hull_class() -> String:
	if sub != null and sub.has_method("_active_hull_class"):
		var hc: Variant = sub.call("_active_hull_class")
		if hc is String and str(hc) != "":
			return str(hc)
	var hid := str(Game.get("hull_id")).to_lower()
	for cls in ["cruiser", "frigate", "corvette", "diver"]:
		if hid.contains(cls):
			return cls
	return "diver"


func _player_hull_rows(hull_cls: String) -> Array[String]:
	var out: Array[String] = []
	if sub != null and sub.has_method("_active_hull_rows"):
		var raw: Variant = sub.call("_active_hull_rows")
		if raw is Array and not (raw as Array).is_empty():
			for r in (raw as Array):
				out.append(str(r))
			return out
	var fallback: Array = SubScript.HULL_SILHOUETTES.get(hull_cls, SubScript.HULL) as Array
	for r in fallback:
		out.append(str(r))
	return out


func _read_fitted_arsenal() -> Dictionary:
	var active_wpn := ""
	var gw_active: Variant = Game.get("active_weapon")
	if gw_active is String and str(gw_active) != "":
		active_wpn = str(gw_active)
	elif Game.get("equipped_weapon") is String and str(Game.get("equipped_weapon")) != "":
		active_wpn = str(Game.get("equipped_weapon"))
	else:
		active_wpn = "dart"

	var mods: Array[String] = []
	var raw_eq: Variant = Game.get("equipped")
	if raw_eq is Dictionary:
		for k in (raw_eq as Dictionary):
			var v: Variant = (raw_eq as Dictionary)[k]
			if v is String and str(v) != "":
				mods.append(str(v))
			elif v is Array:
				for item in (v as Array):
					mods.append(str(item))
	elif raw_eq is Array:
		for item in (raw_eq as Array):
			mods.append(str(item))

	var raw_fitted: Variant = Game.get("fitted_modules")
	if raw_fitted is Array:
		for fm in (raw_fitted as Array):
			var s := str(fm)
			if s != "" and not (s in mods):
				mods.append(s)

	if not (active_wpn in mods):
		mods.append(active_wpn)

	var has_sonic := false
	var has_arc := false
	var has_torpedo := false
	var has_drone := str(Game.get("upgrade")) == "drone"
	for m in mods:
		var ml := m.to_lower()
		if ml in ["sonic_emitter", "resonance_cannon"] or ml.contains("sonic") or ml.contains("resonance"):
			has_sonic = true
		if ml in ["arc_tether", "pulse_laser", "plasma_lance", "entropy_ray"] or ml.contains("arc") or ml.contains("laser") or ml.contains("lance"):
			has_arc = true
		if ml in ["dart", "dart_torpedo", "lattice_torpedo", "railspike_driver", "depth_charge", "harpoon_gun", "recursion_cannon", "julia_projector"] or ml.contains("torpedo") or ml.contains("dart") or ml.contains("rail"):
			has_torpedo = true
		if ml in ["drone", "pilotfish", "pilotfish_drone", "remora_drone", "wrasse_drone", "lantern_drone"] or ml.contains("drone"):
			has_drone = true
	return {
		"active": active_wpn,
		"mods": mods,
		"has_sonic": has_sonic,
		"has_arc": has_arc,
		"has_torpedo": has_torpedo,
		"has_drone": has_drone,
	}


## Hook called by Sonar when a player sonar pulse sweeps over the Seed arena.
func reveal_sonar(origin_px: Vector2, radius_px: float) -> void:
	var boss := _active_boss()
	if boss.is_empty():
		return
	if int(boss.get("boss_phase", 1)) != 1:
		return
	var bpos: Vector2 = boss.get("pos", Vector2.ZERO) as Vector2
	if bpos.distance_to(origin_px) <= radius_px + float(boss.get("hit_radius", 58.0)):
		if _sonar_sweep_cd <= 0.0:
			_sonar_sweep_cd = SONAR_REPLY_COOLDOWN
			on_player_sonar_ping(origin_px, radius_px)


## Phase I — Echo: answers every player sonar ping with an expanding counter-sonar ring.
func on_player_sonar_ping(origin_px: Vector2, radius_px: float) -> void:
	var boss := _active_boss()
	if boss.is_empty():
		return
	var phase := int(boss.get("boss_phase", 1))
	if phase != 1:
		return
	var tier := int(boss.get("tier", maxi(5, active_tier())))
	var bpos: Vector2 = boss.get("pos", Vector2.ZERO) as Vector2
	var max_r := clampf(maxf(380.0, radius_px * 0.72), 380.0, 920.0)
	var dmg := scaled_damage(tier) * 0.85 * float(boss.get("dmg_mult", 1.0))
	projectiles.append({
		"pos": bpos,
		"vel": Vector2.ZERO,
		"dmg": dmg,
		"life": 1.35,
		"max_life": 1.35,
		"radius": 28.0,
		"min_radius": 28.0,
		"max_radius": max_r,
		"thickness": 15.0,
		"kind": "ring",
		"label": "Phase I Echo",
		"echo_origin": origin_px,
		"rot": (origin_px - bpos).angle(),
		"col": MINDVIRUS_MAGENTA,
		"mindvirus": false,
		"eid": "the_diver_below",
	})
	boss["hit"] = maxf(float(boss.get("hit", 0.0)), 0.14)
	if Audio != null and Audio.has_method("play_sfx"):
		Audio.play_sfx("sonar_ping", 0.05, -3.0)


func _on_damaged(e: Dictionary, _amount: float) -> void:
	if str(e.get("species", "")) != "the_diver_below":
		return
	_sync_boss_phase(e)


func _sync_boss_phase(e: Dictionary) -> void:
	var mhp := maxf(1.0, float(e.get("max_hp", 1.0)))
	var ratio := clampf(float(e.get("hp", 0.0)) / mhp, 0.0, 1.0)
	var cur := int(e.get("boss_phase", 1))
	if cur < 2 and ratio <= 0.66:
		e["boss_phase"] = 2
		e["phase_label"] = PHASE_LABELS[2]
		_enter_phase_2(e)
		phase_changed.emit(2, PHASE_LABELS[2])
		cur = 2
	if cur < 3 and ratio <= 0.33 and float(e.get("hp", 0.0)) > 0.0:
		e["boss_phase"] = 3
		e["phase_label"] = PHASE_LABELS[3]
		_enter_phase_3(e)
		phase_changed.emit(3, PHASE_LABELS[3])


func _enter_phase_2(e: Dictionary) -> void:
	if not bool(e.get("drones_launched", false)):
		e["drones_launched"] = true
		_spawn_mirror_drones(e, int(e.get("tier", maxi(5, active_tier()))))
	_banner_text = "PHASE II :: MIRROR"
	_banner_t = 2.4


func _enter_phase_3(e: Dictionary) -> void:
	e["recursion_zoom_req"] = true
	e["spiral_ang"] = ((e.get("pos", Vector2.ZERO) as Vector2) - arena_center).angle()
	e["spiral_r"] = clampf((e.get("pos", Vector2.ZERO) as Vector2).distance_to(arena_center), 160.0, 460.0)
	_banner_text = "RECURSION DETECTED"
	_banner_t = 4.5
	_update_recursion_zoom_meta(e)
	_spawn_mini_clones(e, int(e.get("tier", maxi(5, active_tier()))), 2)


func _update_recursion_zoom_meta(e: Dictionary) -> void:
	var mhp := maxf(1.0, float(e.get("max_hp", 1.0)))
	var ratio := clampf(float(e.get("hp", 0.0)) / mhp, 0.0, 0.33) / 0.33
	var target_zoom := lerpf(2.25, 1.18, ratio)
	var payload := {
		"active": true,
		"target_zoom": target_zoom,
		"focus_pos": e.get("pos", arena_center),
		"banner": "RECURSION DETECTED",
		"compression": 1.0 - ratio,
	}
	set_meta("recursion_zoom_req", payload)
	if Game != null:
		Game.set_meta("recursion_zoom_req", payload)


func _spawn_mirror_drones(parent: Dictionary, tier: int) -> void:
	var puid := int(parent.get("boss_uid", 0))
	var existing := 0
	for other in enemies:
		if str(other.get("species", "")) == "mirror_drone" and int(other.get("parent_uid", -1)) == puid and float(other.get("hp", 0.0)) > 0.0:
			existing += 1
	var ppos: Vector2 = parent.get("pos", Vector2.ZERO) as Vector2
	var d_hp := 48.0 * WorldLawsScript.enemy_hp_mult(tier)
	for k in range(existing, 2):
		var ang := float(k) * PI
		enemies.append({
			"species": "mirror_drone",
			"is_minion": true,
			"skip_bestiary": true,
			"parent_uid": puid,
			"orbit_ang": ang,
			"pos": ppos + Vector2.RIGHT.rotated(ang) * DRONE_ORBIT_R,
			"vel": Vector2.ZERO,
			"hp": d_hp,
			"max_hp": d_hp,
			"hit_radius": 18.0,
			"phase": ang,
			"hit": 0.0,
			"stun_t": 0.0,
			"cd": 0.9 + 0.4 * float(k),
			"rarity": "normal",
			"affixes": [],
			"dmg_mult": 1.0,
			"mindvirus": false,
		})


func _spawn_mini_clones(parent: Dictionary, tier: int, count: int) -> void:
	var puid := int(parent.get("boss_uid", 0))
	var cur_clones := 0
	for other in enemies:
		if str(other.get("species", "")) == "diver_mini_clone" and int(other.get("parent_uid", -1)) == puid and float(other.get("hp", 0.0)) > 0.0:
			cur_clones += 1
	var ppos: Vector2 = parent.get("pos", Vector2.ZERO) as Vector2
	var hull_cls := str(parent.get("hull_class", "diver"))
	var hull_rows: Array = parent.get("hull_rows", SubScript.HULL)
	var c_hp := base_hp() * 0.14 * WorldLawsScript.enemy_hp_mult(tier)
	var to_spawn := mini(count, MAX_MINI_CLONES - cur_clones)
	for k in maxi(0, to_spawn):
		var ang := randf() * TAU
		var cpos := _advect_move(ppos, Vector2.RIGHT.rotated(ang) * 90.0, 0.5, true)
		enemies.append({
			"species": "diver_mini_clone",
			"is_minion": true,
			"skip_bestiary": true,
			"parent_uid": puid,
			"pos": cpos,
			"vel": Vector2.RIGHT.rotated(ang) * 180.0,
			"hp": c_hp,
			"max_hp": c_hp,
			"hit_radius": _hull_hit_radius(hull_cls, CLONE_SCALE),
			"scale_mult": CLONE_SCALE,
			"half_scale": true,
			"hull_class": hull_cls,
			"hull_rows": hull_rows,
			"facing": 1.0 if cos(ang) >= 0.0 else -1.0,
			"tilt": 0.0,
			"phase": ang,
			"hit": 0.0,
			"stun_t": 0.0,
			"cd": 1.1 + float(k) * 0.35,
			"rarity": "normal",
			"affixes": [],
			"dmg_mult": 0.75,
			"mindvirus": false,
		})


func _on_killed(e: Dictionary) -> void:
	if str(e.get("species", "")) != "the_diver_below":
		return
	var tier := int(e.get("tier", maxi(5, active_tier())))
	e["skip_bestiary"] = true
	if Game != null and Game.has_method("record_bestiary"):
		Game.call("record_bestiary", "the_diver_below", false, true)
	if Game != null and Game.has_method("collect_figure"):
		Game.call("collect_figure", "fig_097")
	_clear_recursion_zoom_meta()
	mirror_tethers.clear()

	var puid := int(e.get("boss_uid", 0))
	for other in enemies:
		if other != e and int(other.get("parent_uid", -1)) == puid:
			other["hp"] = 0.0
			other["skip_bestiary"] = true

	var order := (int(Game.get("ng_cycle")) if Game != null and Game.get("ng_cycle") != null else 0) + 2
	var relic := {
		"id": "seed_relic",
		"name": "The Seed Relic (Order %d)" % order,
		"pos": e.get("pos", arena_center),
		"tier": tier,
		"order": order,
		"t": 0.0,
	}
	relics.append(relic)
	last_defeat_summary = {
		"enemy_id": "the_diver_below",
		"tier": tier,
		"order": order,
		"banner": "OCEANIC FRACTAL ABYSS :: ORDER %d" % order,
		"relic": relic,
	}
	_banner_text = "OCEANIC FRACTAL ABYSS :: ORDER %d" % order
	_banner_t = 5.0
	if Game != null:
		Game.set_meta("seed_boss_defeated", last_defeat_summary)
	seed_boss_defeated.emit()


func _drop_special_loot(e: Dictionary, tier: int) -> void:
	if str(e.get("species", "")) != "the_diver_below":
		return
	var epos: Vector2 = e.get("pos", arena_center) as Vector2
	if loot_drops != null and is_instance_valid(loot_drops):
		if loot_drops.has_method("spawn_seed_relic"):
			loot_drops.call("spawn_seed_relic", epos, maxi(5, tier))
		if loot_drops.has_method("spawn_crystal"):
			loot_drops.call("spawn_crystal", epos + Vector2(-24.0, 0.0), maxi(5, tier), 3)
		if loot_drops.has_method("spawn_artifact"):
			loot_drops.call("spawn_artifact", epos + Vector2(28.0, -18.0), maxi(5, tier), true)


func _process(delta: float) -> void:
	_sonar_sweep_cd = maxf(0.0, _sonar_sweep_cd - delta)
	_banner_t = maxf(0.0, _banner_t - delta)
	_step_tethers(delta)
	_step_relics(delta)
	super._process(delta)


func _step_tethers(delta: float) -> void:
	for i in range(mirror_tethers.size() - 1, -1, -1):
		var t := mirror_tethers[i]
		t["t"] = float(t.get("t", 0.0)) - delta
		if float(t["t"]) <= 0.0:
			mirror_tethers.remove_at(i)


func _step_relics(delta: float) -> void:
	for i in range(relics.size() - 1, -1, -1):
		var r := relics[i]
		r["t"] = float(r.get("t", 0.0)) + delta
		if sub != null and not Game.docked:
			var rpos: Vector2 = r.get("pos", Vector2.ZERO) as Vector2
			if sub.position.distance_to(rpos) <= 64.0:
				var tier := int(r.get("tier", 5))
				if Game != null:
					if Game.has_method("add_crystal"):
						Game.call("add_crystal", maxi(5, tier), 2)
					Game.set_meta("seed_relic_collected", r)
				if Audio != null and Audio.has_method("play_sfx"):
					Audio.play_sfx("lock_complete", 0.04, 1.5)
				relics.remove_at(i)


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	var sid := str(e.get("species", "the_diver_below"))
	match sid:
		"mirror_drone":
			return _step_mirror_drone(e, delta, tier)
		"diver_mini_clone":
			return _step_mini_clone(e, delta, tier)
		_:
			return _step_boss(e, delta, tier)


func _step_boss(e: Dictionary, delta: float, tier: int) -> bool:
	_sync_boss_phase(e)
	var bphase := int(e.get("boss_phase", 1))
	e["phase"] = float(e.get("phase", 0.0)) + delta * (1.8 + 0.6 * float(bphase))
	e["cd"] = maxf(0.0, float(e.get("cd", 0.0)) - delta)
	e["weapon_cd"] = maxf(0.0, float(e.get("weapon_cd", 0.0)) - delta)
	e["radial_cd"] = maxf(0.0, float(e.get("radial_cd", 0.0)) - delta)

	var epos: Vector2 = e.get("pos", arena_center) as Vector2
	var to_sub := sub.position - epos
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)

	var desp_rate := 1.0
	if sub != null and sub.has_method("desperation_mult"):
		desp_rate = clampf(float(sub.call("desperation_mult")), 1.0, 1.5)

	if bphase == 1:
		# Phase I — Echo: mirrors player movement across arena_center.
		var offset := sub.position - arena_center
		if offset.length() > 540.0:
			offset = offset.normalized() * 540.0
		var mirror_target := arena_center - offset
		if mirror_target.distance_to(sub.position) < 150.0:
			mirror_target = sub.position - dir * 240.0
		var sub_vel: Vector2 = sub.get("velocity") if sub.get("velocity") is Vector2 else Vector2.ZERO
		var desired := (mirror_target - epos).limit_length(CRUISE_SPEED) - sub_vel * 0.35
		e["vel"] = (e.get("vel", Vector2.ZERO) as Vector2).lerp(desired, 1.0 - exp(-4.0 * delta))
		var sub_facing: Variant = sub.get("facing")
		e["facing"] = -float(sub_facing) if sub_facing != null else (-1.0 if dir.x < 0.0 else 1.0)
		var sub_tilt: Variant = sub.get("tilt")
		e["tilt"] = -float(sub_tilt) if sub_tilt != null else 0.0
		e["heading"] = dir.angle()
		if float(e["radial_cd"]) <= 0.0 and dist < 960.0:
			e["radial_cd"] = 2.6
			_fire_radial_fractal(e, tier, 6)
	elif bphase == 2:
		# Phase II — Mirror: strafes at combat distance and fires copied fitted weapons + drones.
		if not bool(e.get("drones_launched", false)):
			e["drones_launched"] = true
			_spawn_mirror_drones(e, tier)
		var orbit_dir := dir.orthogonal() * (1.0 if sin(float(e.phase) * 0.4) >= 0.0 else -1.0)
		var range_push := (dist - 290.0) * 0.75
		var desired := (dir * clampf(range_push, -170.0, 210.0)) + orbit_dir * 165.0
		e["vel"] = (e.get("vel", Vector2.ZERO) as Vector2).lerp(desired.limit_length(CRUISE_SPEED * 1.15), 1.0 - exp(-3.6 * delta))
		e["facing"] = 1.0 if dir.x >= 0.0 else -1.0
		e["tilt"] = atan2(dir.y, maxf(0.15, absf(dir.x)))
		e["heading"] = dir.angle()
		if float(e["weapon_cd"]) <= 0.0 and dist < 980.0:
			e["weapon_cd"] = 1.35 / desp_rate
			_fire_mirrored_arsenal(e, dir, tier, desp_rate)
	else:
		# Phase III — Recursion: inward spiral toward sub-pixel threshold + mini-clone Fractals.
		var mhp := maxf(1.0, float(e.get("max_hp", 1.0)))
		var p3_ratio := clampf(float(e.get("hp", 0.0)) / (mhp * 0.33), 0.0, 1.0)
		e["scale_mult"] = lerpf(0.35, BOSS_SCALE, p3_ratio)
		e["spiral_ang"] = float(e.get("spiral_ang", 0.0)) + delta * (1.55 + (1.0 - p3_ratio) * 1.25)
		e["spiral_r"] = maxf(64.0, lerpf(90.0, 340.0, p3_ratio))
		var pivot := arena_center if arena_center.distance_to(sub.position) < 900.0 else sub.position
		var target_pos := pivot + Vector2.RIGHT.rotated(float(e["spiral_ang"])) * float(e["spiral_r"])
		var desired := (target_pos - epos).limit_length(SPIRAL_SPEED)
		e["vel"] = (e.get("vel", Vector2.ZERO) as Vector2).lerp(desired, 1.0 - exp(-5.0 * delta))
		e["facing"] = 1.0 if dir.x >= 0.0 else -1.0
		e["tilt"] = atan2(dir.y, maxf(0.15, absf(dir.x)))
		e["heading"] = dir.angle()
		_update_recursion_zoom_meta(e)

		e["clones_cd"] = float(e.get("clones_cd", 0.0)) - delta
		if float(e["clones_cd"]) <= 0.0:
			e["clones_cd"] = 6.5
			_spawn_mini_clones(e, tier, 1)
		if float(e["radial_cd"]) <= 0.0 and dist < 960.0:
			e["radial_cd"] = 1.65 / desp_rate
			_fire_radial_fractal(e, tier, 8)
		if float(e["weapon_cd"]) <= 0.0 and dist < 960.0:
			e["weapon_cd"] = 1.45 / desp_rate
			_fire_mirrored_arsenal(e, dir, tier, desp_rate)

	e["pos"] = _advect_move(epos, e.get("vel", Vector2.ZERO) as Vector2, delta, true)

	var hit_r := float(e.get("hit_radius", 58.0)) * clampf(float(e.get("scale_mult", BOSS_SCALE)) / BOSS_SCALE, 0.45, 1.0)
	if (e.pos as Vector2).distance_to(sub.position) <= hit_r + SUB_HIT_RADIUS and float(e.cd) <= 0.0:
		e["cd"] = 0.85
		_damage_sub(scaled_damage(tier) * 0.9, "krill_bite", e)
	return true


func _fire_radial_fractal(e: Dictionary, tier: int, count: int) -> void:
	var epos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
	var spin := float(e.get("phase", 0.0)) * 0.4
	var dmg := scaled_damage(tier) * 0.68
	for k in count:
		var ang := spin + TAU * float(k) / float(count)
		var vel := Vector2.RIGHT.rotated(ang) * 320.0
		var col := MINDVIRUS_MAGENTA if (k % 2 == 0) else Palette.AMBER
		_spawn_projectile(epos, vel, dmg, 2.5, 9.0, "pulse_sq", col)


func _fire_mirrored_arsenal(e: Dictionary, dir: Vector2, tier: int, desp_rate: float) -> void:
	var arsenal := _read_fitted_arsenal()
	var choices: Array[String] = []
	if bool(arsenal.get("has_sonic", false)):
		choices.append("sonic")
	if bool(arsenal.get("has_arc", false)):
		choices.append("arc")
	if bool(arsenal.get("has_torpedo", false)):
		choices.append("torpedo")
	if choices.is_empty():
		choices = ["torpedo", "sonic", "arc"]
	elif choices.size() == 1:
		# Ensure Phase II demonstrates full mirrored weapon variety alongside the primary mount.
		for extra in ["sonic", "arc", "torpedo"]:
			if not (extra in choices):
				choices.append(extra)
	var idx := int(e.get("mirror_cycle", 0)) % choices.size()
	e["mirror_cycle"] = idx + 1
	var mode := choices[idx]
	var epos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
	var base_dmg := scaled_damage(tier) * desp_rate

	match mode:
		"sonic":
			_spawn_projectile(epos, Vector2.ZERO, base_dmg * 0.80, 1.15, 290.0, "ring", Palette.AMBER)
			for off in [-0.24, 0.0, 0.24]:
				_spawn_projectile(epos, dir.rotated(off) * 355.0, base_dmg * 0.55, 2.2, 10.0, "pulse_sq", MINDVIRUS_MAGENTA)
		"arc":
			var target_pos := sub.position if sub != null else (epos + dir * 320.0)
			var pts: Array[Vector2] = [epos]
			var segs := 5
			for s in range(1, segs):
				var u := float(s) / float(segs)
				var mid := epos.lerp(target_pos, u) + dir.orthogonal() * randf_range(-26.0, 26.0)
				pts.append(mid)
			pts.append(target_pos)
			mirror_tethers.append({"points": pts, "t": 0.35, "max_t": 0.35})
			if sub != null and epos.distance_to(sub.position) <= 520.0:
				_damage_sub(base_dmg * 0.72, "krill_bite", e)
		_:
			for off in [-0.26, -0.13, 0.0, 0.13, 0.26]:
				var col := Palette.AMBER if is_zero_approx(off) else MINDVIRUS_MAGENTA
				_spawn_projectile(epos, dir.rotated(off) * 410.0, base_dmg * 0.58, 2.4, 9.5, "chevron", col)


func _step_mirror_drone(e: Dictionary, delta: float, tier: int) -> bool:
	var puid := int(e.get("parent_uid", -1))
	var parent: Dictionary = {}
	for other in enemies:
		if str(other.get("species", "")) == "the_diver_below" and int(other.get("boss_uid", -2)) == puid and float(other.get("hp", 0.0)) > 0.0:
			parent = other
			break
	if parent.is_empty():
		return false
	e["phase"] = float(e.get("phase", 0.0)) + delta * 3.2
	e["orbit_ang"] = float(e.get("orbit_ang", 0.0)) + delta * 1.65
	e["cd"] = maxf(0.0, float(e.get("cd", 0.0)) - delta)
	var target_pos := (parent.get("pos", Vector2.ZERO) as Vector2) + Vector2.RIGHT.rotated(float(e["orbit_ang"])) * DRONE_ORBIT_R
	var epos: Vector2 = e.get("pos", target_pos) as Vector2
	e["vel"] = (target_pos - epos) * 6.0
	e["pos"] = _advect_move(epos, e["vel"] as Vector2, delta, true)
	var dist := (e.pos as Vector2).distance_to(sub.position)
	if float(e["cd"]) <= 0.0 and dist < 680.0:
		e["cd"] = 1.45
		var dir := (sub.position - (e.pos as Vector2)).normalized()
		_spawn_projectile(e.pos as Vector2, dir * 390.0, scaled_damage(tier) * 0.42, 2.0, 7.5, "chevron", Palette.AMBER)
	return true


func _step_mini_clone(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.get("phase", 0.0)) + delta * 3.4
	e["cd"] = maxf(0.0, float(e.get("cd", 0.0)) - delta)
	var epos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
	var to_sub := sub.position - epos
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	var weave := dir.orthogonal() * sin(float(e["phase"])) * 120.0
	var desired := dir * 210.0 + weave
	e["vel"] = (e.get("vel", Vector2.ZERO) as Vector2).lerp(desired, 1.0 - exp(-4.5 * delta))
	e["pos"] = _advect_move(epos, e["vel"] as Vector2, delta, true)
	e["facing"] = 1.0 if dir.x >= 0.0 else -1.0
	e["tilt"] = atan2(dir.y, maxf(0.15, absf(dir.x)))
	if float(e["cd"]) <= 0.0 and dist < 620.0:
		e["cd"] = 1.8
		_spawn_projectile(e.pos as Vector2, dir * 340.0, scaled_damage(tier) * 0.45, 2.0, 8.0, "pulse_sq", MINDVIRUS_MAGENTA)
	if (e.pos as Vector2).distance_to(sub.position) < 32.0 and float(e["cd"]) <= 0.0:
		e["cd"] = 1.0
		_damage_sub(scaled_damage(tier) * 0.45, "krill_bite", e)
	return true


func _draw() -> void:
	_draw_relics()
	_draw_mirror_tethers()
	super._draw()
	_draw_recursion_banner()


func _draw_relics() -> void:
	var font := Palette.mono_font
	for r in relics:
		var pos: Vector2 = r.get("pos", Vector2.ZERO) as Vector2
		var t := float(r.get("t", 0.0))
		draw_line(pos + Vector2(0.0, 14.0), pos + Vector2(0.0, -72.0), Color(Palette.AMBER, 0.45), 2.2, true)
		draw_arc(pos, 18.0 + sin(t * 4.0) * 3.0, 0.0, TAU, 20, Color(Palette.AMBER, 0.9), 1.6, true)
		draw_arc(pos, 11.0, t * 2.5, t * 2.5 + PI * 1.4, 14, Color(MINDVIRUS_MAGENTA, 0.85), 1.4, true)
		if font != null:
			draw_string(font, pos + Vector2(-8.0, 7.0), "⟳", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.AMBER)
			draw_string(font, pos + Vector2(-56.0, 26.0), str(r.get("name", "THE SEED RELIC")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.AMBER)


func _draw_mirror_tethers() -> void:
	for mt in mirror_tethers:
		var pts: Array = mt.get("points", [])
		if pts.size() < 2:
			continue
		var a := clampf(float(mt.get("t", 0.0)) / maxf(0.01, float(mt.get("max_t", 0.35))), 0.0, 1.0)
		var packed := PackedVector2Array()
		for p in pts:
			packed.append(p as Vector2)
		draw_polyline(packed, Color(MINDVIRUS_MAGENTA, 0.9 * a), 2.4, true)
		draw_polyline(packed, Color(Palette.AMBER, 0.75 * a), 1.1, true)


func _draw_recursion_banner() -> void:
	var boss := _active_boss()
	var font := Palette.mono_font
	if font == null:
		return
	if not boss.is_empty() and int(boss.get("boss_phase", 1)) == 3:
		var bpos: Vector2 = boss.get("pos", Vector2.ZERO) as Vector2
		var sc := float(boss.get("scale_mult", BOSS_SCALE))
		var pulse_r := 32.0 + 18.0 * sin(Depth.time * 5.0)
		draw_arc(bpos, pulse_r * (sc / BOSS_SCALE + 0.35), 0.0, TAU, 28, Color(Palette.AMBER, 0.7), 1.6, true)
		draw_string(font, bpos + Vector2(-6.0, 7.0), "o", HORIZONTAL_ALIGNMENT_LEFT, -1, int(lerpf(36.0, 16.0, sc / BOSS_SCALE)), Palette.AMBER)
	if _banner_t > 0.0 and _banner_text != "":
		var anchor := (boss.get("pos", arena_center) as Vector2) if not boss.is_empty() else (sub.position if sub != null else arena_center)
		var alpha := clampf(_banner_t, 0.0, 1.0)
		draw_string(font, anchor + Vector2(-115.0, -98.0), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.AMBER, alpha))


func _draw_entity(e: Dictionary) -> void:
	var sid := str(e.get("species", "the_diver_below"))
	if sid == "mirror_drone":
		_draw_mirror_drone(e)
		return
	_draw_mirrored_hull(e)


func _draw_mirror_drone(e: Dictionary) -> void:
	var pos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
	var ph := float(e.get("phase", 0.0))
	var col := Palette.FOAM if float(e.get("hit", 0.0)) > 0.0 else MINDVIRUS_MAGENTA
	var tri := PackedVector2Array([
		pos + Vector2.RIGHT.rotated(ph) * 14.0,
		pos + Vector2.RIGHT.rotated(ph + TAU / 3.0) * 11.0,
		pos + Vector2.RIGHT.rotated(ph + 2.0 * TAU / 3.0) * 11.0,
		pos + Vector2.RIGHT.rotated(ph) * 14.0,
	])
	draw_polyline(tri, Color(col, 0.92), 1.5, true)
	draw_polyline(tri, Color(Palette.AMBER, 0.55), 1.0, true)
	_draw_amber_core(pos, 5.0, float(e.get("hit", 0.0)), ph)


func _draw_mirrored_hull(e: Dictionary) -> void:
	var pos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
	var sc := float(e.get("scale_mult", BOSS_SCALE))
	var facing_dir := float(e.get("facing", -1.0))
	var rot := float(e.get("tilt", 0.0)) * facing_dir
	var rows: Array = e.get("hull_rows", SubScript.HULL)
	if rows.is_empty():
		rows = SubScript.HULL
	var w := maxi(1, str(rows[0]).length())
	var h := maxi(1, rows.size())
	var cell := Vector2(11.0, 19.0) * sc

	# Hull polygon silhouette scaled from AsciiSub geometry.
	var stern := (-0.6 - (w - 1) * 0.5) * cell.x * signf(facing_dir)
	var bow := ((float(w) - 0.6) - (w - 1) * 0.5) * cell.x * signf(facing_dir)
	var body_h := cell.y * (0.78 if h <= 3 else (0.95 if h <= 4 else 1.25))
	var body := PackedVector2Array()
	var n := 20
	for i in n + 1:
		var u := float(i) / float(n)
		var x := lerpf(stern, bow, u)
		var taper := 1.0 - pow(maxf(0.0, (u - 0.55) / 0.45), 1.6)
		var round_s := sqrt(clampf(u / 0.08, 0.0, 1.0))
		body.append(pos + Vector2(x, -body_h * taper * round_s).rotated(rot))
	for i in range(n, -1, -1):
		var u := float(i) / float(n)
		var x := lerpf(stern, bow, u)
		var taper := 1.0 - pow(maxf(0.0, (u - 0.55) / 0.45), 1.6)
		var round_s := sqrt(clampf(u / 0.08, 0.0, 1.0))
		body.append(pos + Vector2(x, body_h * taper * round_s).rotated(rot))
	body.append(body[0])

	var top_y := (0.0 - (h - 1) * 0.5) * cell.y
	var bot_y := (float(h - 1) - (h - 1) * 0.5) * cell.y
	var cx_fn := func(c: float) -> float: return (c - (w - 1) * 0.5) * cell.x * signf(facing_dir)
	var fw := float(w)
	var sail := PackedVector2Array([
		pos + Vector2(cx_fn.call(fw * 0.225), -body_h * 0.6).rotated(rot),
		pos + Vector2(cx_fn.call(fw * 0.275), top_y - cell.y * 0.55).rotated(rot),
		pos + Vector2(cx_fn.call(fw * 0.6125), top_y - cell.y * 0.55).rotated(rot),
		pos + Vector2(cx_fn.call(fw * 0.70), -body_h * 0.6).rotated(rot),
	])
	var keel := PackedVector2Array([
		pos + Vector2(cx_fn.call(fw * 0.2125), body_h * 0.6).rotated(rot),
		pos + Vector2(cx_fn.call(fw * 0.2875), bot_y + cell.y * 0.5).rotated(rot),
		pos + Vector2(cx_fn.call(fw * 0.60), bot_y + cell.y * 0.5).rotated(rot),
		pos + Vector2(cx_fn.call(fw * 0.675), body_h * 0.6).rotated(rot),
	])

	var hit_t := float(e.get("hit", 0.0))
	var col_mag := Palette.FOAM if hit_t > 0.0 else MINDVIRUS_MAGENTA
	var col_gold := Palette.FOAM if hit_t > 0.0 else Palette.AMBER
	# Chromatic offset inverted Mindvirus + gold outlines.
	var off := Vector2(2.6, -1.8)
	var body_shift := PackedVector2Array()
	for pt in body:
		body_shift.append(pt + off)
	draw_polyline(body_shift, Color(col_gold, 0.78), 1.8, true)
	draw_polyline(body, Color(col_mag, 0.94), 2.1, true)
	draw_polyline(sail, Color(col_gold, 0.82), 1.7, true)
	draw_polyline(keel, Color(col_mag, 0.72), 1.5, true)

	# Scaled inverted ASCII hull glyphs.
	var font := Palette.mono_font
	var glyph_sz := clampi(roundi(18.0 * sc / BOSS_SCALE), 10, 28)
	if font != null and sc >= 0.45:
		for r in h:
			var row_s := str(rows[r])
			for c in w:
				var src_c := c if facing_dir > 0.0 else w - 1 - c
				var ch := row_s[src_c]
				if ch == " ":
					continue
				if facing_dir < 0.0 and SubScript.MIRROR.has(ch):
					ch = str(SubScript.MIRROR[ch])
				var local := Vector2((float(c) - (w - 1) * 0.5) * cell.x, (float(r) - (h - 1) * 0.5) * cell.y).rotated(rot)
				var gcol := Palette.AMBER if ch == "o" else (MINDVIRUS_MAGENTA if (c + r) % 2 == 0 else Palette.AMBER.lerp(Palette.FOAM, 0.25))
				draw_string(font, pos + local + Vector2(-cell.x * 0.35, float(glyph_sz) * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_sz, Color(gcol, 0.88))

	_draw_amber_core(pos, 14.0 * (sc / BOSS_SCALE), hit_t, float(e.get("phase", 0.0)))
