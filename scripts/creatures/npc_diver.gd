class_name NpcDiver
extends Node2D
## Unified NPC Diver Manager (GDD §17.1–17.5):
##   - Tier I (Live): Friendly Drifters — Peddler, Contractor, Wanderer
##   - Tier II+ (Stubbed roles): Surveyor & Salvager
##   - Tier II–III (Commented M5 Stub): Brine Corsairs (parley tolls, cargo siphon)
##   - Tier IV–V (Commented M5 Stub): Warbands & Radiant Warlords
##
## Players emit a Sonar Ping ([SPACE]) to mark a Drifter LOCKED ON, then press [F]
## within hail range to open ASCII portrait comms. Hitting a friendly Drifter a
## random 2–4 times turns them hostile & drops Drifter standing.

signal hail_requested(diver: Dictionary)

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const ContractDBScript := preload("res://scripts/quests/contract_db.gd")

const HULL_GLYPHS := [
	"   _/^\\_   ",
	"*=[=(d)=]=>",
	"   '-_-'   ",
]
const HAIL_RANGE := 250.0
const LOCK_DURATION := 45.0
const DRIFTER_SPEED := 145.0
const HOSTILE_SPEED := 260.0
const MAX_TIER1_DRIFTERS := 4
const BOLT_SPEED := 520.0

var sub: Node2D
var sonar: Node2D
var loot_drops: Node2D
var grouper_node: Node2D

var divers: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []

var _uid := 1
var _cell := Vector2(8.5, 14.0)
var _font: Font
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_font = Palette.mono_font
	var sz := _font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	_cell = Vector2(sz.x, 16.5)
	_rng.seed = int(Game.world_seed) ^ 0x71d7e2
	Game.tide_turned.connect(func(_t: int) -> void: _respawn_for_disc())
	Depth.sublevel_changed.connect(func(_t: int, _s: int, _b: RefCounted) -> void: _respawn_for_disc())
	call_deferred("_respawn_for_disc")


func _respawn_for_disc() -> void:
	divers.clear()
	projectiles.clear()
	var tier := maxi(1, Depth.current_tier)
	var roles := ["peddler", "contractor", "wanderer"]
	if tier >= 2:
		# Tier II adds Surveyor & Salvager Drifters per §17.2.
		roles.append("surveyor")
		roles.append("salvager")
	# ── M5 STUB: Tier II–III Brine Corsairs & Tier IV–V Warband patrols ───────
	# if tier >= 2 and Game.alignment < 21: spawn_corsair_band(tier)
	# if tier >= 4: spawn_warband_patrol(tier)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.disc_seed) ^ 0x55a1c9
	var count := mini(MAX_TIER1_DRIFTERS + (1 if tier >= 2 else 0), roles.size())
	var center := Game.station_pos if (Game.layout == null or Game.layout.has_station) else Vector2.ZERO
	for i in count:
		var role: String = roles[i % roles.size()]
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.35, 0.35)
		var dist := rng.randf_range(340.0, 960.0) * AbyssField.PX_PER_M * 0.45
		var pos := center + Vector2.RIGHT.rotated(ang) * clampf(dist, 480.0, 1450.0)
		if Depth.density_at(pos) >= Depth.reef_threshold - 0.02:
			pos = center + Vector2.RIGHT.rotated(ang) * 420.0
		spawn_drifter(role, pos)
	queue_redraw()


