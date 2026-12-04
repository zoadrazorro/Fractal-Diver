extends Node2D
## Primeite deposits for the First Expedition.
## Landmarks (3) are placed from the world SEED once and never move.
## Tide deposits (5) re-roll from the TIDE index on every dock.
## Hidden until a sonar ring passes over them (or you get close).

signal deposit_mined(dep: Dictionary)

const PX := AbyssField.PX_PER_M
const LANDMARK_NAMES := ["PRIME SPIRE α", "PRIME SPIRE β", "PRIME SPIRE γ"]
const REVEAL_S := 20.0
const NEAR_SEE_PX := 30.0 * PX   # you notice a vein yourself within 30 m
const FONT_SIZE := 18

var sonar: Node2D
var sub: Node2D
var deposits: Array[Dictionary] = []
var _landmark_spots: Array[Vector2] = []


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	Game.tide_turned.connect(func(_t: int) -> void: regenerate())
	regenerate()


## Find a point on a natural reef margin (open-water side) along random rays.
func _find_margin(rng: RandomNumberGenerator, center: Vector2, min_m: float, max_m: float, avoid: Array) -> Vector2:
	var thr := Depth.reef_threshold
	for attempt in 80:
		var dir := Vector2.RIGHT.rotated(rng.randf() * TAU)
		var dist := rng.randf_range(min_m, max_m) * PX
		var p := center + dir * dist
		if p.length() > AbyssField.MAP_RADIUS_PX - 200.0 * PX:
			continue
		var ok := true
		for a in avoid:
			if (a as Vector2).distance_to(p) < 90.0 * PX:
				ok = false
				break
		if not ok or Depth.raw_density_at(p) > thr:
			continue
		# March outward until we touch reef, then step back into open water.
		var prev := p
		for step in 40:
			var q := p + dir * step * 2.0 * PX
			var d := Depth.raw_density_at(q)
			if d > thr:
				return prev
			prev = q
	return center + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(min_m, max_m) * PX


func regenerate() -> void:
	var station := Game.STATION_POS
	if _landmark_spots.is_empty():
		Game.set_deposit_coves([])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(int(Game.world_seed) * 31 + 7)
		for i in 3:
			_landmark_spots.append(_find_margin(rng, station, 220.0, 420.0, _landmark_spots))
	var trng := RandomNumberGenerator.new()
	trng.seed = hash(int(Game.world_seed) * 97 + Game.tide * 7919 + 1)
	var spots: Array = _landmark_spots.duplicate()
	var tide_spots: Array = []
	for i in 5:
		var p := _find_margin(trng, station, 120.0, 520.0, spots)
		spots.append(p)
		tide_spots.append(p)
	deposits.clear()
	for i in _landmark_spots.size():
		deposits.append(_make(_landmark_spots[i], true, LANDMARK_NAMES[i], 20))
	for p in tide_spots:
		deposits.append(_make(p, false, "PRIMEITE VEIN", trng.randi_range(10, 16)))
	Game.set_deposit_coves(spots)


func _make(pos: Vector2, landmark: bool, label: String, amount: int) -> Dictionary:
	return {"pos": pos, "landmark": landmark, "name": label, "amount": amount,
			"mined": false, "reveal": 0.0, "known": false, "phase": randf() * TAU}


func reveal(dep: Dictionary) -> void:
	if not dep.known:
		Game.stats.deposits_found.append([snappedf(dep.pos.x / PX, 0.1), snappedf(dep.pos.y / PX, 0.1)])
	dep.known = true
	dep.reveal = REVEAL_S


