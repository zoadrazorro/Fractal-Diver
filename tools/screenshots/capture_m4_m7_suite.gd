extends SceneTree
## Comprehensive M4–M7 visual showcase screenshot suite (GDD §5–24):
## Captures 18 1920x1080 PNGs covering Artifact Dives, Substations, Cruiser/Drones,
## Skill Trees & Mastery, Recursion Forge, Deep Fauna & Mindvirus, Leviathan,
## Voidwhale Pod, Corsairs/Warlords, Abyss Atlas [M], 10x10 Reliquary, 89 Lore
## Archive, Bestiary Codex, Singularity/Accessibility/NG+, The Seed (#20 Diver Below),
## and ALEPH-NULL Strata 8 & 9, plus `00_contact_sheet.png`.
##
## Run from repo root (needs an active display):
##   ~/Documents/Godot_v4.7.2-stable_linux.x86_64 --path . -s tools/screenshots/capture_m4_m7_suite.gd

var _driver: Node


func _initialize() -> void:
	_driver = Driver.new()
	_driver.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child.call_deferred(_driver)


class Driver extends Node:
	const SHOT_SIZE := Vector2i(1920, 1080)
	const THUMB := Vector2i(480, 270)
	const SHEET_COLS := 4

	var main: Node
	var game: Node
	var depth: Node
	var out_dir := ""
	var shots: Array[String] = []

	func _ready() -> void:
		game = get_node("/root/Game")
		depth = get_node("/root/Depth")
		game.persist_enabled = false
		AudioServer.set_bus_mute(0, true)
		out_dir = ProjectSettings.globalize_path("res://docs/screenshots/m4_m7")
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--out="):
				out_dir = a.substr(6)
		DirAccess.make_dir_recursive_absolute(out_dir)
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(SHOT_SIZE)
		main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(main)
		_run()

	func _process(_d: float) -> void:
		if main and main.sub and not game.docked:
			if float(main.sub.get("hull_integrity")) < 0.85:
				main.sub.call("repair_full")

	func _wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, false, true).timeout

	func _shot(shot_name: String) -> void:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img.get_size() != SHOT_SIZE:
			img.resize(SHOT_SIZE.x, SHOT_SIZE.y, Image.INTERPOLATE_LANCZOS)
		var path := "%s/%02d_%s.png" % [out_dir, shots.size() + 1, shot_name]
		img.save_png(path)
		shots.append(path)
		print("[capture_m4_m7] ", path)

	func _dismiss_cards() -> void:
		if main.title_card != null and main.title_card.has_method("dismiss"):
			main.title_card.call("dismiss")

	func _run() -> void:
		await _wait(0.35)
		var mm: Control = main.get("main_menu")
		if mm != null and mm.has_method("close_menu"):
			mm.call("close_menu")
		_dismiss_cards()
		game.tutorial_completed = true
		var am_hud: Control = main.get("agent_mission")
		if am_hud != null:
			am_hud.visible = false

		# Seed showcase state cleanly (in-memory only: persist_enabled == false).
		var hulls_arr: Array[String] = ["diver_mk1", "corvette_mk1", "frigate_mk1", "cruiser_mk1"]
		game.owned_hulls = hulls_arr
		game.hull_id = "cruiser_mk1"
		var mods_arr: Array[String] = [
			"pulse_laser", "plasma_lance", "sonic_emitter",
			"shield_booster", "remora_drone", "lantern_drone",
			"qad_drive", "singularity_drive",
		]
		game.fitted_modules = mods_arr
		game.qbits = 4250
		game.wallet_qbits = 380
		game.data_crystals = {1: 6, 2: 5, 3: 4, 4: 3, 5: 3}
		game.voidic_gas = 4.0
		game.mindvirus_spores = 9
		game.recursion_cube_unlocked = true
		game.singularity_drive_mk = 2
		game.seed_defeated = true
		game.has_aleph_skin = true
		game.synapse_points = {"weapons": 5, "armor": 3, "wildcard": 4}
		game.grant_mastery_xp("pulse_laser", 140)
		game.grant_mastery_xp("plasma_lance", 220)
		game.unlock_skill_node("weapons", "ordnance", 1)
		game.unlock_skill_node("weapons", "kinetics", 1)
		var dt_arr: Array[int] = [1, 2, 3, 4, 5]
		game.discovered_tiers = dt_arr
		main.sub.call("refresh_fitting")

		# Give 3 rich Artifact Keys
		var art_sys := load("res://scripts/world/artifact_system.gd")
		game.stored_artifacts.clear()
		game.grant_artifact(art_sys.call("roll_artifact", 1, false, 101))
		game.grant_artifact(art_sys.call("roll_artifact", 3, true, 303))
		game.grant_artifact(art_sys.call("roll_artifact", 5, true, 505))

		# 1. Inventory [A] Artifact Keys
		var inv: Control = main.get("inventory_screen")
		inv.call("open")
		inv.set("show_artifacts", true)
		inv.queue_redraw()
		await _wait(0.25)
		await _shot("artifact_key_inventory")
		inv.call("close")

		# 2. Artifact Dive Stratum + Substation + Gate
		var art_ctrl: Node2D = main.get("artifact_ctrl")
		art_ctrl.call("begin_artifact_run", 1, false)
		await _wait(0.35)
		_dismiss_cards()
		var sdata: Dictionary = art_ctrl.get("stratum_data")
		var subs: Array = sdata.get("substations", [])
		if not subs.is_empty():
			var s_pos := (subs[0].get("pos_m", Vector2.ZERO) as Vector2) * 18.0
			main.sub.position = s_pos + Vector2(-70.0, 20.0)
		await _wait(0.45)
		await _shot("artifact_dive_stratum")

		# 3. Substation Services UI
		var sub_data: Dictionary = subs[0] if not subs.is_empty() else {
			"id": "substation_cantor",
			"name": "SUBSTATION CANTOR-3",
			"services": art_sys.call("roll_substation_services", 3, 777, []),
		}
		main.dock_screen.call("open_substation", sub_data)
		await _wait(0.25)
		await _shot("substation_services")
		main.dock_screen.call("_undock_now")
		await _wait(0.15)
		art_ctrl.call("_deactivate")
		game.active_artifact.clear()

		# 4. Cruiser + Drones + Plasma Lance firing in Tier I / II open reef
		depth.call("set_sublevel", 2, 0, true)
		_dismiss_cards()
		main.sub.position = game.station_pos + Vector2(220.0, 120.0)
		game.equipped_weapon = "plasma_lance"
		main.sub.call("refresh_fitting")
		if main.pilotfish != null and main.pilotfish.has_method("sync_drones"):
			main.pilotfish.call("sync_drones")
		Input.action_press("fire")
		await _wait(0.55)
		await _shot("hull_cruiser_and_drones")
		Input.action_release("fire")

		# 5. Fitting Screen — Skill Trees Tab
		var fit: Control = main.get("fitting_screen")
		fit.call("open")
		fit.set("_view_mode", "skills")
		fit.queue_redraw()
		await _wait(0.25)
		await _shot("fitting_core_and_skills")
		fit.call("close")

		# 6. Dock Screen — Fabricator / Recursion Forge & Theorems
		main.call("_on_dock")
		main.dock_screen.active_tab = main.dock_screen.TAB_FABRICATOR
		main.dock_screen.queue_redraw()
		await _wait(0.25)
		await _shot("dock_recursion_forge")
		main.dock_screen.call("_undock_now")
		await _wait(0.15)

		# 7. Tier IV Fauna & Minibosses (Menger Halls + Mindvirus aura)
		depth.call("set_sublevel", 4, 1, true)
		_dismiss_cards()
		main.sub.position = Vector2(300.0, -200.0)
		var t4_mgr: Node2D = main.get("tier4_fauna")
		var mb_mgr: Node2D = main.get("tier34_minibosses")
		if t4_mgr != null:
			t4_mgr.call("spawn_near", main.sub.position + Vector2(140.0, -50.0), 3)
			for e in (t4_mgr.get("enemies") as Array):
				e["mindvirus"] = true
		if mb_mgr != null:
			mb_mgr.call("spawn_near", main.sub.position + Vector2(-180.0, 60.0), 1)
		await _wait(0.55)
		await _shot("tier4_fauna_and_miniboss")

		# 8. #18 Mandelbrot Leviathan Boss
		depth.call("set_sublevel", 3, 2, true)
		_dismiss_cards()
		main.sub.position = Vector2(-240.0, 120.0)
		var db_mgr: Node2D = main.get("deep_bosses")
		if db_mgr != null:
			db_mgr.get("enemies").clear()
			var lev: Dictionary = db_mgr.call("spawn_species", "mandelbrot_leviathan", main.sub.position + Vector2(210.0, -30.0), 3)
			if not lev.is_empty():
				main.sub.position = (lev.get("pos", Vector2.ZERO) as Vector2) + Vector2(-220.0, 20.0)
		await _wait(0.65)
		await _shot("mandelbrot_leviathan")

		# 9. #19 Voidwhale Matriarch & Pod
		depth.call("set_sublevel", 5, 1, true)
		_dismiss_cards()
		main.sub.position = Vector2(180.0, 140.0)
		if db_mgr != null:
			db_mgr.get("enemies").clear()
			var whale: Dictionary = db_mgr.call("spawn_voidwhale_pod", main.sub.position + Vector2(200.0, -40.0), 5)
			if not whale.is_empty():
				main.sub.position = (whale.get("pos", Vector2.ZERO) as Vector2) + Vector2(-240.0, 30.0)
		await _wait(0.55)
		await _shot("voidwhale_matriarch_pod")

		# 10. Brine Corsair / Warlord Encounter + Pirate Comms Parley
		depth.call("set_sublevel", 3, 1, true)
		_dismiss_cards()
		var npcs: Node2D = main.get("npc_divers")
		if npcs != null and main.npc_comms != null:
			var band: Array = npcs.call("spawn_corsair_band", 3, main.sub.position + Vector2(180.0, 0.0))
			var cap_npc: Dictionary = band[0] if not band.is_empty() else {"id": 91, "role": "pirate_captain", "faction": "corsairs", "name": "Captain Kestrel", "hostile": true}
			main.npc_comms.call("open_for", cap_npc)
			await _wait(0.25)
			await _shot("corsairs_and_warlord")
			main.npc_comms.call("close")
			await _wait(0.15)

		# 11. Abyss Atlas [M] with charted sector paint & milestone progress
		depth.call("set_sublevel", 1, 1, true)
		_dismiss_cards()
		for a_i in 10:
			game.call("record_chart_sample", 1, 1, Vector2.RIGHT.rotated(TAU * float(a_i) / 12.0) * 650.0 * 18.0)
		var atl: Control = main.get("atlas_screen")
		atl.call("open")
		atl.queue_redraw()
		await _wait(0.25)
		await _shot("abyss_atlas_m")
		atl.call("close")

		# Unlock all 100 Figures, 40 Lore chips & Bestiary scans for Codex screens
		for i in 100:
			game.call("collect_figure", "fig_%03d" % i, true)
		for l in range(1, 56):
			game.call("unlock_lore", "lore_%02d" % l, true)
		for sp_id in ["koch_krill", "cantor_jelly", "mandelbrot_leviathan", "voidwhale_matriarch", "the_diver_below"]:
			for _k in 5:
				game.call("record_bestiary", sp_id, true, true)
		game.hull_skin = "aleph"
		main.sub.call("refresh_fitting")

		# 12–15. Reliquary 10x10 / Lore Archive / Bestiary Codex / Singularity & NG+
		var rel: Control = main.get("reliquary_screen")
		rel.call("open")
		for pair in [[0, "reliquary_10x10_cabinet"], [1, "lore_archive_89_chips"], [2, "bestiary_codex"], [3, "singularity_accessibility_ng"]]:
			rel.set("active_tab", pair[0])
			rel.queue_redraw()
			await _wait(0.25)
			await _shot(pair[1])
		rel.call("close")

		# 16. Tier V Low2 — The Seed vs #20 The Diver Below
		main.sub.position = Vector2(0.0, 240.0)
		depth.call("set_sublevel", 5, 2, true)
		_dismiss_cards()
		main.call("_check_enter_the_seed")
		await _wait(0.60)
		await _shot("the_seed_diver_below")

		# 17. ALEPH-NULL Stratum 8 — Old Gods
		art_ctrl.call("begin_aleph_null_run", true)
		art_ctrl.call("load_stratum", 8)
		await _wait(0.35)
		_dismiss_cards()
		if db_mgr != null:
			var d_list: Array = db_mgr.get("enemies")
			if not d_list.is_empty():
				main.sub.position = (d_list[0].get("pos", Vector2.ZERO) as Vector2) + Vector2(-240.0, 40.0)
		await _wait(0.45)
		await _shot("aleph_null_stratum_8_old_gods")

		# 18. ALEPH-NULL Stratum 9 — The Metafractal Heart (ALEPH)
		art_ctrl.call("load_stratum", 9)
		await _wait(0.35)
		_dismiss_cards()
		var ab_mgr: Node2D = main.get("aleph_boss")
		if ab_mgr != null:
			var a_list: Array = ab_mgr.get("enemies")
			if not a_list.is_empty():
				main.sub.position = (a_list[0].get("pos", Vector2.ZERO) as Vector2) + Vector2(-240.0, 0.0)
		await _wait(0.45)
		await _shot("aleph_null_stratum_9_heart")

		_contact_sheet()
		print("[capture_m4_m7] COMPLETE: %d PNGs + contact sheet saved to %s" % [shots.size(), out_dir])
		get_tree().quit()

	func _contact_sheet() -> void:
		var rows := ceili(float(shots.size()) / SHEET_COLS)
		var sheet := Image.create(THUMB.x * SHEET_COLS, THUMB.y * rows, false, Image.FORMAT_RGB8)
		sheet.fill(Color(0.02, 0.04, 0.12))
		for i in shots.size():
			var img := Image.load_from_file(shots[i])
			img.convert(Image.FORMAT_RGB8)
			img.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, THUMB), Vector2i((i % SHEET_COLS) * THUMB.x, (i / SHEET_COLS) * THUMB.y))
		sheet.save_png(out_dir + "/00_contact_sheet.png")
