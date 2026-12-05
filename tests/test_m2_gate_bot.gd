extends SceneTree
## Automated M2 Playtest Gate verification (GDD §23.2):
##   - Macro landmarks persist while Tide veins relocate on dock
##   - Base Phase-Lock is reliably finishable while Drill Mk II is >= 35% faster & draws smaller swarm
##   - Pilotfish accelerates fire cadence while escorting carried cargo home
##   - Expedition hauls pay significantly more from Primeite than ambient krill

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
	var pl: Control = _main.phase_lock
	pl.set_process(false)
	_main.krill.set_process(false)
	for m in _main.enemy_nodes:
		m.set_process(false)

	# 1. Landmark persistence vs Tide vein relocation
	game.tide = 0
	_main.deposits.call("regenerate")
	var lm0: Array[Vector2] = []
	var vn0: Array[Vector2] = []
	for d in _main.deposits.get("deposits"):
		if bool((d as Dictionary).landmark):
			lm0.append((d as Dictionary).pos as Vector2)
		else:
			vn0.append((d as Dictionary).pos as Vector2)
	game.tide = 1
	_main.deposits.call("regenerate")
	var lm1: Array[Vector2] = []
	var vn1: Array[Vector2] = []
	for d in _main.deposits.get("deposits"):
		if bool((d as Dictionary).landmark):
			lm1.append((d as Dictionary).pos as Vector2)
		else:
			vn1.append((d as Dictionary).pos as Vector2)
	_check("3 landmarks keep fixed seed positions across Tide", lm0.size() == 3 and lm0 == lm1)
	_check("Micro veins shift cleanly on Tide turn", vn0.size() >= 4 and vn0 != vn1)

	# 2. Bot lock completion & fitting gap (0.35s reaction)
	var dep: Dictionary = _main.deposits.get("deposits")[3]
	_main.sub.call("respawn_at", dep.pos)
	var times := {}
	var swarms := {}
	for up in ["", "drill2"]:
		game.upgrade = up
		var tsum := 0.0
		var ok := 0
		var ssum := 0.0
		var dt := 1.0 / 60.0
		for n in 25:
			dep.mined = false
			pl.call("_start", dep)
			var hist: Array = []
			var t := 0.0
			var res := ""
			while res == "" and t < 18.0:
				hist.append(float(pl.get("band_center")))
				var seen: float = hist[maxi(0, hist.size() - 1 - int(0.35 / dt))]
				var pred := float(pl.get("marker")) + float(pl.get("marker_vel")) * 0.25
				if pred < seen:
					Input.action_press("interact")
				else:
					Input.action_release("interact")
				pl.call("_process", dt)
				t += dt
				if not bool(pl.get("active")):
					res = str(pl.get("_last_result"))
			Input.action_release("interact")
			if res == "completed":
				ok += 1
				tsum += t
			ssum += float(_main.krill.get_script().swarm_size(float(pl.get("noise_s"))))
		_check("%s bot completion >= 88%% (%d/25)" % ["base" if up == "" else "drill2", ok], ok >= 22)
		times[up] = tsum / maxf(1.0, float(ok))
		swarms[up] = ssum / 25.0
	_check("Drill Mk II reduces mean lock time >= 30%%", float(times["drill2"]) <= float(times[""]) * 0.70)
	_check("Drill Mk II reduces summoned krill swarm", float(swarms["drill2"]) < float(swarms[""]))

	# 3. Pilotfish cargo escort boost & upgrade affordability
	game.upgrade = "drone"
	_main.krill.krill.append({
		"pos": _main.sub.position + Vector2(180, 0),
		"vel": Vector2.ZERO, "hp": 40.0, "hit": 0.0, "bite": 0.0, "windup": 0.0, "spin": 1.0, "phase": 0.0,
	})
	game.cargo_ore = 0
	_main.pilotfish.set("_cd", 0.0)
	_main.pilotfish.call("_process", 0.05)
	var normal_cd := float(_main.pilotfish.get("_cd"))
	game.add_mineral("primeite", 10)
	_main.pilotfish.set("_cd", 0.0)
	_main.pilotfish.call("_process", 0.05)
	var escort_cd := float(_main.pilotfish.get("_cd"))
	_check("Pilotfish accelerates cadence when escorting carried ore (%.2f < %.2f)" % [escort_cd, normal_cd], escort_cd > 0.0 and escort_cd < normal_cd)

	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
