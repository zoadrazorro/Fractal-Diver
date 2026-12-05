extends Node2D
## Mineral deposits across the Abyss (GDD §8.1–8.2):
## Landmarks (3) are placed from the disc SEED once and never move.
## Tide deposits (5) re-roll from the TIDE index on every dock.
## Hidden until a sonar ring passes over them (or you get close).

signal deposit_mined(dep: Dictionary)

const PX := AbyssField.PX_PER_M
const LANDMARK_NAMES := ["PRIME SPIRE α", "PRIME SPIRE β", "PRIME SPIRE γ"]
const LANDMARK_TAGS := ["α", "β", "γ"]
const MINERAL_ORDER := ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]
const MINERAL_DB_PATH := "res://scripts/economy/mineral_db.gd"
const PHI := 1.6180339887
const REVEAL_S := 20.0
const NEAR_SEE_PX := 30.0 * PX         # you notice a vein yourself within 30 m
const LANDMARK_GLINT_PX := 45.0 * PX   # landmarks glint amber when unrevealed within 45 m
const FONT_SIZE := 18

var sonar: Node2D
var sub: Node2D
var deposits: Array[Dictionary] = []
var _landmark_spots: Array[Vector2] = []
var _landmark_minerals: Array[String] = []
var _built_disc_sig := ""
var _crystal_popups: Array[Dictionary] = []


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	Game.tide_turned.connect(func(_t: int) -> void: regenerate())
	Game.disc_built.connect(func(_t: int, _s: int) -> void: _on_disc_built())
	regenerate()


func _on_disc_built() -> void:
	_landmark_spots.clear()
	_landmark_minerals.clear()
	_built_disc_sig = ""
	regenerate()


## Pick an appropriate mineral ID for (tier, sublevel), preserving Primeite in Tier I Mid.
func _pick_mineral(rng: RandomNumberGenerator, tier: int, sublevel: int) -> String:
	if tier == 1 and sublevel == 1:
		return "primeite"
	if ResourceLoader.exists(MINERAL_DB_PATH):
		var db := load(MINERAL_DB_PATH) as GDScript
		if db and db.has_method("pick_for_sublevel"):
			return str(db.call("pick_for_sublevel", rng, tier, sublevel))
	var k := WorldLaws.tier_in_cycle(tier)
	var primary_idx := clampi(k - 1, 0, MINERAL_ORDER.size() - 1)
	var roll := rng.randf()
	var s_count := WorldLaws.sublevel_count(tier)
	if sublevel >= s_count - 1 and k < 5 and roll < 0.25:
		return MINERAL_ORDER[primary_idx + 1]
	if sublevel == 0 and k > 1 and roll < 0.20:
		return MINERAL_ORDER[primary_idx - 1]
	return MINERAL_ORDER[primary_idx]


func _mineral_display_name(mineral_id: String) -> String:
	if ResourceLoader.exists(MINERAL_DB_PATH):
		var db := load(MINERAL_DB_PATH) as GDScript
		if db and db.has_method("name_for"):
			return str(db.call("name_for", mineral_id)).to_upper()
	return mineral_id.to_upper()


func _mineral_tier(mineral_id: String) -> int:
	if ResourceLoader.exists(MINERAL_DB_PATH):
		var db := load(MINERAL_DB_PATH) as GDScript
		if db and db.has_method("tier_for"):
			return int(db.call("tier_for", mineral_id))
	var idx := MINERAL_ORDER.find(mineral_id)
	return idx + 1 if idx >= 0 else 1


func _near_pod_px(p: Vector2) -> bool:
	if Game.layout == null:
		return false
	for hp in Game.layout.habitation_pods:
		if p.distance_to((hp.pos as Vector2) * PX) < 120.0 * PX:
			return true
	return false


