class_name ArtifactController
extends Node2D
## Runtime orchestrator for M4 Artifact Dive runs (GDD §5, §6.2, §7.4):
## Generates & renders the active procedural fractal stratum (Substations,
## Stratum Gate, optional mid-run Jump Gate, Final Boss Jump Gate, Nested
## Recursive Seeds), spawns modifier-tuned enemies & deposits, handles [F]/[Q]
## portal interactions and [B] Restore Beacon placement.

signal dive_ended(outcome: String, detail: Dictionary)

const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")
const ArtifactLayoutScript := preload("res://scripts/world/artifact_layout.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")

const INTERACT_R := 78.0

var sub: Node2D
var deposits: Node2D
var loot_drops: Node2D
var dock_screen: Control
var title_card: Control
var enemy_nodes: Array[Node2D] = []
var grouper_node: Node2D
var barracuda_node: Node2D
var deep_bosses: Node2D

var stratum_idx := 0
var stratum_data: Dictionary = {}
var boss_defeated := false
var boss_spawned := false
var stratum_timer_s := 60.0
var _storm_t := 0.0
var _echo_cd := 0.0


func _ready() -> void:
	visible = false
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


## Enter or re-enter an active Artifact Dive (or nested child Artifact).
func begin_artifact_run(art_or_idx: Variant, is_nested: bool = false, beacon_restore: Dictionary = {}) -> Dictionary:
	var ret_pos := sub.position if sub != null else Vector2.ZERO
	var res: Dictionary
	if beacon_restore.is_empty():
		res = Game.enter_artifact(art_or_idx, ret_pos, is_nested)
	else:
		res = {"ok": true, "artifact": Game.active_artifact}
	if not bool(res.get("ok", false)):
		return res
	var start_stratum := int(beacon_restore.get("stratum", 0))
	load_stratum(start_stratum, beacon_restore.get("pos", Vector2.ZERO))
	Audio.play_cue("artifact_enter", 0.04, 0.0)
	return {"ok": true, "artifact": Game.active_artifact}


