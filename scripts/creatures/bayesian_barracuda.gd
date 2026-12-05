extends "res://scripts/creatures/enemy_base.gd"
## Bayesian Barracuda (Tier I post-mining hunter; not #13 Fractal Barracuda).
## Never spawns on its own. A Phase-Lock loud enough (LOCK_NOISE_S of drilling)
## calls one a few seconds after it ends, after the krill swarm, so the trip home
## has a predator on it.
##
## It hunts a *belief*, not the sub. While the sub is within SENSE_R the belief
## is pulled toward the true position and its uncertainty (sigma) shrinks. Out of
## range, the belief dead-reckons along the last seen velocity and sigma grows.
## A sonar ping within its hearing snaps the belief back onto the sub, so pinging
## gives you away. If sigma passes GIVE_UP_SIGMA it loses you and swims off.
## While it is searching, its guess is drawn as a faint violet ring.

const LOCK_NOISE_S := 3.0          # drilling needed to call one
const CALL_DELAY_S := 4.0          # arrives after the krill swarm (1 s)
const SENSE_R := 720.0             # px (~40 m): sees the sub directly
const PING_HEAR_R := 1150.0        # px: hears a sonar ping this close (sonar MAX_RADIUS)
const OBS_GAIN := 4.0              # belief pull toward an observation, per s
const SIGMA_MIN := 30.0
const SIGMA_SHRINK := 3.0          # per s while sensing
const SIGMA_GROW := 85.0           # px per s while blind
const GIVE_UP_SIGMA := 1100.0
const CRUISE := 430.0              # sub max is 560; boost outruns it
const LUNGE := 760.0
const LUNGE_RANGE := 260.0
const TELEGRAPH_S := 0.32
const LUNGE_S := 0.42
const PEEL_S := 0.9
const BITE_R := 50.0            # snout reach at the doubled body size
const LOST_S := 3.5
const DROP_CHANCE := 0.10         # before LootDrops.DROP_RATE (0.4): 4% in play
const DROP_MIN := 3
const DROP_MAX := 5

var _pending := 0
var _pending_t := 0.0
var _last_pings := 0


func enemy_id() -> String:
	return "bayesian_barracuda"


func base_hp() -> float:
	return 36.0                    # ~5 darts, ~4 laser hits


func base_damage() -> float:
	return 20.0                    # per bite, about one bite per 2.3 s


func min_tier() -> int:
	return 1


func max_local_cap() -> int:
	return 2


func ambient_spawns() -> bool:
	return false                   # only drilling noise calls it


func spawn_dist_range() -> Vector2:
	return Vector2(1250.0, 1450.0)


func flow_factor() -> float:
	return 24.0


func hit_radius() -> float:
	return 26.0


## Whether a lock of `noise_s` seconds calls a Barracuda when it ends.
static func calls_hunter(noise_s: float) -> bool:
	return noise_s >= LOCK_NOISE_S


func _on_world_reset(t: int) -> void:
	super._on_world_reset(t)
	_pending = 0


func _on_lock_ended(_result: String) -> void:
	if Game.docked or not calls_hunter(float(lock.get("noise_s"))):
		return
	_pending = mini(_pending + 1, max_local_cap())
	_pending_t = CALL_DELAY_S


func _process(delta: float) -> void:
	if lock and not lock.is_connected("lock_ended", _on_lock_ended):
		lock.connect("lock_ended", _on_lock_ended)   # main wires `lock` after _ready
	if sub and not Game.docked and not bool(Game.get("descent_active")):
		var locking := lock != null and bool(lock.get("active"))
		if _pending > 0 and not locking:
			_pending_t -= delta
			if _pending_t <= 0.0:
				spawn_near(sub.position, _pending)
				_pending = 0
		var pings := int(Game.stats.get("sonar_pings", 0))
		if pings != _last_pings:
			if pings > _last_pings:
				_hear_ping()
			_last_pings = pings
	super._process(delta)


