extends "res://scripts/creatures/enemy_base.gd"
## Tier IV Bestiary Fauna Manager (GDD §16.1–16.2):
## Cycles #11 Lorenz Shoal, #12 Penrose Crab, #13 Fractal Barracuda.

const SPECIES: Array[String] = [
	"lorenz_shoal",
	"penrose_crab",
	"fractal_barracuda",
]

const LORENZ_SIGMA := 10.0
const LORENZ_RHO := 28.0
const LORENZ_BETA := 8.0 / 3.0
const CRAB_SPEED := 145.0
const BARRACUDA_CRUISE := 270.0
const BARRACUDA_DART := 535.0

var _cycle_idx := 0
var _pack_uid := 1


func enemy_id() -> String:
	return "tier4_fauna"


func enemy_id_for_entity(e: Dictionary) -> String:
	return str(e.get("species", "lorenz_shoal"))


func base_hp() -> float:
	return 56.0


func base_damage() -> float:
	return 19.0


func min_tier() -> int:
	return 4


func max_local_cap() -> int:
	return 12


func ambient_interval() -> float:
	return 13.0


func hit_radius() -> float:
	return 20.0


func spawn_near(center: Vector2, n: int) -> void:
	var t := active_tier()
	var cap := count_cap(t)
	var dist_range := spawn_dist_range()
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.15
	for _i in n:
		if enemies.size() >= cap:
			return
		var sid: String = SPECIES[_cycle_idx % SPECIES.size()]
		_cycle_idx += 1
		var pos := _pick_open_spawn(center, dist_range, station_safe_r)
		if sid == "fractal_barracuda" and n == 1:
			_spawn_barracuda_band(pos, t, mini(5, cap - enemies.size()))
		else:
			enemies.append(_make_entity_for_species(pos, t, sid))


func spawn_species(species_id: String, pos: Vector2, tier: int = -1, band_count: int = 1) -> Dictionary:
	var t := active_tier() if tier < 1 else tier
	var sid := species_id if species_id in SPECIES else SPECIES[0]
	if sid == "fractal_barracuda" and band_count > 1:
		var list := _spawn_barracuda_band(pos, t, band_count)
		return list[0] if not list.is_empty() else {}
	var e := _make_entity_for_species(pos, t, sid)
	enemies.append(e)
	return e


func _spawn_barracuda_band(anchor: Vector2, tier: int, count: int) -> Array[Dictionary]:
	var band: Array[Dictionary] = []
	var n := clampi(count, 1, 9)
	var pid := _pack_uid
	_pack_uid += 1
	for k in n:
		var ang := TAU * float(k) / float(n)
		var bpos := anchor + Vector2.RIGHT.rotated(ang) * 72.0
		var e := _make_entity_for_species(bpos, tier, "fractal_barracuda")
		e["pack_id"] = pid
		e["pack_slot"] = k
		e["pack_size"] = n
		enemies.append(e)
		band.append(e)
	return band


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var sid: String = SPECIES[_cycle_idx % SPECIES.size()]
	_cycle_idx += 1
	return _make_entity_for_species(pos, tier, sid)


func _make_entity_for_species(pos: Vector2, tier: int, sid: String) -> Dictionary:
	var e := super._make_entity(pos, tier)
	var hp_mult := WorldLawsScript.enemy_hp_mult(tier)
	e["species"] = sid
	e["heading"] = (sub.position - pos).angle() if sub else randf() * TAU
	match sid:
		"lorenz_shoal":
			e["hp"] = 38.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 20.0
			e["lorenz"] = Vector3(randf_range(0.5, 4.0), randf_range(0.5, 4.0), randf_range(12.0, 22.0))
			e["anchor"] = pos
			e["dodge_flash"] = 0.0
			e["dodged_count"] = 0
		"penrose_crab":
			e["hp"] = 82.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 26.0
			e["adapt_stacks"] = {}
			e["last_adapt_type"] = ""
			e["state"] = "march"
			e["state_t"] = 2.0
		"fractal_barracuda":
			e["hp"] = 44.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 18.0
			e["pack_id"] = 0
			e["pack_slot"] = 0
			e["pack_size"] = 5
			e["state"] = "encircle"
			e["state_t"] = 0.0
	return e


