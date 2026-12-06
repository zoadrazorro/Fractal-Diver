extends Node2D
## Sonar ping: an expanding ring of ( ) ~ glyphs that lights up the reef shader,
## reveals stealthed enemies (Julia Anglers, Null Moths), and records Bestiary scans (GDD §19.1).

signal sonar_pinged(origin_px: Vector2, radius_px: float)

const DURATION := 1.7
const MAX_RADIUS := 1150.0
const COOLDOWN := 0.8
const FONT_SIZE := 20
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")
const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")
const SkillTreesScript := preload("res://scripts/fitting/skill_trees.gd")

var sub: Node2D
var enemy_nodes: Array[Node2D] = []
var descent_cryptids: Node2D
var origin := Vector2.ZERO
var radius := 0.0
var alpha := 0.0

var _t := -1.0
var _cool := 0.0
var _ping_id: int = 0
var _last_seen_t: float = -1.0
var _notified_1arg: Array[Node2D] = []
var _echo_blips: Array[Dictionary] = []
var _first_contact_popups: Array[Dictionary] = []


func effective_max_radius() -> float:
	var mult := 1.0
	if sub != null:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.get("sonar_range_mult") != null:
			mult = float(fit.get("sonar_range_mult"))
		var raw_sk: Variant = Game.get("skill_ranks")
		if fit == null or (raw_sk is Dictionary and fit.get("skill_ranks") != raw_sk):
			var raw_mm: Variant = Game.get("module_mastery")
			var raw_ng: Variant = Game.get("ng_cycle")
			var sk: Dictionary = raw_sk if raw_sk is Dictionary else {}
			var mm: Dictionary = {}
			if raw_mm is Dictionary:
				for mk in (raw_mm as Dictionary):
					var mv: Variant = (raw_mm as Dictionary)[mk]
					mm[mk] = int((mv as Dictionary).get("level", 0)) if mv is Dictionary else int(mv)
			var ng: int = int(raw_ng) if raw_ng != null else 0
			var bon := SkillTreesScript.compute_bonuses(sk, mm, "diver", ng)
			mult = maxf(mult, float(bon.get("sonar_range_mult", 1.0)))
	return MAX_RADIUS * maxf(0.5, mult)


func effective_cooldown() -> float:
	var cd_mult := 1.0
	var in_art := Game.has_method("in_artifact") and bool(Game.call("in_artifact"))
	if in_art:
		var art: Variant = Game.get("active_artifact")
		var has_lightless := false
		if art is Dictionary:
			var mods: Variant = (art as Dictionary).get("modifiers", [])
			if mods is Array:
				var mod_arr := mods as Array
				var summary := ArtifactSystemScript.modifier_summary(mod_arr)
				cd_mult = float(summary.get("sonar_cd_mult", 1.0))
				for raw in mod_arr:
					var mid := str((raw as Dictionary).get("id", "")) if raw is Dictionary else str(raw)
					if mid == "lightless":
						has_lightless = true
						break
		if sub != null and sub.get("artifact_mods") is Dictionary:
			var am := sub.get("artifact_mods") as Dictionary
			if not has_lightless and bool(am.get("lightless", false)):
				has_lightless = true
			elif am.has("sonar_cd_mult") and is_equal_approx(cd_mult, 1.0):
				cd_mult = float(am.get("sonar_cd_mult", 1.0))
		if has_lightless:
			# GDD §5.5: Lightless halves sonar cooldown (-50%), overriding the +25% artifact summary.
			cd_mult = (cd_mult / 1.25) * 0.50
	return COOLDOWN * clampf(cd_mult, 0.2, 2.0)


func trigger_ping() -> bool:
	if _cool > 0.0 or not sub or Game.docked or bool(Game.get("descent_active")):
		return false
	Game.note("sonar_pings")
	AgentSystemScript.record_event("sonar", 1)
	origin = sub.position
	_t = 0.0
	radius = 0.0
	alpha = 1.0
	_cool = effective_cooldown()
	_ping_id += 1
	_notified_1arg.clear()
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.call("play_sfx", "sonar_ping", 0.03, 0.0)
	sonar_pinged.emit(origin, effective_max_radius())
	if int(Game.stats.get("sonar_pings", 0)) >= 21 and Game.has_method("evaluate_riddle_unlocks"):
		Game.bestiary_riddle_flags["sonar_echo_riddle"] = true
		Game.evaluate_riddle_unlocks()
	return true


