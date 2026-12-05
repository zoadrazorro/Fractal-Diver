class_name DiscLayout
extends RefCounted

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
## Deterministic per-sublevel topological layout on the 3,000 m Abyss Disc.
## Generates:
##   - Eye (0, 0) + Great Trench (on deepest sublevel of each tier)
##   - Benthic Station (on first Mid sublevel of each tier)
##   - 2-3 Dive Trenches (120 m wide, 400-600 m long, >= 600 m apart)
##   - 2-3 Up-currents near the rim (every disc below Tier I High)
##   - 3 Landing Basins per parent trench (or Great Trench)

var world_seed := 1337
var tier := 1
var sublevel := 1
var disc_seed := 1

const POD_NAMES := ["POD ALPHA-1", "POD BETA-2", "POD GAMMA-3", "POD DELTA-4"]

var has_station := false
var station_pos_m := Vector2.ZERO
var has_great_trench := false
var great_trench_pos_m := Vector2.ZERO

## Array of {id: int, mouth: Vector2, mid: Vector2, tail: Vector2, center: Vector2, half_width: float, shoulder: float}
var dive_trenches: Array[Dictionary] = []
## Array of {id: int, pos: Vector2, radius: float, shoulder: float}
var up_currents: Array[Dictionary] = []
## Array of {trench_id: int, lane: int, pos: Vector2, radius: float, shoulder: float}
var landing_basins: Array[Dictionary] = []
## Array of {id: int, name: String, pos: Vector2, radius: float, shoulder: float}
var habitation_pods: Array[Dictionary] = []


static func generate(w_seed: int, t: int, s: int) -> DiscLayout:
	var layout := DiscLayout.new()
	layout.world_seed = w_seed
	layout.tier = maxi(1, t)
	layout.sublevel = clampi(s, 0, WorldLawsScript.sublevel_count(layout.tier) - 1)
	layout.disc_seed = WorldLawsScript.disc_seed(w_seed, layout.tier, layout.sublevel)
	layout._build()
	return layout


static func _station_pos_for(w_seed: int, t: int) -> Vector2:
	if t == 1:
		return Vector2(150.0, -100.0)
	var d_seed: int = WorldLawsScript.disc_seed(w_seed, t, WorldLawsScript.station_sublevel(t))
	var srng := RandomNumberGenerator.new()
	srng.seed = d_seed
	var ang := srng.randf_range(0.0, TAU)
	var rad := srng.randf_range(190.0, 290.0)
	return Vector2.RIGHT.rotated(ang) * rad


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = disc_seed
	var n_sub: int = WorldLawsScript.sublevel_count(tier)
	var k: int = WorldLawsScript.tier_in_cycle(tier)

	# 1. Station on first Mid sublevel (exact M2 coordinates on Tier I Mid).
	has_station = (sublevel == WorldLawsScript.station_sublevel(tier))
	if has_station:
		station_pos_m = _station_pos_for(world_seed, tier)
		if tier > 1:
			# Advance rng identically if needed later.
			rng.randf()
			rng.randf()

	# 2. Great Trench at the Eye on each tier's deepest sublevel.
	has_great_trench = (sublevel == n_sub - 1)
	great_trench_pos_m = Vector2.ZERO

	# 3. Dive Trenches on all non-deepest sublevels.
	if not has_great_trench:
		dive_trenches = _generate_trenches(world_seed, tier, sublevel, has_station, station_pos_m)

	# 4. Up-currents near the rim (every disc except Tier I High, the surface).
	if not (tier == 1 and sublevel == 0):
		var n_up := 2 if k == 1 else 3
		var base_ang := rng.randf_range(0.0, TAU)
		for i in n_up:
			var a := base_ang + TAU * float(i) / float(n_up) + rng.randf_range(-0.28, 0.28)
			var r := rng.randf_range(1080.0, 1250.0)
			up_currents.append({
				"id": i,
				"pos": Vector2.RIGHT.rotated(a) * r,
				"radius": 36.0,
				"shoulder": 56.0,
			})

	# 5. Landing basins for arrivals from the sublevel/tier directly above.
	if not (tier == 1 and sublevel == 0):
		_build_landing_basins(rng)

	# 6. Habitation Pods scattered across every sublevel disc for mid-traversal dock & refit.
	_build_habitation_pods()


