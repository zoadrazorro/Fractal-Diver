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
const AlephNullRunScript := preload("res://scripts/world/aleph_null_run.gd")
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
var aleph_boss: Node2D

var stratum_idx := 0
var stratum_data: Dictionary = {}
var boss_defeated := false
var boss_spawned := false
var stratum_timer_s := 60.0
var trial_locks_completed := 0
var trial_locks_required := 0
var beacons_used := 0
var break_in_gate: Dictionary = {}
var _storm_t := 0.0
var _echo_cd := 0.0
var _perfect_locks_snap := 0
var _deposits_hooked := false
var _turret_projectiles: Array[Dictionary] = []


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
		if bool(res.get("ok", false)) and not is_nested:
			beacons_used = 0
	else:
		res = {"ok": true, "artifact": Game.active_artifact}
	if not bool(res.get("ok", false)):
		return res
	var start_stratum := int(beacon_restore.get("stratum", 0))
	load_stratum(start_stratum, beacon_restore.get("pos", Vector2.ZERO))
	Audio.play_cue("artifact_enter", 0.04, 0.0)
	return {"ok": true, "artifact": Game.active_artifact}


## Enter the secret 10-stratum ALEPH-NULL gauntlet (GDD §19.4).
## Checks `Game.is_aleph_unlocked()` unless `bypass_unlock_check` is true for tests.
func begin_aleph_null_run(bypass_unlock_check: bool = false) -> Dictionary:
	if not bypass_unlock_check:
		if not (Game.has_method("is_aleph_unlocked") and bool(Game.call("is_aleph_unlocked"))):
			return {"ok": false, "reason": "ALEPH-NULL requires all 100 Cryptic Figures."}
	var ng_cycle := maxi(0, int(Game.get("ng_cycle"))) if Game.get("ng_cycle") != null else 0
	var aleph_art := AlephNullRunScript.build_aleph_artifact(ng_cycle)
	var res := begin_artifact_run(aleph_art, false)
	if bool(res.get("ok", false)) and not Game.active_artifact.is_empty():
		Game.active_artifact["beacons_used"] = beacons_used
	return res


