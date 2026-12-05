extends "res://scripts/creatures/enemy_base.gd"
## Apollonian Grouper (Bestiary #14 — Tier I Shallows Miniboss & Tier II+ scaled):
## Built from nested Apollonian Soddy circle packings around an amber core.
## Periodically spawns smaller circle-fish from interstitial gaps; destroying
## circle-fish shrinks the Grouper and weakens its hull.

const GROUPER_SPEED := 125.0
const CIRCLE_FISH_SPEED := 230.0
const SPAWN_INTERVAL := 6.2
const BOLT_CD := 2.4
const BOLT_SPEED := 360.0
const MAX_CIRCLE_FISH := 6

var _spawn_uid := 1


func enemy_id() -> String:
	return "apollonian_grouper"


func base_hp() -> float:
	return 95.0


func base_damage() -> float:
	return 14.0


func min_tier() -> int:
	return 1


func max_local_cap() -> int:
	# 1 active miniboss + up to 6 circle_fish minions
	return 1 + MAX_CIRCLE_FISH


func ambient_interval() -> float:
	return 36.0


func spawn_dist_range() -> Vector2:
	return Vector2(920.0, 1420.0)


func hit_radius() -> float:
	return 44.0


func spawn_near(center: Vector2, n: int) -> void:
	# Allow 1 main Grouper miniboss at a time via normal spawn_near calls.
	var has_boss := false
	for e in enemies:
		if str(e.get("kind", "grouper")) == "grouper" and float(e.get("hp", 0.0)) > 0.0:
			has_boss = true
			break
	if has_boss:
		return
	var t := active_tier()
	var dist_range := spawn_dist_range()
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.35
	for _i in mini(1, n):
		var pos := _pick_open_spawn(center, dist_range, station_safe_r)
		enemies.append(_make_entity(pos, t))


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	e["kind"] = "grouper"
	e["gid"] = _spawn_uid
	_spawn_uid += 1
	e["size_scale"] = 1.0
	e["spawn_cd"] = 2.6
	e["heading"] = (sub.position - pos).angle() if sub else randf() * TAU
	return e


func _spawn_circle_fish(parent: Dictionary, tier: int) -> void:
	var fish_count := 0
	for e in enemies:
		if str(e.get("kind", "")) == "circle_fish":
			fish_count += 1
	if fish_count >= MAX_CIRCLE_FISH:
		return
	var ang := randf() * TAU
	var r := 56.0 * float(parent.get("size_scale", 1.0))
	var fpos: Vector2 = (parent.pos as Vector2) + Vector2.RIGHT.rotated(ang) * r
	var hp := 12.0 * WorldLawsScript.enemy_hp_mult(tier)
	enemies.append({
		"kind": "circle_fish",
		"parent_gid": int(parent.get("gid", 0)),
		"pos": fpos,
		"vel": Vector2.RIGHT.rotated(ang) * 140.0,
		"hp": hp,
		"max_hp": hp,
		"hit_radius": 15.0,
		"phase": randf() * TAU,
		"hit": 0.0,
		"cd": 0.8,
		"heading": ang,
	})


func _on_killed(e: Dictionary) -> void:
	if str(e.get("kind", "")) == "circle_fish":
		var pgid := int(e.get("parent_gid", 0))
		for other in enemies:
			if str(other.get("kind", "")) == "grouper" and int(other.get("gid", -1)) == pgid and float(other.get("hp", 0.0)) > 0.0:
				other.hp = float(other.hp) - 12.0
				other.hit = 0.25
				other["size_scale"] = maxf(0.64, float(other.get("size_scale", 1.0)) - 0.06)
				other["hit_radius"] = 44.0 * float(other["size_scale"])


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	e.phase = float(e.phase) + delta * 1.4
	if str(e.get("kind", "grouper")) == "circle_fish":
		return _step_circle_fish(e, delta, tier)

	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var desired_ang := to_sub.angle() if dist > 1.0 else float(e.heading)
	e.heading = lerp_angle(float(e.heading), desired_ang, 2.2 * delta)
	var dir := Vector2.RIGHT.rotated(float(e.heading))
	var want_spd := GROUPER_SPEED if dist > 230.0 else GROUPER_SPEED * 0.45
	e.vel = (e.vel as Vector2).lerp(dir * want_spd, 1.0 - exp(-2.5 * delta))
	e.pos = _advect_move(e.pos, e.vel, delta, true)

	e.spawn_cd = float(e.get("spawn_cd", 2.0)) - delta
	if float(e.spawn_cd) <= 0.0 and dist < 1100.0:
		e.spawn_cd = SPAWN_INTERVAL
		_spawn_circle_fish(e, tier)

	e.cd = float(e.cd) - delta
	if float(e.cd) <= 0.0 and dist < 680.0:
		e.cd = BOLT_CD
		var aim := to_sub.normalized()
		for off in [-0.22, 0.0, 0.22]:
			_spawn_projectile(
				e.pos + aim * 44.0,
				aim.rotated(off) * BOLT_SPEED,
				scaled_damage(tier) * 0.65,
				2.3,
				9.0,
				"chevron",
				Palette.TEAL
			)

	var sc := float(e.get("size_scale", 1.0))
	if dist < 44.0 * sc + SUB_HIT_RADIUS and float(e.get("state_t", 0.0)) <= 0.0:
		e.state_t = 1.0
		_damage_sub(scaled_damage(tier))
	else:
		e.state_t = maxf(0.0, float(e.get("state_t", 0.0)) - delta)
	return true