func _effective_damage(e: Dictionary, amount: float, dmg_type: String, hit_pos: Vector2) -> float:
	var eff := super._effective_damage(e, amount, dmg_type, hit_pos)
	var sid := str(e.get("species", ""))
	match sid:
		"lorenz_shoal":
			var is_aoe := dmg_type in ["aoe", "resonance"]
			var stunned := float(e.get("stun_t", 0.0)) > 0.0
			if not is_aoe and not stunned:
				# Chaotic strange-attractor dodge vs single-target fire.
				var dodge_idx := int(e.get("dodged_count", 0))
				if dodge_idx % 2 == 0 and randf() < 0.65:
					e["dodged_count"] = dodge_idx + 1
					e["dodge_flash"] = 0.28
					return 0.0
			if is_aoe:
				eff *= 1.40
		"penrose_crab":
			var stacks: Dictionary = e.get("adapt_stacks", {})
			var cur_stacks := int(stacks.get(dmg_type, 0))
			# Base +20% all-resist + 10% per adaptive stack for that damage type.
			var resist := clampf(0.20 + 0.10 * float(cur_stacks), 0.0, 0.75)
			if dmg_type == "entropic":
				resist *= 0.5   # Entropic pierces half of adaptive resistance
				eff *= 1.25
			elif dmg_type == "ionic":
				eff *= 1.25
			eff *= (1.0 - resist)
			stacks[dmg_type] = mini(5, cur_stacks + 1)
			e["adapt_stacks"] = stacks
			e["last_adapt_type"] = dmg_type
		"fractal_barracuda":
			if dmg_type == "ionic" or dmg_type == "aoe":
				eff *= 1.45
			elif dmg_type == "thermal":
				eff *= 0.65
	return eff


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	var sid := str(e.get("species", "lorenz_shoal"))
	match sid:
		"lorenz_shoal":
			return _step_lorenz(e, delta, tier)
		"penrose_crab":
			return _step_crab(e, delta, tier)
		"fractal_barracuda":
			return _step_barracuda(e, delta, tier)
	return true


