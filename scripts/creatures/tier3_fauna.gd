extends "res://scripts/creatures/enemy_base.gd"
## Tier III Bestiary Fauna Manager (GDD §16.1–16.2):
## Cycles #7 Dragon-Curve Squid, #8 Menger Urchin, #9 Julia Anglerfish, #10 Mindvirus Lamprey.

const SPECIES: Array[String] = [
	"dragon_curve_squid",
	"menger_urchin",
	"julia_anglerfish",
	"mindvirus_lamprey",
]

const SQUID_SPEED := 205.0
const INK_CLOUD_R := 88.0
const INK_CLOUD_LIFE := 5.2
const URCHIN_SPINE_SPEED := 310.0
const ANGLER_TRIGGER_R := 275.0
const ANGLER_LUNGE_SPEED := 525.0
const LAMPREY_SPEED := 305.0
const LAMPREY_SHAKE_SPEED := 600.0

var ink_clouds: Array[Dictionary] = []
var _cycle_idx := 0


func enemy_id() -> String:
	return "tier3_fauna"


func enemy_id_for_entity(e: Dictionary) -> String:
	return str(e.get("species", "dragon_curve_squid"))


func base_hp() -> float:
	return 42.0


func base_damage() -> float:
	return 15.0


func min_tier() -> int:
	return 3


func max_local_cap() -> int:
	return 8


func ambient_interval() -> float:
	return 14.0


func hit_radius() -> float:
	return 20.0


func _on_world_reset(tide: int) -> void:
	super._on_world_reset(tide)
	ink_clouds.clear()


func _on_sublevel_changed(t: int, s: int, b: RefCounted) -> void:
	super._on_sublevel_changed(t, s, b)
	ink_clouds.clear()


func spawn_species(species_id: String, pos: Vector2, tier: int = -1) -> Dictionary:
	var t := active_tier() if tier < 1 else tier
	var sid := species_id if species_id in SPECIES else SPECIES[0]
	var e := _make_entity_for_species(pos, t, sid)
	enemies.append(e)
	return e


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
		"dragon_curve_squid":
			e["hp"] = 44.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 20.0
			e["state"] = "stalk"
			e["ink_cd"] = randf_range(1.5, 2.8)
			e["fold_t"] = 0.0
		"menger_urchin":
			e["hp"] = 56.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 24.0
			e["state"] = "turret"
			e["rot"] = randf() * TAU
			e["spin"] = 0.65 if randf() < 0.5 else -0.65
			e["state_t"] = randf_range(1.1, 2.0)
			e["hole_parity"] = 0
		"julia_anglerfish":
			e["hp"] = 38.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 19.0
			e["state"] = "lurk"
			e["stealthed"] = true
			e["real_crystal"] = randf() < 0.22
			e["lunge_dir"] = Vector2.RIGHT.rotated(float(e["heading"]))
			e["bit_this_lunge"] = false
		"mindvirus_lamprey":
			e["hp"] = 32.0 * hp_mult
			e["max_hp"] = e["hp"]
			e["hit_radius"] = 16.0
			e["state"] = "hunt"
			e["mindvirus"] = true
			e["latched"] = false
			e["latch_t"] = 0.0
			e["shake_t"] = 0.0
			e["flicker_t"] = 0.0
			var tail: Array[Vector2] = []
			var back := -Vector2.RIGHT.rotated(float(e["heading"]))
			for j in 6:
				tail.append(pos + back * float(j * 11))
			e["segments"] = tail
	return e


