extends Node
## Game state for the M2 "First Expedition" slice + multi-tier Abyss disc wiring:
## world seed + Tide, per-sublevel DiscLayout + ChannelNet, economy, upgrade
## choice, expedition stats, route memory and telemetry logs (user://expeditions/).

signal tide_turned(tide: int)
signal qbits_changed(qbits: int)
signal cargo_changed(ore: int)
signal crystals_changed(crystals: Dictionary)
signal weapon_toggled(weapon_id: String)
signal blueprint_bound(id: String)
signal expedition_finished(summary: Dictionary)
signal disc_built(tier: int, sublevel: int)

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")
const DiscLayoutScript := preload("res://scripts/world/disc_layout.gd")
const MineralDBScript := preload("res://scripts/economy/mineral_db.gd")

const PX := AbyssField.PX_PER_M
const STATION_POS := Vector2(150.0, -100.0) * PX       # Station Primus (world px)
const STATION_COVE_M := 70.0
const ORE_PRICE := 4                                   # Primeite, qb / unit
const UPGRADE_COST := 300
const MAX_DARTS := 40
const ROUTE_SAMPLE_S := 0.4

const UPGRADES := {
	"drill2": {"name": "Lattice Drill Mk II", "desc": "+35% lock band width, +45% lock speed. Lock faster, get out sooner."},
	"drone": {"name": "Pilotfish Drone", "desc": "Orbits you and auto-intercepts krill while you mine."},
}

var world_seed := 1337.0
var tide := 0
var current_tier := 1
var current_sublevel := 1
var disc_seed := 1
var station_pos := STATION_POS
var layout: DiscLayoutScript


## Small keys [0..10) derived via 32-bit integer mixing from the active disc seed
## and Tide, so CPU and 32-bit GPU shader floats remain bit-identical.
func seed_key() -> float:
	return WorldLawsScript.seed_key_from_disc(disc_seed)


func tide_key() -> float:
	return WorldLawsScript.tide_key_from_disc(disc_seed, tide)


var qbits := 0
var cargo_ore := 0
var cargo_minerals: Dictionary = {"primeite": 0, "fibonite": 0, "eulerium": 0, "mandelbrite": 0, "zetacite": 0}
var data_crystals: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
var equipped_weapon := "dart"
var hull_id := "diver_mk1"
var fitted_modules: Array[String] = []
var descent_active := false
var bound_blueprints: Array[String] = []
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
	build_disc(1, 1)
	_begin_expedition()


## Generate the DiscLayout and bake the guaranteed-navigable ChannelNet for (tier, sublevel).
func build_disc(t: int, s: int) -> void:
	var t0 := Time.get_ticks_msec()
	current_tier = maxi(1, t)
	current_sublevel = clampi(s, 0, WorldLawsScript.sublevel_count(current_tier) - 1)
	disc_seed = WorldLawsScript.disc_seed(int(world_seed), current_tier, current_sublevel)
	layout = DiscLayoutScript.generate(int(world_seed), current_tier, current_sublevel)
	station_pos = layout.station_pos_m * PX if layout.has_station else STATION_POS
	channels.build(disc_seed, layout.required_nodes_m(), layout.trench_segments_m(), layout.basins_m())
	print("[Game] T%s %s (%s) disc: %d nodes, %d segs, %d trenches, %d basins, baked in %d ms" % [
		WorldLawsScript.roman(current_tier), WorldLawsScript.sublevel_name(current_tier, current_sublevel),
		BiomeDefScript.for_sublevel(current_tier, current_sublevel).id,
		channels.nodes.size(), channels.segments.size(),
		layout.dive_trenches.size(), layout.landing_basins.size(),
		Time.get_ticks_msec() - t0,
	])
	disc_built.emit(current_tier, current_sublevel)


func _process(delta: float) -> void:
	if docked:
		return
	stats.duration_s += delta
	if descent_active:
		return
	_route_t += delta
	if _route_t >= ROUTE_SAMPLE_S:
		_route_t = 0.0
		var sub := _sub()
		if sub:
			route.append(sub.position)
			stats.max_dist_m = maxf(stats.max_dist_m, sub.position.distance_to(station_pos) / PX)


