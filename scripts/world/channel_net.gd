class_name ChannelNet
extends RefCounted
## Guaranteed navigable channels: a seeded, connected web of open water across
## the whole Abyss Disc. The reef can never form inside a channel core, so the
## player can always cross the map.
##
## Graph: jittered grid of nodes (plus Primus and the Eye), joined by a minimum
## spanning tree (connectivity) plus extra short edges (loops, so few dead
## ends), plus a ring channel just inside the rim (the seam is always
## crossable). Edges meander. The web is baked once into a distance field
## (metres to the nearest channel centreline) that both the shader and the
## CPU sample with the SAME manual bilinear filter, so the carved reef you see
## is exactly the carved reef you hit.

const N := 512                       # distance field resolution over the disc
const SPAN_M := 3000.0               # field covers [-1500, 1500] m on both axes
const CELL_M := SPAN_M / N
const MAX_D := 40.0                  # distances are clamped here (metres)
const CORE_M := 13.0                 # guaranteed-open half-width (26 m wide)
const SHOULDER_M := 32.0             # carve fades out to here
const AMP := 0.65                    # enough to beat any reef density
const NODE_SPACING_M := 270.0
const EXTRA_EDGE_FRACTION := 0.35    # loops on top of the spanning tree
const RIM_RING_M := 1478.0

var dist := PackedFloat32Array()
var texture: ImageTexture
var nodes: Array[Vector2] = []       # metres
var segments: Array = []             # [Vector2 a, Vector2 b] in metres


## Carve amount for a distance (metres) to the nearest channel centreline.
static func carve_for(d_m: float) -> float:
	return AMP * (1.0 - smoothstep(CORE_M, SHOULDER_M, d_m))


func build(seed_val: int, must_include: Array[Vector2]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	nodes.clear()
	segments.clear()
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


## Stamp every segment into the clamped distance field (bounding boxes only).
func _bake() -> void:
	dist.resize(N * N)
	dist.fill(MAX_D)
	for sg in segments:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 1e-6)
		var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(MAX_D, MAX_D)
		var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(MAX_D, MAX_D)
		var i0 := clampi(int((lo.x + 1500.0) / CELL_M), 0, N - 1)
		var i1 := clampi(int((hi.x + 1500.0) / CELL_M) + 1, 0, N - 1)
		var j0 := clampi(int((lo.y + 1500.0) / CELL_M), 0, N - 1)
		var j1 := clampi(int((hi.y + 1500.0) / CELL_M) + 1, 0, N - 1)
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
				if d < dist[row + i]:
					dist[row + i] = d
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RF, dist.to_byte_array())
	texture = ImageTexture.create_from_image(img)


## Distance (m) to the nearest channel centreline at a point in metres.
## Manual bilinear on texel centres; the shader's fd_channel_dist is its twin.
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


## A random point in a channel, `offset_m` to the side of its centreline.
func random_bank_point(rng: RandomNumberGenerator, offset_m: float) -> Vector2:
	var sg: Array = segments[rng.randi() % segments.size()]
	var a: Vector2 = sg[0]
	var b: Vector2 = sg[1]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	return a.lerp(b, rng.randf()) + (b - a).orthogonal().normalized() * offset_m * side
