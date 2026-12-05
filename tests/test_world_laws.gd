extends SceneTree
## Permanent verification gate for WorldLaws, BiomeDef, DiscLayout, and ChannelNet.
## Run: $GODOT --headless --path . -s tests/test_world_laws.gd

var _step := 0


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		var packed := load("res://scenes/main.tscn") as PackedScene
		root.add_child(packed.instantiate())
		return false

	var game := root.get_node("Game")
	var depth := root.get_node("Depth")
	var WorldLawsScript := load("res://scripts/world/world_laws.gd")
	var BiomeDefScript := load("res://scripts/world/biome_def.gd")

	print("=== 1. TIER & SUBLEVEL DEPTH CONTINUITY (T=1..15) ===")
	var prev_max := 0.0
	var total_discs_cycle0 := 0
	for t in range(1, 16):
		var tb: Vector2 = WorldLawsScript.tier_depth_bounds(t)
		if absf(tb.x - prev_max) > 1e-4:
			push_error("Tier %d discontinuity: prev=%f cur=%f" % [t, prev_max, tb.x])
			quit(1)
			return true
		prev_max = tb.y
		var n_sub: int = WorldLawsScript.sublevel_count(t)
		if t <= 5:
			total_discs_cycle0 += n_sub
		var s_prev := tb.x
		for s in n_sub:
			var sb: Vector2 = WorldLawsScript.sublevel_depth_bounds(t, s)
			if absf(sb.x - s_prev) > 1e-4:
				push_error("Sublevel discontinuity T%d s%d" % [t, s])
				quit(1)
				return true
			s_prev = sb.y
			var mid := 0.5 * (sb.x + sb.y)
			var loc: Dictionary = WorldLawsScript.location_at_depth(mid)
			if loc.tier != t or loc.sublevel != s:
				push_error("location_at_depth mismatch at %f: got T%d s%d expected T%d s%d" % [mid, loc.tier, loc.sublevel, t, s])
				quit(1)
				return true
		var st_s: int = WorldLawsScript.station_sublevel(t)
		var st_d: float = WorldLawsScript.station_depth_m(t)
		var st_b: Vector2 = WorldLawsScript.sublevel_depth_bounds(t, st_s)
		if st_d < st_b.x or st_d > st_b.y:
			push_error("Station depth %f outside Mid sublevel bounds %s" % [st_d, st_b])
			quit(1)
			return true

	if total_discs_cycle0 != 21:
		push_error("Expected 21 discs in Cycle 0, got %d" % total_discs_cycle0)
		quit(1)
		return true
	print("PASS: 15 tiers continuous; Cycle 0 discs = %d" % total_discs_cycle0)

	print("=== 2. BIOME CONTRAST & NAVIGABILITY FLOOD-FILL TEST ===")
	var seeds := [1337, 42]
	var tides := [0, 3]
	var tiers_to_test := [1, 2, 3, 4, 5, 6, 10]
	var total_checks := 0
	var failures := 0
	var px := AbyssField.PX_PER_M

	for w_seed in seeds:
		game.world_seed = float(w_seed)
		for tide_val in tides:
			game.tide = tide_val
			for t in tiers_to_test:
				var n_sub: int = WorldLawsScript.sublevel_count(t)
				for s in n_sub:
					depth.set_sublevel(t, s, true)
					var b = depth.biome
					var cr_reef: float = BiomeDefScript.contrast_ratio(b.reef, b.water)
					var cr_dep_w: float = BiomeDefScript.contrast_ratio(b.deposit_tint, b.water)
					var cr_dep_r: float = BiomeDefScript.contrast_ratio(b.deposit_tint, b.reef)
					if cr_reef < 1.80:
						push_error("FAIL contrast reef/water %.2f on T%d s%d (%s)" % [cr_reef, t, s, b.id])
						failures += 1

					var layout = game.layout
					var targets: Array[Vector2] = [Vector2.ZERO]
					var start_m := Vector2.ZERO
					if layout.has_station:
						start_m = layout.station_pos_m
						targets.append(layout.station_pos_m)
					elif layout.landing_basins.size() > 0:
						start_m = layout.landing_basins[0].pos
					for tr in layout.dive_trenches:
						targets.append(tr.mouth)
						targets.append(tr.tail)
					for up in layout.up_currents:
						targets.append(up.pos)
					for lb in layout.landing_basins:
						targets.append(lb.pos)

					var drng := RandomNumberGenerator.new()
					drng.seed = game.disc_seed ^ (tide_val * 7919 + 1)
					for _di in 8:
						var dp: Vector2 = game.channels.random_bank_point(drng, 18.0)
						if dp.length() < 1420.0:
							targets.append(dp)

					var density_fn := func(p_m: Vector2) -> float:
						return depth.density_at(p_m * px)

					var res: Dictionary = game.channels.verify_navigability(density_fn, depth.reef_threshold, start_m, targets, 160)
					total_checks += 1
					if not res.ok:
						push_error("FAIL nav T%d s%d (%s) seed=%d tide=%d -> targets %d/%d, rim %d/%d, cov=%.1f%%" % [
							t, s, b.id, w_seed, tide_val,
							res.targets_reached, res.targets_total,
							res.rim_reached, res.rim_total, res.reef_coverage * 100.0
						])
						failures += 1
					elif w_seed == 1337 and tide_val == 0 and t <= 5:
						print("  T%s %-7s | %-18s | CR=%.2f (dep %.2f/%.2f) | cov=%4.1f%% | targets %d/%d | rim %d/36" % [
							WorldLawsScript.roman(t), WorldLawsScript.sublevel_name(t, s),
							b.id, cr_reef, cr_dep_w, cr_dep_r, res.reef_coverage * 100.0,
							res.targets_reached, res.targets_total, res.rim_reached
						])

	print("Total disc checks: %d, failures: %d" % [total_checks, failures])
	quit(0 if failures == 0 else 1)
	return true