func _hear_ping() -> void:
	for e in enemies:
		if (e.pos as Vector2).distance_to(sub.position) <= PING_HEAR_R:
			e.belief = sub.position
			e.belief_vel = sub.get("velocity") as Vector2
			e.sigma = SIGMA_MIN
			if e.state == "lost":
				e.state = "stalk"


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var e := super._make_entity(pos, tier)
	e["state"] = "stalk"
	e["heading"] = (sub.position - pos).angle() if sub else randf() * TAU
	e["belief"] = sub.position if sub else pos
	e["belief_vel"] = Vector2.ZERO
	e["sigma"] = 220.0
	e["sensing"] = false
	e["orbit"] = 1.0 if randf() < 0.5 else -1.0
	e["cd"] = 1.2
	return e


func _step_entity(e: Dictionary, delta: float, tier: int) -> bool:
	e.phase = float(e.phase) + delta * 5.0
	e.cd = maxf(0.0, float(e.cd) - delta)
	var pos: Vector2 = e.pos
	var true_d := pos.distance_to(sub.position)

	# Belief update: observe if close, otherwise predict and grow uncertainty.
	e.sensing = true_d <= SENSE_R
	if e.sensing:
		var k := 1.0 - exp(-OBS_GAIN * delta)
		e.belief = (e.belief as Vector2).lerp(sub.position, k)
		e.belief_vel = (e.belief_vel as Vector2).lerp(sub.get("velocity") as Vector2, k)
		e.sigma = maxf(SIGMA_MIN, float(e.sigma) * exp(-SIGMA_SHRINK * delta))
	else:
		e.belief = (e.belief as Vector2) + (e.belief_vel as Vector2) * delta
		e.belief_vel = (e.belief_vel as Vector2) * exp(-0.6 * delta)
		e.sigma = float(e.sigma) + SIGMA_GROW * delta
		if float(e.sigma) > GIVE_UP_SIGMA and e.state != "lost":
			e.state = "lost"
			e.state_t = LOST_S

	var belief: Vector2 = e.belief
	var to_b := belief - pos
	var bd := to_b.length()
	var dir_b := to_b / maxf(bd, 0.001)
	var heading := float(e.heading)
	var speed := CRUISE
	match e.state:
		"stalk":
			# Close on the belief; near it, curve in from the side rather than head-on.
			var tangent := dir_b.orthogonal() * float(e.orbit)
			var desired := (dir_b + tangent * clampf(1.0 - bd / 420.0, 0.0, 0.7)).normalized()
			heading = rotate_toward(heading, desired.angle(), 3.2 * delta)
			if not e.sensing:
				speed = CRUISE * 0.8   # searching
			if e.sensing and true_d < LUNGE_RANGE and float(e.cd) <= 0.0:
				e.state = "telegraph"
				e.state_t = TELEGRAPH_S
		"telegraph":
			speed = CRUISE * 0.25
			heading = rotate_toward(heading, (sub.position - pos).angle(), 7.0 * delta)
			e.state_t = float(e.state_t) - delta
			if e.state_t <= 0.0:
				e.state = "lunge"
				e.state_t = LUNGE_S
		"lunge":
			speed = LUNGE
			heading = rotate_toward(heading, (sub.position - pos).angle(), 1.1 * delta)
			if true_d < BITE_R + SUB_HIT_RADIUS:
				_damage_sub(scaled_damage(tier))
				_peel(e)
			else:
				e.state_t = float(e.state_t) - delta
				if e.state_t <= 0.0:
					_peel(e)
		"peel":
			heading = rotate_toward(heading, (pos - sub.position).angle() + 0.6 * float(e.orbit), 3.5 * delta)
			e.state_t = float(e.state_t) - delta
			if e.state_t <= 0.0:
				e.state = "stalk"
		"lost":
			speed = CRUISE * 0.7
			heading = rotate_toward(heading, (pos - belief).angle(), 1.5 * delta)
			e.state_t = float(e.state_t) - delta
			if e.state_t <= 0.0:
				return false   # it gave up: gone, no loot

	e.heading = heading
	var desired_vel := Vector2.RIGHT.rotated(heading) * speed
	e.vel = (e.vel as Vector2).lerp(desired_vel, 1.0 - exp(-6.0 * delta))
	e.pos = _advect_move(e.pos, e.vel, delta, true)
	return true