func spawn_drifter(role: String, pos: Vector2) -> Dictionary:
	var tier := maxi(1, Depth.current_tier)
	var tol := _rng.randi_range(2, 4)
	var hp := 42.0 * WorldLawsScript.enemy_hp_mult(tier)
	var d := {
		"uid": _uid,
		"role": role,
		"faction": "drifter",
		"pos": pos,
		"vel": Vector2.ZERO,
		"heading": _rng.randf_range(0.0, TAU),
		"facing": 1.0,
		"hp": hp,
		"max_hp": hp,
		"tolerance": tol,
		"hits_taken": 0,
		"hostile": false,
		"locked_on": false,
		"locked_t": 0.0,
		"ping_pulse": 0.0,
		"ping_cd": _rng.randf_range(3.5, 8.0),
		"fire_cd": 1.0,
		"warn_t": 0.0,
		"warn_text": "",
		"rumor_given": false,
		"contract": ContractDBScript.roll_drifter_contract(tier, int(Game.disc_seed) + _uid * 97) if role == "contractor" else {},
		"stock_item": preload("res://scripts/economy/loot_gen.gd").roll_module(tier, "uncommon", true, int(Game.disc_seed) + _uid * 31) if role == "peddler" else {},
		"hit": 0.0,
		"stun_t": 0.0,
	}
	_uid += 1
	divers.append(d)
	return d


## Find nearest Drifter hit by player weapons (keeps Pilotfish off friendly NPCs).
func nearest(at: Vector2, max_dist: float) -> Dictionary:
	var best := {}
	var bd := max_dist
	for d in divers:
		if float(d.get("hp", 0.0)) <= 0.0:
			continue
		var dist := at.distance_to(d.pos as Vector2)
		if dist < bd:
			bd = dist
			best = d
	return best


## Handle player shots hitting an NPC Diver: random 2-4 shot tolerance before turning hostile.
func damage_area(at: Vector2, radius: float, amount: float) -> int:
	var kills := 0
	for d in divers:
		if float(d.get("hp", 0.0)) <= 0.0:
			continue
		if at.distance_to(d.pos as Vector2) <= radius + 28.0:
			d.hit = 0.18
			if not bool(d.hostile):
				d.hits_taken = int(d.hits_taken) + 1
				var tol := int(d.tolerance)
				if int(d.hits_taken) >= tol:
					d.hostile = true
					d.locked_on = false
					d.warn_t = 3.0
					d.warn_text = "HOSTILE! TARGETING HULL!"
					Game.adjust_standing(-20, 25)
				else:
					d.warn_t = 2.4
					d.warn_text = "CEASE FIRE! (%d/%d)" % [int(d.hits_taken), tol]
					continue
			d.hp = float(d.hp) - amount
			if float(d.hp) <= 0.0:
				kills += 1
	return kills


## Stun hostile NPC Divers within radius of `at`; returns count stunned.
func stun_area(at: Vector2, radius: float, duration: float) -> int:
	if duration <= 0.0:
		return 0
	var count := 0
	for d in divers:
		if float(d.get("hp", 0.0)) <= 0.0 or not bool(d.hostile):
			continue
		if at.distance_to(d.pos as Vector2) <= radius + 28.0:
			d["stun_t"] = maxf(float(d.get("stun_t", 0.0)), duration)
			d.hit = maxf(float(d.hit), 0.14)
			count += 1
	return count


## Returns nearest locked-on friendly Drifter within HAIL_RANGE, else {}.
func nearest_hailable(world_pos: Vector2) -> Dictionary:
	var best := {}
	var bd := HAIL_RANGE
	for d in divers:
		if float(d.get("hp", 0.0)) <= 0.0 or bool(d.hostile):
			continue
		if not bool(d.locked_on):
			continue
		var dist := world_pos.distance_to(d.pos as Vector2)
		if dist <= bd:
			bd = dist
			best = d
	return best


func prompt(world_pos: Vector2) -> String:
	var h := nearest_hailable(world_pos)
	if not h.is_empty():
		return "[F] HAIL %s" % str(h.role).to_upper()
	for d in divers:
		if float(d.get("hp", 0.0)) <= 0.0 or bool(d.hostile):
			continue
		if not bool(d.locked_on) and world_pos.distance_to(d.pos as Vector2) <= HAIL_RANGE:
			return "[SPACE] PING TO LOCK %s" % str(d.role).to_upper()
	return ""