## A point on a channel bank (strictly connected to ChannelNet), at a straight-line
## distance from `center` in [min_m, max_m], away from `avoid` spots, Pods, and Station.
func _find_bank(rng: RandomNumberGenerator, center: Vector2, min_m: float, max_m: float, avoid: Array) -> Vector2:
	var thr := Depth.reef_threshold
	var has_station: bool = Game.layout == null or Game.layout.has_station
	var primus_clear_px := (Game.STATION_COVE_M + 40.0) * PX
	var fallback := Vector2.ZERO
	for pass_cfg in [[1200, 20.0, 22.0], [600, 13.0, 18.0]]:
		var attempts: int = pass_cfg[0]
		var offset_m: float = pass_cfg[1]
		var max_ch_m: float = pass_cfg[2]
		for _attempt in attempts:
			var p: Vector2 = Game.channels.random_bank_point(rng, offset_m) * PX
			var dm := p.distance_to(center) / PX
			if dm < min_m or dm > max_m:
				continue
			if p.length() > AbyssField.MAP_RADIUS_PX - 150.0 * PX:
				continue
			if has_station and p.distance_to(Game.station_pos) < primus_clear_px:
				continue
			if _near_pod_px(p):
				continue
			var ok := true
			for a in avoid:
				if (a as Vector2).distance_to(p) < 90.0 * PX:
					ok = false
					break
			if not ok:
				continue
			var ch_m: float = Game.channels.sample_m(p / PX)
			if ch_m > max_ch_m:
				continue
			var d_raw: float = Depth.raw_density_at(p)
			if d_raw < thr - 0.05:
				return p
			if d_raw < thr and fallback == Vector2.ZERO:
				fallback = p
	if fallback != Vector2.ZERO:
		return fallback
	# Guaranteed ChannelNet-connected fallback from baked MST nodes.
	var target_m := 0.5 * (min_m + max_m)
	var best := Vector2.ZERO
	var best_err := INF
	for n_m in Game.channels.nodes:
		var p: Vector2 = (n_m as Vector2) * PX
		var dm := p.distance_to(center) / PX
		if dm < min_m or dm > max_m:
			continue
		if p.length() > AbyssField.MAP_RADIUS_PX - 150.0 * PX:
			continue
		if has_station and p.distance_to(Game.station_pos) < primus_clear_px:
			continue
		if _near_pod_px(p):
			continue
		var ok := true
		for a in avoid:
			if (a as Vector2).distance_to(p) < 90.0 * PX:
				ok = false
				break
		if ok and absf(dm - target_m) < best_err:
			best_err = absf(dm - target_m)
			best = p
	return best


func regenerate() -> void:
	var tier := Depth.current_tier
	var sublevel := Depth.current_sublevel
	var disc_sig := "%d:%d:%d" % [int(Game.world_seed), tier, sublevel]
	if disc_sig != _built_disc_sig:
		_landmark_spots.clear()
		_landmark_minerals.clear()
		_built_disc_sig = disc_sig

	var is_m2_home := (tier == 1 and sublevel == 1)
	var has_station: bool = Game.layout == null or Game.layout.has_station
	var center := Game.station_pos if has_station else Vector2.ZERO
	var lm_min_m := 220.0 if has_station else 160.0
	var lm_max_m := 420.0 if has_station else 680.0
	var vein_min_m := 120.0 if has_station else 90.0
	var vein_max_m := 560.0 if has_station else 920.0

	if _landmark_spots.is_empty():
		Game.set_deposit_coves([])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(int(Game.world_seed) * 31 + 7) if is_m2_home else hash(int(Game.disc_seed) * 31 + 7)
		for i in 3:
			_landmark_spots.append(_find_bank(rng, center, lm_min_m, lm_max_m, _landmark_spots))
			_landmark_minerals.append(_pick_mineral(rng, tier, sublevel))

	var trng := RandomNumberGenerator.new()
	trng.seed = hash(int(Game.world_seed) * 97 + Game.tide * 7919 + 1) if is_m2_home else hash(int(Game.disc_seed) * 97 + Game.tide * 7919 + 1)
	var spots: Array = _landmark_spots.duplicate()
	var tide_spots: Array = []
	for i in 5:
		var p := _find_bank(trng, center, vein_min_m, vein_max_m, spots)
		spots.append(p)
		tide_spots.append(p)

	deposits.clear()
	var tier_bonus := maxi(0, tier - 1) * 2
	for i in _landmark_spots.size():
		var m_id: String = _landmark_minerals[i] if i < _landmark_minerals.size() else "primeite"
		var lm_name: String = LANDMARK_NAMES[i] if (is_m2_home and m_id == "primeite") else "%s SPIRE %s" % [_mineral_display_name(m_id), LANDMARK_TAGS[i]]
		deposits.append(_make(_landmark_spots[i], true, lm_name, 20 + tier_bonus, m_id, _mineral_tier(m_id), false))
	for p in tide_spots:
		var m_id := _pick_mineral(trng, tier, sublevel)
		var is_rare := trng.randf() < 0.25
		var v_name := "PRIMEITE VEIN" if (is_m2_home and not is_rare) else ("%s%s VEIN" % ["RARE " if is_rare else "", _mineral_display_name(m_id)])
		deposits.append(_make(p, false, v_name, trng.randi_range(10, 16) + tier_bonus, m_id, _mineral_tier(m_id), is_rare))
	Game.set_deposit_coves(spots)


