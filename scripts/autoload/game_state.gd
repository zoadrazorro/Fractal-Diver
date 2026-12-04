extends Node
## Game state for the M2 "First Expedition" slice: world seed + Tide, economy,
## the single upgrade choice, the current expedition's stats, route memory and
## telemetry logs (user://expeditions/).

signal tide_turned(tide: int)
signal qbits_changed(qbits: int)
signal cargo_changed(ore: int)
signal expedition_finished(summary: Dictionary)

const PX := AbyssField.PX_PER_M
const STATION_POS := Vector2(150.0, -100.0) * PX       # Station Primus (world px)
const STATION_COVE_M := 70.0
const ORE_PRICE := 4                                   # Primeite, qb / unit
const UPGRADE_COST := 300
const MAX_DARTS := 40
const ROUTE_SAMPLE_S := 0.4

const UPGRADES := {
	"drill2": {"name": "Lattice Drill Mk II", "desc": "+33% lock band width, +40% yield rate. Lock faster, get out sooner."},
	"drone": {"name": "Pilotfish Drone", "desc": "Orbits you and shoots krill while you lock."},
}

var world_seed := 1337.0
var tide := 0


## The shader hashes in 32-bit floats; large inputs lose precision and the GPU
## reef stops matching the CPU collision reef. So the field only ever sees
## small keys (0..10) derived from the seed and Tide.
func seed_key() -> float:
	return fposmod(world_seed * 0.6180339, 1.0) * 10.0


func tide_key() -> float:
	return fposmod(tide * 0.7548777 + world_seed * 0.31, 1.0) * 10.0
var qbits := 0
var cargo_ore := 0
var darts := MAX_DARTS
var upgrade := ""            # "", "drill2" or "drone"
var expedition_index := 0
var docked := false
var undocked_at_ms := 0

## Coves carved into the reef: Array of {pos: Vector2 (px), radius_m: float, amp: float}.
var coves: Array[Dictionary] = []

var stats: Dictionary = {}
const ChannelNetScript := preload("res://scripts/world/channel_net.gd")
var channels := ChannelNetScript.new()
var route := PackedVector2Array()
var last_route := PackedVector2Array()
var last_deaths := PackedVector2Array()
var last_deposits := PackedVector2Array()
var _route_t := 0.0


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	channels.build(int(world_seed), [STATION_POS / PX, Vector2.ZERO])
	print("[Game] channel net: %d nodes, %d segments, baked in %d ms" % [
			channels.nodes.size(), channels.segments.size(), Time.get_ticks_msec() - t0])
	_begin_expedition()


func _process(delta: float) -> void:
	if docked:
		return
	stats.duration_s += delta
	_route_t += delta
	if _route_t >= ROUTE_SAMPLE_S:
		_route_t = 0.0
		var sub := _sub()
		if sub:
			route.append(sub.position)
			stats.max_dist_m = maxf(stats.max_dist_m, sub.position.distance_to(STATION_POS) / PX)


func _sub() -> Node2D:
	return get_tree().get_first_node_in_group("player_sub") as Node2D


# ── Coves (station + deposits) ───────────────────────────────────────────────

func set_deposit_coves(deposit_positions: Array) -> void:
	coves.clear()
	coves.append({"pos": STATION_POS, "radius_m": STATION_COVE_M, "amp": 0.3})
	for p in deposit_positions:
		coves.append({"pos": p, "radius_m": 7.0, "amp": 0.12})


func cove_clearing(field_p: Vector2) -> float:
	var total := 0.0
	for c in coves:
		var cp: Vector2 = c.pos / AbyssField.UNIT
		var r: float = c.radius_m * PX / AbyssField.UNIT
		total += AbyssField.clearing(field_p, Vector3(cp.x, cp.y, r), c.amp)
	return total


