extends "res://scripts/creatures/enemy_base.gd"
## ALEPH, the Metafractal Heart — Secret Run ALEPH-NULL Stratum 9 Boss (GDD §19.4, §20):
## Living crystalline multi-ring Metafractal built from the 100 Cryptic Figures,
## crowned by three interlocking rotating glyph crowns (`א`, `∅`, `∞`).
## Innately Mindvirus-infected (`is_mindvirus_innate() == true`) and cycles every
## 12.0 s through all boss archetypes:
##   0. Kraken Slam tentacles
##   1. Leviathan Gravity Wells + cardioid bulbs
##   2. Voidwhale Darkness Pulse
##   3. Diver Mirror Volleys
## Escalates speed by `Game.recursion_bonus()`, drops top-tier rewards, and emits
## `aleph_defeated` on kill.

signal archetype_changed(archetype_idx: int, archetype_name: String)
signal aleph_defeated

const ARCHETYPE_DURATION := 12.0
const ARCHETYPES: Array[String] = [
	"Kraken Slam",
	"Leviathan Wells",
	"Voidwhale Pulse",
	"Diver Mirror",
]
const CROWN_GLYPHS: Array[String] = ["א", "∅", "∞"]

const BASE_SPEED := 165.0
const BULB_SPEED := 275.0
const GRAVITY_WELL_R := 76.0
const GRAVITY_PULL_R := 260.0
const MAX_ALEPH_BULBS := 4

var arena_center := Vector2.ZERO
var gravity_wells: Array[Dictionary] = []
var tentacles: Array[Dictionary] = []
var darkness_pulses: Array[Dictionary] = []
var last_defeat_summary: Dictionary = {}

var _boss_uid := 1


func enemy_id() -> String:
	return "aleph_heart"


func enemy_id_for_entity(e: Dictionary) -> String:
	var sid := str(e.get("species", "aleph_heart"))
	if sid == "":
		return "aleph_heart"
	return sid


func is_boss() -> bool:
	return true


func is_boss_entity(e: Dictionary) -> bool:
	return str(e.get("species", "aleph_heart")) == "aleph_heart"


func is_mindvirus_innate() -> bool:
	return true


func base_hp() -> float:
	return 960.0


func base_damage() -> float:
	return 34.0


func min_tier() -> int:
	return 6


func max_local_cap() -> int:
	return 10


func ambient_interval() -> float:
	return 120.0


func ambient_spawns() -> bool:
	return false


func spawn_dist_range() -> Vector2:
	return Vector2(500.0, 820.0)


func hit_radius() -> float:
	return 64.0


func _on_world_reset(tide: int) -> void:
	super._on_world_reset(tide)
	_clear_aleph_fx()


func _on_sublevel_changed(t: int, s: int, b: RefCounted) -> void:
	super._on_sublevel_changed(t, s, b)
	_clear_aleph_fx()


func _clear_aleph_fx() -> void:
	gravity_wells.clear()
	tentacles.clear()
	darkness_pulses.clear()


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
	var boss := _active_aleph()
	if boss.is_empty():
		return 0
	return damage_area_typed(boss.get("pos", Vector2.ZERO) as Vector2, 0.0, amount, dmg_type)


func has_active_aleph() -> bool:
	return not _active_aleph().is_empty()


func _active_aleph() -> Dictionary:
	for e in enemies:
		if str(e.get("species", "")) == "aleph_heart" and float(e.get("hp", 0.0)) > 0.0:
			return e
	return {}


func current_archetype(e: Dictionary = {}) -> String:
	var ref := e if not e.is_empty() else _active_aleph()
	if ref.is_empty():
		return ARCHETYPES[0]
	var idx := clampi(int(ref.get("archetype_idx", 0)), 0, ARCHETYPES.size() - 1)
	return ARCHETYPES[idx]


func spawn_near(center: Vector2, n: int) -> void:
	if n <= 0 or has_active_aleph():
		return
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.4
	var pos := _pick_open_spawn(center, spawn_dist_range(), station_safe_r)
	var cyc := int(Game.get("ng_cycle")) if Game != null and Game.get("ng_cycle") != null else 0
	spawn_aleph(pos, cyc)