## Populate mineral & cache veins for an M4 Artifact Stratum layout.
func load_artifact_deposits(dep_list: Array, mods: Dictionary = {}) -> void:
	deposits.clear()
	var spots: Array = []
	var y_mult := float(mods.get("yield_mult", 1.0))
	for raw in dep_list:
		if not (raw is Dictionary):
			continue
		var d := raw as Dictionary
		var pos := (d.get("pos_m", Vector2.ZERO) as Vector2) * PX
		var m_id := str(d.get("mineral", "primeite"))
		var mt := _mineral_tier(m_id)
		var amt := maxi(4, roundi(float(d.get("amount", 12)) * y_mult))
		var rare := bool(d.get("rare", false))
		var lbl := "%s %s" % ["RARE" if rare else "STRATUM", _mineral_display_name(m_id)]
		var entry := _make(pos, false, lbl, amt, m_id, mt, rare)
		entry["reveal"] = 15.0 if bool(d.get("revealed", false)) else 0.0
		deposits.append(entry)
		spots.append(pos)
	Game.set_deposit_coves(spots)


func _make(pos: Vector2, landmark: bool, label: String, amount: int, mineral_id := "primeite", mineral_tier := 1, rare := false) -> Dictionary:
	return {
		"pos": pos, "landmark": landmark, "name": label, "amount": amount,
		"mineral": mineral_id, "mineral_tier": mineral_tier, "rare": rare,
		"mined": false, "reveal": 0.0, "known": false, "phase": randf() * TAU,
	}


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


## Complete or partially harvest a deposit, awarding minerals and rolling Data Crystals.
func mine(dep: Dictionary, ore: int, perfect_lock: bool = false) -> void:
	dep.mined = true
	var mineral_id: String = str(dep.get("mineral", "primeite"))
	if Game.has_method("add_mineral"):
		Game.call("add_mineral", mineral_id, ore)
	else:
		Game.add_ore(ore)

	var is_rare: bool = bool(dep.get("rare", false))
	var full_lock: bool = ore >= int(dep.get("amount", 10))
	var drop_crystal := false
	if perfect_lock:
		drop_crystal = true
	elif is_rare and full_lock:
		drop_crystal = randf() < 0.55
	elif bool(dep.get("landmark", false)) and full_lock:
		drop_crystal = randf() < 0.25

	if drop_crystal:
		var c_tier: int = Depth.current_tier
		if Game.has_method("add_crystal"):
			Game.call("add_crystal", c_tier, 1)
		Audio.play_sfx("crystal_drop", 0.04, 0.0)
		_crystal_popups.append({
			"pos": dep.pos,
			"text": "+1 DATA CRYSTAL [T%s]" % WorldLaws.roman(c_tier),
			"t": 2.4,
		})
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
	for i in range(_crystal_popups.size() - 1, -1, -1):
		_crystal_popups[i].t -= delta
		if float(_crystal_popups[i].t) <= 0.0:
			_crystal_popups.remove_at(i)
	queue_redraw()


func _draw_poly(center: Vector2, radius: float, sides: int, angle: float, col: Color, width := 2.0) -> void:
	var pts := PackedVector2Array()
	for j in sides + 1:
		pts.append(center + Vector2.RIGHT.rotated(angle + TAU * float(j) / float(sides)) * radius)
	draw_polyline(pts, col, width, true)