func _process(delta: float) -> void:
	if not sub or Game.docked or bool(Game.get("descent_active")):
		return

	var ring_r := -1.0
	var ring_o := Vector2.ZERO
	if sonar and float(sonar.get("alpha")) > 0.0:
		ring_r = float(sonar.get("radius"))
		ring_o = sonar.get("origin")

	for i in range(divers.size() - 1, -1, -1):
		var d := divers[i]
		if float(d.hp) <= 0.0:
			Game.adjust_standing(-15, 25)
			if loot_drops != null and is_instance_valid(loot_drops):
				loot_drops.call("spawn_qbits", d.pos, 25 * maxi(1, Depth.current_tier))
				loot_drops.call("spawn_module", d.pos, Depth.current_tier, "uncommon", false)
			Audio.play_sfx("krill_pop", 0.04, -2.0)
			divers.remove_at(i)
			continue

		d.hit = maxf(0.0, float(d.hit) - delta)
		d.warn_t = maxf(0.0, float(d.warn_t) - delta)
		d.ping_pulse = maxf(0.0, float(d.ping_pulse) - delta)

		if ring_r > 0.0 and ring_o.distance_to(d.pos as Vector2) <= ring_r and not bool(d.hostile):
			if not bool(d.locked_on):
				d.locked_on = true
				d.locked_t = LOCK_DURATION
				d.ping_pulse = 1.2
			else:
				d.locked_t = LOCK_DURATION

		if bool(d.locked_on):
			d.locked_t = float(d.locked_t) - delta
			if float(d.locked_t) <= 0.0:
				d.locked_on = false

		if not bool(d.hostile):
			d.ping_cd = float(d.ping_cd) - delta
			if float(d.ping_cd) <= 0.0:
				d.ping_cd = _rng.randf_range(5.5, 10.0)
				if (d.pos as Vector2).distance_to(sub.position) < 950.0:
					d.ping_pulse = 1.0

		var stun_t := float(d.get("stun_t", 0.0))
		if stun_t > 0.0:
			d["stun_t"] = maxf(0.0, stun_t - delta)
			d.vel = (d.vel as Vector2).lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
			d.pos = (d.pos as Vector2) + (d.vel as Vector2) * delta
		else:
			_step_ai(d, delta)

	_step_projectiles(delta)

	var h := nearest_hailable(sub.position)
	if not h.is_empty() and Input.is_action_just_pressed("interact"):
		hail_requested.emit(h)

	queue_redraw()


func _step_ai(d: Dictionary, delta: float) -> void:
	var pos: Vector2 = d.pos
	if bool(d.hostile):
		var to_sub := sub.position - pos
		var dist := to_sub.length()
		var dir := to_sub.normalized() if dist > 1.0 else Vector2.RIGHT
		var want := dir * HOSTILE_SPEED if dist > 230.0 else dir.orthogonal() * HOSTILE_SPEED * 0.7
		d.vel = (d.vel as Vector2).lerp(want, 1.0 - exp(-3.0 * delta))
		d.facing = signf(dir.x) if absf(dir.x) > 0.1 else float(d.facing)
		d.fire_cd = float(d.fire_cd) - delta
		if float(d.fire_cd) <= 0.0 and dist < 640.0:
			d.fire_cd = 0.85
			projectiles.append({
				"pos": pos + dir * 32.0,
				"vel": dir * BOLT_SPEED,
				"dmg": 11.0 * WorldLawsScript.enemy_damage_mult(Depth.current_tier),
				"life": 1.6,
			})
	else:
		# Calm channel patrol.
		d.heading = float(d.heading) + sin(Depth.time * 0.4 + float(d.uid)) * 0.35 * delta
		var dir := Vector2.RIGHT.rotated(float(d.heading))
		d.vel = (d.vel as Vector2).lerp(dir * DRIFTER_SPEED, 1.0 - exp(-1.8 * delta))
		if absf((d.vel as Vector2).x) > 8.0:
			d.facing = signf((d.vel as Vector2).x)

	var step: Vector2 = (d.vel as Vector2 + Depth.flow_at(pos) * 35.0) * delta
	var cand := pos + step
	if Depth.density_at(cand) < Depth.reef_threshold - 0.02:
		d.pos = cand
	else:
		d.heading = float(d.heading) + PI * 0.55
		d.vel = -(d.vel as Vector2) * 0.4


