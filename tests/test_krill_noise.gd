extends SceneTree
## Krill noise rule (M2 playtest, 2026-12-05): no krill spawn while a Phase-Lock
## runs; when it ends, its noise calls one swarm of KrillSwarm.swarm_size(noise_s)
## krill, SWARM_DELAY_S later. A lock of 3 s or more also calls one Bayesian
## Barracuda CALL_DELAY_S after it ends; it loses a sub that flees out of sight,
## and a sonar ping gives the sub away again.
##   $GODOT --headless --path . -s tests/test_krill_noise.gd   -> "DONE fails=0"

var KrillScript: GDScript   # loaded once autoloads exist; a preload here fails to compile
const LOCK_FOR_S := 6.0

var main: Node
var game: Node
var frame := 0
var fails := 0
var phase := 0
var t0 := 0.0
var dep: Dictionary = {}
var max_during := 0
var noise_at_end := 0.0
var cuda: Node
var BarracudaScript: GDScript


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails += 1


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		game = root.get_node("Game")
		return false
	if frame < 20:
		return false
	var krill: Node = main.krill
	KrillScript = krill.get_script()
	for m in main.enemy_nodes:
		if cuda == null and m.has_method("enemy_id") and m.call("enemy_id") == "bayesian_barracuda":
			cuda = m
			BarracudaScript = m.get_script()
	match phase:
		0:
			check("swarm_size(0.5) == 0", KrillScript.swarm_size(0.5) == 0)
			check("swarm_size(3) == 3", KrillScript.swarm_size(3.0) == 3)
			check("Drill Mk II lock (5.5 s) calls 3", KrillScript.swarm_size(5.5) == 3)
			check("base lock (9.4 s) calls the max, 5", KrillScript.swarm_size(9.4) == 5)
			check("swarm never exceeds 5", KrillScript.swarm_size(60.0) == 5)
			check("2.5 s lock calls no Barracuda", not BarracudaScript.calls_hunter(2.5))
			check("3 s lock calls a Barracuda", BarracudaScript.calls_hunter(3.0))
			check("Barracuda never spawns ambiently", not bool(cuda.call("ambient_spawns")))
			main.agent_mission.call("skip_mission")
			for d in main.deposits.get("deposits"):
				if not d.landmark:
					dep = d
					break
			main.sub.call("respawn_at", dep.pos)
			krill.get("krill").clear()
			krill.set("_ambient_t", 0.01)   # would fire at once if the lock didn't hold it off
			main.phase_lock.call("_start", dep)
			t0 = now()
			phase = 1
		1:
			main.sub.position = dep.pos   # stay in range: the lock must not be abandoned
			max_during = maxi(max_during, krill.get("krill").size())
			if not (cuda.get("enemies") as Array).is_empty():
				max_during = 99
			if now() - t0 >= LOCK_FOR_S:
				check("no Barracuda during the lock", (cuda.get("enemies") as Array).is_empty())
				check("no krill spawned during a %.0f s lock (max %d)" % [LOCK_FOR_S, max_during], max_during == 0)
				noise_at_end = float(main.phase_lock.get("noise_s"))
				krill.set("_ambient_t", 30.0)   # keep the ambient trickle out of the count
				main.phase_lock.call("_finish", "abandoned")
				t0 = now()
				phase = 2
		2:
			var delay: float = KrillScript.SWARM_DELAY_S
			if now() - t0 < delay * 0.5:
				if frame % 30 == 0:
					check("swarm waits for its delay", krill.get("krill").size() == 0)
			elif now() - t0 >= delay + 0.4:
				var want: int = KrillScript.swarm_size(noise_at_end)
				var got: int = krill.get("krill").size()
				check("swarm after the lock: %d krill for %.1f s of noise (got %d)" % [want, noise_at_end, got], got == want)
				check("no Barracuda yet at %.1f s" % (now() - t0), (cuda.get("enemies") as Array).is_empty())
				phase = 3
		3:
			var call_delay: float = BarracudaScript.CALL_DELAY_S
			if now() - t0 >= call_delay + 0.5:
				var hunters: Array = cuda.get("enemies")
				check("one Barracuda hunts after the lock (got %d)" % hunters.size(), hunters.size() == 1)
				if hunters.is_empty():
					print("DONE fails=%d" % fails)
					quit(1)
					return false
				krill.get("krill").clear()
				var h: Dictionary = hunters[0]
				h.pos = main.sub.position + Vector2(400.0, 0.0)
				h.state = "stalk"
				h.cd = 99.0          # watch it track without biting
				h.sigma = 200.0
				t0 = now()
				phase = 4
		4:
			var h: Dictionary = (cuda.get("enemies") as Array)[0]
			h.cd = 99.0
			if now() - t0 >= 1.5:
				check("sees the sub close by: sigma %.0f <= 60" % float(h.sigma), float(h.sigma) <= 60.0 and bool(h.sensing))
				# Flee: put the sub out of sight (but inside ping hearing range).
				main.sub.position = h.pos + Vector2(1000.0, 0.0)
				main.sub.set("velocity", Vector2.ZERO)
				t0 = now()
				phase = 5
		5:
			var h: Dictionary = (cuda.get("enemies") as Array)[0]
			h.cd = 99.0
			h.pos = main.sub.position - Vector2(1000.0, 0.0)   # hold it out of sight
			if now() - t0 >= 2.0:
				check("blind: uncertainty grows (sigma %.0f > 150)" % float(h.sigma), float(h.sigma) > 150.0 and not bool(h.sensing))
				game.note("sonar_pings")
				phase = 6
				t0 = now()
		6:
			if now() - t0 >= 0.2:
				var h: Dictionary = (cuda.get("enemies") as Array)[0]
				var err := (h.belief as Vector2).distance_to(main.sub.position)
				check("sonar ping gives the sub away (belief error %.0f px)" % err, err < 60.0)
				h.sigma = 5000.0          # far past GIVE_UP_SIGMA
				h.pos = main.sub.position - Vector2(1000.0, 0.0)
				t0 = now()
				phase = 7
		7:
			var hunters: Array = cuda.get("enemies")
			if not hunters.is_empty():
				hunters[0].cd = 99.0
				hunters[0].pos = main.sub.position - Vector2(1000.0, 0.0)
			if hunters.is_empty() or now() - t0 >= BarracudaScript.LOST_S + 1.0:
				check("loses the sub and swims off", hunters.is_empty())
				print("DONE fails=%d" % fails)
				quit(1 if fails > 0 else 0)
	return false