func load_stratum(s_idx: int, spawn_pos_override: Variant = null) -> void:
	var art: Dictionary = Game.active_artifact
	if art.is_empty():
		_deactivate()
		return
	var is_aleph := bool(art.get("is_aleph_null", false))
	stratum_idx = clampi(s_idx, 0, maxi(0, int(art.get("strata_count", 10 if is_aleph else 4)) - 1))
	if is_aleph:
		stratum_data = AlephNullRunScript.build_trial_stratum(art, stratum_idx)
	else:
		stratum_data = ArtifactLayoutScript.build_stratum(art, stratum_idx)

	boss_spawned = false
	var requires_boss := bool(stratum_data.get("is_boss_stratum", false)) or bool(stratum_data.get("requires_boss_clear", false))
	boss_defeated = not requires_boss
	stratum_timer_s = 60.0
	_storm_t = 0.0
	trial_locks_completed = 0
	trial_locks_required = int(stratum_data.get("locks_required", 0))
	break_in_gate = (stratum_data.get("destructible_gate", {}) as Dictionary).duplicate(true)
	_turret_projectiles.clear()
	_perfect_locks_snap = int(Game.stats.get("perfect_locks", 0))
	if deposits != null and not _deposits_hooked and deposits.has_signal("deposit_mined"):
		deposits.connect("deposit_mined", _on_deposit_mined)
		_deposits_hooked = true

	var tier := maxi(1, int(art.get("tier", 1)))
	var mods := ArtifactSystemScript.modifier_summary(art.get("modifiers", []))
	if is_aleph:
		var vis_ov := float(stratum_data.get("vis_mult_override", 1.0))
		if vis_ov < 1.0:
			mods["vis_mult"] = minf(float(mods.get("vis_mult", 1.0)), vis_ov)
		if bool(stratum_data.get("all_mindvirus", false)):
			mods["all_mindvirus"] = true
			mods["mindvirus_mult"] = maxf(float(mods.get("mindvirus_mult", 1.0)), float(stratum_data.get("mindvirus_density", 3.0)))
		art["mods_summary"] = mods
		art["current_stratum"] = stratum_idx

	var biome_tier := tier
	if int(stratum_data.get("lock_k", 0)) == 5:
		biome_tier = 5 * maxi(0, int(art.get("ng_cycle", 0))) + 5

	var bio: BiomeDef = stratum_data.get("biome") as BiomeDef
	if bio != null:
		Depth.apply_external_biome(bio, biome_tier, stratum_idx)
	if sub != null:
		var rad_px := float(stratum_data.get("radius_m", 640.0)) * AbyssField.PX_PER_M
		sub.set("artifact_radius_px", rad_px)
		sub.set("artifact_topology", str(stratum_data.get("topology", art.get("topology", "sphere"))))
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
	if is_aleph:
		var banner := str(stratum_data.get("title_banner", AlephNullRunScript.format_title_banner(art, stratum_idx)))
		ZoneTitles.register_artifact_title(zid, str(art.get("title", "ALEPH-NULL")), "~ %s ~" % banner)
	else:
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
			if "enemies" in mgr:
				mgr.set("enemies", [])
			if "krill" in mgr:
				mgr.set("krill", [])
			if "projectiles" in mgr:
				mgr.set("projectiles", [])
	if aleph_boss != null and is_instance_valid(aleph_boss) and "enemies" in aleph_boss:
		aleph_boss.set("enemies", [])
	if loot_drops != null and loot_drops.has_method("clear_drops"):
		loot_drops.call("clear_drops")
	if deposits != null and deposits.has_method("load_artifact_deposits"):
		deposits.call("load_artifact_deposits", stratum_data.get("deposits", []), mods)

	var e_mult := float(mods.get("enemy_mult", 1.0))
	var center := sub.position if sub != null else Vector2.ZERO
	if bool(stratum_data.get("is_aleph_null", false)):
		_populate_aleph_stratum(tier, e_mult, center)
		return
	if bool(stratum_data.get("is_boss_stratum", false)) and grouper_node != null:
		boss_spawned = true
		grouper_node.call("spawn_variant", (stratum_data.get("boss_pos_m", Vector2(220, 0)) as Vector2) * AbyssField.PX_PER_M, "unique", 1)
		Audio.play_cue("boss_roar", 0.04, 0.0)
	elif stratum_idx >= 2 and deep_bosses != null:
		if tier == 3 and deep_bosses.has_method("spawn_species"):
			deep_bosses.call("spawn_species", "mandelbrot_leviathan", center + Vector2(540.0, 0.0), tier)
		elif tier >= 5 and deep_bosses.has_method("spawn_voidwhale_pod"):
			deep_bosses.call("spawn_voidwhale_pod", center + Vector2(460.0, 0.0), tier)
		elif tier >= 4 and barracuda_node != null:
			barracuda_node.call("spawn_near", center, clampi(roundi(2.0 * e_mult), 1, 4))