static func _generate_trenches(w_seed: int, t: int, s: int, station_here: bool, station_m: Vector2) -> Array[Dictionary]:
	var d_seed: int = WorldLawsScript.disc_seed(w_seed, t, s)
	var trng := RandomNumberGenerator.new()
	trng.seed = d_seed ^ 0x4f1bbcdc
	var k: int = WorldLawsScript.tier_in_cycle(t)
	var count := 2 if k == 1 else 3
	var out: Array[Dictionary] = []
	var base_a := trng.randf_range(0.0, TAU)
	for i in count:
		var chosen := false
		var best_tr := {}
		for attempt in 60:
			var a := base_a + TAU * float(i) / float(count) + trng.randf_range(-0.42, 0.42)
			var r_mouth := trng.randf_range(380.0, 640.0)
			var mouth := Vector2.RIGHT.rotated(a) * r_mouth
			if station_here and mouth.distance_to(station_m) < 280.0:
				continue
			var length := trng.randf_range(420.0, 580.0)
			# Aim roughly outward/tangentially so the trench stays well inside the rim.
			var dir_ang := a + trng.randf_range(-0.65, 0.65)
			var dir := Vector2.RIGHT.rotated(dir_ang)
			var tail := mouth + dir * length
			if tail.length() > 1180.0:
				tail = mouth + (-mouth.normalized().rotated(trng.randf_range(-0.7, 0.7))) * length
			if tail.length() < 240.0 or tail.length() > 1220.0:
				continue
			if station_here and tail.distance_to(station_m) < 280.0:
				continue
			var center := 0.5 * (mouth + tail)
			var ok := true
			for prev in out:
				if (prev.mouth as Vector2).distance_to(mouth) < 600.0:
					ok = false
					break
				if (prev.center as Vector2).distance_to(center) < 600.0:
					ok = false
					break
			if not ok:
				continue
			var perp := (tail - mouth).orthogonal().normalized()
			var mid := center + perp * trng.randf_range(-32.0, 32.0)
			best_tr = {
				"id": i,
				"mouth": mouth,
				"mid": mid,
				"tail": tail,
				"center": center,
				"half_width": 60.0,
				"shoulder": 85.0,
			}
			chosen = true
			break
		if not chosen:
			# Deterministic fallback on evenly spaced ring.
			var fa := base_a + TAU * float(i) / float(count)
			var mouth := Vector2.RIGHT.rotated(fa) * 520.0
			var tail := Vector2.RIGHT.rotated(fa + 0.35) * 950.0
			var center := 0.5 * (mouth + tail)
			best_tr = {
				"id": i, "mouth": mouth, "mid": center, "tail": tail,
				"center": center, "half_width": 60.0, "shoulder": 85.0,
			}
		out.append(best_tr)
	return out


func _build_landing_basins(rng: RandomNumberGenerator) -> void:
	if sublevel == 0:
		# Arriving from previous tier's Great Trench at the Eye.
		var base_a := rng.randf_range(0.0, TAU)
		for lane in 3:
			var a := base_a + TAU * float(lane) / 3.0
			var pos := Vector2.RIGHT.rotated(a) * 165.0
			landing_basins.append({
				"trench_id": 0, "lane": lane, "pos": pos,
				"radius": 36.0, "shoulder": 56.0,
			})
		return

	# Arriving from sublevel - 1's Dive Trenches: 3 landing basins (left, center, right) per trench.
	var parent_station_here: bool = (sublevel - 1 == WorldLawsScript.station_sublevel(tier))
	var parent_station := _station_pos_for(world_seed, tier) if parent_station_here else Vector2.ZERO
	var parent_trenches := _generate_trenches(world_seed, tier, sublevel - 1, parent_station_here, parent_station)
	for tr in parent_trenches:
		var base_p: Vector2 = tr.center
		if base_p.length() > 1080.0:
			base_p = base_p.normalized() * 1080.0
		var fwd := ((tr.tail as Vector2) - (tr.mouth as Vector2)).normalized()
		var lat := fwd.orthogonal()
		for lane in 3:
			var offset := float(lane - 1) * 135.0
			var pos := base_p + lat * offset + fwd * rng.randf_range(-25.0, 25.0)
			if pos.length() > 1200.0:
				pos = pos.normalized() * 1160.0
			if has_station and pos.distance_to(station_pos_m) < 190.0:
				var away := (pos - station_pos_m).normalized()
				if away == Vector2.ZERO:
					away = Vector2.DOWN
				pos = station_pos_m + away * 200.0
			landing_basins.append({
				"trench_id": tr.id, "lane": lane, "pos": pos,
				"radius": 34.0, "shoulder": 54.0,
			})


