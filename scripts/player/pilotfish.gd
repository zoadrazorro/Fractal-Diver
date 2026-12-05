extends Node2D
## Drone Bay controller (GDD §12.3):
##   - Pilotfish ("drone" / "pilotfish"): combat escort, faster cadence when carrying cargo.
##   - Remora ("remora_drone"): periodically auto-mines unmined deposits within 360 px at 40%-60% yield.
##   - Cleaner Wrasse ("wrasse_drone"): regenerates sub.armor (+4.0/s, x1.25 with Repair mastery).
##   - Lantern Drone ("lantern_drone"): illuminates hull and reveals stealthed enemies within 400 px.

const SkillTreesScript := preload("res://scripts/fitting/skill_trees.gd")

const ORBIT_R := 95.0
const RANGE := 540.0
const FIRE_EVERY := 0.65
const ESCORT_FIRE_EVERY := 0.50
const DAMAGE := 9.0
const REMORA_RANGE := 360.0
const REMORA_INTERVAL := 1.8
const WRASSE_ARMOR_PER_S := 4.0
const LANTERN_REVEAL_RANGE := 400.0

var sub: Node2D
var krill: Node2D
var enemy_nodes: Array[Node2D] = []
var deposits: Node2D

var _angle := 0.0
var _cd := 0.0
var _remora_cd := 0.0
var _target: Dictionary = {}
var _tracer: Array = []          # [from, to, t]
var _remora_tracer: Array = []   # [from, to, t]


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _active_enemies() -> Array[Node2D]:
	var list: Array[Node2D] = []
	if not enemy_nodes.is_empty():
		for m in enemy_nodes:
			if m != null and is_instance_valid(m) and not (m in list):
				list.append(m)
	elif krill != null and is_instance_valid(krill):
		list.append(krill)
	var p := get_parent()
	if p != null:
		var p_nodes: Variant = p.get("enemy_nodes")
		if p_nodes is Array:
			for m2 in (p_nodes as Array):
				if m2 is Node2D and is_instance_valid(m2) and not (m2 in list):
					list.append(m2 as Node2D)
		for ch in p.get_children():
			if ch is Node2D and is_instance_valid(ch) and not (ch in list):
				if ch.has_method("nearest") and (ch.has_method("damage_area") or ch.has_method("damage_area_typed")):
					if ch.get("divers") == null:
						list.append(ch as Node2D)
	return list


func _active_deposits() -> Node2D:
	if deposits != null and is_instance_valid(deposits):
		return deposits
	var p := get_parent()
	if p != null:
		var dep: Variant = p.get("deposits")
		if dep is Node2D and is_instance_valid(dep):
			deposits = dep as Node2D
			return deposits
	return null


func _nearest_enemy(at: Vector2, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_dist
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr) or not mgr.has_method("nearest"):
			continue
		var cand: Dictionary = mgr.call("nearest", at, bd)
		if not cand.is_empty() and cand.has("pos"):
			if cand.has("hostile") and not bool(cand.get("hostile", false)):
				continue
			var d := at.distance_to(cand.pos as Vector2)
			if d < bd:
				bd = d
				best = cand
	return best


func _fitted_mods() -> Array:
	var mods: Variant = Game.get("fitted_modules")
	return mods as Array if mods is Array else []


func _has_combat_drone() -> bool:
	if Game.upgrade == "drone":
		return true
	var mods := _fitted_mods()
	return ("drone" in mods) or ("pilotfish" in mods) or ("pilotfish_drone" in mods)


func _has_remora() -> bool:
	var mods := _fitted_mods()
	return ("remora_drone" in mods) or ("remora" in mods)


func _has_wrasse() -> bool:
	var mods := _fitted_mods()
	return ("wrasse_drone" in mods) or ("wrasse" in mods)


func _has_lantern() -> bool:
	var mods := _fitted_mods()
	return ("lantern_drone" in mods) or ("lantern" in mods)


func _has_drone() -> bool:
	return _has_combat_drone() or _has_remora() or _has_wrasse() or _has_lantern()