func _populate_aleph_stratum(tier: int, e_mult: float, center: Vector2) -> void:
	match stratum_idx:
		0:
			# Strange Currents
			if barracuda_node != null:
				barracuda_node.call("spawn_near", center, clampi(roundi(2.0 * e_mult), 1, 4))
		1:
			# Lightless: stealth predators
			if barracuda_node != null:
				barracuda_node.call("spawn_near", center, 3)
			var ang_mgr := _find_enemy_manager("julia_angler")
			if ang_mgr != null:
				ang_mgr.call("spawn_near", center, 2)
		2:
			# The Five Ores: quiet lock trial (optional patrol)
			var ray_mgr := _find_enemy_manager("sierpinski_ray")
			if ray_mgr != null:
				ray_mgr.call("spawn_near", center, 1)
		3:
			# Hangar Gate: gate defenders
			var mini_mgr := _find_enemy_manager("tier3_4_miniboss")
			if mini_mgr != null:
				mini_mgr.call("spawn_near", center, 1)
		4:
			# Redline: all enemies Mindvirus-infected + volatile krill swarms
			var krill_mgr := _find_krill_manager()
			if krill_mgr != null:
				krill_mgr.call("spawn_near", center, 8)
				var k_arr: Variant = krill_mgr.get("krill")
				if k_arr is Array:
					for k in (k_arr as Array):
						if k is Dictionary:
							(k as Dictionary)["mindvirus"] = true
							(k as Dictionary)["volatile"] = true
			if barracuda_node != null:
				barracuda_node.call("spawn_near", center, 3)
			_force_mindvirus_on_all_enemies()
		5:
			# Ordnance: fractal barrage turret rings (handled in stratum_data & _process)
			pass
		6:
			# Bestiary Echoes: elite variants of Tier I-IV fauna
			var echo_ids: Array = stratum_data.get("echo_waves", [])
			for i in echo_ids.size():
				var eid := str(echo_ids[i])
				var mgr := _find_enemy_manager(eid)
				if mgr != null and mgr.has_method("spawn_variant"):
					var rar := "unique" if i == echo_ids.size() - 1 else "champion"
					var spawned: Variant = mgr.call("spawn_variant", center, rar, 1)
					if spawned is Array:
						for e in (spawned as Array):
							if e is Dictionary:
								(e as Dictionary)["is_echo"] = true
		7:
			# The Infection: dense Mindvirus Bloom
			var t3_mgr := _find_enemy_manager("tier3_fauna")
			if t3_mgr != null:
				t3_mgr.call("spawn_near", center, 4)
			var t4_mgr := _find_enemy_manager("tier4_fauna")
			if t4_mgr != null:
				t4_mgr.call("spawn_near", center, 4)
			if barracuda_node != null:
				barracuda_node.call("spawn_near", center, 3)
			_force_mindvirus_on_all_enemies()
		8:
			# Old Gods: Mandelbrot Leviathan + Voidwhale Matriarch dual boss arena
			boss_spawned = true
			boss_defeated = false
			if deep_bosses != null:
				var p_lev := (stratum_data.get("boss_pos_m", Vector2(210.0, -90.0)) as Vector2) * AbyssField.PX_PER_M
				var p_whale := (stratum_data.get("secondary_boss_pos_m", Vector2(-210.0, 90.0)) as Vector2) * AbyssField.PX_PER_M
				if deep_bosses.has_method("spawn_species"):
					deep_bosses.call("spawn_species", "mandelbrot_leviathan", p_lev, tier)
				if deep_bosses.has_method("spawn_voidwhale_pod"):
					var whale: Variant = deep_bosses.call("spawn_voidwhale_pod", p_whale, maxi(5, tier))
					if whale is Dictionary:
						(whale as Dictionary)["enraged"] = true
						(whale as Dictionary)["hostile"] = true
						(whale as Dictionary)["state"] = "enraged"
				Audio.play_cue("boss_roar", 0.04, 0.0)
		9:
			# The Metafractal Heart: ALEPH living fractal boss arena
			boss_spawned = true
			boss_defeated = false
			var boss_p := (stratum_data.get("boss_pos_m", Vector2(220.0, 0.0)) as Vector2) * AbyssField.PX_PER_M
			_spawn_aleph_boss(boss_p, tier)
			Audio.play_cue("boss_roar", 0.04, 0.0)


func _find_enemy_manager(eid: String) -> Node2D:
	for mgr in enemy_nodes:
		if mgr != null and is_instance_valid(mgr) and mgr.has_method("enemy_id"):
			if str(mgr.call("enemy_id")) == eid:
				return mgr
	return null


func _find_krill_manager() -> Node2D:
	for mgr in enemy_nodes:
		if mgr != null and is_instance_valid(mgr) and ("krill" in mgr) and not ("enemies" in mgr):
			return mgr
	return null


func _force_mindvirus_on_all_enemies() -> void:
	for mgr in enemy_nodes:
		if mgr != null and is_instance_valid(mgr) and ("enemies" in mgr):
			var arr: Variant = mgr.get("enemies")
			if arr is Array:
				for e in (arr as Array):
					if e is Dictionary:
						(e as Dictionary)["mindvirus"] = true