func _collect_enemy_managers() -> Array[Node2D]:
	var list: Array[Node2D] = []
	for m in enemy_nodes:
		if m != null and is_instance_valid(m) and not (m in list):
			list.append(m)
	if descent_cryptids != null and is_instance_valid(descent_cryptids) and not (descent_cryptids in list):
		list.append(descent_cryptids)
	var p := get_parent()
	if p != null:
		var p_nodes: Variant = p.get("enemy_nodes")
		if p_nodes is Array:
			for m2 in (p_nodes as Array):
				if m2 is Node2D and is_instance_valid(m2) and not (m2 in list):
					list.append(m2 as Node2D)
		var dm: Variant = p.get("descent_mode")
		if dm is Node and is_instance_valid(dm):
			var cr: Variant = (dm as Node).get("cryptids")
			if cr is Node2D and is_instance_valid(cr) and not (cr in list):
				list.append(cr as Node2D)
		for ch in p.get_children():
			if ch is Node2D and is_instance_valid(ch) and not (ch in list):
				if ch.has_method("reveal_sonar") or (ch.has_method("nearest") and (ch.has_method("damage_area") or ch.has_method("damage_area_typed") or ch.has_method("nearest_blowhole"))):
					list.append(ch as Node2D)
	return list


func _skill_bonuses() -> Dictionary:
	if sub != null:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.get("skill_bonuses") is Dictionary:
			return fit.get("skill_bonuses") as Dictionary
	return {}


func _sweep_ping_enemies() -> void:
	var sk := _skill_bonuses()
	var deep_echo := bool(sk.get("deep_echo", false))
	var stun_fauna := bool(sk.get("sonar_stuns_fauna", false))
	var mgrs := _collect_enemy_managers()
	for mgr in mgrs:
		if mgr.has_method("on_player_sonar_ping"):
			mgr.call("on_player_sonar_ping", origin, radius)
		if mgr.has_method("reveal_sonar"):
			var argc := mgr.get_method_argument_count("reveal_sonar")
			if argc >= 2:
				mgr.call("reveal_sonar", origin, radius)
			elif not (mgr in _notified_1arg):
				_notified_1arg.append(mgr)
				if argc == 1:
					mgr.call("reveal_sonar", 3.5)
				else:
					mgr.call("reveal_sonar")

		var list_var: Variant = mgr.get("enemies")
		if list_var is Array:
			for raw in (list_var as Array):
				if not (raw is Dictionary):
					continue
				var e := raw as Dictionary
				if float(e.get("hp", 0.0)) <= 0.0:
					continue
				var epos: Vector2 = e.get("pos", Vector2.ZERO)
				if origin.distance_to(epos) > radius:
					continue
				var was_stealth := bool(e.get("stealthed", false)) or str(e.get("state", "")) == "lurk"
				if was_stealth:
					e["stealthed"] = false
					e["sonar_outline_t"] = 3.5
					e["hit"] = maxf(float(e.get("hit", 0.0)), 0.9)
				if was_stealth or (deep_echo and bool(e.get("mindvirus", false))):
					_add_echo_blip(epos, float(e.get("hit_radius", 18.0)), bool(e.get("mindvirus", false)))
				if int(e.get("_sonar_ping_id", 0)) != _ping_id:
					e["_sonar_ping_id"] = _ping_id
					if stun_fauna and not bool(e.get("is_boss", false)) and not bool(e.get("is_miniboss", false)) and float(e.get("max_hp", 0.0)) <= 60.0:
						e["stun_t"] = maxf(float(e.get("stun_t", 0.0)), 0.65)
					_record_entity_scan(mgr, e, epos)

		var krill_var: Variant = mgr.get("krill")
		if krill_var is Array:
			for raw_k in (krill_var as Array):
				if not (raw_k is Dictionary):
					continue
				var k := raw_k as Dictionary
				if float(k.get("hp", 0.0)) <= 0.0:
					continue
				var kpos: Vector2 = k.get("pos", Vector2.ZERO)
				if origin.distance_to(kpos) > radius:
					continue
				if int(k.get("_sonar_ping_id", 0)) != _ping_id:
					k["_sonar_ping_id"] = _ping_id
					if stun_fauna:
						k["stun_t"] = maxf(float(k.get("stun_t", 0.0)), 0.65)
					_record_entity_scan(mgr, k, kpos, "koch_krill")