func _skill_bonuses() -> Dictionary:
	var raw_sk: Variant = Game.get("skill_ranks")
	if sub != null:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.get("skill_bonuses") is Dictionary:
			if not (raw_sk is Dictionary) or fit.get("skill_ranks") == raw_sk:
				return fit.get("skill_bonuses") as Dictionary
	var raw_mm: Variant = Game.get("module_mastery")
	var raw_ng: Variant = Game.get("ng_cycle")
	var sk: Dictionary = raw_sk if raw_sk is Dictionary else {}
	var mm: Dictionary = {}
	if raw_mm is Dictionary:
		for mk in (raw_mm as Dictionary):
			var mv: Variant = (raw_mm as Dictionary)[mk]
			mm[mk] = int((mv as Dictionary).get("level", 0)) if mv is Dictionary else int(mv)
	var ng: int = int(raw_ng) if raw_ng != null else 0
	return SkillTreesScript.compute_bonuses(sk, mm, "diver", ng)


func _drone_dmg_mult() -> float:
	if sub != null:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.get("drone_dmg_mult") != null:
			return float(fit.get("drone_dmg_mult"))
	return 1.0


func _step_remora(delta: float) -> void:
	_remora_cd = maxf(0.0, _remora_cd - delta)
	if not _has_remora() or _remora_cd > 0.0:
		return
	var dep_node := _active_deposits()
	if dep_node == null or not dep_node.has_method("nearest") or not dep_node.has_method("mine"):
		return
	var dep: Dictionary = dep_node.call("nearest", sub.position, REMORA_RANGE)
	if dep.is_empty() or bool(dep.get("mined", false)):
		return
	var sk := _skill_bonuses()
	var yield_rate := float(sk.get("remora_yield_rate", 0.40))
	var raw_amt := float(dep.get("amount", 10))
	var yield_amt := maxi(1, roundi(raw_amt * clampf(yield_rate, 0.40, 0.60)))
	dep_node.call("mine", dep, yield_amt, false)
	_remora_cd = REMORA_INTERVAL
	_remora_tracer = [position, dep.get("pos", sub.position) as Vector2, 0.28]
	if Game.has_method("grant_mastery_xp"):
		Game.call("grant_mastery_xp", "remora_drone", 4, "wildcard")


func _step_wrasse(delta: float) -> void:
	if not _has_wrasse():
		return
	if sub.get("armor") == null:
		return
	var sk := _skill_bonuses()
	var wrasse_mult := float(sk.get("wrasse_repair_mult", 1.0))
	var max_arm := float(sub.call("_effective_max_armor")) if sub.has_method("_effective_max_armor") else float(sub.get("MAX_ARMOR"))
	var cur_arm := float(sub.get("armor"))
	if cur_arm < max_arm:
		sub.set("armor", minf(max_arm, cur_arm + WRASSE_ARMOR_PER_S * wrasse_mult * delta))


func _step_lantern() -> void:
	if not _has_lantern():
		return
	for mgr in _active_enemies():
		if mgr.has_method("reveal_sonar") and mgr.get_method_argument_count("reveal_sonar") >= 2:
			mgr.call("reveal_sonar", sub.position, LANTERN_REVEAL_RANGE)
		var list_var: Variant = mgr.get("enemies")
		if list_var is Array:
			for raw in (list_var as Array):
				if not (raw is Dictionary):
					continue
				var e := raw as Dictionary
				if float(e.get("hp", 0.0)) <= 0.0:
					continue
				var epos: Vector2 = e.get("pos", Vector2.ZERO)
				if sub.position.distance_to(epos) <= LANTERN_REVEAL_RANGE:
					if bool(e.get("stealthed", false)) or str(e.get("state", "")) == "lurk":
						e["stealthed"] = false
						e["sonar_outline_t"] = maxf(float(e.get("sonar_outline_t", 0.0)), 0.8)
						e["hit"] = maxf(float(e.get("hit", 0.0)), 0.25)