## Spawn ALEPH, the Metafractal Heart, at Stratum 9 arena center with NG+ cycle scaling.
func spawn_aleph(arena_center_px: Vector2, ng_cycle: int = 0) -> Dictionary:
	var existing := _active_aleph()
	if not existing.is_empty():
		return existing
	arena_center = arena_center_px
	var game_ng := int(Game.get("ng_cycle")) if Game != null and Game.get("ng_cycle") != null else 0
	var eff_ng := maxi(maxi(0, ng_cycle), game_ng)
	var base_t := maxi(6, active_tier())
	var cycle_t := 6 + eff_ng * 5
	var tier := maxi(base_t, cycle_t)
	var pos := arena_center_px
	if sub != null and sub.position.distance_to(arena_center_px) < 120.0:
		pos = _pick_open_spawn(arena_center_px, Vector2(280.0, 440.0), 0.0)
	var boss := _make_aleph(pos, tier, eff_ng)
	enemies.append(boss)
	archetype_changed.emit(0, ARCHETYPES[0])
	return boss


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var cyc := int(Game.get("ng_cycle")) if Game != null and Game.get("ng_cycle") != null else 0
	return _make_aleph(pos, maxi(6, tier), cyc)


func _make_aleph(pos: Vector2, tier: int, eff_ng: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	var rec_bonus := _compute_recursion_speed(eff_ng)
	var bid := _boss_uid
	_boss_uid += 1
	var mhp := base_hp() * hp_mult
	e["species"] = "aleph_heart"
	e["is_boss"] = true
	e["boss_uid"] = bid
	e["tier"] = tier
	e["ng_cycle"] = eff_ng
	e["base_rec_bonus"] = rec_bonus
	e["speed_mult"] = rec_bonus
	e["hp"] = mhp
	e["max_hp"] = mhp
	e["hit_radius"] = hit_radius()
	e["mindvirus"] = true
	e["archetype_idx"] = 0
	e["archetype_name"] = ARCHETYPES[0]
	e["archetype_t"] = 0.0
	e["archetype_cd"] = 1.2
	e["crown_angles"] = [0.0, TAU / 3.0, 2.0 * TAU / 3.0]
	e["heading"] = (sub.position - pos).angle() if sub != null else PI
	return e


func _compute_recursion_speed(eff_ng: int = 0) -> float:
	var game_rec := 1.0
	if Game != null and Game.has_method("recursion_bonus"):
		game_rec = float(Game.call("recursion_bonus"))
	return maxf(game_rec, pow(1.07, float(maxi(0, eff_ng))))


func _spawn_aleph_bulb(parent: Dictionary, tier: int) -> void:
	var cnt := 0
	for other in enemies:
		if str(other.get("species", "")) == "aleph_bulb" and float(other.get("hp", 0.0)) > 0.0:
			cnt += 1
	if cnt >= MAX_ALEPH_BULBS:
		return
	var ang := randf() * TAU
	var ppos: Vector2 = parent.get("pos", Vector2.ZERO) as Vector2
	var bpos := ppos + Vector2.RIGHT.rotated(ang) * 78.0
	var hp := 36.0 * WorldLawsScript.enemy_hp_mult(tier)
	enemies.append({
		"species": "aleph_bulb",
		"is_minion": true,
		"skip_bestiary": true,
		"parent_uid": int(parent.get("boss_uid", 0)),
		"pos": bpos,
		"vel": Vector2.RIGHT.rotated(ang) * 165.0,
		"hp": hp,
		"max_hp": hp,
		"hit_radius": 20.0,
		"phase": randf() * TAU,
		"hit": 0.0,
		"stun_t": 0.0,
		"cd": 1.0,
		"rarity": "normal",
		"affixes": [],
		"dmg_mult": 1.0,
		"mindvirus": true,
	})


func _on_killed(e: Dictionary) -> void:
	if str(e.get("species", "")) != "aleph_heart":
		return
	var tier := int(e.get("tier", maxi(6, active_tier())))
	e["skip_bestiary"] = true
	if Game != null and Game.has_method("record_bestiary"):
		Game.call("record_bestiary", "aleph_heart", false, true)
	_clear_aleph_fx()

	var puid := int(e.get("boss_uid", 0))
	for other in enemies:
		if other != e and int(other.get("parent_uid", -1)) == puid:
			other["hp"] = 0.0
			other["skip_bestiary"] = true

	last_defeat_summary = {
		"enemy_id": "aleph_heart",
		"tier": tier,
		"ng_cycle": int(e.get("ng_cycle", 0)),
		"speed_mult": float(e.get("speed_mult", 1.0)),
	}
	if Game != null:
		Game.set_meta("aleph_boss_defeated", last_defeat_summary)
	aleph_defeated.emit()


func _drop_special_loot(e: Dictionary, tier: int) -> void:
	if str(e.get("species", "")) != "aleph_heart":
		return
	_grant_voidic_gas(6)
	var epos: Vector2 = e.get("pos", arena_center) as Vector2
	if loot_drops != null and is_instance_valid(loot_drops):
		if loot_drops.has_method("spawn_crystal"):
			loot_drops.call("spawn_crystal", epos + Vector2(-28.0, 0.0), maxi(6, tier), 4)
		if loot_drops.has_method("spawn_artifact"):
			loot_drops.call("spawn_artifact", epos + Vector2(28.0, 0.0), maxi(6, tier), true)


func _process(delta: float) -> void:
	_step_gravity_wells(delta)
	_step_tentacles(delta)
	_step_darkness_pulses(delta)
	super._process(delta)


func _step_gravity_wells(delta: float) -> void:
	for i in range(gravity_wells.size() - 1, -1, -1):
		var w := gravity_wells[i]
		w["life"] = float(w.get("life", 0.0)) - delta
		if float(w["life"]) <= 0.0:
			gravity_wells.remove_at(i)
			continue
		if sub == null or Game.docked:
			continue
		var wpos: Vector2 = w.get("pos", Vector2.ZERO) as Vector2
		var to_w := wpos - sub.position
		var dist := to_w.length()
		if dist < GRAVITY_PULL_R and dist > 4.0:
			var vel: Variant = sub.get("velocity")
			if vel is Vector2:
				sub.set("velocity", (vel as Vector2) + to_w.normalized() * 225.0 * delta)
		w["tick"] = float(w.get("tick", 0.0)) - delta
		if dist <= GRAVITY_WELL_R and float(w["tick"]) <= 0.0:
			w["tick"] = 0.45
			_damage_sub_resolved(float(w.get("dmg", 20.0)) * 0.5, "krill_bite", true, "aleph_heart")


func _step_tentacles(delta: float) -> void:
	for i in range(tentacles.size() - 1, -1, -1):
		var tn := tentacles[i]
		var prev_t := float(tn.get("t", 0.0))
		var next_t := prev_t + delta * float(tn.get("speed_mult", 1.0))
		tn["t"] = next_t
		var windup := float(tn.get("windup", 0.65))
		var dur := float(tn.get("duration", 1.25))
		if prev_t < windup and next_t >= windup and not bool(tn.get("slammed", false)):
			tn["slammed"] = true
			if sub != null and not Game.docked:
				var origin: Vector2 = tn.get("origin", Vector2.ZERO) as Vector2
				var tip: Vector2 = tn.get("tip", origin) as Vector2
				var d := _dist_to_segment(sub.position, origin, tip)
				if d <= 34.0:
					_damage_sub_resolved(float(tn.get("dmg", 28.0)), "krill_bite", true, "aleph_heart")
		if next_t >= dur:
			tentacles.remove_at(i)


func _step_darkness_pulses(delta: float) -> void:
	for i in range(darkness_pulses.size() - 1, -1, -1):
		var dp := darkness_pulses[i]
		dp["life"] = float(dp.get("life", 0.0)) - delta
		if float(dp["life"]) <= 0.0:
			darkness_pulses.remove_at(i)
			continue
		var prog := 1.0 - float(dp["life"]) / maxf(0.01, float(dp.get("max_life", 1.4)))
		var r := lerpf(32.0, float(dp.get("max_r", 420.0)), prog)
		dp["radius"] = r
		if sub != null and not Game.docked and not bool(dp.get("hit_done", false)):
			var d := sub.position.distance_to(dp.get("pos", Vector2.ZERO) as Vector2)
			if absf(d - r) <= 20.0:
				dp["hit_done"] = true
				_damage_sub_resolved(float(dp.get("dmg", 26.0)), "krill_bite", true, "aleph_heart")


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 1e-4:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	var sid := str(e.get("species", "aleph_heart"))
	if sid == "aleph_bulb":
		return _step_aleph_bulb(e, delta, tier)
	return _step_aleph_heart(e, delta, tier)


func _step_aleph_heart(e: Dictionary, delta: float, tier: int) -> bool:
	var rec := maxf(_compute_recursion_speed(int(e.get("ng_cycle", 0))), float(e.get("base_rec_bonus", 1.0)))
	e["speed_mult"] = rec
	e["phase"] = float(e.get("phase", 0.0)) + delta * 1.6 * rec
	e["cd"] = maxf(0.0, float(e.get("cd", 0.0)) - delta)

	# Rotate the three interlocking glyph crowns (א, ∅, ∞).
	var crowns: Array = e.get("crown_angles", [0.0, TAU / 3.0, 2.0 * TAU / 3.0])
	if crowns.size() >= 3:
		crowns[0] = float(crowns[0]) + delta * 0.95 * rec
		crowns[1] = float(crowns[1]) - delta * 1.25 * rec
		crowns[2] = float(crowns[2]) + delta * 1.65 * rec
		e["crown_angles"] = crowns

	# Timed 12.0s archetype rotation.
	var arch_t := float(e.get("archetype_t", 0.0)) + delta
	if arch_t >= ARCHETYPE_DURATION:
		arch_t -= ARCHETYPE_DURATION
		var next_idx := (int(e.get("archetype_idx", 0)) + 1) % ARCHETYPES.size()
		e["archetype_idx"] = next_idx
		e["archetype_name"] = ARCHETYPES[next_idx]
		e["archetype_cd"] = 0.45
		archetype_changed.emit(next_idx, ARCHETYPES[next_idx])
	e["archetype_t"] = arch_t

	var epos: Vector2 = e.get("pos", arena_center) as Vector2
	var to_sub := sub.position - epos
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	e["heading"] = dir.angle()

	var orbit := dir.orthogonal() * sin(float(e["phase"]) * 0.45)
	var desired := (dir * clampf((dist - 280.0) * 0.8, -140.0, 210.0) + orbit * 145.0).limit_length(BASE_SPEED * rec)
	e["vel"] = (e.get("vel", Vector2.ZERO) as Vector2).lerp(desired, 1.0 - exp(-3.4 * delta))
	e["pos"] = _advect_move(epos, e["vel"] as Vector2, delta, true)

	e["archetype_cd"] = float(e.get("archetype_cd", 0.8)) - delta
	if float(e["archetype_cd"]) <= 0.0 and dist < 1050.0:
		_trigger_archetype_attack(e, dir, tier, rec)

	if (e.pos as Vector2).distance_to(sub.position) <= float(e.get("hit_radius", 64.0)) + SUB_HIT_RADIUS and float(e.cd) <= 0.0:
		e["cd"] = 0.85 / rec
		_damage_sub(scaled_damage(tier), "krill_bite", e)
	return true


func _trigger_archetype_attack(e: Dictionary, dir: Vector2, tier: int, rec: float) -> void:
	var idx := int(e.get("archetype_idx", 0))
	var epos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
	var dmg := scaled_damage(tier)
	match idx:
		0:
			# Kraken Slam tentacles.
			e["archetype_cd"] = 1.9 / rec
			var base_ang := dir.angle()
			for k in 4:
				var ang := base_ang + (float(k) - 1.5) * 0.44
				tentacles.append({
					"origin": epos,
					"tip": epos + Vector2.RIGHT.rotated(ang) * 340.0,
					"t": 0.0,
					"windup": 0.62 / rec,
					"duration": 1.22 / rec,
					"speed_mult": rec,
					"dmg": dmg * 0.88,
					"slammed": false,
				})
		1:
			# Leviathan Gravity Wells + cardioid bulbs.
			e["archetype_cd"] = 2.4 / rec
			_spawn_aleph_bulb(e, tier)
			gravity_wells.append({
				"pos": sub.position + Vector2(randf_range(-56.0, 56.0), randf_range(-56.0, 56.0)),
				"life": 4.2,
				"max_life": 4.2,
				"dmg": dmg * 0.72,
				"tick": 0.25,
			})
			_spawn_projectile(epos, dir * 340.0 * rec, dmg * 0.65, 2.4, 10.0, "chevron", Palette.TEAL)
		2:
			# Voidwhale Darkness Pulse.
			e["archetype_cd"] = 2.1 / rec
			darkness_pulses.append({
				"pos": epos,
				"radius": 32.0,
				"max_r": 440.0,
				"life": 1.35 / rec,
				"max_life": 1.35 / rec,
				"dmg": dmg * 0.82,
				"hit_done": false,
			})
			for off in [-0.28, 0.0, 0.28]:
				_spawn_projectile(epos, dir.rotated(off) * 320.0 * rec, dmg * 0.62, 2.3, 10.0, "pulse_sq", Palette.VIOLET)
		_:
			# Diver Mirror Volleys.
			e["archetype_cd"] = 1.35 / rec
			_spawn_projectile(epos, Vector2.ZERO, dmg * 0.78, 1.05, 290.0, "ring", MINDVIRUS_MAGENTA)
			for off in [-0.30, -0.15, 0.0, 0.15, 0.30]:
				var col := Palette.AMBER if is_zero_approx(off) else MINDVIRUS_MAGENTA
				_spawn_projectile(epos, dir.rotated(off) * 400.0 * rec, dmg * 0.56, 2.3, 9.5, "chevron", col)


func _step_aleph_bulb(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.get("phase", 0.0)) + delta * 4.2
	e["cd"] = maxf(0.0, float(e.get("cd", 0.0)) - delta)
	var epos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
	var to_sub := sub.position - epos
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	var weave := dir.orthogonal() * sin(float(e["phase"])) * 0.5
	e["vel"] = (e.get("vel", Vector2.ZERO) as Vector2).lerp((dir + weave).normalized() * BULB_SPEED, 1.0 - exp(-4.0 * delta))
	e["pos"] = _advect_move(epos, e["vel"] as Vector2, delta, true)
	if (e.pos as Vector2).distance_to(sub.position) < 28.0 and float(e["cd"]) <= 0.0:
		e["cd"] = 0.85
		_damage_sub(scaled_damage(tier) * 0.4, "krill_bite", e)
	return true


func _draw() -> void:
	_draw_gravity_wells()
	_draw_darkness_pulses()
	_draw_tentacles()
	super._draw()


func _draw_gravity_wells() -> void:
	for w in gravity_wells:
		var pos: Vector2 = w.get("pos", Vector2.ZERO) as Vector2
		var alpha := clampf(float(w.get("life", 0.0)) / maxf(0.01, float(w.get("max_life", 4.2))), 0.0, 1.0)
		draw_circle(pos, GRAVITY_WELL_R * 0.48, Color(Palette.VIOLET_DEEP, 0.38 * alpha))
		for k in 3:
			var a := Depth.time * (2.6 + float(k)) + float(k) * 2.0
			draw_arc(pos, GRAVITY_WELL_R * (0.4 + 0.25 * float(k)), a, a + PI * 1.25, 16, Color(Palette.VIOLET, 0.82 * alpha), 1.4, true)


func _draw_darkness_pulses() -> void:
	for dp in darkness_pulses:
		var pos: Vector2 = dp.get("pos", Vector2.ZERO) as Vector2
		var r := float(dp.get("radius", 32.0))
		var alpha := clampf(float(dp.get("life", 0.0)) / maxf(0.01, float(dp.get("max_life", 1.35))), 0.0, 1.0)
		draw_circle(pos, r * 0.55, Color(0.02, 0.01, 0.05, 0.42 * alpha))
		draw_arc(pos, r, 0.0, TAU, 32, Color(Palette.VIOLET, 0.88 * alpha), 2.4, true)
		draw_arc(pos, maxf(8.0, r - 12.0), 0.0, TAU, 28, Color(MINDVIRUS_MAGENTA, 0.65 * alpha), 1.4, true)


func _draw_tentacles() -> void:
	for tn in tentacles:
		var origin: Vector2 = tn.get("origin", Vector2.ZERO) as Vector2
		var tip: Vector2 = tn.get("tip", origin) as Vector2
		var t := float(tn.get("t", 0.0))
		var windup := float(tn.get("windup", 0.62))
		var dur := float(tn.get("duration", 1.22))
		if t < windup:
			var charge := clampf(t / maxf(0.01, windup), 0.0, 1.0)
			draw_line(origin, tip, Color(Palette.AMBER, 0.35 + 0.45 * charge), 1.4, true)
			draw_arc(tip, 14.0 * (1.2 - charge * 0.5), 0.0, TAU, 12, Color(Palette.AMBER, 0.75), 1.3, true)
		else:
			var fade := clampf(1.0 - (t - windup) / maxf(0.01, dur - windup), 0.0, 1.0)
			var pts := PackedVector2Array()
			var dir := (tip - origin)
			var orth := dir.orthogonal().normalized()
			for s in 9:
				var u := float(s) / 8.0
				var wave := sin(u * PI * 2.5 + Depth.time * 18.0) * 16.0 * (1.0 - u * 0.4)
				pts.append(origin.lerp(tip, u) + orth * wave)
			draw_polyline(pts, Color(MINDVIRUS_MAGENTA, 0.92 * fade), 2.8, true)
			draw_polyline(pts, Color(Palette.FOAM, 0.7 * fade), 1.2, true)


func _draw_entity(e: Dictionary) -> void:
	if str(e.get("species", "")) == "aleph_bulb":
		var bpos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
		var bcol := Palette.AMBER if float(e.get("hit", 0.0)) > 0.0 else Palette.TEAL
		draw_arc(bpos, 17.0, 0.0, TAU, 16, Color(bcol, 0.9), 1.4, true)
		_draw_amber_core(bpos, 5.2, float(e.get("hit", 0.0)), float(e.get("phase", 0.0)))
		return
	_draw_aleph_heart(e)


func _draw_aleph_heart(e: Dictionary) -> void:
	var pos: Vector2 = e.get("pos", Vector2.ZERO) as Vector2
	var hit_t := float(e.get("hit", 0.0))
	var ph := float(e.get("phase", 0.0))
	var col_outer := Palette.AMBER if hit_t > 0.0 else Palette.FOAM
	var col_mid := Palette.AMBER if hit_t > 0.0 else MINDVIRUS_MAGENTA
	var col_inner := Palette.AMBER if hit_t > 0.0 else Palette.TEAL

	# Living crystalline multi-ring Metafractal geometry.
	var outer_pts := PackedVector2Array()
	for k in 13:
		var a := ph * 0.35 + TAU * float(k % 12) / 12.0
		var r := 74.0 if (k % 2 == 0) else 52.0
		outer_pts.append(pos + Vector2.RIGHT.rotated(a) * r)
	draw_polyline(outer_pts, Color(col_outer, 0.88), 1.8, true)

	var mid_pts := PackedVector2Array()
	for k in 9:
		var a := -ph * 0.55 + TAU * float(k % 8) / 8.0
		var r := 50.0 if (k % 2 == 0) else 34.0
		mid_pts.append(pos + Vector2.RIGHT.rotated(a) * r)
	draw_polyline(mid_pts, Color(col_mid, 0.86), 1.6, true)

	var inner_pts := PackedVector2Array()
	for k in 7:
		var a := ph * 0.85 + TAU * float(k % 6) / 6.0
		inner_pts.append(pos + Vector2.RIGHT.rotated(a) * 28.0)
	draw_polyline(inner_pts, Color(col_inner, 0.9), 1.4, true)

	# Three interlocking rotating glyph crowns: א, ∅, ∞.
	var crowns: Array = e.get("crown_angles", [0.0, TAU / 3.0, 2.0 * TAU / 3.0])
	var crown_radii := [86.0, 64.0, 42.0]
	var crown_counts := [6, 5, 4]
	var crown_cols := [Palette.FOAM, MINDVIRUS_MAGENTA, Palette.AMBER]
	var crown_tilts := [0.0, 0.52, -0.52]
	var font := Palette.mono_font
	for c_idx in 3:
		var rot := float(crowns[c_idx]) if c_idx < crowns.size() else 0.0
		var rad: float = crown_radii[c_idx]
		var ccol: Color = crown_cols[c_idx]
		var tilt_a: float = crown_tilts[c_idx]
		draw_arc(pos, rad, rot, rot + PI * 1.55, 22, Color(ccol, 0.55), 1.25, true)
		if font != null:
			var glyph := CROWN_GLYPHS[c_idx]
			var cnt: int = crown_counts[c_idx]
			for g in cnt:
				var ga := rot + TAU * float(g) / float(cnt)
				var raw_off := Vector2(cos(ga) * rad, sin(ga) * rad * 0.82).rotated(tilt_a)
				draw_string(font, pos + raw_off + Vector2(-6.0, 6.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(ccol, 0.94))

	if font != null:
		var lbl := "ALEPH :: %s" % current_archetype(e).to_upper()
		draw_string(font, pos + Vector2(-72.0, -96.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Palette.AMBER, 0.9))

	_draw_amber_core(pos, 14.5, hit_t, ph)