func _add_echo_blip(pos: Vector2, rad: float, is_mv: bool) -> void:
	for b in _echo_blips:
		if (b.pos as Vector2).distance_to(pos) < 12.0:
			b["t"] = 3.0
			return
	_echo_blips.append({"pos": pos, "r": rad + 6.0, "t": 3.0, "mv": is_mv})


func _record_entity_scan(mgr: Node2D, e: Dictionary, pos: Vector2, fallback_eid: String = "") -> void:
	if bool(e.get("skip_bestiary", false)):
		return
	var eid := fallback_eid
	if eid == "":
		if mgr.has_method("enemy_id_for_entity"):
			eid = str(mgr.call("enemy_id_for_entity", e))
		elif str(e.get("species", "")) != "":
			eid = str(e.get("species", ""))
		elif mgr.has_method("enemy_id"):
			eid = str(mgr.call("enemy_id"))
	if eid == "":
		return
	var log_v: Variant = Game.get("bestiary_log")
	var first_contact := (log_v is Dictionary) and not (log_v as Dictionary).has(eid)
	if Game.has_method("record_bestiary"):
		Game.call("record_bestiary", eid, true, false)
	if first_contact:
		if Game.has_method("add_xp"):
			Game.call("add_xp", 15, "first_contact_" + eid)
		_first_contact_popups.append({
			"pos": pos,
			"text": "FIRST CONTACT: %s" % eid.replace("_", " ").to_upper(),
			"t": 2.4,
		})


func _process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if Input.is_action_just_pressed("sonar"):
		trigger_ping()
	if _t >= 0.0:
		if _t < _last_seen_t or _ping_id == 0:
			_ping_id += 1
			_notified_1arg.clear()
		_last_seen_t = _t
		_t += delta
		var k := _t / DURATION
		if k >= 1.0:
			_t = -1.0
			_last_seen_t = -1.0
			alpha = 0.0
		else:
			radius = effective_max_radius() * (1.0 - pow(1.0 - k, 2.2))
			alpha = 1.0 - k
			_sweep_ping_enemies()
	else:
		_last_seen_t = -1.0

	for i in range(_echo_blips.size() - 1, -1, -1):
		_echo_blips[i].t = float(_echo_blips[i].t) - delta
		if float(_echo_blips[i].t) <= 0.0:
			_echo_blips.remove_at(i)
	for i in range(_first_contact_popups.size() - 1, -1, -1):
		_first_contact_popups[i].t = float(_first_contact_popups[i].t) - delta
		if float(_first_contact_popups[i].t) <= 0.0:
			_first_contact_popups.remove_at(i)

	origin = Depth.bloom(origin)
	queue_redraw()


## Shader parameters in field units.
func field_pos() -> Vector2:
	return Depth.to_field(origin)


func field_radius() -> float:
	return radius / AbyssField.UNIT


func _draw() -> void:
	var font := Palette.mono_font
	for b in _echo_blips:
		var a := clampf(float(b.t) / 3.0, 0.0, 1.0)
		var col := Palette.FOAM if not bool(b.mv) else Palette.AMBER
		draw_arc(b.pos as Vector2, float(b.r), 0.0, TAU, 20, Color(col, 0.75 * a), 1.4, true)
		draw_string(font, (b.pos as Vector2) + Vector2(-10, -float(b.r) - 6.0), "(~)",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Palette.TEAL, 0.85 * a))

	for fp in _first_contact_popups:
		var kf := clampf(float(fp.t) / 2.4, 0.0, 1.0)
		var rise := (1.0 - kf) * 32.0
		draw_string(font, (fp.pos as Vector2) + Vector2(-84, -36 - rise), str(fp.text),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Palette.FOAM, kf))

	if alpha <= 0.0:
		return
	var count := maxi(12, int(TAU * radius / 26.0))
	for i in count:
		var a := TAU * i / count
		var dir := Vector2.RIGHT.rotated(a)
		var ch := "~"
		if absf(dir.x) > 0.7:
			ch = ")" if dir.x > 0.0 else "("
		var col := Color(Palette.TEAL, alpha).lerp(Color(Palette.FOAM, alpha), 0.3 * alpha)
		draw_string(font, origin + dir * radius + Vector2(-6, 7), ch,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