func _spawn_aleph_boss(pos: Vector2, _tier: int) -> void:
	if aleph_boss == null or not is_instance_valid(aleph_boss) or not aleph_boss.has_method("spawn_aleph"):
		return
	if "sub" in aleph_boss and aleph_boss.get("sub") == null and sub != null:
		aleph_boss.set("sub", sub)
	if "loot_drops" in aleph_boss and aleph_boss.get("loot_drops") == null and loot_drops != null:
		aleph_boss.set("loot_drops", loot_drops)
	var cycle := maxi(0, int(Game.active_artifact.get("ng_cycle", 0)))
	var min_args := 0
	var max_args := 0
	for m in aleph_boss.get_method_list():
		if str(m.get("name", "")) == "spawn_aleph":
			var args: Array = m.get("args", [])
			var defs: Array = m.get("default_args", [])
			max_args = args.size()
			min_args = max_args - defs.size()
			break
	if min_args <= 2 and max_args >= 2:
		aleph_boss.call("spawn_aleph", pos, cycle)
	elif min_args <= 1 and max_args >= 1:
		aleph_boss.call("spawn_aleph", pos)
	elif max_args == 0:
		aleph_boss.call("spawn_aleph")
	else:
		aleph_boss.call("spawn_aleph", pos, cycle)


## Record a completed Phase-Lock in ALEPH-NULL Stratum 2 (The Five Ores).
func notify_trial_lock(perfect: bool) -> void:
	if trial_locks_required <= 0:
		return
	if perfect:
		trial_locks_completed = mini(trial_locks_required, trial_locks_completed + 1)
		if trial_locks_completed >= trial_locks_required:
			Audio.play_cue("jump_gate", 0.04, 0.0)
	queue_redraw()


func _on_deposit_mined(dep: Dictionary) -> void:
	if not Game.in_artifact() or trial_locks_required <= 0:
		return
	var cur_perf := int(Game.stats.get("perfect_locks", 0))
	if cur_perf > _perfect_locks_snap:
		_perfect_locks_snap = cur_perf
		notify_trial_lock(true)
	else:
		notify_trial_lock(false)
		if bool(stratum_data.get("require_perfect_locks", false)) and trial_locks_completed < trial_locks_required:
			dep["mined"] = false