func cove_uniforms() -> Array:
	var pts := PackedVector3Array()
	var amps := PackedFloat32Array()
	for c in coves:
		var cp: Vector2 = c.pos / AbyssField.UNIT
		pts.append(Vector3(cp.x, cp.y, c.radius_m * PX / AbyssField.UNIT))
		amps.append(c.amp)
	while pts.size() < 16:
		pts.append(Vector3.ZERO)
		amps.append(0.0)
	return [pts, amps, coves.size()]


# ── Economy & cargo ──────────────────────────────────────────────────────────

func add_ore(n: int) -> void:
	cargo_ore += n
	stats.ore_mined += n
	cargo_changed.emit(cargo_ore)


func can_afford_upgrade() -> bool:
	return qbits >= UPGRADE_COST


func buy_upgrade(id: String) -> bool:
	if id == upgrade or not UPGRADES.has(id) or qbits < UPGRADE_COST:
		return false
	qbits -= UPGRADE_COST
	upgrade = id
	qbits_changed.emit(qbits)
	return true


# ── Stats hooks (called by gameplay nodes) ───────────────────────────────────

func note(key: String, amount: float = 1.0) -> void:
	if stats.has(key):
		stats[key] += amount


func note_damage(amount: float, source: String) -> void:
	stats.damage_taken += amount
	var by: Dictionary = stats.damage_by_source
	by[source] = by.get(source, 0.0) + amount


# ── Expedition lifecycle ─────────────────────────────────────────────────────

func _begin_expedition() -> void:
	expedition_index += 1
	route = PackedVector2Array()
	_route_t = 0.0
	stats = {
		"expedition": expedition_index, "tide": tide, "upgrade": upgrade,
		"duration_s": 0.0, "ore_mined": 0, "ore_sold": 0, "qbits_earned": 0,
		"damage_taken": 0.0, "damage_by_source": {}, "krill_killed": 0,
		"locks_attempted": 0, "locks_completed": 0, "locks_timed_out": 0,
		"locks_abandoned": 0, "perfect_locks": 0, "sonar_pings": 0,
		"darts_fired": 0, "deaths": 0, "max_dist_m": 0.0,
		"deposits_found": [], "death_positions": [], "outcome": "",
	}


## Called on docking (outcome "docked") or death (outcome "died").
func finish_expedition(outcome: String) -> Dictionary:
	stats.outcome = outcome
	if outcome == "died":
		stats.deaths += 1
		var sub := _sub()
		if sub:
			stats.death_positions.append([snappedf(sub.position.x / PX, 0.1), snappedf(sub.position.y / PX, 0.1)])
		cargo_ore = 0
	else:
		var earned := cargo_ore * ORE_PRICE
		stats.ore_sold = cargo_ore
		stats.qbits_earned = earned
		qbits += earned
		cargo_ore = 0
	darts = MAX_DARTS
	last_route = route.duplicate()
	last_deaths = PackedVector2Array()
	for d in stats.death_positions:
		last_deaths.append(Vector2(d[0], d[1]) * PX)
	last_deposits = PackedVector2Array()
	for d in stats.deposits_found:
		last_deposits.append(Vector2(d[0], d[1]) * PX)
	var summary := stats.duplicate(true)
	_write_log(summary)
	cargo_changed.emit(cargo_ore)
	qbits_changed.emit(qbits)
	expedition_finished.emit(summary)
	docked = true
	return summary


## Undock: the Tide turns and a new expedition begins.
func undock() -> void:
	tide += 1
	docked = false
	undocked_at_ms = Time.get_ticks_msec()
	_begin_expedition()
	tide_turned.emit(tide)


func _write_log(summary: Dictionary) -> void:
	var dir := "user://expeditions"
	DirAccess.make_dir_recursive_absolute(dir)
	var path_m := []
	for p in route:
		path_m.append([snappedf(p.x / PX, 0.1), snappedf(p.y / PX, 0.1)])
	var data := summary.duplicate(true)
	data["seed"] = world_seed
	data["path_m"] = path_m
	data["timestamp"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open("%s/exp_%03d.json" % [dir, summary.expedition], FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))
