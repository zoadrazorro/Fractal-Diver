extends Node2D
## Shared base class for Tier I+ vector enemy managers (GDD §2, §16, §20).
## Handles GDD §20 runtime scaling, Depth.flow_at advection, reef-safe spawning,
## shared projectile management, Contract D targeting/damage API, and the
## invariant thin additive vector lines radiating from an always-amber fractal core.

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")

const DESPAWN_DIST := 2650.0
const DEFAULT_HIT_RADIUS := 16.0
const SUB_HIT_RADIUS := 16.0

var sub: Node2D
var lock: Node
var loot_drops: Node2D
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var _ambient_t := 5.0


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	Game.tide_turned.connect(_on_world_reset)
	Depth.sublevel_changed.connect(_on_sublevel_changed)


func _on_world_reset(_tide: int) -> void:
	enemies.clear()
	projectiles.clear()


func _on_sublevel_changed(_t: int, _s: int, _b: RefCounted) -> void:
	enemies.clear()
	projectiles.clear()


# ── Subclass configuration hooks ─────────────────────────────────────────────

func enemy_id() -> String:
	return "enemy"


func base_hp() -> float:
	return 20.0


func base_damage() -> float:
	return 8.0


func min_tier() -> int:
	return 1


func max_local_cap() -> int:
	return 5


func ambient_interval() -> float:
	return 14.0


func spawn_dist_range() -> Vector2:
	return Vector2(780.0, 1180.0)


func flow_factor() -> float:
	return 40.0


func hit_radius() -> float:
	return DEFAULT_HIT_RADIUS


## False for enemies that only appear when something calls them (e.g. drilling noise).
func ambient_spawns() -> bool:
	return true


# ── GDD §20 Runtime Scaling ──────────────────────────────────────────────────

func active_tier() -> int:
	return maxi(1, Depth.current_tier)


func scaled_hp(tier: int = -1) -> float:
	var t := active_tier() if tier < 1 else tier
	return base_hp() * WorldLawsScript.enemy_hp_mult(t)


func scaled_damage(tier: int = -1) -> float:
	var t := active_tier() if tier < 1 else tier
	return base_damage() * WorldLawsScript.enemy_damage_mult(t)


func count_cap(tier: int = -1) -> int:
	var t := active_tier() if tier < 1 else tier
	return mini(max_local_cap(), WorldLawsScript.enemy_count_cap(t))


# ── Contract D Target & Spawn API ────────────────────────────────────────────

func spawn_near(center: Vector2, n: int) -> void:
	var t := active_tier()
	var cap := count_cap(t)
	var dist_range := spawn_dist_range()
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.15
	for i in n:
		if enemies.size() >= cap:
			return
		var pos := _pick_open_spawn(center, dist_range, station_safe_r)
		enemies.append(_make_entity(pos, t))


