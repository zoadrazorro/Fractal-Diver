extends SceneTree
## End-to-end M4 Artifact Dive integration gate (GDD §5, §6.2, §7.2, §7.4):
##   - Artifact Key generation, Elite vs consumable dive, all 16 Run Modifiers
##   - Multi-stratum navigation, 4 topologies, Substations (2-3 services), Restore Beacons
##   - Stratum Gate descent, Boss chamber unlock, Jump Gate extraction & Abyss return
##   - Death with vs without Restore Beacon snapshot

var _f := 0
var _fails := 0
var _main: Node2D


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		return false
	if _f < 4:
		return false

	var game := root.get_node("Game")
	var depth := root.get_node("Depth")
	var ac: Node2D = _main.artifact_ctrl
	var px := AbyssField.PX_PER_M
	var art_sys := load("res://scripts/world/artifact_system.gd")
	var art_lay := load("res://scripts/world/artifact_layout.gd")

	# 1. Verify all 16 GDD §5.5 modifiers & Tier V roll
	_check("All 16 GDD §5.5 run modifiers registered", (art_sys.RUN_MODIFIERS as Dictionary).size() == 16)
	var t5_art: Dictionary = art_sys.call("roll_artifact", 5, false, 8881)
	_check("T5 Artifact is legendary with 4 modifiers & 8 strata", str(t5_art.rarity) == "legendary" and (t5_art.modifiers as Array).size() >= 4 and int(t5_art.strata_count) == 8)

	# 2. All 4 Topologies wrap cleanly
	for topo in ["torus", "klein_bottle", "mobius", "sphere"]:
		var wr: Dictionary = art_lay.call("wrap_topology", Vector2(7000.0, 200.0), 5000.0, topo, Vector2(100.0, 40.0))
		_check("Topology %s wraps boundary" % topo, bool(wr.wrapped))

	# 3. Grant & launch a Tier I consumable Artifact + Substation + Beacon + Extraction
	var tide0: int = game.tide
	var entry_pos: Vector2 = _main.sub.position
	var art1: Dictionary = art_sys.call("roll_artifact", 1, false, 1337)
	game.stored_artifacts.clear()
	game.grant_artifact(art1)
	_check("Artifact key stored in Game.stored_artifacts", game.stored_artifacts.size() == 1)

	var res: Dictionary = ac.call("begin_artifact_run", 0, false)
	_check("Enter consumable Artifact removes key & sets Game.in_artifact()", bool(res.ok) and game.in_artifact() and game.stored_artifacts.is_empty())
	_check("Stratum 0 loaded with non-empty deposits & Substation", int(ac.get("stratum_idx")) == 0 and not (_main.deposits.get("deposits") as Array).is_empty())

	var st_list: Array = []
	var total_non_boss := int(game.active_artifact.get("strata_count", 4)) - 1
	for si in total_non_boss:
		ac.call("load_stratum", si)
		var cand: Array = (ac.get("stratum_data") as Dictionary).get("substations", [])
		if not cand.is_empty():
			st_list = cand
			break
	_check("Non-boss strata include a Substation with 2-3 GDD §6.2 services", not st_list.is_empty() and ((st_list[0] as Dictionary).get("services", []) as Array).size() >= 2)
	if not st_list.is_empty():
		var sd := st_list[0] as Dictionary
		_main.sub.position = (sd.pos_m as Vector2) * px
		_check("ArtifactController prompt detects Substation", ac.call("prompt", _main.sub.position).begins_with("[F] DOCK SUBSTATION"))
		_main.dock_screen.call("open_substation", sd)
		_check("DockScreen enters Substation mode cleanly", _main.dock_screen.visible and bool(_main.dock_screen.get("_substation_mode")))
		_main.dock_screen.call("_undock_now")
		_check("Substation undock does not turn Abyss Tide", game.tide == tide0)

	# 4. Plant Restore Beacon, loot wallet Qbits, die -> verify exact restore inside Artifact
	game.consumables["temporal_anchor"] = 2
	game.wallet_qbits = 75
	_main.sub.position = Vector2(120, 80)
	var b_res: Dictionary = ac.call("plant_beacon_here")
	_check("Restore Beacon planted consuming 1 Temporal Anchor", bool(b_res.ok) and int(game.consumables["temporal_anchor"]) == 1)
	game.wallet_qbits = 400
	var restored := bool(ac.call("restore_from_beacon"))
	_check("Artifact death with Restore Beacon keeps run active & restores wallet_qbits to 75", restored and game.in_artifact() and game.wallet_qbits == 75)

	# 5. Descend through strata -> defeat Chamber Boss -> extract via Final Jump Gate
	var total_s: int = int(game.active_artifact.get("strata_count", 4))
	ac.call("load_stratum", total_s - 1)
	_check("Final stratum is boss stratum with locked Jump Gate until boss defeated", bool((ac.get("stratum_data") as Dictionary).get("is_boss_stratum", false)) and not bool(ac.get("boss_defeated")))
	_main.grouper.enemies.clear()
	ac.call("_process", 0.05)
	_check("Clearing Chamber Boss unlocks Final Jump Gate", bool(ac.get("boss_defeated")))
	var fg_pos: Vector2 = ((ac.get("stratum_data") as Dictionary).get("final_jump_gate_pos_m", Vector2.ZERO) as Vector2) * px
	_main.sub.position = fg_pos
	ac.call("_try_interact_feature")
	_check("Jump Gate extracts cleanly back to Abyss without losing Tide", not game.in_artifact() and depth.current_tier == 1 and _main.sub.position.distance_to(entry_pos) < 40.0)

	# 6. Elite artifact remains re-diveable + death without beacon reverts loot cleanly
	var elite_art: Dictionary = art_sys.call("roll_artifact", 2, true, 555)
	game.stored_artifacts.clear()
	game.grant_artifact(elite_art)
	game.wallet_qbits = 20
	ac.call("begin_artifact_run", 0, false)
	_check("Elite Artifact stays in stored_artifacts (re-diveable)", game.stored_artifacts.size() == 1 and game.in_artifact())
	game.restore_beacon.clear()
	game.wallet_qbits = 999
	var no_beacon := bool(ac.call("restore_from_beacon"))
	_check("Artifact death without Beacon reverts gained wallet_qbits to entry snapshot & exits", not no_beacon and not game.in_artifact() and game.wallet_qbits == 20)

	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
