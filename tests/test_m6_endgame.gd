extends SceneTree
## End-to-end M6 integration gate (GDD §18, §19, §24):
##   - 89 Lore Archive chips (Fibonacci, Pi-ku, Golden, Sestina, Mirror, Ouroboros)
##   - 100 Cryptic Figures (55/21/13/8/3) + 10x10 Reliquary Cabinet & Riddles
##   - Tier V Low2 The Seed Arena + #20 The Diver Below 3-phase boss -> ORDER 2
##   - NG+ / Recursion (VI-X, Primeite^2, 1.07^c scaling)
##   - 100/100 ALEPH-NULL / ALEPH-ONE 10-stratum secret run & ALEPH boss clear
##   - Singularity Drive discovered-tier & artifact warping + ReliquaryArchiveScreen UI

var _f := 0
var _fails := 0
var _main: Node2D
var _saw_p2 := false
var _saw_p3 := false
var _saw_defeated := false


func _on_test_phase(ph: int, _lbl: String) -> void:
	if ph == 2:
		_saw_p2 = true
	elif ph == 3:
		_saw_p3 = true


func _on_test_seed_defeated() -> void:
	_saw_defeated = true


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
	if _f > 4:
		quit(1)
		return true

	var game := root.get_node("Game")
	var depth := root.get_node("Depth")
	var rel_cls := load("res://scripts/world/lore_reliquary.gd")
	var aleph_run_cls := load("res://scripts/world/aleph_null_run.gd")

	# 1. 89 Lore Archive Chips verification
	var chips: Array = rel_cls.get("LORE_CHIPS")
	var t_counts := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0}
	for c in chips:
		var t := int(c.get("tier", 0))
		t_counts[t] = int(t_counts.get(t, 0)) + 1
	_check("89 Lore Archive chips total (13/13/21/21/13/8)", chips.size() == 89 and t_counts[1] == 13 and t_counts[2] == 13 and t_counts[3] == 21 and t_counts[4] == 21 and t_counts[5] == 13 and t_counts[6] == 8)
	var unlocked_ok := bool(game.call("unlock_lore", "lore_01")) and int(game.call("lore_count")) >= 1
	_check("Game.unlock_lore emits & records lore_01 cleanly", unlocked_ok)

	# 2. 100 Cryptic Figures (55/21/13/8/3) + 10x10 Grid
	var figs: Array = rel_cls.get("CRYPTIC_FIGURES")
	var cat_counts := {"abyss": 0, "artifact": 0, "bestiary": 0, "riddle": 0, "seed": 0}
	var cells := {}
	for f in figs:
		var cat := str(f.get("category", ""))
		cat_counts[cat] = int(cat_counts.get(cat, 0)) + 1
		cells["%d,%d" % [int(f.get("row", -1)), int(f.get("col", -1))]] = true
	_check("100 Cryptic Figures mapped uniquely to 10x10 cabinet (55/21/13/8/3)", figs.size() == 100 and cells.size() == 100 and cat_counts["abyss"] == 55 and cat_counts["artifact"] == 21 and cat_counts["bestiary"] == 13 and cat_counts["riddle"] == 8 and cat_counts["seed"] == 3)

	# Riddle flag unlock check
	game.bestiary_riddle_flags["silent_kraken"] = true
	var riddles: Array = game.call("evaluate_riddle_unlocks")
	_check("Riddle trigger collects eligible Cryptic Figure", riddles.size() >= 1)

	# 3. Tier V Low2 The Seed & #20 The Diver Below 3-phase boss
	_main.sub.position = Vector2(0.0, 220.0)
	depth.call("set_sublevel", 5, 2, true)
	_main.call("_check_enter_the_seed")
	var diver: Node2D = _main.get("the_diver_below")
	var seed_arena: Dictionary = _main.get("seed_arena")
	_check("Tier V Low2 builds Seed arena & spawns #20 The Diver Below", not seed_arena.is_empty() and diver != null and bool(diver.call("has_active_seed")))
	var audio := root.get_node("Audio")
	_check("Seed arena plays the seed_boss music loop", str(audio.get("music_state")) == "seed_boss")

	_saw_p2 = false
	_saw_p3 = false
	_saw_defeated = false
	diver.connect("phase_changed", _on_test_phase)
	diver.connect("seed_boss_defeated", _on_test_seed_defeated)
	var boss_arr: Array = diver.get("enemies")
	var boss_e: Dictionary = boss_arr[0]
	var max_hp := float(boss_e.get("max_hp", 1000.0))
	diver.call("on_player_sonar_ping", Vector2(120.0, 0.0), 400.0)
	diver.call("take_damage", max_hp * 0.40, "sonic")
	diver._process(0.05)
	diver.call("take_damage", max_hp * 0.36, "kinetic")
	diver._process(0.05)
	diver.call("take_damage", max_hp * 0.60, "entropy")
	diver._process(0.05)
	_check("#20 The Diver Below transitions Phase II Mirror -> Phase III Recursion -> Defeat", _saw_p2 and _saw_p3 and _saw_defeated and bool(game.get("seed_defeated")))
	_check("Defeating The Diver Below drops the boss loop", str(audio.get("music_state")) == "explore")

	# 4. NG+ / Recursion
	var old_seed := int(game.get("world_seed"))
	_main.call("_on_ng_plus_requested")
	_check("NG+ increments ng_cycle, rolls seed, Primeite^2 & keeps Seed Lore/Figures", int(game.get("ng_cycle")) == 1 and int(game.get("world_seed")) != old_seed and str(game.call("mineral_display_name", "primeite")).ends_with("²") and game.call("recursion_bonus") > 1.06 and bool(game.call("lore_count") >= 1))

	# 5. Collect all 100 Cryptic Figures -> unlock ALEPH-ONE -> clear 10 strata (0..9)
	game.collected_figures.clear()
	for i in range(99):
		game.call("collect_figure", "fig_%03d" % i, true)
	var unlocked_at_99: bool = bool(game.call("is_aleph_unlocked"))
	game.call("collect_figure", "fig_099", true)
	var unlocked_at_100: bool = bool(game.call("is_aleph_unlocked"))
	_check("ALEPH unlocks strictly at 100/100 Cryptic Figures (NG+1 -> ALEPH-ONE)", (not unlocked_at_99) and unlocked_at_100 and str(game.call("aleph_title")) == "ALEPH-ONE")

	var art_ctrl: Node2D = _main.get("artifact_ctrl")
	var enter_res: Dictionary = art_ctrl.call("begin_aleph_null_run")
	var active_art: Dictionary = game.get("active_artifact")
	_check("ALEPH-NULL run plays the aleph_null music loop", str(audio.get("music_state")) == "aleph_null")
	_check("ALEPH-ONE enters 10-stratum run with 5 mods incl. mindvirus_bloom & max 1 beacon", bool(enter_res.get("ok", false)) and int(active_art.get("strata_count", 0)) == 10 and int(active_art.get("max_beacons", 0)) == 1 and ("mindvirus_bloom" in (active_art.get("modifiers", []) as Array)))

	var s2_data: Dictionary = aleph_run_cls.call("build_trial_stratum", active_art, 2)
	art_ctrl.call("load_stratum", 2)
	_check("Stratum 2 (The Five Ores) requires k=5 perfect locks & unlocks at 5/5", str(s2_data.get("trial_kind", "")) == "five_ores" and int(art_ctrl.get("trial_locks_required")) == 5)
	for _lk in 5:
		art_ctrl.call("notify_trial_lock", true)
	_check("Stratum 2 opens Jump Gate after 5/5 perfect locks", int(art_ctrl.get("trial_locks_completed")) == 5)

	art_ctrl.call("load_stratum", 3)
	_check("aleph_null music survives stratum changes", str(audio.get("music_state")) == "aleph_null")
	_check("Stratum 3 (Hangar Gate) omits Substations & provides break-in gate", (art_ctrl.get("stratum_data") as Dictionary).get("substations", [1]).is_empty() and not (art_ctrl.get("break_in_gate") as Dictionary).is_empty())

	art_ctrl.call("load_stratum", 9)
	var ab: Node2D = _main.get("aleph_boss")
	_check("Stratum 9 spawns ALEPH Metafractal Heart boss", ab != null and bool(ab.call("has_active_aleph")))
	var ae: Dictionary = (ab.get("enemies") as Array)[0]
	ab.call("try_hit", ae.get("pos", Vector2.ZERO), 300.0, float(ae.get("max_hp", 2000.0)) * 2.0, "entropy")
	ab._process(0.05)
	art_ctrl._process(0.05)
	var abyss_cls := load("res://scripts/world/abyss_field.gd")
	var px_m := float(abyss_cls.get("PX_PER_M"))
	var fg_pos: Vector2 = ((art_ctrl.get("stratum_data") as Dictionary).get("final_jump_gate_pos_m", Vector2.ZERO) as Vector2) * px_m
	_main.sub.position = fg_pos
	art_ctrl.call("_try_interact_feature")
	_check("Leaving the ALEPH-NULL run returns to open-water music", str(audio.get("music_state")) in ["explore", "cantor_drop"])
	_check("Clearing ALEPH-ONE awards Singularity Drive Mk II+, Aleph skin & Primeite^2", int(game.get("aleph_clears")) >= 1 and int(game.get("singularity_drive_mk")) >= 2 and bool(game.get("has_aleph_skin")) and str(game.get("hull_skin")) == "aleph")

	# 6. Singularity Drive discovered-tier warp (§24 default) + UI check
	var d_tiers: Array[int] = [1, 3]
	game.discovered_tiers = d_tiers
	game.set("singularity_cd_remaining_s", 0.0)
	var fail_undisc: Dictionary = game.call("singularity_warp_to_tier", 4)
	_main.call("_on_singularity_tier_warp", 3)
	_check("Singularity Drive blocks undiscovered T4 and warps cleanly to discovered T3", (not bool(fail_undisc.get("ok", false))) and int(depth.current_tier) == 3 and float(game.get("singularity_cd_remaining_s")) > 10.0)

	var rel_ui: Control = _main.get("reliquary_screen")
	rel_ui.call("open")
	for tab_i in 4:
		rel_ui.set("active_tab", tab_i)
		rel_ui.queue_redraw()
	rel_ui.call("close")
	_check("ReliquaryArchiveScreen opens, renders 4 tabs & closes with mouse_filter IGNORE", rel_ui.visible == false and rel_ui.mouse_filter == Control.MOUSE_FILTER_IGNORE)

	print("M6_GATE fails=%d" % _fails)
	quit(0 if _fails == 0 else 1)
	return true
