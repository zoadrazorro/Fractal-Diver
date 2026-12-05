class_name ChannelNet
extends RefCounted
## Guaranteed navigable channels: a seeded, connected web of open water across
## the whole Abyss Disc. The reef can never form inside a channel core, so the
## player can always cross the map.
##
## Graph: jittered grid of nodes (plus Station, Eye, Dive Trenches, Up-currents,
## and Landing Basins), joined by a minimum spanning tree (connectivity) plus
## extra short edges (loops, so few dead ends), plus a ring channel just inside
## the rim (the seam is always crossable). Edges meander. Wide trenches and
## circular basins are stamped using effective-distance mapping into the same
## 512x512 distance field that both CPU and GPU sample with an identical manual
## bilinear filter.

const N := 512                       # distance field resolution over the disc
const SPAN_M := 3000.0               # field covers [-1500, 1500] m on both axes
const CELL_M := SPAN_M / N
const MAX_D := 40.0                  # distances are clamped here (metres)
const CORE_M := 13.0                 # guaranteed-open half-width (26 m wide)
const SHOULDER_M := 32.0             # carve fades out to here
const AMP := 0.75                    # beats any clamped [0, 1] reef density
const NODE_SPACING_M := 270.0
const EXTRA_EDGE_FRACTION := 0.35    # loops on top of the spanning tree
const RIM_RING_M := 1478.0

var dist := PackedFloat32Array()
var texture: ImageTexture
var nodes: Array[Vector2] = []       # metres
var segments: Array = []             # [Vector2 a, Vector2 b] in metres (regular channels)
var wide_trenches: Array = []        # [{a, b, core, shoulder}] in metres
var basins: Array = []               # [{pos, radius, shoulder}] in metres


## Carve amount for an effective distance (metres) to the nearest channel.
static func carve_for(d_m: float) -> float:
	return AMP * (1.0 - smoothstep(CORE_M, SHOULDER_M, d_m))


## Map a physical distance `d` from a feature with half-width `core_m` and
## fade `shoulder_m` into the canonical [CORE_M, SHOULDER_M] distance field.
static func _effective_dist(d: float, core_m: float, shoulder_m: float) -> float:
	if d <= core_m:
		return d * (CORE_M / maxf(core_m, 0.1))
	return CORE_M + (d - core_m) * ((SHOULDER_M - CORE_M) / maxf(shoulder_m - core_m, 0.1))


func build(seed_val: int, must_include: Array[Vector2], trenches: Array = [], extra_basins: Array = []) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	nodes.clear()
	segments.clear()
	wide_trenches = trenches.duplicate(true)
	basins = extra_basins.duplicate(true)

	for p in must_include:
		nodes.append(p)
	# Jittered hex-ish grid inside the disc.
	var s := NODE_SPACING_M
	var row := 0
	var y := -1500.0
	while y <= 1500.0:
		var x := -1500.0 + (s * 0.5 if row % 2 == 1 else 0.0)
		while x <= 1500.0:
			var p := Vector2(x, y) + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * s
			if p.length() < RIM_RING_M - 60.0:
				var clash := false
				for q in must_include:
					if q.distance_to(p) < s * 0.45:
						clash = true
						break
				if not clash:
					nodes.append(p)
			x += s
		y += s * 0.866
		row += 1
	# Minimum spanning tree (Prim) -> every node connected.
	var n := nodes.size()
	var in_tree := PackedByteArray()
	in_tree.resize(n)
	var best := PackedFloat32Array()
	best.resize(n)
	var parent := PackedInt32Array()
	parent.resize(n)
	for i in n:
		best[i] = INF
		parent[i] = -1
	best[0] = 0.0
	var edges: Array = []
	var has_edge := {}
	for _k in n:
		var u := -1
		var bu := INF
		for i in n:
			if in_tree[i] == 0 and best[i] < bu:
				bu = best[i]
				u = i
		in_tree[u] = 1
		if parent[u] >= 0:
			edges.append([parent[u], u])
			has_edge[_key(parent[u], u)] = true
		for v in n:
			if in_tree[v] == 0:
				var d := nodes[u].distance_to(nodes[v])
				if d < best[v]:
					best[v] = d
					parent[v] = u
	# Extra short edges -> loops instead of dead ends.
	var extras: Array = []
	for i in n:
		for j in range(i + 1, n):
			var d := nodes[i].distance_to(nodes[j])
			if d < s * 1.25 and not has_edge.has(_key(i, j)):
				extras.append([i, j])
	extras.sort_custom(func(a, b): return _ehash(a, seed_val) < _ehash(b, seed_val))
	var n_extra := int(edges.size() * EXTRA_EDGE_FRACTION)
	for k in mini(n_extra, extras.size()):
		edges.append(extras[k])
	# Meandering polylines for each edge.
	for e in edges:
		var a: Vector2 = nodes[e[0]]
		var b: Vector2 = nodes[e[1]]
		var perp := (b - a).orthogonal().normalized()
		var pts: Array[Vector2] = [a]
		for k in range(1, 4):
			var t := k / 4.0
			pts.append(a.lerp(b, t) + perp * rng.randf_range(-0.12, 0.12) * a.distance_to(b))
		pts.append(b)
		for k in pts.size() - 1:
			segments.append([pts[k], pts[k + 1]])
	# Rim ring: open water just inside the seam (crossable anywhere).
	var ring_n := 160
	for k in ring_n:
		var a0 := TAU * k / ring_n
		var a1 := TAU * (k + 1) / ring_n
		segments.append([Vector2.RIGHT.rotated(a0) * RIM_RING_M, Vector2.RIGHT.rotated(a1) * RIM_RING_M])
	# Spokes from the outermost nodes to the ring.
	for i in n:
		if nodes[i].length() > RIM_RING_M - 330.0:
			segments.append([nodes[i], nodes[i].normalized() * RIM_RING_M])
	_bake()


