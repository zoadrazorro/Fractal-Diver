extends SceneTree
## End-to-end M7 integration & complete GDD gate (GDD §21, §23, §24):
##   - Abyss Atlas [M]: sonar-painted charting 50% blueprint & 100% rare reward
##   - Accessibility toggles: CRT on/off, intensity shader scaling, high-contrast HUD
##   - In-flight Module Hotkeys [1..5] + Overdrive [Ctrl+1..5]
##   - Bestiary Codex 3-scan unlock + endgame Audio states (seed_boss / aleph_null)
##   - Coexistence of all fullscreen terminal overlays (Dock, Fitting, Inventory, Atlas, Reliquary)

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
	if _f > 4:
		quit(1)
		return true

	var game := root.get_node("Game")
	var depth := root.get_node("Depth")
	var audio := root.get_node("Audio")
	var palette := root.get_node("Palette")

	# 1. AtlasScreen [M] open/draw/zoom/close
	var atlas_ui: Control = _main.get("atlas_screen")
	_check("AtlasScreen wired & starts closed with MOUSE_FILTER_IGNORE", atlas_ui != null and not atlas_ui.visible and atlas_ui.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	atlas_ui.call("open")
	atlas_ui.queue_redraw()
	var open_ok := atlas_ui.visible and atlas_ui.mouse_filter == Control.MOUSE_FILTER_STOP
	atlas_ui.call("close")
	_check("AtlasScreen opens, draws, pauses cleanly & closes cleanly", open_ok and not atlas_ui.visible and atlas_ui.mouse_filter == Control.MOUSE_FILTER_IGNORE)

	# 2. Tier Charting 50% Blueprint + 100% Rare Reward
	var bp_before: int = (game.get("bound_blueprints") as Array).size()
	var mod_before: int = (game.get("stored_modules") as Array).size()
	var n_sub := int(depth.call("sublevel_count_for", 1)) if depth.has_method("sublevel_count_for") else 3
	for s in range(n_sub):
		for a_i in 12:
			for r_i in 4:
				var ang := TAU * float(a_i) / 12.0 + 0.05
				var rad_px := (float(r_i) + 0.5) * (1500.0 / 4.0) * 18.0
				game.call("record_chart_sample", 1, s, Vector2.RIGHT.rotated(ang) * rad_px)
	var pct := float(game.call("tier_chart_pct", 1))
	_check("Tier I charting reaches 100%% and grants 50%% blueprint + 100%% Rare module", pct >= 99.9 and (game.get("bound_blueprints") as Array).size() > bp_before and (game.get("stored_modules") as Array).size() > mod_before)

	# 3. Accessibility toggles & CRT shader live sync
	game.call("set_accessibility", "crt_enabled", false)
	var crt_rect: ColorRect = _main.get("_crt_rect")
	var crt_mat: ShaderMaterial = _main.get("_crt_mat")
	_check("CRT toggle disables _crt_rect visibility live", crt_rect != null and not crt_rect.visible)
	game.call("set_accessibility", "crt_enabled", true)
	game.call("set_accessibility", "crt_intensity", 0.5)
	game.call("set_accessibility", "high_contrast_hud", true)
	game.call("set_accessibility", "screen_shake_enabled", false)
	var curv := float(crt_mat.get_shader_parameter("curvature")) if crt_mat != null else -1.0
	var p_lbl: Label = _main.get("prompt_label")
	_check("CRT intensity scales shader curvature & high-contrast HUD updates label", is_equal_approx(curv, 0.025) and p_lbl != null and p_lbl.get_theme_color("font_color") == palette.FOAM and not bool(game.get("screen_shake_enabled")))

	# 4. In-flight Module Hotkeys [1..5] & Overdrive [Ctrl+1..5]
	game.fitted_modules.clear()
	game.fitted_modules.append("shield_booster")
	_main.sub.call("refresh_fitting")
	_main.sub.set("shield", 20.0)
	_main.sub.set("charge", 100.0)
	var od_res: Dictionary = game.call("activate_module_hotkey", 1, true)
	var hk_res: Dictionary = game.call("activate_module_hotkey", 1, false)
	_check("Module hotkey 1 & Overdrive toggle restore shield cleanly", bool(od_res.get("overdrive", false)) and str(hk_res.get("module", "")) == "shield_booster" and float(_main.sub.get("shield")) >= 75.0)

	# 5. Bestiary Codex 3-scan unlock + endgame Audio states
	for _sc in 3:
		game.call("record_bestiary", "cantor_jelly", true, false)
	var rel_ui: Control = _main.get("reliquary_screen")
	var best_entry: Dictionary = rel_ui.call("_bestiary_entry", {"id": "cantor_jelly", "aliases": []})
	_check("Bestiary Codex unlocks weaknesses after 3 scans", bool(best_entry.get("unlocked", false)) and int(best_entry.get("scans", 0)) >= 3)

	var mus_files: Variant = audio.get("MUSIC_FILES")
	var sfx_files: Variant = audio.get("SFX_FILES")
	_check("Endgame Audio loops (seed_boss, aleph_null) & M7 SFX loaded cleanly", (mus_files is Dictionary) and (mus_files as Dictionary).has("seed_boss") and (mus_files as Dictionary).has("aleph_null") and (sfx_files is Dictionary) and (sfx_files as Dictionary).has("singularity_warp") and (sfx_files as Dictionary).has("overdrive_burst"))

	# 6. UI Non-Overlap & HUD Input Pass-Through Guard
	var dm: Label = _main.get("depth_meter")
	_check("HUD panels never block mouse clicks (MOUSE_FILTER_IGNORE)", dm.mouse_filter == Control.MOUSE_FILTER_IGNORE and rel_ui.mouse_filter == Control.MOUSE_FILTER_IGNORE and atlas_ui.mouse_filter == Control.MOUSE_FILTER_IGNORE)

	print("M7_GATE fails=%d" % _fails)
	quit(0 if _fails == 0 else 1)
	return true