## Apply damage to the Stratum 3 Hangar Bulkhead Gate; returns true when breached.
func damage_break_in_gate(amount: float) -> bool:
	if break_in_gate.is_empty() or bool(break_in_gate.get("broken", false)):
		return false
	var hp := maxf(0.0, float(break_in_gate.get("hp", 0.0)) - maxf(0.0, amount))
	break_in_gate["hp"] = hp
	if hp <= 0.0:
		break_in_gate["broken"] = true
		Audio.play_cue("jump_gate", 0.04, 0.0)
		queue_redraw()
		return true
	queue_redraw()
	return false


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
	if bool(stratum_data.get("is_aleph_heart", false)) and boss_spawned and not boss_defeated:
		if aleph_boss != null and is_instance_valid(aleph_boss) and not _is_aleph_boss_alive():
			boss_defeated = true
			Game.add_xp(250 * maxi(1, int(art.get("tier", 6))), "aleph_boss")
			Audio.play_cue("jump_gate", 0.04, 0.0)
			if loot_drops != null and loot_drops.has_method("spawn_module"):
				loot_drops.call("spawn_module", sub.position + Vector2(36, 0), clampi(int(art.get("tier", 6)), 1, 5), "rare", true)
	elif bool(stratum_data.get("requires_boss_clear", false)) and not bool(stratum_data.get("is_boss_stratum", false)) and boss_spawned and not boss_defeated:
		if not _has_living_deep_bosses():
			boss_defeated = true
			Game.add_xp(180 * maxi(1, int(art.get("tier", 6))), "old_gods_boss")
			Audio.play_cue("jump_gate", 0.04, 0.0)
	elif bool(stratum_data.get("is_boss_stratum", false)) and boss_spawned and not boss_defeated:
		var alive_boss := grouper_node != null and not (grouper_node.get("enemies") as Array).is_empty()
		if not alive_boss:
			boss_defeated = true
			Game.add_xp(140 * maxi(1, int(art.get("tier", 1))), "artifact_boss")
			Audio.play_cue("jump_gate", 0.04, 0.0)
			if loot_drops != null and loot_drops.has_method("spawn_artifact"):
				loot_drops.call("spawn_artifact", sub.position + Vector2(36, 0), clampi(int(art.get("tier", 1)) + 1, 1, 5), randf() < 0.25)

	# Trial stratum runtime mechanics (Stratum 0 currents, Stratum 3 break-in gate, Stratum 5 turret rings)
	if bool(stratum_data.get("is_aleph_null", false)):
		_step_aleph_trial(delta, maxi(1, int(art.get("tier", 6))))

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
	var max_b := int(Game.active_artifact.get("max_beacons", 0))
	var used_b := maxi(beacons_used, int(Game.active_artifact.get("beacons_used", 0)))
	if max_b > 0 and used_b >= max_b:
		return {"ok": false, "reason": "Restore Beacon limit reached (%d/%d for this run)." % [used_b, max_b]}
	var mods := ArtifactSystemScript.modifier_summary(Game.active_artifact.get("modifiers", []))
	var free_beacon := bool(mods.get("temporal_fray", false))
	var res := Game.plant_restore_beacon(stratum_idx, sub.position, free_beacon)
	if bool(res.get("ok", false)):
		beacons_used = used_b + 1
		Game.active_artifact["beacons_used"] = beacons_used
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
			if trial_locks_required > 0 and trial_locks_completed < trial_locks_required:
				best = {
					"kind": "locked_gate",
					"pos": sg_p,
					"prompt": "STRATUM GATE LOCKED — PERFECT LOCKS %d/%d (k=5)" % [trial_locks_completed, trial_locks_required],
				}
			elif not break_in_gate.is_empty() and not bool(break_in_gate.get("broken", false)):
				best = {
					"kind": "locked_gate",
					"pos": sg_p,
					"prompt": "HANGAR GATE SEALED — BREACH WITH WEAPONS OR HULL (%d/%d HP)" % [
						ceili(float(break_in_gate.get("hp", 0.0))),
						ceili(float(break_in_gate.get("max_hp", 1.0))),
					],
				}
			elif bool(stratum_data.get("requires_boss_clear", false)) and not boss_defeated:
				best = {
					"kind": "locked_gate",
					"pos": sg_p,
					"prompt": "STRATUM GATE LOCKED — DEFEAT OLD GODS FIRST",
				}
			else:
				var next_num := stratum_idx + 1 if bool(stratum_data.get("is_aleph_null", false)) else stratum_idx + 2
				best = {"kind": "stratum_gate", "pos": sg_p, "prompt": "[F / Q] DESCEND TO STRATUM %d" % next_num}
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
			var active_art := Game.active_artifact
			var is_aleph_complete := bool(active_art.get("is_aleph_null", false)) and stratum_idx == 9 and clean_done
			var ng_c := maxi(0, int(active_art.get("ng_cycle", 0)))
			Audio.play_cue("jump_gate", 0.04, 0.0)
			var out := Game.extract_artifact(clean_done)
			if is_aleph_complete:
				var aleph_res: Variant = _call_complete_aleph_run(ng_c)
				if aleph_res != null:
					out["aleph_completion"] = aleph_res
				_deactivate()
				dive_ended.emit("aleph_complete", out)
			elif not Game.in_artifact():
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
	break_in_gate.clear()
	_turret_projectiles.clear()
	trial_locks_completed = 0
	trial_locks_required = 0
	if sub != null:
		sub.set("artifact_radius_px", 0.0)
		sub.set("artifact_mods", {})
	if Audio.has_method("set_silent_running"):
		Audio.call("set_silent_running", false)


func _is_aleph_boss_alive() -> bool:
	if aleph_boss == null or not is_instance_valid(aleph_boss):
		return false
	if aleph_boss.has_method("has_active_aleph"):
		return bool(aleph_boss.call("has_active_aleph"))
	if aleph_boss.has_method("is_defeated"):
		return not bool(aleph_boss.call("is_defeated"))
	if "defeated" in aleph_boss:
		return not bool(aleph_boss.get("defeated"))
	if "enemies" in aleph_boss and aleph_boss.get("enemies") is Array:
		for e in (aleph_boss.get("enemies") as Array):
			if e is Dictionary and float((e as Dictionary).get("hp", 1.0)) > 0.0:
				return true
		return false
	if "active" in aleph_boss:
		return bool(aleph_boss.get("active"))
	if "hp" in aleph_boss:
		return float(aleph_boss.get("hp")) > 0.0
	return false


func _has_living_deep_bosses() -> bool:
	if deep_bosses == null or not is_instance_valid(deep_bosses):
		return false
	var arr: Variant = deep_bosses.get("enemies")
	if not (arr is Array):
		return false
	for e in (arr as Array):
		if e is Dictionary:
			var ed := e as Dictionary
			if float(ed.get("hp", 0.0)) <= 0.0:
				continue
			if deep_bosses.has_method("is_boss_entity") and bool(deep_bosses.call("is_boss_entity", ed)):
				return true
			if bool(ed.get("is_boss", false)):
				return true
	return false