func _key(i: int, j: int) -> int:
	return mini(i, j) * 100000 + maxi(i, j)


func _ehash(e: Array, seed_val: int) -> int:
	return hash(str(seed_val, ":", mini(e[0], e[1]), ":", maxi(e[0], e[1])))


func _stamp_segment(a: Vector2, b: Vector2, core_m: float, shoulder_m: float) -> void:
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 1e-6)
	var pad := shoulder_m + CELL_M
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(pad, pad)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(pad, pad)
	var i0 := clampi(int((lo.x + 1500.0) / CELL_M), 0, N - 1)
	var i1 := clampi(int((hi.x + 1500.0) / CELL_M) + 1, 0, N - 1)
	var j0 := clampi(int((lo.y + 1500.0) / CELL_M), 0, N - 1)
	var j1 := clampi(int((hi.y + 1500.0) / CELL_M) + 1, 0, N - 1)
	var uniform_core := absf(core_m - CORE_M) < 1e-4 and absf(shoulder_m - SHOULDER_M) < 1e-4
	for j in range(j0, j1 + 1):
		var cy := (j + 0.5) * CELL_M - 1500.0
		var row := j * N
		for i in range(i0, i1 + 1):
			var cx := (i + 0.5) * CELL_M - 1500.0
			var px := cx - a.x
			var py := cy - a.y
			var t := clampf((px * ab.x + py * ab.y) / len2, 0.0, 1.0)
			var dx := px - ab.x * t
			var dy := py - ab.y * t
			var d := sqrt(dx * dx + dy * dy)
			var de := d if uniform_core else _effective_dist(d, core_m, shoulder_m)
			if de < dist[row + i]:
				dist[row + i] = de


func _stamp_basin(center: Vector2, radius_m: float, shoulder_m: float) -> void:
	var pad := shoulder_m + CELL_M
	var i0 := clampi(int((center.x - pad + 1500.0) / CELL_M), 0, N - 1)
	var i1 := clampi(int((center.x + pad + 1500.0) / CELL_M) + 1, 0, N - 1)
	var j0 := clampi(int((center.y - pad + 1500.0) / CELL_M), 0, N - 1)
	var j1 := clampi(int((center.y + pad + 1500.0) / CELL_M) + 1, 0, N - 1)
	for j in range(j0, j1 + 1):
		var cy := (j + 0.5) * CELL_M - 1500.0
		var row := j * N
		for i in range(i0, i1 + 1):
			var cx := (i + 0.5) * CELL_M - 1500.0
			var d := sqrt((cx - center.x) * (cx - center.x) + (cy - center.y) * (cy - center.y))
			var de := _effective_dist(d, radius_m, shoulder_m)
			if de < dist[row + i]:
				dist[row + i] = de


## Stamp every regular segment, wide trench and circular basin into the clamped distance field.
func _bake() -> void:
	dist.resize(N * N)
	dist.fill(MAX_D)
	for sg in segments:
		_stamp_segment(sg[0], sg[1], CORE_M, SHOULDER_M)
	for tr in wide_trenches:
		_stamp_segment(tr.a, tr.b, tr.core, tr.shoulder)
	for bs in basins:
		_stamp_basin(bs.pos, bs.radius, bs.shoulder)
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RF, dist.to_byte_array())
	texture = ImageTexture.create_from_image(img)


## Distance (m) to the nearest channel centreline at a point in metres.
## Manual bilinear on texel centres; the shader's ch_dist is its twin.
func sample_m(p_m: Vector2) -> float:
	var u := (p_m.x + 1500.0) / CELL_M - 0.5
	var v := (p_m.y + 1500.0) / CELL_M - 0.5
	var fu := floorf(u)
	var fv := floorf(v)
	var tx := u - fu
	var ty := v - fv
	var i := int(fu)
	var j := int(fv)
	var a := _at(i, j)
	var b := _at(i + 1, j)
	var c := _at(i, j + 1)
	var d := _at(i + 1, j + 1)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


