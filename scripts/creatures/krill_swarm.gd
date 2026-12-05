extends Node2D
## Koch Krill (Bestiary #1): snowflake-outline swarmers. Harmless alone,
## dangerous in numbers. Drilling makes noise, and noise draws krill: a lock
## runs undisturbed by new arrivals, then the swarm it called comes in after it.

const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")

const MAX_KRILL := 28
const SPEED := 315.0
const HP := 8.0
const BITE := 7.0
const BITE_CD := 0.85
const BITE_DIST := 30.0
const BITE_REACH := 38.0
const AGGRO_GLINT_DIST := 78.0
const BITE_WINDUP := 0.14
const SPAWN_DIST := 1150.0
const AMBIENT_EVERY := 14.0
const CARGO_AMBIENT_EVERY := 9.0
const CARGO_ORE_THRESHOLD := 20
# Krill are a nuisance, not an income (M2 playtest: killing out-earned mining).
const DROP_CHANCE := 0.05         # before LootDrops.DROP_RATE (0.4): 2% in play
const DROP_MIN := 2
const DROP_MAX := 3
const AMBIENT_PACK := 2
const AMBIENT_CAP := 4
const CARGO_AMBIENT_CAP := 6
# Post-lock swarm (M2 playtest: krill overwhelmed the sub *during* locks).
# Nothing new spawns while a lock runs; when it ends, the noise it made calls
# one swarm: SWARM_BASE + 1 per SWARM_NOISE_PER_KRILL s of drilling, capped.
# Shorter locks (Drill Mk II) call smaller swarms.
const SWARM_MIN_NOISE_S := 1.0     # a lock stopped before this is too quiet to hear
const SWARM_BASE := 2
const SWARM_NOISE_PER_KRILL := 3.0
const SWARM_MAX := 5
const SWARM_DELAY_S := 1.0         # spawned this long after the lock ends, ~64 m out

var sub: Node2D
var lock: Control
var loot_drops: Node2D
var krill: Array[Dictionary] = []
var _ambient_t := 6.0
var _swarm_pending := 0            # krill owed by the last lock's noise
var _swarm_t := 0.0


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	Game.tide_turned.connect(func(_t: int) -> void:
		krill.clear()
		_swarm_pending = 0)


## Krill a lock of `noise_s` seconds calls once it ends (0 if too short).
static func swarm_size(noise_s: float) -> int:
	if noise_s < SWARM_MIN_NOISE_S:
		return 0
	return mini(SWARM_MAX, SWARM_BASE + int(floor(noise_s / SWARM_NOISE_PER_KRILL)))


func _on_lock_ended(_result: String) -> void:
	if Game.docked:
		return
	var n := swarm_size(float(lock.get("noise_s")))
	if n > 0:
		_swarm_pending = n
		_swarm_t = SWARM_DELAY_S


func spawn_near(center: Vector2, n: int) -> void:
	for i in n:
		if krill.size() >= MAX_KRILL:
			return
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		krill.append({
			"pos": center + dir * randf_range(SPAWN_DIST, SPAWN_DIST + 200.0),
			"vel": Vector2.ZERO, "hp": HP, "bite": 0.0, "windup": 0.0,
			"phase": randf() * TAU, "spin": randf_range(-3.0, 3.0), "hit": 0.0, "stun_t": 0.0,
		})


## Stun krill within radius of a point for `duration` seconds; returns count stunned.
func stun_area(at: Vector2, radius: float, duration: float) -> int:
	if duration <= 0.0:
		return 0
	var count := 0
	for k in krill:
		if float(k.hp) > 0.0 and at.distance_to(k.pos) <= radius:
			k["stun_t"] = maxf(float(k.get("stun_t", 0.0)), duration)
			k.windup = 0.0
			k.hit = maxf(float(k.hit), 0.14)
			count += 1
	return count


## Damage krill within radius of a point; returns kills.
func damage_area(at: Vector2, radius: float, amount: float) -> int:
	var kills := 0
	for k in krill:
		if k.hp > 0.0 and at.distance_to(k.pos) <= radius:
			k.hp -= amount
			k.hit = 0.15
			if k.hp <= 0.0:
				kills += 1
	return kills


