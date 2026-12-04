extends Node2D
## Primeite deposits for the First Expedition.
## Landmarks (3) are placed from the world SEED once and never move.
## Tide deposits (5) re-roll from the TIDE index on every dock.
## Hidden until a sonar ring passes over them (or you get close).

signal deposit_mined(dep: Dictionary)

const PX := AbyssField.PX_PER_M
const LANDMARK_NAMES := ["PRIME SPIRE α", "PRIME SPIRE β", "PRIME SPIRE γ"]
const REVEAL_S := 20.0
const NEAR_SEE_PX := 260.0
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
	for d in deposits:
		if d.mined:
			continue
		var vis: float = 0.18   # faint glint even when unrevealed
		if d.reveal > 0.0:
			vis = 0.55 + 0.45 * minf(d.reveal / 2.0, 1.0)
		elif d.known:
			vis = 0.4
		var pulse := 0.85 + 0.15 * sin(t * 3.0 + d.phase)
		var size := 16.0 if d.landmark else 10.0
		var col := Palette.FOAM.lerp(Palette.TEAL, 0.35)
		col.a = vis * pulse
		# Cubic Primeite crystal cluster: prime-faceted squares (vector layer).
		for k in [2, 3, 5]:
			var r: float = size * (0.5 + k * 0.18)
			var a: float = t * 0.2 * (1 if k % 2 == 0 else -1) + d.phase + k
			var pts := PackedVector2Array()
			for j in k + 1:
				pts.append(d.pos + Vector2.RIGHT.rotated(a + TAU * j / k) * r)
			if k == 2:
				pts = PackedVector2Array([d.pos + Vector2(-r, -r).rotated(a), d.pos + Vector2(r, -r).rotated(a),
						d.pos + Vector2(r, r).rotated(a), d.pos + Vector2(-r, r).rotated(a), d.pos + Vector2(-r, -r).rotated(a)])
			draw_polyline(pts, col, 1.5, true)
		if d.reveal > 0.0 or d.known:
			var label: String = "%s  [%d]" % [d.name, d.amount]
			draw_string(font, d.pos + Vector2(-size, -size - 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
					Color(Palette.AMBER if d.landmark else Palette.TEAL, vis))