func _at(i: int, j: int) -> float:
	return dist[clampi(j, 0, N - 1) * N + clampi(i, 0, N - 1)]


## Carve at a field-space point, antipodally symmetric in the rim band (like
## the reef density itself) so the seam stays invisible.
func carve_field(q: Vector2) -> float:
	var w := 0.5 * smoothstep(AbyssField.R_UNITS - AbyssField.RIM_BAND, AbyssField.R_UNITS, q.length())
	var m := AbyssField.UNIT / AbyssField.PX_PER_M   # metres per field unit
	var c := carve_for(sample_m(q * m))
	if w <= 0.0:
		return c
	return lerpf(c, carve_for(sample_m(-q * m)), w)


## A random point in a regular channel, `offset_m` to the side of its centreline.
func random_bank_point(rng: RandomNumberGenerator, offset_m: float) -> Vector2:
	var sg: Array = segments[rng.randi() % segments.size()]
	var a: Vector2 = sg[0]
	var b: Vector2 = sg[1]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	return a.lerp(b, rng.randf()) + (b - a).orthogonal().normalized() * offset_m * side


## Flood-fill navigability test (GDD §4.6):
## Verifies that from `start_m`, a sub-sized hull (~4.5 m clearance) can reach
## every target in `targets_m` and all 36 rim directions without crossing reef.
func verify_navigability(density_m_fn: Callable, threshold: float, start_m: Vector2, targets_m: Array[Vector2], grid_n: int = 256) -> Dictionary:
	var step_m := SPAN_M / float(grid_n)
	var passable := PackedByteArray()
	passable.resize(grid_n * grid_n)
	var visited := PackedByteArray()
	visited.resize(grid_n * grid_n)

	var disc_cells := 0
	var reef_cells := 0
	var probe_offsets := [Vector2(4.5, 0.0), Vector2(-4.5, 0.0), Vector2(0.0, 4.5), Vector2(0.0, -4.5)]

	for j in grid_n:
		var y := (float(j) + 0.5) * step_m - 1500.0
		var row := j * grid_n
		for i in grid_n:
			var x := (float(i) + 0.5) * step_m - 1500.0
			var p := Vector2(x, y)
			if p.length() > 1492.0:
				continue
			disc_cells += 1
			var d0: float = density_m_fn.call(p)
			if d0 >= threshold:
				reef_cells += 1
				continue
			var clear := true
			if d0 >= threshold - 0.18:
				for off in probe_offsets:
					if float(density_m_fn.call(p + off)) >= threshold:
						clear = false
						break
			if clear:
				passable[row + i] = 1

	var to_cell := func(p_m: Vector2) -> Vector2i:
		return Vector2i(
			clampi(int((p_m.x + 1500.0) / step_m), 0, grid_n - 1),
			clampi(int((p_m.y + 1500.0) / step_m), 0, grid_n - 1)
		)

	var start_c: Vector2i = to_cell.call(start_m)
	var queue := PackedInt32Array()
	# Seed BFS from start cell (or immediate 3x3 neighbor if slightly on edge).
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nx := clampi(start_c.x + dx, 0, grid_n - 1)
			var ny := clampi(start_c.y + dy, 0, grid_n - 1)
			var idx := ny * grid_n + nx
			if passable[idx] == 1 and visited[idx] == 0:
				visited[idx] = 1
				queue.append(idx)

	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var cx := cur % grid_n
		var cy := cur / grid_n
		for d_xy in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + d_xy.x
			var ny: int = cy + d_xy.y
			if nx < 0 or nx >= grid_n or ny < 0 or ny >= grid_n:
				continue
			var nidx: int = ny * grid_n + nx
			if passable[nidx] == 1 and visited[nidx] == 0:
				visited[nidx] = 1
				queue.append(nidx)

	var has_visited_near := func(p_m: Vector2) -> bool:
		var c: Vector2i = to_cell.call(p_m)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var nx := clampi(c.x + dx, 0, grid_n - 1)
				var ny := clampi(c.y + dy, 0, grid_n - 1)
				if visited[ny * grid_n + nx] == 1:
					return true
		return false

	var reached_targets := 0
	for tp in targets_m:
		if has_visited_near.call(tp):
			reached_targets += 1

	var rim_reached := 0
	for r_i in 36:
		var rp := Vector2.RIGHT.rotated(TAU * float(r_i) / 36.0) * RIM_RING_M
		if has_visited_near.call(rp):
			rim_reached += 1

	var coverage := float(reef_cells) / float(maxi(1, disc_cells))
	return {
		"ok": reached_targets == targets_m.size() and rim_reached == 36,
		"targets_reached": reached_targets,
		"targets_total": targets_m.size(),
		"rim_reached": rim_reached,
		"rim_total": 36,
		"reef_coverage": coverage,
		"visited_cells": queue.size(),
	}
