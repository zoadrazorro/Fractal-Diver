extends SceneTree
## M2 gate instrument (GDD §23.2, "Do I recognise the reef?" / "Does the Tide
## make it feel fresh?"). On T1 Mid, seed 1337, Tides 0-7: deposit positions
## (landmarks must not move, veins must) and the share of reef/water cells within
## 600 m of Primus that match Tide 0. Prints one JSON line prefixed "JSON:".
##   $GODOT --headless --path . -s tools/playtest/tide_probe.gd | grep ^JSON: | cut -c6- > tides.json
var frame := 0
func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		var m = load("res://scenes/main.tscn").instantiate()
		root.add_child(m)
		set_meta("main", m)
		return false
	if frame < 10:
		return false
	var main = get_meta("main")
	var game = root.get_node("Game")
	var depth = root.get_node("Depth")
	game.persist_enabled = false
	game.world_seed = 1337.0
	depth.set_sublevel(1, 1, true)
	var out := {"tides": [], "station_m": [game.station_pos.x / 18.0, game.station_pos.y / 18.0]}
	var grids := []
	var thr: float = depth.reef_threshold
	for t in 8:
		game.tide = t
		main.deposits.call("regenerate")
		var deps := []
		for d in main.deposits.get("deposits"):
			deps.append({"x": d.pos.x / 18.0, "y": d.pos.y / 18.0, "landmark": d.landmark, "amount": d.amount})
		var g := PackedByteArray()
		var reef := 0
		for iy in range(-40, 41):
			for ix in range(-40, 41):
				var p: Vector2 = game.station_pos + Vector2(ix, iy) * 15.0 * 18.0   # 15 m grid, +-600 m
				var r := 1 if depth.density_at(p) >= thr else 0
				g.append(r)
				reef += r
		grids.append(g)
		out.tides.append({"tide": t, "deposits": deps, "reef_frac": reef / float(g.size())})
	var same := []
	for t in 8:
		var s := 0
		for i in grids[0].size():
			if grids[0][i] == grids[t][i]:
				s += 1
		same.append(s / float(grids[0].size()))
	out["same_as_tide0"] = same
	print("JSON:" + JSON.stringify(out))
	quit()
	return true