func load_stratum(s_idx: int, spawn_pos_override: Variant = null) -> void:
	var art: Dictionary = Game.active_artifact
	if art.is_empty():
		_deactivate()
		return
	stratum_idx = clampi(s_idx, 0, maxi(0, int(art.get("strata_count", 4)) - 1))
	stratum_data = ArtifactLayoutScript.build_stratum(art, stratum_idx)
	boss_spawned = false
	boss_defeated = not bool(stratum_data.get("is_boss_stratum", false))
	stratum_timer_s = 60.0
	_storm_t = 0.0

	var tier := maxi(1, int(art.get("tier", 1)))
	var mods := ArtifactSystemScript.modifier_summary(art.get("modifiers", []))
	var bio: BiomeDef = stratum_data.get("biome") as BiomeDef
	if bio != null:
		Depth.apply_external_biome(bio, tier, stratum_idx)
	if sub != null:
		var rad_px := float(stratum_data.get("radius_m", 640.0)) * AbyssField.PX_PER_M
		sub.set("artifact_radius_px", rad_px)
		sub.set("artifact_topology", str(art.get("topology", "sphere")))
		sub.set("artifact_mods", mods)
		var entry_p := Vector2.ZERO
		if spawn_pos_override is Vector2 and (spawn_pos_override as Vector2) != Vector2.ZERO:
			entry_p = spawn_pos_override as Vector2
		else:
			entry_p = (stratum_data.get("entry_pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		sub.position = entry_p
		sub.set("velocity", Vector2.ZERO)

	_populate_stratum_world(tier, mods)
	visible = true
	if Audio.has_method("set_silent_running"):
		Audio.call("set_silent_running", bool(mods.get("silent_running", false)))
	var zid := str(art.get("id", "artifact_run")) + "_s%d" % stratum_idx
	var sub_txt := "~ stratum %d/%d :: %s (%s) ~" % [
		stratum_idx + 1, int(art.get("strata_count", 4)),
		str(art.get("rarity", "common")).to_upper(), str(art.get("topology", "sphere")).replace("_", " ").to_upper()
	]
	ZoneTitles.register_artifact_title(zid, str(art.get("title", "ARTIFACT CHAMBER")), sub_txt)
	if title_card != null and title_card.has_method("show_zone"):
		title_card.call("show_zone", zid)
	queue_redraw()


func _populate_stratum_world(tier: int, mods: Dictionary) -> void:
	for mgr in enemy_nodes:
		if mgr != null and is_instance_valid(mgr):
			mgr.set("enemies", [])
			if "projectiles" in mgr:
				mgr.set("projectiles", [])
	if loot_drops != null and loot_drops.has_method("clear_drops"):
		loot_drops.call("clear_drops")
	if deposits != null and deposits.has_method("load_artifact_deposits"):
		deposits.call("load_artifact_deposits", stratum_data.get("deposits", []), mods)

	var e_mult := float(mods.get("enemy_mult", 1.0))
	var center := sub.position if sub != null else Vector2.ZERO
	if bool(stratum_data.get("is_boss_stratum", false)) and grouper_node != null:
		boss_spawned = true
		grouper_node.call("spawn_variant", (stratum_data.get("boss_pos_m", Vector2(220, 0)) as Vector2) * AbyssField.PX_PER_M, "unique", 1)
		Audio.play_cue("boss_roar", 0.04, 0.0)
	elif stratum_idx >= 2 and deep_bosses != null:
		if tier == 3 and deep_bosses.has_method("spawn_leviathan"):
			deep_bosses.call("spawn_leviathan", center + Vector2(540.0, 0.0), tier)
		elif tier >= 5 and deep_bosses.has_method("spawn_voidwhale_pod"):
			deep_bosses.call("spawn_voidwhale_pod", center + Vector2(460.0, 0.0), tier)
		elif tier >= 4 and barracuda_node != null:
			barracuda_node.call("spawn_near", center, clampi(roundi(2.0 * e_mult), 1, 4))


func _process(delta: float) -> void:
	if not Game.in_artifact():
		if visible:
			_deactivate()
		return
	if Game.docked or sub == null:
		return

	var art: Dictionary = Game.active_artifact
	var mods := ArtifactSystemScript.modifier_summary(art.get("modifiers", []))
	# Check Boss chamber defeat
	if bool(stratum_data.get("is_boss_stratum", false)) and boss_spawned and not boss_defeated:
		var alive_boss := grouper_node != null and not (grouper_node.get("enemies") as Array).is_empty()
		if not alive_boss:
			boss_defeated = true
			Game.add_xp(140 * maxi(1, int(art.get("tier", 1))), "artifact_boss")
			Audio.play_cue("jump_gate", 0.04, 0.0)
			if loot_drops != null and loot_drops.has_method("spawn_artifact"):
				loot_drops.call("spawn_artifact", sub.position + Vector2(36, 0), clampi(int(art.get("tier", 1)) + 1, 1, 5), randf() < 0.25)

	# Temporal Fray stratum timer (60 s before pressure tick kicks in)
	if bool(mods.get("temporal_fray", false)):
		stratum_timer_s = maxf(0.0, stratum_timer_s - delta)
		if stratum_timer_s <= 0.0 and sub.has_method("take_damage"):
			sub.call("take_damage", 4.0 * delta, "temporal_fray")

	# Voidic Storm periodic charge zap
	if bool(mods.get("voidic_storm", false)):
		_storm_t += delta
		if _storm_t >= 4.0:
			_storm_t = 0.0
			if sub.has_method("consume_charge"):
				sub.call("consume_charge", 8.0)

	# Handle in-run Restore Beacon [B] & interact [F] / [Q]
	if Input.is_action_just_pressed("plant_beacon"):
		plant_beacon_here()
	elif Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("dive"):
		_try_interact_feature()

	queue_redraw()


func plant_beacon_here() -> Dictionary:
	if not Game.in_artifact() or sub == null:
		return {"ok": false, "reason": "Restore Beacons only function inside Artifact Dives."}
	var mods := ArtifactSystemScript.modifier_summary(Game.active_artifact.get("modifiers", []))
	var free_beacon := bool(mods.get("temporal_fray", false))
	var res := Game.plant_restore_beacon(stratum_idx, sub.position, free_beacon)
	if bool(res.get("ok", false)):
		Audio.play_cue("restore_beacon", 0.04, 0.0)
	return res


func nearest_feature(at: Vector2) -> Dictionary:
	if not Game.in_artifact() or stratum_data.is_empty():
		return {}
	var best: Dictionary = {}
	var bd := INTERACT_R
	for st in (stratum_data.get("substations", []) as Array):
		var sd := st as Dictionary
		var p := (sd.get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		var d := at.distance_to(p)
		if d <= bd:
			bd = d
			best = {"kind": "substation", "pos": p, "data": sd, "prompt": "[F] DOCK SUBSTATION (%s)" % str(sd.get("name", "OUTPOST"))}
	if not bool(stratum_data.get("is_boss_stratum", false)):
		var sg_p := (stratum_data.get("stratum_gate_pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		var sg_d := at.distance_to(sg_p)
		if sg_d <= bd:
			bd = sg_d
			best = {"kind": "stratum_gate", "pos": sg_p, "prompt": "[F / Q] DESCEND TO STRATUM %d" % (stratum_idx + 2)}
	var early_v: Variant = stratum_data.get("early_jump_gate_pos_m", null)
	if early_v is Vector2:
		var ep := (early_v as Vector2) * AbyssField.PX_PER_M
		var ed := at.distance_to(ep)
		if ed <= bd:
			bd = ed
			best = {"kind": "jump_gate", "early": true, "pos": ep, "prompt": "[F] EARLY JUMP GATE (EXTRACT WITH LOOT)"}
	if bool(stratum_data.get("is_boss_stratum", false)):
		var fg_p := (stratum_data.get("final_jump_gate_pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		var fd := at.distance_to(fg_p)
		if fd <= bd:
			bd = fd
			if boss_defeated:
				best = {"kind": "jump_gate", "early": false, "pos": fg_p, "prompt": "[F] JUMP GATE (COMPLETE ARTIFACT & EXTRACT)"}
			else:
				best = {"kind": "locked_gate", "pos": fg_p, "prompt": "JUMP GATE LOCKED — DEFEAT CHAMBER BOSS FIRST"}
	for ns in (stratum_data.get("nested_seeds", []) as Array):
		var nd := ns as Dictionary
		if bool(nd.get("entered", false)):
			continue
		var np := (nd.get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		var nd_d := at.distance_to(np)
		if nd_d <= bd:
			bd = nd_d
			best = {"kind": "nested_seed", "pos": np, "seed_data": nd, "prompt": "[F] ENTER RECURSIVE ARTIFACT SEED"}
	return best


func prompt(at: Vector2) -> String:
	var feat := nearest_feature(at)
	return str(feat.get("prompt", "")) if not feat.is_empty() else ""


func _try_interact_feature() -> bool:
	if sub == null:
		return false
	var feat := nearest_feature(sub.position)
	if feat.is_empty():
		return false
	match str(feat.get("kind", "")):
		"substation":
			if dock_screen != null and dock_screen.has_method("open_substation"):
				Audio.play_cue("substation_hum", 0.04, 0.0)
				dock_screen.call("open_substation", feat.get("data", {}))
				return true
		"stratum_gate":
			Audio.play_cue("trench_dive", 0.03, 0.0)
			load_stratum(stratum_idx + 1)
			return true
		"jump_gate":
			var clean_done := not bool(feat.get("early", false))
			Audio.play_cue("jump_gate", 0.04, 0.0)
			var out := Game.extract_artifact(clean_done)
			if not Game.in_artifact():
				_deactivate()
				dive_ended.emit("extracted", out)
			else:
				load_stratum(0)
			return true
		"nested_seed":
			var s_data := feat.get("seed_data", {}) as Dictionary
			s_data["entered"] = true
			var parent_t := maxi(1, int(Game.active_artifact.get("tier", 1)))
			var child_art := ArtifactSystemScript.roll_artifact(mini(5, parent_t + 1), false, int(s_data.get("seed", 991)))
			begin_artifact_run(child_art, true)
			return true
	return false


func restore_from_beacon() -> bool:
	var snap := Game.handle_artifact_death()
	if str(snap.get("restored_from", "")) == "restore_beacon":
		load_stratum(int(snap.get("stratum", 0)), snap.get("pos", Vector2.ZERO))
		Audio.play_cue("restore_beacon", 0.04, 0.0)
		return true
	_deactivate()
	dive_ended.emit("died", snap)
	return false


func _deactivate() -> void:
	visible = false
	stratum_data.clear()
	if sub != null:
		sub.set("artifact_radius_px", 0.0)
		sub.set("artifact_mods", {})
	if Audio.has_method("set_silent_running"):
		Audio.call("set_silent_running", false)


func _draw() -> void:
	if not visible or not Game.in_artifact() or stratum_data.is_empty():
		return
	var font := Palette.mono_font
	var rad_px := float(stratum_data.get("radius_m", 640.0)) * AbyssField.PX_PER_M
	draw_arc(Vector2.ZERO, rad_px, 0.0, TAU, 72, Color(Palette.VIOLET.lightened(0.3), 0.55), 2.5, true)

	for st in (stratum_data.get("substations", []) as Array):
		var sd := st as Dictionary
		var p := (sd.get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		draw_circle(p, 26.0, Color(Palette.NAVY_DEEP, 0.85))
		draw_arc(p, 26.0, 0.0, TAU, 16, Palette.TEAL, 2.0, true)
		if font:
			draw_string(font, p + Vector2(-10, 6), "◇", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.TEAL)

	if not bool(stratum_data.get("is_boss_stratum", false)):
		var sgp := (stratum_data.get("stratum_gate_pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		draw_arc(sgp, 30.0, 0.0, TAU, 20, Palette.AMBER, 2.0, true)
		draw_arc(sgp, 18.0, Depth.time, Depth.time + PI * 1.4, 14, Palette.FOAM, 1.5, true)

	var early_v: Variant = stratum_data.get("early_jump_gate_pos_m", null)
	if early_v is Vector2:
		var ep := (early_v as Vector2) * AbyssField.PX_PER_M
		draw_arc(ep, 28.0, 0.0, TAU, 18, Color(Palette.FOAM, 0.85), 1.8, true)
		if font:
			draw_string(font, ep + Vector2(-8, 6), "⊕", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.FOAM)

	if bool(stratum_data.get("is_boss_stratum", false)):
		var fgp := (stratum_data.get("final_jump_gate_pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		var gcol := Palette.AMBER if boss_defeated else Color(Palette.VIOLET, 0.65)
		draw_arc(fgp, 34.0, 0.0, TAU, 24, gcol, 2.2, true)
		if font:
			draw_string(font, fgp + Vector2(-8, 6), "⊕", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, gcol)

	for ns in (stratum_data.get("nested_seeds", []) as Array):
		var nd := ns as Dictionary
		if bool(nd.get("entered", false)):
			continue
		var np := (nd.get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		draw_arc(np, 20.0 + 3.0 * sin(Depth.time * 4.0), 0.0, TAU, 14, Color(0.8, 0.4, 1.0), 1.8, true)