func _effective_damage(e: Dictionary, amount: float, dmg_type: String, hit_pos: Vector2) -> float:
	var eff := super._effective_damage(e, amount, dmg_type, hit_pos)
	var sid := str(e.get("species", ""))
	match sid:
		"dragon_curve_squid":
			if dmg_type == "kinetic":
				eff *= 1.45
			elif dmg_type == "resonance":
				eff *= 0.60
			# Dragon-curve frontal tentacle fold blocks shots directly from front unless flanked or AoE.
			var to_hit := hit_pos - (e.pos as Vector2)
			if dmg_type != "aoe" and to_hit.length_squared() > 9.0:
				var fwd := Vector2.RIGHT.rotated(float(e.get("heading", 0.0)))
				if fwd.dot(to_hit.normalized()) > 0.52 and bool(e.get("folded", true)):
					eff *= 0.35
		"menger_urchin":
			if dmg_type == "resonance":
				eff *= 1.85
			elif dmg_type == "kinetic":
				eff *= 0.50
			elif dmg_type == "thermal":
				eff *= 0.55
		"julia_anglerfish":
			if dmg_type == "kinetic":
				eff *= 1.45
			elif dmg_type == "ionic":
				eff *= 0.65
		"mindvirus_lamprey":
			if dmg_type == "thermal":
				eff *= 1.50
			elif dmg_type == "ionic":
				eff *= 0.75
	return eff


func stun_area(at: Vector2, radius: float, duration: float) -> int:
	var count := super.stun_area(at, radius, duration)
	for e in enemies:
		if str(e.get("species", "")) == "mindvirus_lamprey" and bool(e.get("latched", false)):
			if at.distance_to(e.pos) <= radius + float(e.get("hit_radius", 16.0)):
				e["latched"] = false
				e["latch_t"] = 0.0
				e["state"] = "recover"
				e["state_t"] = 0.9
	return count


func _on_damaged(e: Dictionary, _amount: float) -> void:
	var sid := str(e.get("species", ""))
	if sid == "julia_anglerfish" and str(e.get("state", "")) == "lurk" and sub:
		e["stealthed"] = false
		e["state"] = "telegraph"
		e["state_t"] = 0.28
		e["heading"] = (sub.position - (e.pos as Vector2)).angle()
	elif sid == "mindvirus_lamprey" and bool(e.get("latched", false)):
		e["latched"] = false
		e["latch_t"] = 0.0
		e["state"] = "recover"
		e["state_t"] = 0.6


func _on_killed(e: Dictionary) -> void:
	var sid := str(e.get("species", ""))
	if sid == "julia_anglerfish" and bool(e.get("real_crystal", false)):
		if loot_drops != null and is_instance_valid(loot_drops):
			loot_drops.call("spawn_crystal", e.pos, active_tier(), 1)


func _process(delta: float) -> void:
	super._process(delta)
	if not sub or Game.docked or bool(Game.get("descent_active")):
		return
	_step_ink_clouds(delta)


func _step_ink_clouds(delta: float) -> void:
	for i in range(ink_clouds.size() - 1, -1, -1):
		var cl := ink_clouds[i]
		cl["life"] = float(cl["life"]) - delta
		if float(cl["life"]) <= 0.0:
			ink_clouds.remove_at(i)
			continue
		cl["pos"] = (cl["pos"] as Vector2) + Depth.flow_at(cl["pos"] as Vector2) * 18.0 * delta
		cl["tick"] = float(cl.get("tick", 0.0)) - delta
		if sub.position.distance_to(cl["pos"] as Vector2) <= float(cl["radius"]) and float(cl["tick"]) <= 0.0:
			cl["tick"] = 0.45
			var is_mv := bool(cl.get("mindvirus", false))
			_damage_sub_resolved(float(cl["dmg"]) * 0.45, "krill_bite", is_mv, "dragon_curve_squid")
			if sub.has_method("consume_charge") and float(cl["life"]) > 0.5:
				sub.set_meta("_sonar_ink_blocked_until", Depth.time + 0.5)


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	var sid := str(e.get("species", "dragon_curve_squid"))
	match sid:
		"dragon_curve_squid":
			return _step_squid(e, delta, tier)
		"menger_urchin":
			return _step_urchin(e, delta, tier)
		"julia_anglerfish":
			return _step_angler(e, delta, tier)
		"mindvirus_lamprey":
			return _step_lamprey(e, delta, tier)
	return true


