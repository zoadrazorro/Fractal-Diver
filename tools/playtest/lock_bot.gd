extends SceneTree
## M2 gate instrument (GDD §23.2, "Do I feel my fitting?").
## A bot flies Primeite Phase-Locks (k = 1) on the real PhaseLock node, krill
## off, and reports completion, perfect rate, lock time, time-in-band and the
## size of the krill swarm the lock's noise calls once it ends, for the base drill vs Drill Mk II
## at several reaction delays (a stand-in for player skill). It measures the
## minigame's ceiling, not a human: use it to compare tuning changes.
##   $GODOT --headless --path . -s tools/playtest/lock_bot.gd
var frame := 0
func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		var mm = load("res://scenes/main.tscn").instantiate()
		root.add_child(mm)
		set_meta("main", mm)
		return false
	if frame < 15:
		return false
	var game = root.get_node("Game")
	var depth = root.get_node("Depth")
	game.persist_enabled = false
	depth.set_sublevel(1, 1, false)
	var main = get_meta("main")
	main.main_menu.call("close_menu") if main.main_menu.visible else null
	var pl: Control = main.phase_lock
	pl.set_process(false)
	main.krill.set_process(false)
	for m in main.enemy_nodes:
		m.set_process(false)
	var dep: Dictionary = main.deposits.get("deposits")[3]
	main.sub.call("respawn_at", dep.pos)
	main.sub.set_process(false)
	main.sub.set_physics_process(false)
	var dt := 1.0 / 60.0
	for up in ["", "drill2"]:
		game.upgrade = up
		for delay in [0.15, 0.25, 0.35, 0.5]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 99
			var ok := 0
			var tsum := 0.0
			var inband := 0.0
			var total_t := 0.0
			var packs := 0.0
			var perfect := 0
			var N := 150
			for n in N:
				dep.mined = false
				pl.call("_start", dep)
				var hist: Array = []
				var t := 0.0
				var res := ""
				var bias := rng.randf_range(-0.03, 0.03)
				while res == "" and t < 20.0:
					hist.append(float(pl.get("band_center")))
					var lag := int(delay / dt)
					var seen: float = hist[maxi(0, hist.size() - 1 - lag)]
					var m: float = pl.get("marker")
					var v: float = pl.get("marker_vel")
					var pred := m + v * 0.25
					if pred < seen + bias:
						Input.action_press("interact")
					else:
						Input.action_release("interact")
					var hw: float = pl.call("band_width") * 0.5
					if absf(m - float(pl.get("band_center"))) <= hw:
						inband += dt
					pl.call("_process", dt)
					t += dt
					if not bool(pl.get("active")):
						res = str(pl.get("_last_result"))
				Input.action_release("interact")
				total_t += t
				packs += float(main.krill.get_script().swarm_size(float(pl.get("noise_s"))))
				if res == "completed":
					ok += 1
					tsum += t
					if bool(pl.get("perfect")):
						perfect += 1
			print("%-6s reaction %.2fs  complete %3.0f%%  perfect %3.0f%%  mean lock %.1fs  in-band %2.0f%%  swarm after lock %.1f" % [
				"base" if up == "" else "drill2", delay, 100.0 * ok / N, 100.0 * perfect / N,
				tsum / maxf(ok, 1), 100.0 * inband / total_t, packs / N])
	quit()
	return true