func _draw_mineral_poly(pos: Vector2, size: float, t: float, phase: float, mineral_id: String, col: Color, vis: float) -> void:
	var line_col := Color(col, vis)
	match mineral_id:
		"fibonite":
			# Golden-ratio nested pentagons + 5-point spiral curve.
			for ring in 3:
				var r := size * (1.28 / pow(PHI, float(ring)))
				var a := t * (0.28 if ring % 2 == 0 else -0.42) + phase + float(ring) * (TAU / 10.0)
				_draw_poly(pos, r, 5, a, line_col, 1.9)
			var spiral := PackedVector2Array()
			for s in 19:
				var u := float(s) / 18.0
				var ang := t * 0.4 + phase + u * TAU * 1.5
				var rad := size * 0.25 * pow(PHI, u * 3.2)
				spiral.append(pos + Vector2.RIGHT.rotated(ang) * rad)
			draw_polyline(spiral, Color(col, vis * 0.85), 1.6, true)
		"eulerium":
			# Logarithmic glass prisms: nested hexagons + exponential diamond struts.
			_draw_poly(pos, size * 1.15, 6, t * 0.22 + phase, line_col, 2.0)
			_draw_poly(pos, size * 0.68, 6, -t * 0.35 + phase + 0.5, line_col, 1.8)
			_draw_poly(pos, size * 0.42, 4, t * 0.50 + phase, Color(Palette.FOAM, vis * 0.85), 1.5)
			for j in 6:
				var a := t * 0.22 + phase + TAU * float(j) / 6.0
				var dir := Vector2.RIGHT.rotated(a)
				draw_line(pos + dir * (size * 0.68), pos + dir * (size * 1.24), Color(col, vis * 0.65), 1.4, true)
		"mandelbrite":
			# Self-similar recursive crystal: central diamond + 4 satellite diamonds.
			var rot := t * 0.20 + phase
			_draw_poly(pos, size * 0.88, 4, rot, line_col, 2.0)
			_draw_poly(pos, size * 0.42, 4, rot + PI * 0.25, Color(col, vis * 0.8), 1.6)
			for j in 4:
				var a := rot + TAU * float(j) / 4.0
				var sat := pos + Vector2.RIGHT.rotated(a) * (size * 0.92)
				_draw_poly(sat, size * 0.34, 4, -rot * 1.5 + a, Color(col, vis * 0.85), 1.5)
		"zetacite":
			# Critical-line resonator: vertical zeta axis + harmonic zero bars + heptagon frame.
			var rot := t * 0.16 + phase
			_draw_poly(pos, size * 1.15, 7, rot, line_col, 1.8)
			var axis := Vector2.UP.rotated(rot * 0.35)
			var perp := axis.orthogonal()
			draw_line(pos - axis * (size * 1.25), pos + axis * (size * 1.25), Color(Palette.FOAM, vis * 0.9), 1.8, true)
			for z in [-0.65, 0.0, 0.65]:
				var w := size * (0.68 if is_zero_approx(z) else 0.44)
				var c := pos + axis * (size * float(z))
				draw_line(c - perp * w, c + perp * w, line_col, 1.8, true)
		_:
			# Primeite cluster: square, triangle and pentagon facets (primes 2, 3, 5).
			for k in [2, 3, 5]:
				var r: float = size * (0.45 + k * 0.14)
				var a: float = t * 0.25 * (1 if k % 2 == 0 else -1) + phase + k
				var sides: int = 4 if k == 2 else k
				_draw_poly(pos, r, sides, a, line_col, 2.0)