func _step_circle_fish(e: Dictionary, delta: float, tier: int) -> bool:
	var to_sub := sub.position - (e.pos as Vector2)
	var dist := to_sub.length()
	var dir := to_sub.normalized() if dist > 1.0 else Vector2.RIGHT
	var weave := dir.orthogonal() * sin(float(e.phase) * 2.2) * 0.45
	e.heading = (dir + weave).angle()
	e.vel = (e.vel as Vector2).lerp((dir + weave).normalized() * CIRCLE_FISH_SPEED, 1.0 - exp(-4.0 * delta))
	e.pos = _advect_move(e.pos, e.vel, delta, true)
	e.cd = maxf(0.0, float(e.cd) - delta)
	if dist < 22.0 and float(e.cd) <= 0.0:
		e.cd = 0.9
		_damage_sub(scaled_damage(tier) * 0.35)
	return true


func _draw_entity(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var hit_t: float = float(e.hit)
	var col := Palette.AMBER if hit_t > 0.0 else Palette.FOAM
	if str(e.get("kind", "grouper")) == "circle_fish":
		var r := 13.0
		draw_arc(pos, r, 0.0, TAU, 20, col, 1.3, true)
		for k in 3:
			var a := float(e.phase) + TAU * float(k) / 3.0
			draw_arc(pos + Vector2.RIGHT.rotated(a) * (r * 0.48), r * 0.42, 0.0, TAU, 14, Color(Palette.TEAL, 0.8), 1.0, true)
		_draw_amber_core(pos, 4.5, hit_t, float(e.phase) * 2.0, 5.5)
		return

	# Apollonian Circle Packing Miniboss silhouette.
	var sc := float(e.get("size_scale", 1.0))
	var R := 46.0 * sc
	var ang := float(e.get("heading", 0.0))
	draw_arc(pos, R, 0.0, TAU, 48, col, 2.0, true)

	# Fin & tail vector spines aligned with heading.
	var fwd := Vector2.RIGHT.rotated(ang)
	var side := fwd.orthogonal()
	draw_polyline(PackedVector2Array([
		pos - fwd * (R * 0.92),
		pos - fwd * (R * 1.48) + side * (R * 0.46),
		pos - fwd * (R * 1.32),
		pos - fwd * (R * 1.48) - side * (R * 0.46),
		pos - fwd * (R * 0.92),
	]), Color(Palette.TEAL, 0.85), 1.5, true)

	# Three nested tangent major circles + recursive sub-circles inside gaps.
	var inner_r := R * 0.45
	var rim_col := Palette.AMBER if hit_t > 0.0 else Palette.TEAL
	for i in 3:
		var ca := ang + TAU * float(i) / 3.0 + sin(float(e.phase) * 0.5) * 0.08
		var cc := pos + Vector2.RIGHT.rotated(ca) * (R - inner_r)
		draw_arc(cc, inner_r, 0.0, TAU, 28, Color(rim_col, 0.85), 1.4, true)
		# Depth-2 Apollonian pack inside each circle
		var sub_r := inner_r * 0.42
		for j in 3:
			var sa := ca + TAU * float(j) / 3.0 - float(e.phase) * 0.4
			draw_arc(cc + Vector2.RIGHT.rotated(sa) * (inner_r - sub_r), sub_r, 0.0, TAU, 16, Color(Palette.VIOLET.lightened(0.35), 0.72), 1.0, true)

	# Heart core inside central Soddy circle.
	_draw_amber_core(pos, 11.5 * sc, hit_t, float(e.phase), 4.0)

	# Compact Miniboss HP label.
	var hp_frac := clampf(float(e.hp) / maxf(1.0, float(e.max_hp)), 0.0, 1.0)
	var font := Palette.mono_font
	draw_string(font, pos + Vector2(-62.0, -R - 14.0), "APOLLONIAN GROUPER", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.AMBER)
	draw_line(pos + Vector2(-40.0, -R - 7.0), pos + Vector2(40.0, -R - 7.0), Color(Palette.NAVY_DEEP, 0.9), 4.0)
	draw_line(pos + Vector2(-40.0, -R - 7.0), pos + Vector2(-40.0 + 80.0 * hp_frac, -R - 7.0), Palette.AMBER, 2.5)
