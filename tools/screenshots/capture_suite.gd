extends SceneTree
## Screenshot suite: boots the real game, stages each feature through its normal
## code paths and input actions, and saves one PNG per shot plus a contact sheet.
##
##   $GODOT --path . -s tools/screenshots/capture_suite.gd
##   $GODOT --path . -s tools/screenshots/capture_suite.gd -- --out=/abs/dir
##
## Needs a display (not --headless). It opens a window for about two minutes.
## Launching with -s turns off Game.persist_enabled, so no save slot or
## expedition log is written. Audio is muted for the run.
## Default output: res://docs/screenshots/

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
	var god_mode := true

	func _ready() -> void:
		game = get_node("/root/Game")
		depth = get_node("/root/Depth")
		game.persist_enabled = false
		AudioServer.set_bus_mute(0, true)
		out_dir = ProjectSettings.globalize_path("res://docs/screenshots")
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--out="):
				out_dir = a.substr(6)
		DirAccess.make_dir_recursive_absolute(out_dir)
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(SHOT_SIZE)
		main = load("res://scenes/main.tscn").instantiate()
		get_tree().root.add_child(main)
		_run()

	func _process(_d: float) -> void:
		# Keep the sub alive between shots so a stray bite never pops the death dock.
		if god_mode and main and main.sub and not game.docked:
			if float(main.sub.get("hull_integrity")) < 0.8:
				main.sub.call("repair_full")

	# ── helpers ─────────────────────────────────────────────────────────────

	func wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, false, true).timeout

	func shot(shot_name: String) -> void:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img.get_size() != SHOT_SIZE:
			img.resize(SHOT_SIZE.x, SHOT_SIZE.y, Image.INTERPOLATE_LANCZOS)
		var path := "%s/%02d_%s.png" % [out_dir, shots.size() + 1, shot_name]
		img.save_png(path)
		shots.append(path)
		print("[capture] ", path)

	func tap(action: StringName, hold := 0.08) -> void:
		Input.action_press(action)
		await wait(hold)
		Input.action_release(action)

	## Point the right-stick aim at a world position (the game reads aim from the stick).
	func aim_at(world_pos: Vector2) -> void:
		var dir: Vector2 = (world_pos - main.sub.position).normalized()
		for a in ["aim_left", "aim_right", "aim_up", "aim_down"]:
			Input.action_release(a)
		if dir.x > 0.0: Input.action_press("aim_right", dir.x)
		if dir.x < 0.0: Input.action_press("aim_left", -dir.x)
		if dir.y > 0.0: Input.action_press("aim_down", dir.y)
		if dir.y < 0.0: Input.action_press("aim_up", -dir.y)

	func release_all() -> void:
		for a in InputMap.get_actions():
			Input.action_release(a)

	## Hold fire for `sec`, re-aiming at the nearest live target of `mgr` each 0.1 s.
	func fire_at(mgr: Node, list_prop: String, sec: float) -> void:
		var t := 0.0
		Input.action_press("fire")
		while t < sec:
			var best := Vector2.INF
			for e in mgr.get(list_prop):
				if float(e.get("hp", 1.0)) > 0.0 and (best == Vector2.INF or main.sub.position.distance_to(e.pos) < main.sub.position.distance_to(best)):
					best = e.pos
			if best != Vector2.INF:
				aim_at(best)
			await wait(0.1)
			t += 0.1
		Input.action_release("fire")

	func teleport(px: Vector2) -> void:
		main.sub.call("respawn_at", px)
		main.sub.set("velocity", Vector2.ZERO)

	func clear_enemies() -> void:
		main.krill.get("krill").clear()
		for m in main.enemy_nodes:
			if m != main.krill and m.get("enemies") is Array:
				(m.get("enemies") as Array).clear()

	## Spawn one entity from an enemy manager and park it at `px`.
	func place_enemy(mgr: Node, px: Vector2) -> void:
		var list: Array = mgr.get("enemies")
		var before := list.size()
		mgr.call("spawn_near", px, 1)
		if list.size() > before:
			list[list.size() - 1].pos = px

	func open_water_spot() -> Vector2:
		var lay = game.layout
		if lay != null and lay.has_station:
			return game.station_pos + Vector2(0, 14.0 * AbyssField.PX_PER_M)
		if lay != null and not lay.landing_basins.is_empty():
			return (lay.landing_basins[0].pos as Vector2) * AbyssField.PX_PER_M
		if lay != null and not lay.dive_trenches.is_empty():
			return (lay.dive_trenches[0].mouth as Vector2) * AbyssField.PX_PER_M
		return Vector2.ZERO

	func is_open(p: Vector2, r: float) -> bool:
		var thr: float = depth.reef_threshold - 0.04
		if depth.density_at(p) >= thr:
			return false
		for j in 8:
			if depth.density_at(p + Vector2.from_angle(j * TAU / 8.0) * r) >= thr:
				return false
		return true

	## Open water for the sub, framed by reef on screen: samples the CPU collision
	## field (the same field the shader draws) around `center`.
	func scenic_spot(center: Vector2) -> Vector2:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4099
		var best := center
		var best_score := -1.0
		for i in 260:
			var p := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 2400.0)
			if not is_open(p, 80.0):
				continue
			var reef := 0
			for j in 30:
				var q := p + Vector2.from_angle(j * TAU / 30.0) * (300.0 + 180.0 * float(j % 3))
				if depth.density_at(q) >= depth.reef_threshold:
					reef += 1
			var score := 1.0 - absf(float(reef) / 30.0 - 0.45)
			if score > best_score:
				best_score = score
				best = p
		return best

	func go_to_sublevel(t: int, s: int, scenic := true) -> void:
		depth.set_sublevel(t, s, true)
		main.deposits.call("regenerate")
		clear_enemies()
		main.loot_drops.call("clear_drops")
		var spot := open_water_spot()
		teleport(scenic_spot(spot) if scenic else spot)
		main.title_card.call("dismiss")

	# ── the sequence ────────────────────────────────────────────────────────

	func _run() -> void:
		await wait(1.6)
		if main.main_menu.visible:
			await shot("main_menu")
			main.main_menu.call("start_new_slot", 1)
		else:
			push_warning("Main menu not shown (launched with --skip-menu?)")
		await wait(1.5)
		await shot("title_card_entering_the_abyss")

		await wait(4.0)   # let the card fade; Contract 00 tutorial is on screen
		teleport(game.station_pos + Vector2(-120.0, 300.0))   # frame Primus above the sub
		await wait(0.6)
		await shot("station_primus_and_tutorial")
		main.agent_mission.call("skip_mission")

		# Pick the deposit used for sonar and mining: the nearest one away from Primus.
		var dep := {}
		var best_d := INF
		for d in main.deposits.get("deposits"):
			var dist: float = (d.pos as Vector2).distance_to(game.station_pos)
			if dist > 400.0 and dist < best_d:
				best_d = dist
				dep = d
		if not dep.is_empty():
			teleport((dep.pos as Vector2) + Vector2(-260.0, 120.0))
			await wait(0.4)
		await tap("sonar")
		await wait(0.3)
		await shot("sonar_ping_reveals_deposits")
		await wait(0.8)

		# Small fry: a Koch Krill swarm against the dart tube.
		game.equipped_weapon = "dart"
		var here: Vector2 = main.sub.position
		main.krill.call("spawn_near", here, 9)
		for k in main.krill.get("krill"):
			k.pos = here + Vector2.from_angle(randf() * TAU) * randf_range(140.0, 260.0)
		await fire_at(main.krill, "krill", 1.6)
		Input.action_press("fire")
		await shot("combat_koch_krill_darts")
		release_all()
		await wait(1.0)
		clear_enemies()

		# Phase-Lock mining with krill closing in on the drill noise.
		if not dep.is_empty():
			main.deposits.call("reveal", dep)
			teleport((dep.pos as Vector2) + Vector2(-46.0, 0.0))
			await wait(0.3)
			main.phase_lock.call("_start", dep)
			for i in 10:
				Input.action_press("interact")
				await wait(0.18)
				Input.action_release("interact")
				await wait(0.12)
			main.krill.call("spawn_near", main.sub.position, 5)
			for i in 4:
				Input.action_press("interact")
				await wait(0.18)
				Input.action_release("interact")
				await wait(0.12)
			await shot("phase_lock_mining_minigame")
			release_all()
			main.phase_lock.call("_finish", "abandoned")
			main.phase_lock.set("_last_result_t", 0.0)
			await wait(1.0)
		clear_enemies()

		# Bestiary: five of the Tier I+ enemies around the sub, Pulse Laser out.
		teleport(open_water_spot() + Vector2(0, 380))
		await wait(0.4)
		game.equipped_weapon = "pulse_laser"
		var ring := [Vector2(300, -60), Vector2(-280, -120), Vector2(120, 240), Vector2(-160, 220), Vector2(250, 170)]
		var i_r := 0
		for m in main.enemy_nodes:
			if m == main.krill or m == main.grouper:
				continue
			place_enemy(m, main.sub.position + ring[i_r % ring.size()])
			i_r += 1
		await wait(0.6)
		aim_at(main.sub.position + ring[0])
		Input.action_press("fire")
		await wait(0.5)
		await shot("bestiary_and_pulse_laser")
		release_all()
		clear_enemies()

		# Miniboss: Apollonian Grouper and its circle-fish brood.
		main.loot_drops.call("clear_drops")
		place_enemy(main.grouper, main.sub.position + Vector2(520, -60))
		await wait(1.6)
		await fire_at(main.grouper, "enemies", 0.7)
		Input.action_press("fire")
		await shot("miniboss_apollonian_grouper")
		release_all()
		clear_enemies()
		await wait(0.5)

		# Drifter comms.
		var dr: Dictionary = main.npc_divers.call("spawn_drifter", "peddler", main.sub.position + Vector2(150, -30))
		dr.locked_on = true
		await wait(0.4)
		main.npc_comms.call("open_for", dr)
		await wait(0.6)
		await shot("drifter_comms_peddler")
		main.npc_comms.call("close")
		await wait(0.3)

		main.fitting_screen.call("open")
		await wait(0.6)
		await shot("ship_fitting_bay")
		main.fitting_screen.call("close")
		main.inventory_screen.call("open")
		await wait(0.6)
		await shot("inventory")
		main.inventory_screen.call("close")
		await wait(0.3)

		# Dive Trench mouth, then the Descent itself.
		if game.layout != null and not game.layout.dive_trenches.is_empty():
			var mouth: Vector2 = (game.layout.dive_trenches[0].mouth as Vector2) * AbyssField.PX_PER_M
			teleport(mouth + Vector2(0, -20))
			await wait(1.2)
			await shot("dive_trench_mouth")
			var portal: Dictionary = main.trench_markers.call("nearest_portal", main.sub.position)
			if portal.is_empty():
				portal = {"kind": "dive", "pos": mouth}
			game.equipped_weapon = "dart"
			main.descent_mode.call("start_descent", portal, depth.current_tier, depth.current_sublevel)
			Input.action_press("dive")   # plunge: shelves rush up faster
			for i in 10:
				Input.action_press("move_left" if i % 4 < 2 else "move_right")
				await wait(1.0)
				Input.action_release("move_left")
				Input.action_release("move_right")
			# Stage a Cryptid pack rising toward the sub, then open fire on it.
			var cr: Node = main.descent_mode.get("cryptids")
			var sl: Vector2 = main.descent_mode.get("_sub_local")
			if cr != null:
				var kinds := ["depth_lamprey", "trench_spine", "depth_lamprey", "trench_spine"]
				var offs := [Vector2(-170, -70), Vector2(150, -110), Vector2(-60, 130), Vector2(200, 90)]
				for c in 4:
					cr.call("spawn_cryptid", kinds[c], sl + offs[c], -14.0 - 9.0 * c, depth.current_tier)
			await wait(0.6)
			Input.action_press("fire")
			await wait(0.5)
			await shot("descent_shoot_em_up")
			release_all()
			main.descent_mode.call("_finish_descent")   # land in the next sublevel
			await wait(1.0)
			await shot("cantor_drop_title_card")
			await wait(4.5)
			teleport(scenic_spot(main.sub.position))
			await wait(0.3)
			for j in 2:
				place_enemy(main.enemy_nodes[1], main.sub.position + Vector2(260 - 520 * j, -90))
			Input.action_press("move_down")
			await wait(0.8)
			release_all()
			await shot("biome_cantor_drop")

		go_to_sublevel(2, 0)
		place_enemy(main.enemy_nodes[2], main.sub.position + Vector2(280, -100))
		Input.action_press("move_right")
		await wait(1.2)
		release_all()
		await shot("biome_twilight_spiral_tier_ii")

		go_to_sublevel(3, 0)
		place_enemy(main.enemy_nodes[4], main.sub.position + Vector2(-260, 120))
		Input.action_press("move_left")
		await wait(1.2)
		release_all()
		await shot("biome_midnight_julia_tier_iii")

		# Home to Primus and dock through the real path (no logs: persistence is off).
		go_to_sublevel(1, 1, false)
		await wait(0.5)
		main.call("_on_dock")
		await wait(0.7)
		await shot("dock_expedition_summary")
		var ds: Control = main.dock_screen
		for tab in [[ds.TAB_AGENTS, "dock_agents_contract_board"], [ds.TAB_MARKET, "dock_market"],
				[ds.TAB_BANK, "dock_bank_teller"], [ds.TAB_HANGAR, "dock_hangar"]]:
			ds.active_tab = tab[0]
			ds.queue_redraw()
			await wait(0.4)
			await shot(tab[1])

		_contact_sheet()
		print("[capture] done: %d shots in %s" % [shots.size(), out_dir])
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