func _call_complete_aleph_run(ng_cycle: int) -> Variant:
	if not Game.has_method("complete_aleph_run"):
		return null
	var min_args := 0
	var max_args := 0
	for m in Game.get_method_list():
		if str(m.get("name", "")) == "complete_aleph_run":
			var args: Array = m.get("args", [])
			var defs: Array = m.get("default_args", [])
			max_args = args.size()
			min_args = max_args - defs.size()
			break
	if min_args <= 0:
		return Game.call("complete_aleph_run")
	if max_args >= 1:
		return Game.call("complete_aleph_run", ng_cycle)
	return null


func _step_aleph_trial(delta: float, tier: int) -> void:
	# Stratum 0: swirling current rings push sub tangentially & radially.
	if stratum_idx == 0 and sub != null:
		var vel: Variant = sub.get("velocity")
		if vel is Vector2:
			var v := vel as Vector2
			var sub_r_m := sub.position.length() / AbyssField.PX_PER_M
			for cr in (stratum_data.get("current_rings", []) as Array):
				var ring := cr as Dictionary
				var rr := float(ring.get("radius_m", 240.0))
				if absf(sub_r_m - rr) <= 95.0 and sub.position.length() > 1.0:
					var tang := sub.position.normalized().orthogonal()
					v += tang * float(ring.get("angular_speed", 1.5)) * 180.0 * delta
			sub.set("velocity", v)

	# Stratum 3: Hangar Gate breach by hull ramming or onboard weapons.
	if not break_in_gate.is_empty() and not bool(break_in_gate.get("broken", false)):
		var g_pos := (break_in_gate.get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		var g_rad := float(break_in_gate.get("radius_px", 56.0))
		if sub != null and sub.position.distance_to(g_pos) <= g_rad + 22.0:
			var vel_v: Variant = sub.get("velocity")
			if vel_v is Vector2:
				var spd := (vel_v as Vector2).length()
				if spd >= 110.0:
					damage_break_in_gate(spd * 0.14)
					var push_dir := (sub.position - g_pos).normalized()
					if push_dir == Vector2.ZERO:
						push_dir = Vector2.LEFT
					sub.set("velocity", push_dir * maxf(120.0, spd * 0.45))
					Audio.play_cue("hull_hit", 0.04, 0.0)
		_check_weapons_hit_point(g_pos, g_rad, func(dmg: float) -> void:
			damage_break_in_gate(dmg)
		)

	# Stratum 5: Ordnance turret rings firing fractal barrage patterns.
	if stratum_idx == 5:
		_step_ordnance_turrets(delta, tier)


func _check_weapons_hit_point(target_pos: Vector2, hit_r: float, on_hit: Callable) -> void:
	var p := get_parent()
	if p == null:
		return
	var w_node: Variant = p.get("weapons")
	if w_node == null or not is_instance_valid(w_node):
		return
	for arr_name in ["darts", "projectiles"]:
		var arr: Variant = w_node.get(arr_name)
		if arr is Array:
			var list := arr as Array
			for i in range(list.size() - 1, -1, -1):
				var pr: Variant = list[i]
				if pr is Dictionary and (pr.get("pos", Vector2.INF) as Vector2).distance_to(target_pos) <= hit_r:
					on_hit.call(maxf(8.0, float((pr as Dictionary).get("dmg", 14.0))))
					list.remove_at(i)
	var beams_arr: Variant = w_node.get("beams")
	if beams_arr is Array:
		for bm in (beams_arr as Array):
			if bm is Dictionary:
				var a: Vector2 = bm.get("a", Vector2.ZERO)
				var b: Vector2 = bm.get("b", Vector2.ZERO)
				var closest := Geometry2D.get_closest_point_to_segment(target_pos, a, b)
				if closest.distance_to(target_pos) <= hit_r and not bool(bm.get("_aleph_gate_hit", false)):
					bm["_aleph_gate_hit"] = true
					on_hit.call(maxf(10.0, float(bm.get("dmg", 14.0))))


func _step_ordnance_turrets(delta: float, tier: int) -> void:
	var turrets: Array = stratum_data.get("turret_rings", [])
	var dmg_base := 14.0 * pow(1.22, float(mini(tier - 1, 8)))
	for tr in turrets:
		if not (tr is Dictionary):
			continue
		var td := tr as Dictionary
		if bool(td.get("destroyed", false)):
			continue
		var t_pos := (td.get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		_check_weapons_hit_point(t_pos, 30.0, func(dmg: float) -> void:
			var hp := maxf(0.0, float(td.get("hp", 0.0)) - dmg)
			td["hp"] = hp
			if hp <= 0.0:
				td["destroyed"] = true
		)
		if bool(td.get("destroyed", false)):
			continue
		td["phase"] = float(td.get("phase", 0.0)) + delta * 1.15
		td["cd"] = float(td.get("cd", 1.5)) - delta
		if float(td["cd"]) <= 0.0 and sub != null and t_pos.distance_to(sub.position) <= 1350.0:
			td["cd"] = 2.2
			var pat := str(td.get("pattern", "spiral"))
			var arms := 6 if pat == "koch_ring" else 4
			var ph := float(td["phase"])
			for k in arms:
				var ang := ph + TAU * float(k) / float(arms)
				_turret_projectiles.append({
					"pos": t_pos,
					"vel": Vector2.RIGHT.rotated(ang) * 280.0,
					"life": 3.4,
					"dmg": dmg_base,
				})
	for i in range(_turret_projectiles.size() - 1, -1, -1):
		var pr := _turret_projectiles[i]
		pr["life"] = float(pr["life"]) - delta
		pr["pos"] = (pr["pos"] as Vector2) + (pr["vel"] as Vector2) * delta
		if float(pr["life"]) <= 0.0:
			_turret_projectiles.remove_at(i)
			continue
		if sub != null and (pr["pos"] as Vector2).distance_to(sub.position) <= 20.0:
			if sub.has_method("take_damage"):
				sub.call("take_damage", float(pr["dmg"]), "ordnance_turret")
			_turret_projectiles.remove_at(i)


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
		var gate_locked := (trial_locks_required > 0 and trial_locks_completed < trial_locks_required) \
			or (not break_in_gate.is_empty() and not bool(break_in_gate.get("broken", false))) \
			or (bool(stratum_data.get("requires_boss_clear", false)) and not boss_defeated)
		var gate_col := Color(Palette.VIOLET, 0.7) if gate_locked else Palette.AMBER
		draw_arc(sgp, 30.0, 0.0, TAU, 20, gate_col, 2.0, true)
		draw_arc(sgp, 18.0, Depth.time, Depth.time + PI * 1.4, 14, Palette.FOAM if not gate_locked else Palette.VIOLET, 1.5, true)

	if not break_in_gate.is_empty() and not bool(break_in_gate.get("broken", false)):
		var gp := (break_in_gate.get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		var gr := float(break_in_gate.get("radius_px", 56.0))
		draw_arc(gp, gr, 0.0, TAU, 6, Color("#ff5e7e"), 2.4, true)
		if font:
			var hp_pct := roundi(100.0 * float(break_in_gate.get("hp", 0.0)) / maxf(1.0, float(break_in_gate.get("max_hp", 1.0))))
			draw_string(font, gp + Vector2(-36, -gr - 10), "GATE %d%%" % hp_pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AMBER)

	for cr in (stratum_data.get("current_rings", []) as Array):
		var ring := cr as Dictionary
		var rr_px := float(ring.get("radius_m", 240.0)) * AbyssField.PX_PER_M
		draw_arc(Vector2.ZERO, rr_px, 0.0, TAU, 64, Color(Palette.TEAL, 0.25), 1.6, true)

	for tr in (stratum_data.get("turret_rings", []) as Array):
		if tr is Dictionary and not bool((tr as Dictionary).get("destroyed", false)):
			var td := tr as Dictionary
			var tp := (td.get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
			draw_arc(tp, 20.0, 0.0, TAU, 6, Palette.AMBER, 1.8, true)
			draw_circle(tp, 5.0, Color("#ff4d6d"))

	for tp_proj in _turret_projectiles:
		draw_circle(tp_proj["pos"] as Vector2, 4.5, Palette.AMBER)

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