func _step_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p := projectiles[i]
		p.life = float(p.life) - delta
		if float(p.life) <= 0.0:
			projectiles.remove_at(i)
			continue
		p.pos = (p.pos as Vector2) + (p.vel as Vector2) * delta
		if sub and sub.position.distance_to(p.pos as Vector2) <= 24.0:
			# NPC Diver damage uses source "npc_diver" so killing blows invoke Grudge theft!
			sub.call("take_damage", float(p.dmg), "npc_diver")
			projectiles.remove_at(i)
			continue
		if Depth.density_at(p.pos as Vector2) >= Depth.reef_threshold:
			projectiles.remove_at(i)


func _draw() -> void:
	for p in projectiles:
		draw_circle(p.pos as Vector2, 4.0, Palette.AMBER)
	for d in divers:
		_draw_drifter(d)


func _draw_drifter(d: Dictionary) -> void:
	var pos: Vector2 = d.pos
	var hostile := bool(d.hostile)
	var hit_t := float(d.hit)
	var hull_col := Palette.AMBER if (hostile or hit_t > 0.0) else Palette.FOAM
	var fac := float(d.facing)

	# Soft backing halo & silhouette so Drifters read cleanly as ASCII vessels.
	draw_circle(pos, 26.0, Color(Palette.AMBER if hostile else Palette.TEAL, 0.14))
	draw_rect(Rect2(pos - Vector2(38.0, 14.0), Vector2(76.0, 28.0)), Color(Palette.NAVY_DEEP, 0.85), true)
	draw_rect(Rect2(pos - Vector2(38.0, 14.0), Vector2(76.0, 28.0)), Color(hull_col, 0.65), false, 1.2)

	for r in HULL_GLYPHS.size():
		var row: String = HULL_GLYPHS[r]
		var txt := row if fac >= 0.0 else row.reverse()
		var off := Vector2(-txt.length() * _cell.x * 0.42, (float(r) - 1.0) * _cell.y * 0.85 + 4.0)
		draw_string(_font, pos + off, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, hull_col)

	# Friendly ping ripple.
	var pp := float(d.ping_pulse)
	if pp > 0.0:
		var rad := 26.0 + (1.0 - pp) * 75.0
		draw_arc(pos, rad, 0.0, TAU, 32, Color(Palette.TEAL, pp * 0.75), 1.4, true)

	# Sonar LOCKED-ON brackets + hail cue.
	if bool(d.locked_on) and not hostile:
		var br := 38.0 + 3.0 * sin(Depth.time * 5.0)
		draw_arc(pos, br, -0.5, 0.5, 8, Palette.AMBER, 2.0, true)
		draw_arc(pos, br, PI - 0.5, PI + 0.5, 8, Palette.AMBER, 2.0, true)
		draw_string(_font, pos + Vector2(-42.0, -34.0), "LOCKED [F] HAIL",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Palette.AMBER)

	var tag := "[HOSTILE]" if hostile else str(d.role).to_upper()
	draw_string(_font, pos + Vector2(-36.0, -22.0), tag,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.AMBER if hostile else Palette.TEAL)

	if float(d.get("stun_t", 0.0)) > 0.0:
		draw_arc(pos, 32.0, Depth.time * 4.0, Depth.time * 4.0 + PI, 10, Color(Palette.FOAM, 0.85), 1.5, true)
	if float(d.warn_t) > 0.0:
		draw_string(_font, pos + Vector2(-58.0, 32.0), str(d.warn_text),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.AMBER)