func _process(delta: float) -> void:
	visible = _has_drone()
	if not visible or not sub or Game.docked:
		_target = {}
		_tracer = []
		_remora_tracer = []
		return
	_angle += delta * 1.6
	var want: Vector2 = sub.position + Vector2.RIGHT.rotated(_angle) * ORBIT_R
	position = position.lerp(want, 1.0 - exp(-8.0 * delta)) if position != Vector2.ZERO else want

	_cd = maxf(0.0, _cd - delta)
	if _has_combat_drone():
		_target = _nearest_enemy(sub.position, RANGE)
		var cadence := ESCORT_FIRE_EVERY if Game.cargo_ore > 0 else FIRE_EVERY
		if _cd <= 0.0 and not _target.is_empty():
			_cd = cadence
			_target.hp -= DAMAGE * _drone_dmg_mult()
			_target.hit = 0.15
			_tracer = [position, _target.pos, 0.09]
			if Game.has_method("grant_mastery_xp"):
				Game.call("grant_mastery_xp", "drone", 2, "wildcard")
			var audio := get_node_or_null("/root/Audio")
			if audio:
				audio.call("play_sfx", "pilotfish_zap", 0.07, -3.0)
	else:
		_target = {}

	_step_remora(delta)
	_step_wrasse(delta)
	_step_lantern()

	if not _tracer.is_empty():
		_tracer[2] = float(_tracer[2]) - delta
		if float(_tracer[2]) <= 0.0:
			_tracer = []
	if not _remora_tracer.is_empty():
		_remora_tracer[2] = float(_remora_tracer[2]) - delta
		if float(_remora_tracer[2]) <= 0.0:
			_remora_tracer = []
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	# A small vector chevron fish pointing along its orbit.
	var fwd := Vector2.RIGHT.rotated(_angle + PI / 2.0)
	var side := fwd.orthogonal()
	var pts := PackedVector2Array([fwd * 12.0, -fwd * 8.0 + side * 7.0, -fwd * 4.0, -fwd * 8.0 - side * 7.0, fwd * 12.0])
	draw_polyline(pts, Palette.TEAL, 1.6, true)
	draw_circle(Vector2.ZERO, 2.0, Palette.AMBER)
	if _has_lantern():
		var pulse := 1.0 + 0.12 * sin(Depth.time * 4.0)
		draw_arc(Vector2.ZERO, 16.0 * pulse, 0.0, TAU, 18, Color(Palette.FOAM, 0.42), 1.1, true)
	if _has_wrasse():
		draw_arc(Vector2.ZERO, 11.0, Depth.time * 2.0, Depth.time * 2.0 + PI, 10, Color(Palette.TEAL, 0.55), 1.1, true)
	if not _target.is_empty() and float(_target.get("hp", 0.0)) > 0.0:
		var tp := to_local(_target.pos)
		var lock_k := 1.0 - clampf(_cd / FIRE_EVERY, 0.0, 1.0)
		var ring_r := lerpf(21.0, 14.0, lock_k)
		var ring_a := 0.45 + 0.45 * lock_k
		draw_arc(tp, ring_r, 0.0, TAU, 24, Color(Palette.TEAL, ring_a), 1.3, true)
		var rot := Depth.time * 1.8
		for j in 4:
			var d := Vector2.RIGHT.rotated(rot + TAU * j / 4.0)
			draw_line(tp + d * (ring_r - 3.0), tp + d * (ring_r + 4.5), Color(Palette.FOAM, 0.45 + 0.45 * lock_k), 1.3, true)
	if not _tracer.is_empty():
		draw_line(to_local(_tracer[0]), to_local(_tracer[1]), Color(Palette.FOAM, 0.9), 1.5, true)
	if not _remora_tracer.is_empty():
		var a_rem := clampf(float(_remora_tracer[2]) / 0.28, 0.0, 1.0)
		draw_line(to_local(_remora_tracer[0]), to_local(_remora_tracer[1]), Color(Palette.TEAL, 0.85 * a_rem), 1.6, true)