func _step_squid(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 3.2
	e["fold_t"] = float(e.get("fold_t", 0.0)) + delta
	e["folded"] = sin(float(e["fold_t"]) * 1.4) > -0.35
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	e["heading"] = rotate_toward(float(e.get("heading", 0.0)), dir.angle(), 2.8 * delta)

	var desired := Vector2.ZERO
	if dist > 230.0:
		desired = dir * SQUID_SPEED * (0.65 + 0.45 * maxf(0.0, sin(float(e.phase))))
	elif dist < 130.0:
		desired = -dir * SQUID_SPEED * 0.75 + dir.orthogonal() * 90.0
	else:
		desired = dir.orthogonal() * 145.0 * signf(sin(float(e.phase) * 0.35))
	e["vel"] = (e.vel as Vector2).lerp(desired, 1.0 - exp(-3.5 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	e["ink_cd"] = float(e.get("ink_cd", 2.0)) - delta
	if float(e["ink_cd"]) <= 0.0 and dist < 440.0:
		e["ink_cd"] = 3.4
		ink_clouds.append({
			"pos": (e.pos as Vector2) + dir * 28.0,
			"radius": INK_CLOUD_R,
			"life": INK_CLOUD_LIFE,
			"max_life": INK_CLOUD_LIFE,
			"dmg": scaled_damage(tier) * 0.55,
			"tick": 0.1,
			"mindvirus": bool(e.get("mindvirus", false)),
		})

	e["cd"] = maxf(0.0, float(e.cd) - delta)
	if dist < 34.0 and float(e.cd) <= 0.0:
		e["cd"] = 0.9
		_damage_sub(scaled_damage(tier))
	return true


func _step_urchin(e: Dictionary, delta: float, tier: int) -> bool:
	var spin_mult := 1.8 if str(e.state) == "charge" else 1.0
	e["rot"] = float(e.get("rot", 0.0)) + float(e.get("spin", 0.6)) * spin_mult * delta
	e["cd"] = maxf(0.0, float(e.cd) - delta)

	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	# Stationary turret gently advects only slightly.
	e["vel"] = (e.vel as Vector2).lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)

	if dist < 36.0 and float(e.cd) <= 0.0:
		e["cd"] = 0.9
		_damage_sub(scaled_damage(tier))

	e["state_t"] = float(e.state_t) - delta
	if str(e.state) == "turret":
		if float(e.state_t) <= 0.0 and dist <= 780.0:
			e["state"] = "charge"
			e["state_t"] = 0.45
	elif str(e.state) == "charge":
		if float(e.state_t) <= 0.0:
			_fire_menger_spines(e, tier)
			e["hole_parity"] = (int(e.get("hole_parity", 0)) + 1) % 2
			e["state"] = "turret"
			e["state_t"] = 1.85
	return true


func _fire_menger_spines(e: Dictionary, tier: int) -> void:
	var origin: Vector2 = e.pos
	var rot := float(e.get("rot", 0.0))
	var parity := int(e.get("hole_parity", 0))
	var dmg := scaled_damage(tier) * 0.78
	var col := Palette.TEAL.lerp(Palette.AMBER, 0.35)
	# Rotating Menger holes: 4 primary cardinal or 4 diagonal Menger-face openings.
	var offset := (PI * 0.25) if parity == 1 else 0.0
	for k in 4:
		var a := rot + offset + TAU * float(k) / 4.0
		var d := Vector2.RIGHT.rotated(a)
		_spawn_projectile(origin + d * 24.0, d * URCHIN_SPINE_SPEED, dmg, 2.3, 7.0, "chevron", col)


func _step_angler(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 2.5
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)
	var heading := float(e.get("heading", 0.0))

	match str(e.state):
		"lurk":
			e["stealthed"] = dist > ANGLER_TRIGGER_R * 0.95
			heading = rotate_toward(heading, dir.angle(), 1.4 * delta)
			e["vel"] = (e.vel as Vector2).lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
			if dist <= ANGLER_TRIGGER_R:
				e["stealthed"] = false
				e["state"] = "telegraph"
				e["state_t"] = 0.35
		"telegraph":
			e["stealthed"] = false
			heading = rotate_toward(heading, dir.angle(), 6.8 * delta)
			e["vel"] = (e.vel as Vector2).lerp(-dir * 45.0, 1.0 - exp(-6.0 * delta))
			e["state_t"] = float(e.state_t) - delta
			if float(e.state_t) <= 0.0:
				e["state"] = "lunge"
				e["state_t"] = 0.62
				e["lunge_dir"] = Vector2.RIGHT.rotated(heading)
				e["bit_this_lunge"] = false
		"lunge":
			e["vel"] = (e["lunge_dir"] as Vector2) * ANGLER_LUNGE_SPEED
			e["state_t"] = float(e.state_t) - delta
			if not bool(e.get("bit_this_lunge", false)) and dist <= 34.0 and float(e.cd) <= 0.0:
				e["bit_this_lunge"] = true
				e["cd"] = 0.8
				_damage_sub(scaled_damage(tier) * 1.25)
			if float(e.state_t) <= 0.0:
				e["state"] = "recover"
				e["state_t"] = 1.2
		"recover":
			heading = rotate_toward(heading, dir.angle(), 2.2 * delta)
			e["vel"] = (e.vel as Vector2).lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
			e["state_t"] = float(e.state_t) - delta
			if float(e.state_t) <= 0.0:
				e["state"] = "telegraph" if dist <= ANGLER_TRIGGER_R * 0.85 else "lurk"
				e["state_t"] = 0.35

	e["heading"] = heading
	e["pos"] = _advect_move(e.pos, e.vel, delta, true)
	return true


func _step_lamprey(e: Dictionary, delta: float, tier: int) -> bool:
	e["phase"] = float(e.phase) + delta * 6.0
	e["cd"] = maxf(0.0, float(e.cd) - delta)
	e["mindvirus"] = true

	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub / maxf(dist, 0.001)

	if bool(e.get("latched", false)):
		e["latch_t"] = float(e.get("latch_t", 0.0)) - delta
		var orbit := Vector2.RIGHT.rotated(float(e.phase) * 0.9) * 26.0
		e["pos"] = (e.pos as Vector2).lerp(sub.position + orbit, 1.0 - exp(-12.0 * delta))
		e["heading"] = (sub.position - (e.pos as Vector2)).angle()
		if sub.has_method("consume_charge"):
			sub.call("consume_charge", 12.0 * delta)
		if float(e.cd) <= 0.0:
			e["cd"] = 0.55
			_damage_sub(scaled_damage(tier) * 0.48)
		# Shake off via high sub speed (boost) or latch timeout.
		var sub_vel: Vector2 = sub.get("velocity") if sub.get("velocity") is Vector2 else Vector2.ZERO
		if sub_vel.length() >= LAMPREY_SHAKE_SPEED:
			e["shake_t"] = float(e.get("shake_t", 0.0)) + delta
		else:
			e["shake_t"] = maxf(0.0, float(e.get("shake_t", 0.0)) - delta)
		if float(e.get("shake_t", 0.0)) >= 0.35 or float(e["latch_t"]) <= 0.0:
			e["latched"] = false
			e["state"] = "recover"
			e["state_t"] = 0.85
	elif str(e.state) == "recover":
		e["state_t"] = float(e.state_t) - delta
		e["heading"] = (-dir).angle()
		e["vel"] = (-dir) * LAMPREY_SPEED * 0.75
		e["pos"] = _advect_move(e.pos, e.vel, delta, true)
		if float(e.state_t) <= 0.0:
			e["state"] = "hunt"
	else:
		var weave := dir.orthogonal() * sin(float(e.phase)) * 0.45
		var want_dir := (dir + weave).normalized()
		e["heading"] = rotate_toward(float(e.get("heading", 0.0)), want_dir.angle(), 6.0 * delta)
		e["vel"] = (e.vel as Vector2).lerp(Vector2.RIGHT.rotated(float(e["heading"])) * LAMPREY_SPEED, 1.0 - exp(-6.0 * delta))
		e["pos"] = _advect_move(e.pos, e.vel, delta, true)
		if dist <= 32.0:
			e["latched"] = true
			e["latch_t"] = 3.5
			e["shake_t"] = 0.0

	var segs: Array = e.get("segments", [])
	if segs.size() >= 2:
		segs[0] = e.pos
		for j in range(1, segs.size()):
			var prev: Vector2 = segs[j - 1]
			var cur: Vector2 = segs[j]
			var diff := cur - prev
			var d := diff.length()
			segs[j] = prev + (diff / maxf(d, 0.001)) * 11.0 if d > 0.001 else prev - Vector2.RIGHT.rotated(float(e.get("heading", 0.0))) * 11.0
	return true


func _draw() -> void:
	_draw_ink_clouds()
	super._draw()


func _draw_ink_clouds() -> void:
	for cl in ink_clouds:
		var pos: Vector2 = cl["pos"]
		var r: float = float(cl["radius"])
		var alpha := clampf(float(cl["life"]) / maxf(float(cl["max_life"]), 0.01), 0.0, 1.0)
		var col := MINDVIRUS_MAGENTA if bool(cl.get("mindvirus", false)) else Palette.AMBER.lerp(Palette.VIOLET, 0.45)
		draw_circle(pos, r * 0.72, Color(col, 0.14 * alpha))
		for k in 5:
			var a0 := Depth.time * (1.2 + float(k) * 0.3) + float(k) * 1.25
			draw_arc(pos, r * (0.35 + 0.14 * float(k)), a0, a0 + PI * 1.15, 14, Color(col, 0.62 * alpha), 1.3, true)


func _draw_entity(e: Dictionary) -> void:
	var sid := str(e.get("species", "dragon_curve_squid"))
	match sid:
		"dragon_curve_squid":
			_draw_squid(e)
		"menger_urchin":
			_draw_urchin(e)
		"julia_anglerfish":
			_draw_angler(e)
		"mindvirus_lamprey":
			_draw_lamprey(e)


func _draw_squid(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var ang := float(e.get("heading", 0.0))
	var fwd := Vector2.RIGHT.rotated(ang)
	var side := fwd.orthogonal()
	var col := Palette.AMBER if float(e.hit) > 0.0 else Palette.TEAL.lerp(Palette.AMBER, 0.22)
	# Dragon-curve folded mantle chevron.
	var mantle := PackedVector2Array([
		pos - fwd * 22.0,
		pos - fwd * 6.0 + side * 14.0,
		pos + fwd * 8.0 + side * 6.0,
		pos + fwd * 8.0 - side * 6.0,
		pos - fwd * 6.0 - side * 14.0,
		pos - fwd * 22.0,
	])
	draw_polyline(mantle, Color(col, 0.92), 1.4, true)
	# Folding/unfolding dragon-curve tentacles on front side.
	var fold_k := 0.55 if bool(e.get("folded", true)) else 1.15
	for s: float in [-1.0, 1.0]:
		var p1 := pos + fwd * 12.0 + side * (s * 11.0 * fold_k)
		var p2 := pos + fwd * (20.0 + 4.0 * sin(float(e.phase))) + side * (s * 4.0 * fold_k)
		var p3 := pos + fwd * 26.0 + side * (s * 12.0 * fold_k)
		draw_polyline(PackedVector2Array([pos + fwd * 4.0, p1, p2, p3]), Color(Palette.FOAM, 0.85), 1.2, true)
	_draw_amber_core(pos, 5.8, float(e.hit), ang)


func _draw_urchin(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var rot := float(e.get("rot", 0.0))
	var half := 22.0
	var armor_col := Palette.AMBER if float(e.hit) > 0.0 else Palette.VIOLET.lerp(Palette.FOAM, 0.52)
	var trim_col := Palette.AMBER if str(e.state) == "charge" else Palette.TEAL
	var pts := PackedVector2Array()
	for i in 5:
		var a := rot + PI * 0.25 + TAU * float(i % 4) / 4.0
		pts.append(pos + Vector2.RIGHT.rotated(a) * (half * 1.38))
	draw_polyline(pts, Color(armor_col, 0.92), 1.6, true)
	# Rotating Menger spine quills along solid faces, leaving Menger holes visible.
	var parity := int(e.get("hole_parity", 0))
	for k in 8:
		var a := rot + TAU * float(k) / 8.0
		var is_hole := ((k % 2) == parity)
		var d := Vector2.RIGHT.rotated(a)
		if is_hole:
			draw_circle(pos + d * 17.0, 3.0, Color(trim_col, 0.88))
		else:
			draw_line(pos + d * 10.0, pos + d * 32.0, Color(armor_col, 0.85), 1.4, true)
	_draw_amber_core(pos, 6.6, float(e.hit), -rot)


func _draw_angler(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var heading := float(e.get("heading", 0.0))
	var fwd := Vector2.RIGHT.rotated(heading)
	var side := fwd.orthogonal()
	var stealthed := bool(e.get("stealthed", false)) and float(e.hit) <= 0.0
	var alpha := 0.16 if stealthed else 0.92
	var col := Palette.AMBER if (float(e.hit) > 0.0 or str(e.state) == "telegraph") else Palette.TEAL.lerp(Palette.VIOLET, 0.35)
	for s: float in [-1.0, 1.0]:
		var jaw := PackedVector2Array([
			pos - fwd * 8.0 + side * (s * 6.0),
			pos + fwd * 8.0 + side * (s * 14.0),
			pos + fwd * 22.0 + side * (s * 4.0),
		])
		draw_polyline(jaw, Color(col, alpha), 1.35, true)
	# Crystal-mimic Julia lure always glows softly in the dark.
	var lure_pos := pos + fwd * (34.0 if stealthed else 22.0) + side * sin(float(e.phase)) * 6.5
	draw_line(pos, lure_pos, Color(Palette.TEAL, alpha * 0.65), 1.0, true)
	var lure_col := Palette.FOAM if bool(e.get("real_crystal", false)) else Palette.AMBER
	draw_polyline(PackedVector2Array([
		lure_pos + Vector2(0.0, -7.0),
		lure_pos + Vector2(5.0, 0.0),
		lure_pos + Vector2(0.0, 7.0),
		lure_pos + Vector2(-5.0, 0.0),
		lure_pos + Vector2(0.0, -7.0),
	]), Color(lure_col, 0.95), 1.25, true)
	_draw_amber_core(pos, 5.2, float(e.hit), heading)


func _draw_lamprey(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var heading := float(e.get("heading", 0.0))
	var segs: Array = e.get("segments", [])
	var col := Palette.AMBER if float(e.hit) > 0.0 else Palette.FOAM.lerp(MINDVIRUS_MAGENTA, 0.45)
	if segs.size() >= 2:
		var pts := PackedVector2Array()
		for sp in segs:
			pts.append(sp as Vector2)
		draw_polyline(pts, Color(col, 0.85), 1.3, true)
	draw_arc(pos, 11.0, 0.0, TAU, 12, Color(col, 0.92), 1.35, true)
	for i in 6:
		var a := float(e.phase) * 0.7 + TAU * float(i) / 6.0
		draw_line(pos + Vector2.RIGHT.rotated(a) * 11.0, pos + Vector2.RIGHT.rotated(a) * 5.0, Color(col, 0.8), 1.0, true)
	_draw_amber_core(pos, 4.6, float(e.hit), heading)