func _step_lorenz(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 3.8
	e["dodge_flash"] = maxf(0.0, float(e.get("dodge_flash", 0.0)) - delta)
	e["cd"] = maxf(0.0, float(e.cd) - delta)

	# Integrate Lorenz strange attractor for chaotic butterfly-lobe motion.
	var l_vec: Vector3 = e.get("lorenz", Vector3(1.0, 1.0, 15.0))
	var dt := minf(delta, 0.03) * 0.65
	var dx := LORENZ_SIGMA * (l_vec.y - l_vec.x)
	var dy := l_vec.x * (LORENZ_RHO - l_vec.z) - l_vec.y
	var dz := l_vec.x * l_vec.y - LORENZ_BETA * l_vec.z
	l_vec += Vector3(dx, dy, dz) * dt
	if l_vec.length() > 60.0:
		l_vec = Vector3(1.0, 1.5, 16.0)
	e["lorenz"] = l_vec

	var anchor: Vector2 = e.get("anchor", e.pos)
	var to_sub := sub.position - anchor
	if to_sub.length() > 1.0:
		anchor += to_sub.normalized() * 145.0 * delta
	e["anchor"] = anchor

	var target_pos := anchor + Vector2(l_vec.x * 5.2, (l_vec.z - 22.0) * 4.5)
	var move_vec := target_pos - (e.pos as Vector2)
	e["vel"] = move_vec / maxf(delta, 0.005)
	if (e["vel"] as Vector2).length() > 460.0:
		e["vel"] = (e["vel"] as Vector2).normalized() * 460.0
	e["heading"] = (e["vel"] as Vector2).angle() if (e["vel"] as Vector2).length_squared() > 1.0 else float(e.get("heading", 0.0))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	if sub.position.distance_to(e.pos) < 34.0 and float(e.cd) <= 0.0:
		e["cd"] = 0.85
		_damage_sub(scaled_damage(tier) * 0.78)
	return true


func _step_crab(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 2.4
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	e["heading"] = rotate_toward(float(e.get("heading", 0.0)), dir.angle(), 2.2 * delta)

	var desired := dir * CRAB_SPEED if dist > 110.0 else dir.orthogonal() * (CRAB_SPEED * 0.55)
	e["vel"] = (e.vel as Vector2).lerp(desired, 1.0 - exp(-3.0 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	e["state_t"] = float(e.state_t) - delta
	if float(e.state_t) <= 0.0 and dist < 340.0:
		e["state_t"] = 2.6
		_spawn_projectile(e.pos, Vector2.ZERO, scaled_damage(tier) * 0.85, 0.75, 160.0, "ring", Palette.FOAM)
	if dist < 40.0 and float(e.cd) <= 0.0:
		e["cd"] = 1.05
		_damage_sub(scaled_damage(tier) * 1.15)
	return true


func _step_barracuda(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 5.0
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)

	var slot := int(e.get("pack_slot", 0))
	var psize := maxi(1, int(e.get("pack_size", 5)))
	var active_turn := (int(floor(Depth.time * 1.3)) % psize) == (slot % psize)

	var spd := BARRACUDA_CRUISE
	var want_dir := dir
	if active_turn and dist < 520.0:
		spd = BARRACUDA_DART
		want_dir = dir
	else:
		var orbit_ang := Depth.time * 1.1 + TAU * float(slot) / float(psize)
		var ring_pt := sub.position + Vector2.RIGHT.rotated(orbit_ang) * 245.0
		var to_pt := ring_pt - (e.pos as Vector2)
		want_dir = to_pt.normalized() if to_pt.length_squared() > 4.0 else dir.orthogonal()

	e["heading"] = rotate_toward(float(e.get("heading", 0.0)), want_dir.angle(), 5.5 * delta)
	e["vel"] = (e.vel as Vector2).lerp(Vector2.RIGHT.rotated(float(e["heading"])) * spd, 1.0 - exp(-5.0 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	if dist < 30.0 and float(e.cd) <= 0.0:
		e["cd"] = 0.9
		_damage_sub(scaled_damage(tier))
	return true


func _draw_entity(e: Dictionary) -> void:
	var sid := str(e.get("species", "lorenz_shoal"))
	match sid:
		"lorenz_shoal":
			_draw_lorenz(e)
		"penrose_crab":
			_draw_crab(e)
		"fractal_barracuda":
			_draw_barracuda(e)


func _draw_lorenz(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var dodged := float(e.get("dodge_flash", 0.0)) > 0.0
	var col := Palette.AMBER if float(e.hit) > 0.0 else (Palette.FOAM if dodged else Palette.TEAL)
	# Butterfly strange-attractor twin lobes + schooling chevrons.
	for s: float in [-1.0, 1.0]:
		var lobe_c := pos + Vector2(s * 12.0, 0.0)
		draw_arc(lobe_c, 11.0, 0.0, TAU, 14, Color(col, 0.55), 1.0, true)
	for k in 5:
		var a := float(e.phase) + TAU * float(k) / 5.0
		var fp := pos + Vector2(cos(a) * 18.0, sin(a * 2.0) * 11.0)
		var fwd := Vector2.RIGHT.rotated(a + PI * 0.5)
		var side := fwd.orthogonal()
		draw_polyline(PackedVector2Array([
			fp + fwd * 6.0,
			fp - fwd * 4.0 + side * 3.5,
			fp - fwd * 4.0 - side * 3.5,
			fp + fwd * 6.0,
		]), Color(col, 0.92), 1.15, true)
	_draw_amber_core(pos, 5.0, float(e.hit), float(e.phase) * 0.5)


func _draw_crab(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var ang := float(e.get("heading", 0.0))
	var col := Palette.AMBER if float(e.hit) > 0.0 else Palette.VIOLET.lerp(Palette.FOAM, 0.55)
	# Pentagonal Penrose-tiled carapace.
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 6:
		var a := ang + TAU * float(i % 5) / 5.0
		outer.append(pos + Vector2.RIGHT.rotated(a) * 24.0)
		inner.append(pos + Vector2.RIGHT.rotated(a + PI / 5.0) * 14.0)
	draw_polyline(outer, Color(col, 0.94), 1.65, true)
	draw_polyline(inner, Color(Palette.TEAL, 0.72), 1.1, true)
	for k in 5:
		var a := ang + TAU * float(k) / 5.0
		draw_line(pos + Vector2.RIGHT.rotated(a) * 8.0, pos + Vector2.RIGHT.rotated(a) * 24.0, Color(Palette.TEAL, 0.45), 1.0, true)
	# Twin pincer arms.
	var fwd := Vector2.RIGHT.rotated(ang)
	var side := fwd.orthogonal()
	for s: float in [-1.0, 1.0]:
		var claw := pos + fwd * 22.0 + side * (s * 18.0)
		draw_line(pos + side * (s * 14.0), claw, Color(col, 0.88), 1.4, true)
		draw_arc(claw, 6.0, ang - 0.8, ang + 0.8, 6, Color(Palette.AMBER, 0.78), 1.2, true)
	# Adaptive stack pips.
	var stacks: Dictionary = e.get("adapt_stacks", {})
	var total_s := 0
	for k in stacks:
		total_s += int(stacks[k])
	for p in mini(total_s, 6):
		var pa := -PI * 0.5 + (float(p) - 2.5) * 0.28
		draw_circle(pos + Vector2.RIGHT.rotated(pa) * 30.0, 2.2, Palette.AMBER)
	_draw_amber_core(pos, 6.5, float(e.hit), ang)


func _draw_barracuda(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var ang := float(e.get("heading", 0.0))
	var fwd := Vector2.RIGHT.rotated(ang)
	var side := fwd.orthogonal()
	var col := Palette.AMBER if float(e.hit) > 0.0 else Palette.FOAM.lerp(Palette.TEAL, 0.25)
	# Silver chevron hull + stacked self-similar dorsal fins.
	var body := PackedVector2Array([
		pos + fwd * 22.0,
		pos + fwd * 4.0 + side * 7.0,
		pos - fwd * 18.0 + side * 2.5,
		pos - fwd * 24.0 + side * 8.0,
		pos - fwd * 18.0,
		pos - fwd * 24.0 - side * 8.0,
		pos - fwd * 18.0 - side * 2.5,
		pos + fwd * 4.0 - side * 7.0,
		pos + fwd * 22.0,
	])
	draw_polyline(body, Color(col, 0.94), 1.35, true)
	for f in 2:
		var off := float(f) * 8.0
		draw_polyline(PackedVector2Array([
			pos - fwd * off + side * 5.0,
			pos - fwd * (off + 6.0) + side * 12.0,
			pos - fwd * (off + 8.0) + side * 4.0,
		]), Color(Palette.TEAL, 0.7), 1.0, true)
	_draw_amber_core(pos + fwd * 5.0, 4.6, float(e.hit), ang)
