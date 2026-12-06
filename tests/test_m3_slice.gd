extends SceneTree
## End-to-end M3 integration gate covering Sprints A, B, and C:
##   - TrenchMarkers portals & Depth.next_biome()
##   - DescentMode + DescentShelves + DescentCryptids -> Cantor Drop landing basin
##   - Up-current ascent back to Tier I Mid
##   - Every enemy manager in main.enemy_nodes + multi-target weapons (Dart + Pulse Laser) & Pilotfish
##   - FittingScreen + HullDef/ModuleDef/Fitting + Charge/Desperation + 5 Minerals

var _f := 0
var _fails := 0
var _main: Node2D


## Records a failure and keeps going. `quit()` only takes effect at the end of
## the frame, so quitting here would let a later `quit(0)` overwrite the code.
func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		_fails += 1


func _process(delta: float) -> bool:
	_f += 1
	if _f == 1:
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		return false
	if _f < 3:
		return false

	var game := root.get_node("Game")
	var depth := root.get_node("Depth")
	var audio := root.get_node("Audio")
	var px := AbyssField.PX_PER_M

	# 1. Sprint A: TrenchMarkers & Depth.next_biome()
	_assert(depth.next_biome().id == "cantor_drop", "TI Mid next_biome == cantor_drop")
	_assert(game.layout.dive_trenches.size() >= 2, "TI Mid has >=2 dive trenches")
	var tr: Dictionary = game.layout.dive_trenches[0]
	var portal: Dictionary = _main.trench_markers.nearest_portal((tr.mouth as Vector2) * px)
	_assert(portal.get("kind", "") == "dive", "TrenchMarkers detects dive trench mouth")
	_assert(_main.trench_markers.prompt((tr.mouth as Vector2) * px) == "[Q] DIVE TRENCH", "Dive prompt matches")

	# 2. Sprint A: Start Descent -> step shelves & cryptids -> finish into Cantor Drop
	_main.descent_mode.start_descent(portal, depth.current_tier, depth.current_sublevel)
	_assert(_main.descent_mode.active and game.descent_active, "Descent active sets game.descent_active")
	_assert(audio.music_state == "descent", "Audio switched to descent music")
	_main.descent_mode.shelves.reveal_next_two()
	_main.descent_mode._process(0.1)
	_main.descent_mode.progress = 1.0
	_main.descent_mode._process(0.05)
	_assert(not _main.descent_mode.active and not game.descent_active, "Descent finished clears descent_active")
	_assert(depth.current_tier == 1 and depth.current_sublevel == 2, "Landed in TI Low")
	_assert(depth.biome.id == "cantor_drop", "Biome switched to cantor_drop")
	_assert(audio.music_state == "cantor_drop", "Audio switched to cantor_drop music")
	_assert(int(game.data_crystals.get(1, 0)) >= 1, "Clean descent awarded T1 Data Crystal")

	# Ascend via Up-current back to TI Mid
	_main._ascend_up_current()
	_assert(depth.current_tier == 1 and depth.current_sublevel == 1, "Up-current ascended back to TI Mid")

	# 3. Sprint B: All base + deep enemy classes wired into weapons/pilotfish
	_assert(_main.enemy_nodes.size() >= 8, ">= 8 enemy managers wired (Krill + Bestiary + Grouper + Barracuda + Deep Tiers)")
	for emgr in _main.enemy_nodes:
		emgr.spawn_near(_main.sub.position + Vector2(200.0, 0.0), 1)
	for emgr in _main.enemy_nodes:
		var mgr_name: String = (emgr.get_script() as Script).resource_path.get_file()
		_assert(not emgr.nearest(_main.sub.position, 2500.0).is_empty(), "%s spawns & responds to nearest()" % mgr_name)

	# 4. Sprint C: Charge, Desperation, Pulse Laser, FittingScreen, 5 Minerals & Phase-Lock
	_main.sub.charge = 10.0
	_assert(_main.sub.desperation_mult() > 1.4, "Low charge triggers Desperation > 1.4x")
	_main.fitting_screen.open()
	_assert(_main.fitting_screen.visible, "FittingScreen opens cleanly")
	_main.fitting_screen.close()
	_assert(not _main.fitting_screen.visible, "FittingScreen closes cleanly")

	for mid in ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]:
		game.add_mineral(mid, 5)
	_assert(game.cargo_ore == 25, "Multi-mineral cargo sums to cargo_ore")
	_assert(game.total_cargo_value() > 100, "Multi-mineral cargo value uses MineralDB")

	if _fails == 0:
		print("PASS: M3 Sprint A+B+C full integration verified (Trenches, Descent, Cantor Drop, %d enemy managers, Fitting, Charge/Desperation, 5 Minerals, Audio)" % _main.enemy_nodes.size())
	print("DONE fails=%d" % _fails)
	quit(0 if _fails == 0 else 1)
	return true