## Nearest unmined deposit within range, or {}.
func nearest(pos: Vector2, range_px: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := range_px
	for d in deposits:
		if d.mined:
			continue
		var dist: float = pos.distance_to(d.pos)
		if dist < bd:
			bd = dist
			best = d
	return best


func mine(dep: Dictionary, ore: int) -> void:
	dep.mined = true
	Game.add_ore(ore)
	deposit_mined.emit(dep)


func _process(delta: float) -> void:
	var ring_r := -1.0
	var ring_o := Vector2.ZERO
	if sonar and float(sonar.get("alpha")) > 0.0:
		ring_r = sonar.get("radius")
		ring_o = sonar.get("origin")
	for d in deposits:
		d.reveal = maxf(0.0, d.reveal - delta)
		if d.mined:
			continue
		if ring_r > 0.0 and ring_o.distance_to(d.pos) <= ring_r:
			if d.reveal < REVEAL_S - 0.5:
				reveal(d)
		elif sub and sub.position.distance_to(d.pos) < NEAR_SEE_PX and not d.known:
			reveal(d)
	queue_redraw()


func _draw() -> void:
	var font := Palette.mono_font
	var t := Depth.time
	var view := Depth.view_rect()
	for d in deposits:
		if d.mined:
			continue
		var known: bool = d.known or d.reveal > 0.0
		# Unrevealed veins still glint (so sharp eyes can find them without
		# sonar); revealed ones blaze.
		var vis: float = 0.45 + 0.25 * maxf(0.0, sin(t * 1.7 + d.phase)) ** 6.0
		if d.reveal > 0.0:
			vis = 0.85 + 0.15 * sin(t * 4.0 + d.phase)
		elif d.known:
			vis = 0.75
		var size := 30.0 if d.landmark else 22.0
		var col := (Palette.AMBER if d.landmark else Palette.FOAM.lerp(Palette.TEAL, 0.3)) if known \
				else Palette.TEAL.lerp(Palette.FOAM, 0.3)
		# Soft glow disc behind the crystal so it reads against reef and water.
		for g in 3:
			draw_circle(d.pos, size * (1.6 - g * 0.35), Color(col, 0.05 * vis * (g + 1)))
		# Primeite cluster: square, triangle and pentagon facets (primes 2,3,5).
		for k in [2, 3, 5]:
			var r: float = size * (0.45 + k * 0.14)
			var a: float = t * 0.25 * (1 if k % 2 == 0 else -1) + d.phase + k
			var pts := PackedVector2Array()
			var sides: int = 4 if k == 2 else k
			for j in sides + 1:
				pts.append(d.pos + Vector2.RIGHT.rotated(a + TAU * j / sides) * r)
			draw_polyline(pts, Color(col, vis), 2.0, true)
		draw_circle(d.pos, 3.5, Color(Palette.AMBER, vis))
		# Sonar reveal: a short expanding ping ring.
		var since: float = REVEAL_S - d.reveal
		if d.reveal > 0.0 and since < 1.2:
			var k2 := since / 1.2
			draw_arc(d.pos, size * (1.0 + k2 * 4.0), 0.0, TAU, 40, Color(col, 1.0 - k2), 2.5, true)
		if known:
			var label: String = "%s  [%d ore]" % [d.name, d.amount]
			draw_string(font, d.pos + Vector2(-size, -size - 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
					Color(Palette.AMBER if d.landmark else Palette.TEAL, vis))
			# Off-screen: an arrow at the screen edge pointing to it, with distance.
			var inner := view.grow(-70.0)
			if not view.has_point(d.pos) and sub:
				var c := view.get_center()
				var dir: Vector2 = (d.pos - c).normalized()
				var tx := INF if absf(dir.x) < 1e-4 else (inner.size.x * 0.5) / absf(dir.x)
				var ty := INF if absf(dir.y) < 1e-4 else (inner.size.y * 0.5) / absf(dir.y)
				var edge := c + dir * minf(tx, ty)
				var acol := Color(Palette.AMBER if d.landmark else Palette.TEAL, 0.9)
				var tip := edge + dir * 18.0
				var side := dir.orthogonal() * 10.0
				draw_colored_polygon(PackedVector2Array([tip, edge - dir * 6.0 + side, edge - dir * 6.0 - side]), acol)
				var dist_m := int(sub.position.distance_to(d.pos) / PX)
				draw_string(font, edge - dir * 40.0 + Vector2(-24, 6), "%d m" % dist_m,
						HORIZONTAL_ALIGNMENT_LEFT, -1, 16, acol)
