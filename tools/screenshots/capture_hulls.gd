extends SceneTree
## Captures one crisp 1920x1080 screenshot per HullDef (`diver_mk1`, `diver_mk2`,
## `corvette_mk1`, `frigate_mk1`, `cruiser_mk1`) parked in open water of its
## design depth tier + a 5-panel contact sheet in `docs/screenshots/hulls/`.
##
## Run from repo root:
##   ~/Documents/Godot_v4.7.2-stable_linux.x86_64 --path . -s tools/screenshots/capture_hulls.gd

var _driver: Node


func _initialize() -> void:
	_driver = Driver.new()
	_driver.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child.call_deferred(_driver)


class Driver extends Node:
	const SHOT_SIZE := Vector2i(1920, 1080)
	const THUMB := Vector2i(640, 360)
	const HULL_SPECS := [
		{"id": "diver_mk1", "tier": 1, "sub": 1, "skin": "default", "zoom": 1.45, "mods": ["pulse_laser"]},
		{"id": "diver_mk2", "tier": 2, "sub": 0, "skin": "explorer", "zoom": 1.45, "mods": ["pulse_laser", "drill2"]},
		{"id": "corvette_mk1", "tier": 2, "sub": 1, "skin": "default", "zoom": 1.35, "mods": ["plasma_lance", "sonic_emitter", "shield_booster"]},
		{"id": "frigate_mk1", "tier": 3, "sub": 0, "skin": "outlaw", "zoom": 1.25, "mods": ["plasma_lance", "julia_projector", "remora_drone", "wrasse_drone"]},
		{"id": "cruiser_mk1", "tier": 4, "sub": 0, "skin": "aleph", "zoom": 1.05, "mods": ["recursion_cannon", "plasma_lance", "sonic_emitter", "lantern_drone", "remora_drone", "singularity_drive"]},
	]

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
		out_dir = ProjectSettings.globalize_path("res://docs/screenshots/hulls")
		DirAccess.make_dir_recursive_absolute(out_dir)
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(SHOT_SIZE)
		main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(main)
		_run()

	func _wait(sec: float) -> void:
		await get_tree().create_timer(sec, true, false, true).timeout

	func _open_spot(t: int, s: int) -> Vector2:
		depth.set_sublevel(t, s, true)
		main.deposits.call("regenerate")
		main.loot_drops.call("clear_drops")
		if main.title_card != null:
			main.title_card.call("dismiss")
		var center := game.station_pos + Vector2(0.0, 14.0 * 18.0) if (game.layout != null and game.layout.has_station) else Vector2.ZERO
		var rng := RandomNumberGenerator.new()
		rng.seed = 2026 + t * 17 + s
		var best := center
		var best_score := -1.0
		var thr := float(depth.reef_threshold) - 0.05
		for _i in 220:
			var p := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 2000.0)
			var ok := depth.density_at(p) < thr
			if ok:
				for j in 8:
					if depth.density_at(p + Vector2.from_angle(j * TAU / 8.0) * 140.0) >= thr:
						ok = false
						break
			if not ok:
				continue
			var reef := 0
			for j in 24:
				if depth.density_at(p + Vector2.from_angle(j * TAU / 24.0) * 420.0) >= float(depth.reef_threshold):
					reef += 1
			var score := 1.0 - absf(float(reef) / 24.0 - 0.38)
			if score > best_score:
				best_score = score
				best = p
		return best

	func _run() -> void:
		await _wait(0.35)
		var mm: Control = main.get("main_menu")
		if mm != null and mm.has_method("close_menu"):
			mm.call("close_menu")
		game.tutorial_completed = true
		if main.agent_mission != null:
			main.agent_mission.visible = false
		var all_hulls: Array[String] = ["diver_mk1", "diver_mk2", "corvette_mk1", "frigate_mk1", "cruiser_mk1"]
		game.owned_hulls = all_hulls
		game.has_aleph_skin = true

		for idx in HULL_SPECS.size():
			var sp: Dictionary = HULL_SPECS[idx]
			var hid := str(sp.id)
			var mods: Array[String] = []
			for m in (sp.mods as Array):
				mods.append(str(m))
			game.hull_id = hid
			game.fitted_modules = mods
			game.hull_skin = str(sp.skin)
			var pos := _open_spot(int(sp.tier), int(sp.sub))
			# Clear enemies cleanly so the hull stays centered & serene.
			main.krill.get("krill").clear()
			for m_node in main.enemy_nodes:
				if m_node != main.krill and m_node.get("enemies") is Array:
					(m_node.get("enemies") as Array).clear()
			main.sub.call("refresh_fitting")
			main.sub.call("repair_full")
			main.sub.call("respawn_at", pos)
			if main.pilotfish != null and main.pilotfish.has_method("sync_drones"):
				main.pilotfish.call("sync_drones")
			if main.camera != null:
				var z := float(sp.zoom)
				main.camera.zoom = Vector2(z, z)
			Input.action_press("move_right")
			await _wait(0.30)
			Input.action_release("move_right")
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img.get_size() != SHOT_SIZE:
				img.resize(SHOT_SIZE.x, SHOT_SIZE.y, Image.INTERPOLATE_LANCZOS)
			var path := "%s/hull_%02d_%s.png" % [out_dir, idx + 1, hid]
			img.save_png(path)
			shots.append(path)
			print("[hulls] ", path)

		# Build 3x2 contact sheet for all 5 hulls
		var cols := 3
		var rows := 2
		var sheet := Image.create(THUMB.x * cols, THUMB.y * rows, false, Image.FORMAT_RGB8)
		sheet.fill(Color(0.024, 0.043, 0.122))
		for i in shots.size():
			var himg := Image.load_from_file(shots[i])
			himg.convert(Image.FORMAT_RGB8)
			himg.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(himg, Rect2i(Vector2i.ZERO, THUMB), Vector2i((i % cols) * THUMB.x, (i / cols) * THUMB.y))
		sheet.save_png(out_dir + "/hulls_contact_sheet.png")
		print("[hulls] COMPLETE: %d hull PNGs + sheet in %s" % [shots.size(), out_dir])
		get_tree().quit()