## Required graph nodes (in metres) that ChannelNet must connect.
func required_nodes_m() -> Array[Vector2]:
	var pts: Array[Vector2] = [Vector2.ZERO]
	if has_station:
		pts.append(station_pos_m)
	for tr in dive_trenches:
		pts.append(tr.mouth)
		pts.append(tr.mid)
		pts.append(tr.tail)
	for up in up_currents:
		pts.append(up.pos)
	for lb in landing_basins:
		pts.append(lb.pos)
	for hp in habitation_pods:
		pts.append(hp.pos)
	return pts


## Generate 4 deterministically scattered Habitation Pods per disc away from portals & station.
func _build_habitation_pods() -> void:
	habitation_pods.clear()
	var prng := RandomNumberGenerator.new()
	prng.seed = disc_seed ^ 0x504F4453
	var base_ang := prng.randf_range(0.0, TAU)
	var count := 4
	for i in count:
		var chosen_pos := Vector2.ZERO
		var placed := false
		for attempt in 60:
			var ang := base_ang + TAU * float(i) / float(count) + prng.randf_range(-0.38, 0.38)
			var r_min := 290.0 if (i % 2 == 0) else 660.0
			var r_max := 580.0 if (i % 2 == 0) else 1020.0
			var rad := prng.randf_range(r_min, r_max)
			var cand := Vector2.RIGHT.rotated(ang) * rad
			if cand.length() < 200.0 or cand.length() > 1180.0:
				continue
			if has_station and cand.distance_to(station_pos_m) < 240.0:
				continue
			var ok := true
			for tr in dive_trenches:
				if cand.distance_to(tr.mouth as Vector2) < 135.0 or cand.distance_to(tr.tail as Vector2) < 135.0:
					ok = false
					break
			if not ok:
				continue
			for up in up_currents:
				if cand.distance_to(up.pos as Vector2) < 135.0:
					ok = false
					break
			if not ok:
				continue
			for lb in landing_basins:
				if cand.distance_to(lb.pos as Vector2) < 95.0:
					ok = false
					break
			if not ok:
				continue
			for prev in habitation_pods:
				if cand.distance_to(prev.pos as Vector2) < 380.0:
					ok = false
					break
			if ok:
				chosen_pos = cand
				placed = true
				break
		if not placed:
			var fa := base_ang + TAU * float(i) / float(count) + 0.35
			var fr := 440.0 if (i % 2 == 0) else 820.0
			chosen_pos = Vector2.RIGHT.rotated(fa) * fr
		habitation_pods.append({
			"id": i,
			"name": POD_NAMES[i % POD_NAMES.size()],
			"pos": chosen_pos,
			"radius": 26.0,
			"shoulder": 44.0,
		})


## Wide trench polylines to stamp into ChannelNet's distance field.
func trench_segments_m() -> Array:
	var segs: Array = []
	for tr in dive_trenches:
		segs.append({"a": tr.mouth, "b": tr.mid, "core": tr.half_width, "shoulder": tr.shoulder})
		segs.append({"a": tr.mid, "b": tr.tail, "core": tr.half_width, "shoulder": tr.shoulder})
	return segs


## Circular open basins (station, Great Trench, up-currents, landing basins, habitation pods).
func basins_m() -> Array:
	var out: Array = []
	if has_station:
		out.append({"pos": station_pos_m, "radius": 68.0, "shoulder": 92.0})
	if has_great_trench:
		out.append({"pos": great_trench_pos_m, "radius": 78.0, "shoulder": 106.0})
	for up in up_currents:
		out.append({"pos": up.pos, "radius": up.radius, "shoulder": up.shoulder})
	for lb in landing_basins:
		out.append({"pos": lb.pos, "radius": lb.radius, "shoulder": lb.shoulder})
	for hp in habitation_pods:
		out.append({"pos": hp.pos, "radius": hp.radius, "shoulder": hp.shoulder})
	return out