func _sub() -> Node2D:
	return get_tree().get_first_node_in_group("player_sub") as Node2D


# ── Coves (station + deposits) ───────────────────────────────────────────────

func set_deposit_coves(deposit_positions: Array) -> void:
	coves.clear()
	if layout == null or layout.has_station:
		coves.append({"pos": station_pos, "radius_m": STATION_COVE_M, "amp": 0.3})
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

func _clear_cargo() -> void:
	cargo_ore = 0
	for id in MineralDBScript.IDS:
		cargo_minerals[id] = 0


func _compute_cargo_sale() -> Dictionary:
	var sold := {}
	var tracked := 0
	var earned := 0
	for id in MineralDBScript.IDS:
		var count := int(cargo_minerals.get(id, 0))
		if count > 0:
			sold[id] = count
			tracked += count
			earned += count * MineralDBScript.value_for(id, current_tier)
	var untracked := maxi(0, cargo_ore - tracked)
	if untracked > 0:
		sold["primeite"] = int(sold.get("primeite", 0)) + untracked
		earned += untracked * MineralDBScript.value_for("primeite", current_tier)
	return {"earned": earned, "sold": sold, "units": tracked + untracked}


func add_ore(n: int) -> void:
	add_mineral("primeite", n)


## Adds `amount` units of mineral `id` to cargo while keeping `cargo_ore` synced.
func add_mineral(id: String, amount: int) -> void:
	if amount <= 0:
		return
	var mid := id if MineralDBScript.has_mineral(id) else "primeite"
	cargo_minerals[mid] = int(cargo_minerals.get(mid, 0)) + amount
	cargo_ore += amount
	stats.ore_mined += amount
	cargo_changed.emit(cargo_ore)


## Adds `count` tier-tagged Data Crystals (tier 1..5).
func add_crystal(tier: int, count: int = 1) -> void:
	if count <= 0:
		return
	var t := clampi(tier, 1, 5)
	data_crystals[t] = int(data_crystals.get(t, 0)) + count
	if stats.has("crystals"):
		stats.crystals = data_crystals.duplicate(true)
	crystals_changed.emit(data_crystals)


## Total Qbit value of carried minerals priced at the active `current_tier`.
func total_cargo_value() -> int:
	return int(_compute_cargo_sale().earned)


## Permanently binds a neural blueprint using tier-N Data Crystals.
func bind_blueprint(id: String, tier: int, cost: int) -> bool:
	if id == "" or id in bound_blueprints or cost < 0:
		return false
	var t := clampi(tier, 1, 5)
	var avail := int(data_crystals.get(t, 0))
	if avail < cost:
		return false
	data_crystals[t] = avail - cost
	bound_blueprints.append(id)
	if stats.has("crystals"):
		stats.crystals = data_crystals.duplicate(true)
	crystals_changed.emit(data_crystals)
	blueprint_bound.emit(id)
	return true


## Toggles active weapon between "dart" and "pulse_laser".
func toggle_weapon() -> String:
	equipped_weapon = "pulse_laser" if equipped_weapon == "dart" else "dart"
	weapon_toggled.emit(equipped_weapon)
	return equipped_weapon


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
		"minerals_sold": {}, "crystals": data_crystals.duplicate(true),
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
		stats.minerals_sold = {}
		_clear_cargo()
	else:
		var sale := _compute_cargo_sale()
		var earned: int = sale.earned
		stats.ore_sold = int(sale.units)
		stats.minerals_sold = sale.sold
		stats.qbits_earned = earned
		qbits += earned
		_clear_cargo()
	stats.crystals = data_crystals.duplicate(true)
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
	data["tier"] = current_tier
	data["sublevel"] = current_sublevel
	data["path_m"] = path_m
	data["timestamp"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open("%s/exp_%03d.json" % [dir, summary.expedition], FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))