func _draw() -> void:
	var font := Palette.mono_font
	var t := Depth.time
	var view := Depth.view_rect()
	var biome_tint: Color = Depth.biome.deposit_tint
	for d in deposits:
		if d.mined:
			continue
		var known: bool = d.known or d.reveal > 0.0
		var near_landmark: bool = d.landmark and not known and sub != null and sub.position.distance_to(d.pos) <= LANDMARK_GLINT_PX
		# Unrevealed veins still glint (so sharp eyes can find them without
		# sonar); revealed ones blaze.
		var vis: float = 0.45 + 0.25 * maxf(0.0, sin(t * 1.7 + d.phase)) ** 6.0
		if d.reveal > 0.0:
			vis = 0.85 + 0.15 * sin(t * 4.0 + d.phase)
		elif d.known:
			vis = 0.75
		var size := 30.0 if d.landmark else 22.0
		var col := (Palette.AMBER if d.landmark else Palette.FOAM.lerp(biome_tint, 0.45)) if known \
				else biome_tint.lerp(Palette.FOAM, 0.3)
		# Soft glow disc behind the crystal so it reads against reef and water.
		for g in 3:
			draw_circle(d.pos, size * (1.6 - g * 0.35), Color(col, 0.05 * vis * (g + 1)))
		_draw_mineral_poly(d.pos, size, t, float(d.phase), str(d.get("mineral", "primeite")), col, vis)
		if d.landmark:
			# Distinct double-ring prime geometry so Landmarks read as macro route anchors.
			var ring_col := Palette.AMBER if known else col
			draw_arc(d.pos, size * 1.32, 0.0, TAU, 42, Color(ring_col, vis * 0.65), 1.6, true)
			draw_arc(d.pos, size * 1.54, 0.0, TAU, 48, Color(ring_col, vis * 0.42), 1.2, true)
			for j in 7:
				var a7: float = t * 0.14 + float(d.phase) + TAU * j / 7.0
				var dir7 := Vector2.RIGHT.rotated(a7)
				draw_line(d.pos + dir7 * (size * 1.24), d.pos + dir7 * (size * 1.62), Color(ring_col, vis * 0.75), 1.6, true)
		elif bool(d.get("rare", false)):
			# Rare veins shimmer with an outer dashed halo.
			draw_arc(d.pos, size * 1.35, t * 0.5, t * 0.5 + TAU * 0.72, 24, Color(Palette.FOAM, vis * 0.55), 1.4, true)
		# Always-amber interactable core.
		var core_r := 4.8 if near_landmark else (4.2 if d.landmark else 3.5)
		var core_a: float = maxf(vis, 0.76 + 0.18 * sin(t * 3.2 + float(d.phase))) if near_landmark else vis
		if near_landmark:
			draw_circle(d.pos, 9.5, Color(Palette.AMBER, 0.20 * core_a))
		draw_circle(d.pos, core_r, Color(Palette.AMBER, core_a))
		# Sonar reveal: a short expanding ping ring.
		var since: float = REVEAL_S - d.reveal
		if d.reveal > 0.0 and since < 1.2:
			var k2 := since / 1.2
			draw_arc(d.pos, size * (1.0 + k2 * 4.0), 0.0, TAU, 40, Color(col, 1.0 - k2), 2.5, true)
		if known:
			var label: String = "%s  [%d ore]" % [d.name, d.amount]
			draw_string(font, d.pos + Vector2(-size, -size - 16), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
					Color(Palette.AMBER if d.landmark else biome_tint, vis))
			# Off-screen: an arrow at the screen edge pointing to it, with distance.
			var inner := view.grow(-70.0)
			if not view.has_point(d.pos) and sub:
				var c := view.get_center()
				var dir: Vector2 = (d.pos - c).normalized()
				var tx := INF if absf(dir.x) < 1e-4 else (inner.size.x * 0.5) / absf(dir.x)
				var ty := INF if absf(dir.y) < 1e-4 else (inner.size.y * 0.5) / absf(dir.y)
				var edge := c + dir * minf(tx, ty)
				var acol := Color(Palette.AMBER if d.landmark else biome_tint, 0.9)
				var tip := edge + dir * 18.0
				var side := dir.orthogonal() * 10.0
				draw_colored_polygon(PackedVector2Array([tip, edge - dir * 6.0 + side, edge - dir * 6.0 - side]), acol)
				var dist_m := int(sub.position.distance_to(d.pos) / PX)
				draw_string(font, edge - dir * 40.0 + Vector2(-24, 6), "%d m" % dist_m,
						HORIZONTAL_ALIGNMENT_LEFT, -1, 16, acol)

	for p in _crystal_popups:
		var k_pop := clampf(float(p.t) / 2.4, 0.0, 1.0)
		var rise := (1.0 - k_pop) * 44.0
		draw_string(font, (p.pos as Vector2) + Vector2(-95, -48 - rise), str(p.text),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.AMBER, k_pop))