func _peel(e: Dictionary) -> void:
	e.state = "peel"
	e.state_t = PEEL_S
	e.cd = 1.0
	e.orbit = -float(e.orbit)


func _record_kill_and_loot(e: Dictionary, tier: int) -> void:
	AgentSystemScript.record_event("kill_hostile", 1)
	Game.note("barracuda_killed")
	if loot_drops != null and is_instance_valid(loot_drops) and LootDrops.roll(DROP_CHANCE):
		loot_drops.call("spawn_qbits", e.pos, randi_range(DROP_MIN, DROP_MAX) * tier)


# ── Drawing: thin vector barracuda, amber core behind the jaw ────────────────

func _draw_entity(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var fwd := Vector2.RIGHT.rotated(float(e.heading))
	var side := fwd.orthogonal()
	var hit := float(e.get("hit", 0.0)) > 0.0
	var body_col := Palette.FOAM if hit else Palette.TEAL.lerp(Palette.FOAM, 0.35)
	var telegraph: bool = e.state == "telegraph"
	if telegraph:
		body_col = Palette.AMBER
	var wig := sin(float(e.phase)) * 6.0
	var L := 96.0
	# Spine: a gentle S from snout to tail.
	var spine := PackedVector2Array()
	for i in 7:
		var t := float(i) / 6.0
		spine.append(pos + fwd * (L * (0.55 - t)) + side * (wig * t * t))
	var snout: Vector2 = spine[0]
	var tail: Vector2 = spine[6]
	# Upper and lower outline taper to the snout and the tail.
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in 7:
		var t := float(i) / 6.0
		var w := 11.0 * sin(PI * clampf(t * 1.15, 0.0, 1.0))
		top.append(spine[i] + side * w)
		bot.append(spine[i] - side * w)
	draw_polyline(top, Color(body_col, 0.9), 1.7, true)
	draw_polyline(bot, Color(body_col, 0.9), 1.7, true)
	# Jaw: an underbite line, wider while lunging.
	var gape := 0.42 if e.state == "lunge" else 0.18
	draw_line(snout, snout - fwd * 26.0 - side * (26.0 * gape), Color(body_col, 0.9), 1.6, true)
	# Forked tail and two finlets.
	var tdir := (tail - spine[5]).normalized()
	var tside := tdir.orthogonal()
	draw_polyline(PackedVector2Array([tail + tdir * 18.0 + tside * 16.0, tail, tail + tdir * 18.0 - tside * 16.0]), Color(body_col, 0.85), 1.6, true)
	draw_line(spine[2] + side * 10.0, spine[3] + side * 22.0, Color(body_col, 0.6), 1.3, true)
	draw_line(spine[4] - side * 8.0, spine[4] - side * 18.0 - fwd * 10.0, Color(body_col, 0.6), 1.3, true)
	_draw_amber_core(pos + fwd * (L * 0.25), 9.0, float(e.get("hit", 0.0)), float(e.phase) * 0.3, 6.0)
	# Its guess: where it thinks you are, while it can't see you.
	if not bool(e.sensing) and e.state != "lost":
		var b: Vector2 = e.belief
		var ring := Palette.VIOLET.lerp(Palette.FOAM, 0.45)
		var r := clampf(float(e.sigma), 24.0, 520.0)
		var a := clampf(0.35 - r / 1600.0, 0.08, 0.35)
		for s in 12:
			var a0 := float(s) * TAU / 12.0 + float(e.phase) * 0.05
			draw_arc(b, r, a0, a0 + TAU / 24.0, 4, Color(ring, a), 1.2, true)
		draw_circle(b, 2.5, Color(ring, a + 0.2))