func nearest(at: Vector2, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_dist
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var d: float = at.distance_to(e.pos)
		if d < bd:
			bd = d
			best = e
	return best


func damage_area(at: Vector2, radius: float, amount: float) -> int:
	var kills := 0
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var eff_r := radius + float(e.get("hit_radius", hit_radius()))
		if at.distance_to(e.pos) <= eff_r:
			e.hp -= amount
			e.hit = 0.16
			_on_damaged(e, amount)
			if e.hp <= 0.0:
				kills += 1
	return kills


func _pick_open_spawn(center: Vector2, dist_range: Vector2, station_safe_r: float) -> Vector2:
	var candidate := center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(dist_range.x, dist_range.y)
	for _attempt in 6:
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		var p := center + dir * randf_range(dist_range.x, dist_range.y)
		candidate = p
		if p.distance_to(Game.station_pos) < station_safe_r:
			continue
		if Depth.density_at(p) < Depth.reef_threshold - 0.02:
			return p
	return candidate


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	return {
		"pos": pos,
		"vel": Vector2.ZERO,
		"hp": scaled_hp(tier),
		"max_hp": scaled_hp(tier),
		"hit_radius": hit_radius(),
		"phase": randf() * TAU,
		"hit": 0.0,
		"cd": randf_range(0.6, 1.6),
		"state": "idle",
		"state_t": 0.0,
	}


func _on_damaged(_e: Dictionary, _amount: float) -> void:
	pass


func _on_killed(_e: Dictionary) -> void:
	pass


func _record_kill_and_loot(e: Dictionary, tier: int) -> void:
	var eid := enemy_id()
	AgentSystemScript.record_event("kill_hostile", 1)
	if eid == "cantor_jelly" and not bool(e.get("is_fragment", false)):
		AgentSystemScript.record_event("kill_jelly", 1)
	elif eid == "apollonian_grouper" and str(e.get("kind", "")) != "circle_fish":
		AgentSystemScript.record_event("kill_grouper", 1)
	if loot_drops == null or not is_instance_valid(loot_drops):
		return
	if eid == "apollonian_grouper" and str(e.get("kind", "")) != "circle_fish":
		loot_drops.call("spawn_qbits", e.pos, 26 + tier * 10)
		loot_drops.call("spawn_crystal", e.pos, tier, 1)
		loot_drops.call("spawn_module", e.pos, tier, "uncommon", false)
		return
	if LootDrops.roll(0.55):
		loot_drops.call("spawn_qbits", e.pos, randi_range(5, 12) * tier)
	if LootDrops.roll(0.22):
		loot_drops.call("spawn_module", e.pos, tier, "", false)


# ── Main Simulation Loop ─────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if not sub or Game.docked or bool(Game.get("descent_active")):
		return

	var tier := active_tier()
	if tier >= min_tier() and ambient_spawns():
		_ambient_t = minf(_ambient_t, ambient_interval()) - delta
		if _ambient_t <= 0.0:
			_ambient_t = ambient_interval()
			var cap := count_cap(tier)
			if enemies.size() < cap:
				spawn_near(sub.position, 1)

	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if float(e.get("hp", 0.0)) <= 0.0:
			_on_killed(e)
			Game.note("krill_killed")
			_record_kill_and_loot(e, tier)
			Audio.play_sfx("krill_pop", 0.08, -3.0)
			enemies.remove_at(i)
			continue
		e.hit = maxf(0.0, float(e.get("hit", 0.0)) - delta)
		if sub.position.distance_to(e.pos) > DESPAWN_DIST:
			enemies.remove_at(i)
			continue
		if not _step_entity(e, delta, tier):
			enemies.remove_at(i)

	_step_projectiles(delta)
	queue_redraw()


func _step_entity(_e: Dictionary, _delta: float, _tier: int) -> bool:
	return true


func _step_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		p.life = float(p.life) - delta
		if p.life <= 0.0:
			projectiles.remove_at(i)
			continue
		if p.get("kind", "bolt") == "ring":
			var max_r: float = float(p.get("max_radius", 110.0))
			var progress := 1.0 - float(p.life) / maxf(float(p.max_life), 0.01)
			var r := lerpf(float(p.get("min_radius", 20.0)), max_r, progress)
			p.radius = r
			p.pos = p.pos + Depth.flow_at(p.pos) * 32.0 * delta
			var dist := sub.position.distance_to(p.pos)
			if not bool(p.get("hit_done", false)) and absf(dist - r) <= float(p.get("thickness", 12.0)) + SUB_HIT_RADIUS * 0.5:
				p.hit_done = true
				_damage_sub(float(p.dmg))
		else:
			p.pos = p.pos + (p.vel as Vector2) * delta + Depth.flow_at(p.pos) * 16.0 * delta
			if sub.position.distance_to(p.pos) <= float(p.get("radius", 8.0)) + SUB_HIT_RADIUS:
				_damage_sub(float(p.dmg))
				projectiles.remove_at(i)
				continue
			if Depth.density_at(p.pos) >= Depth.reef_threshold + 0.03:
				projectiles.remove_at(i)


## Apply flow advection and gently deflect away from dense reef interiors.
func _advect_move(pos: Vector2, vel: Vector2, delta: float, avoid_reef: bool = true) -> Vector2:
	var flow := Depth.flow_at(pos) * flow_factor()
	var next := pos + (vel + flow) * delta
	if not avoid_reef:
		return next
	if Depth.density_at(next) < Depth.reef_threshold:
		return next
	# Slide along reef tangent using central-difference gradient.
	var eps := 14.0
	var gx := Depth.density_at(pos + Vector2(eps, 0.0)) - Depth.density_at(pos - Vector2(eps, 0.0))
	var gy := Depth.density_at(pos + Vector2(0.0, eps)) - Depth.density_at(pos - Vector2(0.0, eps))
	var normal := Vector2(gx, gy)
	if normal.length_squared() > 1e-6:
		normal = normal.normalized()
		var pushed := pos - normal * 42.0 * delta
		if Depth.density_at(pushed) < Depth.density_at(pos):
			return pushed
	return pos + flow * 0.25 * delta


func _damage_sub(amount: float, sfx: String = "krill_bite") -> void:
	if not sub or Game.docked:
		return
	sub.call("take_damage", amount, enemy_id())
	Audio.play_sfx(sfx, 0.06, -1.5)


func _spawn_projectile(pos: Vector2, vel: Vector2, dmg: float, life: float, radius: float, kind: String, col: Color) -> void:
	projectiles.append({
		"pos": pos,
		"vel": vel,
		"dmg": dmg,
		"life": life,
		"max_life": life,
		"radius": radius,
		"kind": kind,
		"rot": vel.angle() if vel.length_squared() > 1e-4 else 0.0,
		"col": col,
	})


# ── Strict Palette & Amber Fractal Core Drawing ──────────────────────────────

func _draw() -> void:
	for p in projectiles:
		_draw_projectile(p)
	for e in enemies:
		_draw_entity(e)


func _draw_entity(_e: Dictionary) -> void:
	pass


func _draw_projectile(p: Dictionary) -> void:
	var alpha := clampf(float(p.life) / maxf(float(p.max_life), 0.01), 0.0, 1.0)
	var col := Color(p.col as Color, 0.9 * alpha)
	var pos: Vector2 = p.pos
	var rot: float = float(p.get("rot", 0.0))
	var r: float = float(p.get("radius", 8.0))
	match p.get("kind", "bolt"):
		"chevron":
			var fwd := Vector2.RIGHT.rotated(rot)
			var side := fwd.orthogonal()
			draw_polyline(PackedVector2Array([
				pos - fwd * r * 0.9 + side * r * 0.75,
				pos + fwd * r * 1.1,
				pos - fwd * r * 0.9 - side * r * 0.75,
			]), col, 1.5, true)
			draw_circle(pos, 1.8, Color(Palette.AMBER, 0.85 * alpha))
		"pulse_sq":
			var pts := PackedVector2Array()
			for j in 5:
				pts.append(pos + Vector2.RIGHT.rotated(rot + TAU * float(j % 4) / 4.0 + PI * 0.25) * r)
			draw_polyline(pts, col, 1.4, true)
			draw_circle(pos, 2.0, Color(Palette.AMBER, 0.85 * alpha))
		"ring":
			var segs := 8
			for s in segs:
				var a0 := rot + TAU * float(s) / float(segs)
				var a1 := a0 + TAU / float(segs) * 0.62
				draw_arc(pos, r, a0, a1, 5, col, 1.6, true)
		_:
			draw_circle(pos, r * 0.4, col)


## Always-amber fractal core: thin recursive star & inner core disc in Palette.AMBER.
func _draw_amber_core(center: Vector2, radius: float, hit_t: float, spin: float = 0.0, pulse_speed: float = 4.5) -> void:
	var pulse := 1.0 + 0.14 * sin(Depth.time * pulse_speed + spin)
	var r := radius * pulse * (1.18 if hit_t > 0.0 else 1.0)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 7:
		var a := spin + TAU * float(i % 6) / 6.0
		var b := a + TAU / 12.0
		outer.append(center + Vector2.RIGHT.rotated(a) * r)
		if i < 6:
			outer.append(center + Vector2.RIGHT.rotated(b) * (r * 0.48))
		inner.append(center + Vector2.RIGHT.rotated(-spin * 1.5 + TAU * float(i % 3) / 3.0) * (r * 0.65))
	draw_polyline(outer, Color(Palette.AMBER, 0.92), 1.15, true)
	draw_polyline(PackedVector2Array([inner[0], inner[1], inner[2], inner[0]]), Color(Palette.AMBER, 0.85), 1.1, true)
	draw_circle(center, maxf(2.0, radius * 0.34), Color(Palette.AMBER, 0.98))