func nearest(at: Vector2, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_dist
	for k in krill:
		if k.hp <= 0.0:
			continue
		var d: float = at.distance_to(k.pos)
		if d < bd:
			bd = d
			best = k
	return best


func _process(delta: float) -> void:
	if not sub or Game.docked or bool(Game.get("descent_active")):
		return
	# Ambient trickle (faster and slightly larger cap when hauling ore home).
	var heavy_cargo := Game.cargo_ore >= CARGO_ORE_THRESHOLD
	var ambient_every := CARGO_AMBIENT_EVERY if heavy_cargo else AMBIENT_EVERY
	var ambient_cap := CARGO_AMBIENT_CAP if heavy_cargo else AMBIENT_CAP
	if lock and not lock.is_connected("lock_ended", _on_lock_ended):
		lock.connect("lock_ended", _on_lock_ended)   # main wires `lock` after _ready
	var locking: bool = lock != null and bool(lock.get("active"))
	if not locking:   # the ambient trickle holds off while a lock runs
		_ambient_t = minf(_ambient_t, ambient_every) - delta
		if _ambient_t <= 0.0:
			_ambient_t = ambient_every
			if krill.size() < ambient_cap:
				spawn_near(sub.position, mini(AMBIENT_PACK, ambient_cap - krill.size()))
	# The swarm the last lock's noise called, after the lock ends.
	if _swarm_pending > 0 and not locking:
		_swarm_t -= delta
		if _swarm_t <= 0.0:
			spawn_near(sub.position, _swarm_pending)
			_swarm_pending = 0

	for i in range(krill.size() - 1, -1, -1):
		var k := krill[i]
		if k.hp <= 0.0:
			Game.note("krill_killed")
			Game.add_xp(8 * maxi(1, Depth.current_tier), "kill_krill")
			AgentSystemScript.record_event("kill_hostile", 1)
			if loot_drops != null and is_instance_valid(loot_drops) and LootDrops.roll(DROP_CHANCE):
				loot_drops.call("spawn_qbits", k.pos, randi_range(DROP_MIN, DROP_MAX) * maxi(1, Depth.current_tier))
			Audio.play_sfx("krill_pop", 0.08, -3.0)
			krill.remove_at(i)
			continue
		k.bite = maxf(0.0, k.bite - delta)
		k.hit = maxf(0.0, k.hit - delta)
		var stun_t := float(k.get("stun_t", 0.0))
		if stun_t > 0.0:
			k["stun_t"] = maxf(0.0, stun_t - delta)
			k.windup = 0.0
			k.vel = (k.vel as Vector2).lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
			k.pos += k.vel * delta + Depth.flow_at(k.pos) * 40.0 * delta
			continue
		k.phase += delta * k.spin
		var to: Vector2 = sub.position - k.pos
		var dist := to.length()
		if dist > 2600.0:
			krill.remove_at(i)
			continue
		var dir := to / maxf(dist, 0.001)
		var wobble := dir.orthogonal() * sin(Depth.time * 4.0 + k.phase) * 0.6
		var desired := (dir + wobble).normalized() * SPEED
		if k.windup > 0.0:
			desired = dir * SPEED * 1.15
		elif k.bite > 0.0:
			desired = -dir * SPEED * 0.6   # back off after a bite
		k.vel = (k.vel as Vector2).lerp(desired, 1.0 - exp(-3.5 * delta))
		k.pos += k.vel * delta + Depth.flow_at(k.pos) * 40.0 * delta

		if k.windup > 0.0:
			k.windup = maxf(0.0, k.windup - delta)
			if k.windup <= 0.0 and dist < BITE_REACH and k.bite <= 0.0:
				k.bite = BITE_CD
				sub.call("take_damage", BITE, "koch_krill")
				Audio.play_sfx("krill_bite", 0.06, -1.0)
		elif dist < BITE_DIST and k.bite <= 0.0:
			k.windup = BITE_WINDUP
	queue_redraw()


func _koch(center: Vector2, r: float, rot: float) -> PackedVector2Array:
	# Koch snowflake, one iteration: a 12-point star.
	var pts := PackedVector2Array()
	var tri: Array[Vector2] = []
	for j in 3:
		tri.append(center + Vector2.RIGHT.rotated(rot + TAU * j / 3.0 - PI / 2.0) * r)
	for j in 3:
		var a: Vector2 = tri[j]
		var b: Vector2 = tri[(j + 1) % 3]
		var p1 := a.lerp(b, 1.0 / 3.0)
		var p2 := a.lerp(b, 2.0 / 3.0)
		var peak := p1 + (p2 - p1).rotated(-PI / 3.0)
		pts.append_array(PackedVector2Array([a, p1, peak, p2]))
	pts.append(tri[0])
	return pts


func _draw() -> void:
	var base_col := Palette.FOAM.lerp(Palette.TEAL, 0.5)
	for k in krill:
		var col := base_col
		if k.hit > 0.0 or k.windup > 0.0:
			col = Palette.AMBER
		elif sub and k.bite <= 0.0 and sub.position.distance_to(k.pos) < AGGRO_GLINT_DIST:
			col = base_col.lerp(Palette.AMBER, 0.45)
		draw_polyline(_koch(k.pos, 11.0, k.phase), Color(col, 0.9), 1.4, true)
		if k.windup > 0.0:
			draw_line(k.pos + Vector2(-4.8, 0.0), k.pos + Vector2(4.8, 0.0), Color(Palette.AMBER, 0.95), 1.3, true)
			draw_line(k.pos + Vector2(0.0, -4.8), k.pos + Vector2(0.0, 4.8), Color(Palette.AMBER, 0.95), 1.3, true)
		draw_circle(k.pos, 2.2, Color(Palette.AMBER, 0.9))
		if float(k.get("stun_t", 0.0)) > 0.0:
			draw_arc(k.pos, 14.0, Depth.time * 4.0, Depth.time * 4.0 + PI, 6, Color(Palette.FOAM, 0.8), 1.2, true)
