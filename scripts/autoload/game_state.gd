extends Node
## Game state for the M2 "First Expedition" slice + multi-tier Abyss disc wiring:
## world seed + Tide, per-sublevel DiscLayout + ChannelNet, economy, upgrade
## choice, expedition stats, route memory and telemetry logs (user://expeditions/).

signal tide_turned(tide: int)
signal qbits_changed(qbits: int)
signal wallet_changed(wallet_qbits: int)
signal cargo_changed(ore: int)
signal crystals_changed(crystals: Dictionary)
signal weapon_toggled(weapon_id: String)
signal blueprint_bound(id: String)
signal contracts_changed
signal inventory_changed
signal standing_changed
signal expedition_finished(summary: Dictionary)
signal disc_built(tier: int, sublevel: int)
signal pod_docked(pod: Dictionary)
signal pod_undocked
signal pilot_changed
signal artifact_changed
signal figure_collected(fig_id: String, count: int)
signal lore_unlocked(lore_id: String, count: int)
signal ng_plus_started(ng_cycle: int)
signal singularity_warped(dest_type: String, target: Variant)
signal accessibility_changed
signal chart_milestone_unlocked(tier: int, pct: int)
signal module_hotkey_activated(slot_num: int, overdrive: bool, info: Dictionary)

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")
const DiscLayoutScript := preload("res://scripts/world/disc_layout.gd")
const MineralDBScript := preload("res://scripts/economy/mineral_db.gd")
const PilotStatsScript := preload("res://scripts/fitting/pilot_stats.gd")
const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")
const LoreReliquaryScript := preload("res://scripts/world/lore_reliquary.gd")
const LootGenScript := preload("res://scripts/economy/loot_gen.gd")

const PX := AbyssField.PX_PER_M
const STATION_POS := Vector2(150.0, -100.0) * PX       # Station Primus (world px)
const STATION_COVE_M := 70.0
const ORE_PRICE := 8                                   # Primeite, qb / unit
const UPGRADE_COST := 300
const MAX_DARTS := 40
const MAX_CONTRACTS := 7
const NUM_SAVE_SLOTS := 3
const SAVE_DIR := "user://saves"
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


## False for scripted runs (tests, screenshot tools): no save slots or expedition
## logs are written, so automation can never overwrite a player's files.
## Any `-s`/`--script` launch or a `--no-persist` user arg turns it off.
var persist_enabled := _persist_default()

var qbits := 0                 # Banked Qbits stored safely at Benthic Stations
var wallet_qbits := 0          # Carried wallet Qbits; banked on dock, lost on death (§8.4)
var cargo_ore := 0
var cargo_minerals: Dictionary = {"primeite": 0, "fibonite": 0, "eulerium": 0, "mandelbrite": 0, "zetacite": 0}
var data_crystals: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
var equipped_weapon := "dart"
var hull_id := "diver_mk1"
var owned_hulls: Array[String] = ["diver_mk1"]
var fitted_modules: Array[String] = []
var fitted_items: Array[Dictionary] = []
var stored_modules: Array[Dictionary] = []
var stored_lemmas: Array[String] = []
var stored_artifacts: Array[Dictionary] = []
var active_artifact: Dictionary = {}
var artifact_stack: Array[Dictionary] = []
var restore_beacon: Dictionary = {}
var artifact_entry_snapshot: Dictionary = {}
var consumables: Dictionary = {"charge_cell": 1, "analysis_ping": 1, "temporal_anchor": 1}
var descent_active := false
var tutorial_completed := false
var bound_blueprints: Array[String] = []
var darts := MAX_DARTS
var upgrade := ""            # "", "drill2" or "drone"
var expedition_index := 0
var docked := false
var dock_kind := "station"   # "station" or "pod"
var docked_pod: Dictionary = {}
var undocked_at_ms := 0
var active_slot := 0         # 0 = unsaved/test session; 1..3 = user save slot

var drifter_standing := 0
var alignment := 0           # -100 (Explorer) .. +100 (Outlaw)
var faction_pirate_locked := false
var active_contracts: Array[Dictionary] = []
var agent_chains: Dictionary = {}
var grudges: Array[Dictionary] = []
var last_damage_source := ""
var _next_item_uid := 1
var pilot_level := 1
var pilot_xp := 0
var pilot_unspent := 0
var pilot_attrs: Dictionary = {"hull": 0, "drive": 0, "sync": 0, "cognition": 0}

# M5-M6 progression, mastery, NG+, factions & wanted state
var skill_ranks: Dictionary = {}
var synapse_points: Dictionary = {"weapons": 0, "armor": 0, "wildcard": 0}
var module_mastery: Dictionary = {}
var bestiary_log: Dictionary = {}
var ng_cycle: int = 0
var discovered_tiers: Array[int] = [1]
var defeated_warlords: Array[String] = []
var mindvirus_spores: int = 0
var voidic_gas: float = 0.0
var recursion_cube_unlocked: bool = false
var singularity_drive_mk: int = 0
var hull_skin: String = "default"
var collected_figures: Dictionary = {}
var unlocked_lore: Dictionary = {}
var seed_defeated: bool = false
var seed_defeated_count: int = 0
var aleph_clears: int = 0
var has_aleph_skin: bool = false
var bestiary_riddle_flags: Dictionary = {}
var singularity_spool_remaining_s: float = 0.0
var singularity_cd_remaining_s: float = 0.0
var pending_tier_warp: int = 0
var charted_sectors: Dictionary = {}
var chart_rewards_claimed: Dictionary = {}
var crt_enabled: bool = true
var crt_intensity: float = 1.0
var screen_shake_enabled: bool = true
var high_contrast_hud: bool = false
var font_scale: float = 1.0
var overdrive_slots: Dictionary = {}

var world_tier: int:
	get:
		return current_tier
	set(v):
		current_tier = maxi(1, v)

var world_sublevel: int:
	get:
		return current_sublevel
	set(v):
		current_sublevel = maxi(0, v)

var aleph_skin: bool:
	get:
		return hull_skin == "aleph" or has_aleph_skin

var aleph_cleared: bool:
	get:
		return aleph_clears > 0
var faction_standing: Dictionary = {
	"drifters": 0,
	"corsairs": 0,
	"recursive_dominion": 0,
	"null_covenant": 0,
	"voidbound_clans": 0,
}
var wanted_bounty: int = 0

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
	var prev_tier := current_tier
	var t0 := Time.get_ticks_msec()
	current_tier = maxi(1, t)
	current_sublevel = clampi(s, 0, WorldLawsScript.sublevel_count(current_tier) - 1)
	if prev_tier != current_tier:
		drop_tier_contracts(current_tier)
	prev_tier = prev_tier
	if not discovered_tiers.has(current_tier):
		discovered_tiers.append(current_tier)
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
	if singularity_cd_remaining_s > 0.0:
		singularity_cd_remaining_s = maxf(0.0, singularity_cd_remaining_s - delta)
	if singularity_spool_remaining_s > 0.0:
		singularity_spool_remaining_s = maxf(0.0, singularity_spool_remaining_s - delta)
	if docked:
		return
	stats["duration_s"] = float(stats.get("duration_s", 0.0)) + delta
	if descent_active:
		return
	_route_t += delta
	if _route_t >= ROUTE_SAMPLE_S:
		_route_t = 0.0
		var sub := _sub()
		if sub:
			route.append(sub.position)
			stats["max_dist_m"] = maxf(float(stats.get("max_dist_m", 0.0)), sub.position.distance_to(station_pos) / PX)


func _sub() -> Node2D:
	var tree := get_tree()
	return tree.get_first_node_in_group("player_sub") as Node2D if tree != null else null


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
	stats["ore_mined"] = int(stats.get("ore_mined", 0)) + amount
	add_xp(maxi(4, amount * 4 * MineralDBScript.tier_for(mid)), "mining")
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


const ALL_BOW_WEAPONS := [
	"dart", "pulse_laser", "sonic_emitter",
	"lattice_torpedo", "railspike_driver", "depth_charge", "harpoon_gun",
	"plasma_lance", "julia_projector", "resonance_cannon", "arc_tether",
	"entropy_ray", "recursion_cannon", "voidic_siphon",
]


## Active bow weapons available to cycle; advanced mounts unlock when fitted.
func available_weapons() -> Array[String]:
	var list: Array[String] = ["dart", "pulse_laser"]
	for wid in ALL_BOW_WEAPONS:
		if wid == "dart" or wid == "pulse_laser":
			continue
		if wid in fitted_modules or equipped_weapon == wid:
			list.append(wid)
	return list


## Cycles active weapon across available bow weapons.
func toggle_weapon() -> String:
	var list := available_weapons()
	var idx := list.find(equipped_weapon)
	equipped_weapon = list[(idx + 1) % list.size()] if idx >= 0 else list[0]
	weapon_toggled.emit(equipped_weapon)
	return equipped_weapon


## Human-readable weapon label for dock/fitting/toast UI.
func weapon_label(id: String) -> String:
	match id:
		"pulse_laser":
			return "Pulse Laser (Energy)"
		"sonic_emitter":
			return "Sonic Emitter (AoE Stun)"
		"lattice_torpedo":
			return "Lattice Torpedo (Explosive)"
		"railspike_driver":
			return "Railspike Driver (Kinetic)"
		"depth_charge":
			return "Depth Charge Rack (Explosive)"
		"harpoon_gun":
			return "Harpoon Gun (Tether)"
		"plasma_lance":
			return "Plasma Lance (Thermal)"
		"julia_projector":
			return "Julia Projector (Desperation)"
		"resonance_cannon":
			return "Resonance Cannon (Cone)"
		"arc_tether":
			return "Arc Tether (Ionic Chain)"
		"entropy_ray":
			return "Entropy Ray (Entropic)"
		"recursion_cannon":
			return "Recursion Cannon (Split)"
		"voidic_siphon":
			return "Voidic Siphon (Harvester)"
		_:
			return "Dart Tube (Kinetic)"


## Short HUD/button tag for active weapon.
func weapon_short_label(id: String) -> String:
	match id:
		"pulse_laser":
			return "LASER"
		"sonic_emitter":
			return "SONIC"
		"lattice_torpedo":
			return "LATTICE"
		"railspike_driver":
			return "RAIL"
		"depth_charge":
			return "CHARGE"
		"harpoon_gun":
			return "HARPOON"
		"plasma_lance":
			return "PLASMA"
		"julia_projector":
			return "JULIA"
		"resonance_cannon":
			return "RESONANCE"
		"arc_tether":
			return "ARC"
		"entropy_ray":
			return "ENTROPY"
		"recursion_cannon":
			return "RECUR"
		"voidic_siphon":
			return "SIPHON"
		_:
			return "DART"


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
	last_damage_source = source
	var by: Dictionary = stats.damage_by_source
	by[source] = by.get(source, 0.0) + amount


# ── Wallet / Bank Qbits, Standing & Contracts ────────────────────────────────

## Add Qbits to carried wallet (lost on death unless banked at Station).
func add_wallet_qbits(amount: int) -> void:
	if amount <= 0:
		return
	wallet_qbits += amount
	wallet_changed.emit(wallet_qbits)


## Spend Qbits from carried wallet (e.g. Peddler trades at sea).
func spend_wallet_qbits(amount: int) -> bool:
	if amount < 0 or wallet_qbits < amount:
		return false
	wallet_qbits -= amount
	wallet_changed.emit(wallet_qbits)
	return true


## Deposit all wallet Qbits safely into Station bank.
func bank_wallet_qbits() -> int:
	if wallet_qbits <= 0:
		return 0
	var moved := wallet_qbits
	qbits += moved
	wallet_qbits = 0
	wallet_changed.emit(wallet_qbits)
	qbits_changed.emit(qbits)
	return moved


## True while docked at a Benthic Station (not a Habitation Pod): the only place
## the Station Bank is reachable (§6.1, §8.4).
func at_station_bank() -> bool:
	return docked and dock_kind == "station"


## Station Bank teller: move up to `amount` Qbits from the wallet into the bank.
## Returns the Qbits actually moved (0 away from a Station).
func deposit_qbits(amount: int) -> int:
	if not at_station_bank():
		return 0
	var moved := clampi(amount, 0, wallet_qbits)
	if moved == 0:
		return 0
	wallet_qbits -= moved
	qbits += moved
	wallet_changed.emit(wallet_qbits)
	qbits_changed.emit(qbits)
	return moved


## Station Bank teller: move up to `amount` banked Qbits into the carried wallet,
## where they can pay Peddlers and tolls at sea but are lost on death.
## Returns the Qbits actually moved (0 away from a Station).
func withdraw_qbits(amount: int) -> int:
	if not at_station_bank():
		return 0
	var moved := clampi(amount, 0, qbits)
	if moved == 0:
		return 0
	qbits -= moved
	wallet_qbits += moved
	wallet_changed.emit(wallet_qbits)
	qbits_changed.emit(qbits)
	return moved


## Drop local/tier contracts whenever changing tier; Honor Guard cross-tier chains persist.
func drop_tier_contracts(new_tier: int) -> int:
	if active_contracts.is_empty():
		return 0
	var kept: Array[Dictionary] = []
	var dropped := 0
	for c in active_contracts:
		if bool(c.get("cross_tier", false)) or int(c.get("tier", new_tier)) == new_tier:
			kept.append(c)
		else:
			dropped += 1
	if dropped > 0:
		active_contracts = kept
		contracts_changed.emit()
	return dropped


func adjust_standing(delta_drifter: int, delta_align: int) -> void:
	drifter_standing = clampi(drifter_standing + delta_drifter, -100, 100)
	faction_standing["drifters"] = drifter_standing
	if faction_pirate_locked:
		# Faction Enforcement: Honor Guard oath caps alignment cleanly below Corsair territory.
		alignment = clampi(alignment + delta_align, -100, 0)
	else:
		alignment = clampi(alignment + delta_align, -100, 100)
	standing_changed.emit()


## Adjust Explorer (-100) <-> Outlaw (+100) alignment, respecting Honor Guard lockout.
func adjust_alignment(delta: int) -> String:
	if faction_pirate_locked:
		alignment = clampi(alignment + delta, -100, 0)
	else:
		alignment = clampi(alignment + delta, -100, 100)
	standing_changed.emit()
	return alignment_rank()


## Current Alignment Rank label per GDD §17.7.
func alignment_rank() -> String:
	if alignment <= -61:
		return "Explorer"
	if alignment <= -21:
		return "Pathfinder"
	if alignment <= 20:
		return "Diver"
	if alignment <= 60:
		return "Corsair"
	return "Outlaw"


## Station price multiplier from Alignment Rank (GDD §17.7).
func price_multiplier() -> float:
	match alignment_rank():
		"Explorer":
			return 0.85
		"Pathfinder":
			return 0.93
		"Corsair", "Outlaw":
			return 1.15
		_:
			return 1.0


## Adjust standing for any faction ("drifters", "corsairs", "recursive_dominion", "null_covenant", "voidbound_clans").
func adjust_faction_standing(faction_id: String, delta: int) -> int:
	var val := clampi(int(faction_standing.get(faction_id, 0)) + delta, -100, 100)
	faction_standing[faction_id] = val
	if faction_id == "drifters":
		drifter_standing = val
	standing_changed.emit()
	return val


## Increase Wanted Bounty for Outlaw acts (GDD §17.7).
func add_wanted_bounty(amount: int) -> int:
	if amount <= 0:
		return wanted_bounty
	wanted_bounty += amount
	standing_changed.emit()
	return wanted_bounty


## Pay off active Wanted Bounty at a haven fence or station amnesty terminal.
func pay_bounty(use_wallet: bool = false) -> Dictionary:
	if wanted_bounty <= 0:
		return {"ok": false, "reason": "No active bounty."}
	var cost := wanted_bounty
	if use_wallet:
		if wallet_qbits < cost:
			return {"ok": false, "reason": "Need %d Wallet Qbits to clear bounty." % cost}
		wallet_qbits -= cost
		wallet_changed.emit(wallet_qbits)
	else:
		if qbits + wallet_qbits < cost:
			return {"ok": false, "reason": "Need %d Qbits to clear bounty." % cost}
		var from_bank := mini(qbits, cost)
		var from_wallet := cost - from_bank
		if from_bank > 0:
			qbits -= from_bank
			qbits_changed.emit(qbits)
		if from_wallet > 0:
			wallet_qbits -= from_wallet
			wallet_changed.emit(wallet_qbits)
	wanted_bounty = 0
	standing_changed.emit()
	return {"ok": true, "paid": cost}


## Record bestiary scan/kill counts (GDD §19.1: weakness unlocks at 3 scans or 5 kills).
func record_bestiary(eid: String, scanned: bool = false, killed: bool = false) -> Dictionary:
	if eid == "":
		return {}
	var entry: Dictionary = (bestiary_log.get(eid, {"scans": 0, "kills": 0}) as Dictionary).duplicate()
	if scanned:
		entry["scans"] = int(entry.get("scans", 0)) + 1
	if killed:
		entry["kills"] = int(entry.get("kills", 0)) + 1
	entry["weakness_unlocked"] = int(entry.get("scans", 0)) >= 3 or int(entry.get("kills", 0)) >= 5
	bestiary_log[eid] = entry
	return entry


## Highest Clearance Tier discovered in the current cycle.
func clearance_tier() -> int:
	var best := maxi(1, current_tier)
	for t in discovered_tiers:
		best = maxi(best, int(t))
	return best


## Permanent +7% multiplicative Recursion Bonus per completed NG+ cycle (GDD §18.2).
func recursion_bonus() -> float:
	return pow(1.07, float(maxi(0, ng_cycle)))


func _mastery_tree_for(family_id: String, explicit_tree: String = "") -> String:
	if explicit_tree in ["weapons", "armor", "wildcard"]:
		return explicit_tree
	var mod_spec := ModuleDef.get_module(family_id)
	if mod_spec != null:
		match mod_spec.slot:
			"high":
				return "weapons"
			"low":
				return "armor"
			"mid":
				return "wildcard"
	var fid := family_id.to_lower()
	for kw in ["torpedo", "dart", "rail", "plasma", "laser", "arc", "lance", "cannon", "sonic", "harpoon", "gun", "weapon"]:
		if fid.contains(kw):
			return "weapons"
	for kw in ["shield", "armor", "armour", "plat", "bulkhead", "repair", "hardener", "membrane", "firewall", "hull"]:
		if fid.contains(kw):
			return "armor"
	return "wildcard"


## Grant Module Mastery XP (GDD §15.1): +2% primary stat & +1 Synapse Point per level,
## capped at the player's Clearance Tier (5 levels per NG+ tier band).
func grant_mastery_xp(family_id: String, xp_amt: int, explicit_tree: String = "") -> Dictionary:
	if family_id == "" or xp_amt <= 0:
		return {}
	var tree := _mastery_tree_for(family_id, explicit_tree)
	var entry: Dictionary = (module_mastery.get(family_id, {"level": 0, "xp": 0, "tree": tree}) as Dictionary).duplicate()
	var lvl := int(entry.get("level", 0))
	var xp := int(entry.get("xp", 0)) + xp_amt
	var cap := clearance_tier()
	var gained := 0
	while lvl < cap:
		var need := 100 * (lvl + 1)
		if xp < need:
			break
		xp -= need
		lvl += 1
		gained += 1
		synapse_points[tree] = int(synapse_points.get(tree, 0)) + 1
	if lvl >= cap:
		xp = mini(xp, 100 * (lvl + 1) - 1)
	entry["level"] = lvl
	entry["xp"] = xp
	entry["tree"] = tree
	module_mastery[family_id] = entry
	if gained > 0:
		_sync_player_sub()
		pilot_changed.emit()
	return {
		"family_id": family_id,
		"tree": tree,
		"level": lvl,
		"xp": xp,
		"gained_levels": gained,
		"stat_bonus": 0.02 * float(lvl),
		"capped": lvl >= cap,
	}


## Unlock a Skill Tree node (GDD §15.1-15.5) spending 1 Synapse Point in `tree`.
func unlock_skill_node(tree: String, branch: String, row: int) -> Dictionary:
	if not (tree in ["weapons", "armor", "wildcard"]):
		return {"ok": false, "reason": "Unknown skill tree '%s'." % tree}
	if branch == "" or row < 1:
		return {"ok": false, "reason": "Invalid branch or row."}
	if row > clearance_tier():
		return {"ok": false, "reason": "Row %d requires Clearance Tier %d." % [row, row]}
	var key := "%s:%s:%d" % [tree, branch, row]
	if int(skill_ranks.get(key, 0)) > 0:
		return {"ok": false, "reason": "Node '%s' already unlocked." % key}
	if row > 1:
		var prev_key := "%s:%s:%d" % [tree, branch, row - 1]
		if int(skill_ranks.get(prev_key, 0)) <= 0:
			return {"ok": false, "reason": "Unlock row %d in '%s' first." % [row - 1, branch]}
	var avail := int(synapse_points.get(tree, 0))
	if avail < 1:
		return {"ok": false, "reason": "No %s Synapse Points available." % tree.capitalize()}
	synapse_points[tree] = avail - 1
	skill_ranks[key] = 1
	_sync_player_sub()
	pilot_changed.emit()
	return {"ok": true, "node": key, "tree": tree, "branch": branch, "row": row, "rank": 1}


func has_skill_node(tree: String, branch: String, row: int) -> bool:
	return int(skill_ranks.get("%s:%s:%d" % [tree, branch, row], 0)) > 0


## Grant a module item dict into station/cargo storage with a unique id.
func grant_module_item(item: Dictionary) -> Dictionary:
	var rec := item.duplicate(true)
	rec["uid"] = _next_item_uid
	_next_item_uid += 1
	stored_modules.append(rec)
	inventory_changed.emit()
	return rec


func remove_stored_module(uid: int) -> Dictionary:
	for i in stored_modules.size():
		if int(stored_modules[i].get("uid", -1)) == uid:
			var removed := stored_modules[i]
			stored_modules.remove_at(i)
			inventory_changed.emit()
			return removed
	return {}


func steal_random_fitted_module() -> String:
	if fitted_modules.is_empty():
		return ""
	var idx := randi() % fitted_modules.size()
	var mod_id := String(fitted_modules[idx])
	fitted_modules.remove_at(idx)
	if idx < fitted_items.size():
		fitted_items.remove_at(idx)
	if mod_id == "sonic_emitter" and equipped_weapon == "sonic_emitter" and not ("sonic_emitter" in fitted_modules):
		equipped_weapon = "dart"
	inventory_changed.emit()
	return mod_id


# ── Artifact Dives & Restore Beacons (GDD §5, §7.2, §7.4) ────────────────────

func grant_artifact(art: Dictionary) -> Dictionary:
	var rec := art.duplicate(true)
	if not rec.has("uid"):
		rec["uid"] = _next_item_uid
		_next_item_uid += 1
	if str(rec.get("label", "")) == "":
		rec["label"] = ArtifactSystemScript.describe_artifact(rec)
	if str(rec.get("sonar_summary", "")) == "":
		rec["sonar_summary"] = ArtifactSystemScript.sonar_modifier_summary(rec.get("modifiers", []))
	stored_artifacts.append(rec)
	artifact_changed.emit()
	inventory_changed.emit()
	return rec


func in_artifact() -> bool:
	return not active_artifact.is_empty()


func is_in_artifact() -> bool:
	return in_artifact()


func _consume_stored_artifact(art: Dictionary) -> bool:
	var src_uid := int(art.get("_source_uid", art.get("uid", -1)))
	if src_uid >= 0:
		for i in stored_artifacts.size():
			if int(stored_artifacts[i].get("uid", -1)) == src_uid:
				stored_artifacts.remove_at(i)
				return true
	var art_id := str(art.get("id", ""))
	if art_id != "":
		for i in stored_artifacts.size():
			if str(stored_artifacts[i].get("id", "")) == art_id:
				stored_artifacts.remove_at(i)
				return true
	return false


func enter_artifact(idx_or_art, return_pos: Vector2, is_nested: bool = false) -> Dictionary:
	var art: Dictionary = {}
	if idx_or_art is int:
		var idx := int(idx_or_art)
		if idx < 0 or idx >= stored_artifacts.size():
			return {"ok": false, "reason": "Invalid artifact index %d." % idx}
		art = stored_artifacts[idx].duplicate(true)
		art["_source_uid"] = int(art.get("uid", -1))
	elif idx_or_art is Dictionary:
		if (idx_or_art as Dictionary).is_empty():
			return {"ok": false, "reason": "Artifact key dictionary is empty."}
		art = (idx_or_art as Dictionary).duplicate(true)
		if art.has("uid"):
			art["_source_uid"] = int(art.get("uid", -1))
	else:
		return {"ok": false, "reason": "Unsupported artifact key argument."}

	if in_artifact():
		if not is_nested:
			return {"ok": false, "reason": "Already inside an active Artifact Dive."}
		artifact_stack.append({
			"artifact": active_artifact.duplicate(true),
			"restore_beacon": restore_beacon.duplicate(true),
			"entry_snapshot": artifact_entry_snapshot.duplicate(true),
			"return_pos_x": return_pos.x,
			"return_pos_y": return_pos.y,
		})

	var entry_snap := ArtifactSystemScript.make_restore_snapshot(self, 0, return_pos, false)
	entry_snap["return_pos_x"] = return_pos.x
	entry_snap["return_pos_y"] = return_pos.y
	entry_snap["return_tier"] = current_tier
	entry_snap["return_sublevel"] = current_sublevel

	art["current_stratum"] = 1
	art["mods_summary"] = ArtifactSystemScript.modifier_summary(art.get("modifiers", []))
	art["return_pos_x"] = return_pos.x
	art["return_pos_y"] = return_pos.y

	artifact_entry_snapshot = entry_snap
	restore_beacon = {}
	active_artifact = art
	if not is_nested:
		var is_el := bool(art.get("elite", false)) or bool(art.get("re_diveable", false))
		if not is_el:
			_consume_stored_artifact(art)
	artifact_changed.emit()
	return {"ok": true, "artifact": active_artifact, "nested": is_nested}


func plant_restore_beacon(stratum: int, sub_pos: Vector2, free_shrine: bool = false) -> Dictionary:
	if not in_artifact():
		return {"ok": false, "reason": "Restore Beacons can only be planted inside an Artifact Dive."}
	var mods: Array = active_artifact.get("modifiers", [])
	var is_free := free_shrine or bool(ArtifactSystemScript.modifier_summary(mods).get("temporal_fray", false))
	if not is_free:
		var anchors := int(consumables.get("temporal_anchor", 0))
		if anchors <= 0:
			return {"ok": false, "reason": "No Temporal Anchors remaining to plant Restore Beacon."}
		consumables["temporal_anchor"] = anchors - 1
	restore_beacon = ArtifactSystemScript.make_restore_snapshot(self, stratum, sub_pos, is_free)
	inventory_changed.emit()
	artifact_changed.emit()
	return {"ok": true, "beacon": restore_beacon, "free": is_free}


func extract_artifact(clean_completion: bool = true) -> Dictionary:
	if not in_artifact():
		return {"ok": false, "reason": "Not currently inside an Artifact Dive."}
	var finished_art := active_artifact.duplicate(true)
	var is_elite := bool(finished_art.get("elite", false)) or bool(finished_art.get("re_diveable", false))
	var consumed := false
	if not is_elite:
		consumed = _consume_stored_artifact(finished_art)
	var ret_pos := Vector2(
		float(finished_art.get("return_pos_x", station_pos.x)),
		float(finished_art.get("return_pos_y", station_pos.y))
	)
	if not artifact_stack.is_empty():
		var parent: Dictionary = artifact_stack.pop_back()
		active_artifact = (parent.get("artifact", {}) as Dictionary).duplicate(true)
		restore_beacon = (parent.get("restore_beacon", {}) as Dictionary).duplicate(true)
		artifact_entry_snapshot = (parent.get("entry_snapshot", {}) as Dictionary).duplicate(true)
		ret_pos = Vector2(float(parent.get("return_pos_x", ret_pos.x)), float(parent.get("return_pos_y", ret_pos.y)))
	else:
		active_artifact = {}
		restore_beacon = {}
		artifact_entry_snapshot = {}

	var sub := _sub()
	if sub != null:
		sub.position = ret_pos
	if clean_completion:
		add_xp(50 * clampi(int(finished_art.get("tier", 1)), 1, 5), "artifact")
	artifact_changed.emit()
	inventory_changed.emit()
	return {
		"ok": true,
		"clean": clean_completion,
		"artifact": finished_art,
		"consumed": consumed,
		"elite": is_elite,
		"return_pos": ret_pos,
		"nested_remaining": artifact_stack.size(),
	}


func handle_artifact_death() -> Dictionary:
	if not in_artifact():
		return {"ok": false, "in_artifact": false, "reason": "Not inside an active Artifact Dive."}

	if not restore_beacon.is_empty():
		var snap := restore_beacon.duplicate(true)
		ArtifactSystemScript.restore_snapshot_to_game(self, snap)
		var b_stratum := int(snap.get("stratum", 1))
		var b_pos := Vector2(float(snap.get("pos_x", 0.0)), float(snap.get("pos_y", 0.0)))
		active_artifact["current_stratum"] = b_stratum
		restore_beacon = {}
		var sub := _sub()
		if sub != null and sub.has_method("respawn_at"):
			sub.call("respawn_at", b_pos)
		_sync_player_sub()
		cargo_changed.emit(cargo_ore)
		wallet_changed.emit(wallet_qbits)
		crystals_changed.emit(data_crystals)
		inventory_changed.emit()
		artifact_changed.emit()
		return {
			"ok": true,
			"restored_from": "restore_beacon",
			"stratum": b_stratum,
			"pos": b_pos,
			"in_artifact": true,
			"consumed_artifact": false,
		}

	var failed_art := active_artifact.duplicate(true)
	var is_elite := bool(failed_art.get("elite", false)) or bool(failed_art.get("re_diveable", false))
	var consumed := false
	if not is_elite:
		consumed = _consume_stored_artifact(failed_art)

	var ret_pos := Vector2(
		float(artifact_entry_snapshot.get("return_pos_x", station_pos.x)),
		float(artifact_entry_snapshot.get("return_pos_y", station_pos.y))
	)
	ArtifactSystemScript.restore_snapshot_to_game(self, artifact_entry_snapshot)
	active_artifact = {}
	artifact_stack.clear()
	restore_beacon = {}
	artifact_entry_snapshot = {}

	var sub := _sub()
	if sub != null and sub.has_method("respawn_at"):
		sub.call("respawn_at", ret_pos)
	_sync_player_sub()
	cargo_changed.emit(cargo_ore)
	wallet_changed.emit(wallet_qbits)
	crystals_changed.emit(data_crystals)
	inventory_changed.emit()
	artifact_changed.emit()
	return {
		"ok": true,
		"restored_from": "entry_snapshot",
		"in_artifact": false,
		"consumed_artifact": consumed,
		"elite": is_elite,
		"artifact": failed_art,
		"return_pos": ret_pos,
	}


# ── Expedition lifecycle ─────────────────────────────────────────────────────

func _begin_expedition() -> void:
	expedition_index += 1
	route = PackedVector2Array()
	_route_t = 0.0
	stats = {
		"expedition": expedition_index, "tide": tide, "upgrade": upgrade,
		"duration_s": 0.0, "ore_mined": 0, "ore_sold": 0, "qbits_earned": 0,
		"minerals_sold": {}, "crystals": data_crystals.duplicate(true),
		"damage_taken": 0.0, "damage_by_source": {}, "krill_killed": 0, "barracuda_killed": 0,
		"locks_attempted": 0, "locks_completed": 0, "locks_timed_out": 0,
		"locks_abandoned": 0, "perfect_locks": 0, "sonar_pings": 0,
		"darts_fired": 0, "sonic_pulses_fired": 0, "deaths": 0, "max_dist_m": 0.0,
		"deposits_found": [], "death_positions": [], "outcome": "",
	}


## Called on docking (outcome "docked") or death (outcome "died").
func finish_expedition(outcome: String) -> Dictionary:
	stats.outcome = outcome
	if outcome == "died":
		stats.deaths += 1
		stats["wallet_lost"] = wallet_qbits
		stats["last_killer"] = last_damage_source
		var sub := _sub()
		if sub:
			stats.death_positions.append([snappedf(sub.position.x / PX, 0.1), snappedf(sub.position.y / PX, 0.1)])
		stats.minerals_sold = {}
		wallet_qbits = 0
		_clear_cargo()
		if last_damage_source == "npc_diver":
			var stolen := steal_random_fitted_module()
			stats["stolen_module"] = stolen
			if stolen != "":
				grudges.append({
					"tier": current_tier,
					"module_id": stolen,
					"bounty_qb": int(round(150.0 * pow(1.55, float(maxi(0, current_tier - 1))))),
					"expeditions": 0,
				})
		elif last_damage_source == "mindvirus":
			# Mindvirus devours the hull itself and its fitted modules (GDD §7.3, §24).
			stats["hull_devoured"] = true
			stats["devoured_hull_id"] = hull_id
			stats["devoured_modules"] = Array(fitted_modules).duplicate()
			fitted_modules.clear()
			fitted_items.clear()
			if equipped_weapon == "sonic_emitter":
				equipped_weapon = "dart"
			if hull_id != "diver_mk1":
				owned_hulls.erase(hull_id)
				if not owned_hulls.has("diver_mk1"):
					owned_hulls.append("diver_mk1")
				hull_id = "diver_mk1"
			else:
				if not owned_hulls.has("diver_mk1"):
					owned_hulls.append("diver_mk1")
				hull_id = "diver_mk1"
			inventory_changed.emit()
	else:
		var sale := _compute_cargo_sale()
		var earned: int = sale.earned
		var wallet_banked := wallet_qbits
		stats.ore_sold = int(sale.units)
		stats.minerals_sold = sale.sold
		stats.qbits_earned = earned
		stats["wallet_banked"] = wallet_banked
		qbits += earned + wallet_banked
		wallet_qbits = 0
		_clear_cargo()
		if earned > 0:
			add_xp(maxi(10, roundi(float(earned) * 0.15)), "haul")
	last_damage_source = ""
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
	wallet_changed.emit(wallet_qbits)
	qbits_changed.emit(qbits)
	expedition_finished.emit(summary)
	docked = true
	dock_kind = "station"
	docked_pod = {}
	if active_slot >= 1 and active_slot <= NUM_SAVE_SLOTS:
		save_slot(active_slot)
	return summary


## Undock: the Tide turns and a new expedition begins.
func undock() -> void:
	tide += 1
	docked = false
	dock_kind = "station"
	docked_pod = {}
	dock_kind = "station"
	docked_pod = {}
	undocked_at_ms = Time.get_ticks_msec()
	_begin_expedition()
	if active_slot >= 1 and active_slot <= NUM_SAVE_SLOTS:
		save_slot(active_slot)
	tide_turned.emit(tide)


## Dock at a mid-traversal Habitation Pod for refitting without ending the expedition or turning the Tide.
func dock_pod(pod: Dictionary = {}) -> void:
	docked = true
	dock_kind = "pod"
	docked_pod = pod.duplicate(true)
	pod_docked.emit(docked_pod)


## Undock from a Habitation Pod and resume traversal without turning the Tide.
func undock_pod() -> void:
	docked = false
	dock_kind = "station"
	docked_pod = {}
	dock_kind = "station"
	docked_pod = {}
	undocked_at_ms = Time.get_ticks_msec()
	if active_slot >= 1 and active_slot <= NUM_SAVE_SLOTS:
		save_slot(active_slot)
	pod_undocked.emit()


# ── Save / Load (3 persistent slots: user://saves/slot_1..3.json) ────────────

func _slot_path(slot_idx: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, clampi(slot_idx, 1, NUM_SAVE_SLOTS)]


func reset_new_game(slot_idx: int, new_seed: float = 1337.0) -> void:
	active_slot = clampi(slot_idx, 1, NUM_SAVE_SLOTS)
	world_seed = new_seed
	tide = 0
	qbits = 0
	wallet_qbits = 0
	_clear_cargo()
	data_crystals = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	equipped_weapon = "dart"
	hull_id = "diver_mk1"
	owned_hulls = ["diver_mk1"]
	fitted_modules.clear()
	fitted_items.clear()
	stored_modules.clear()
	stored_lemmas.clear()
	stored_artifacts.clear()
	active_artifact.clear()
	artifact_stack.clear()
	restore_beacon.clear()
	artifact_entry_snapshot.clear()
	consumables = {"charge_cell": 1, "analysis_ping": 1, "temporal_anchor": 1}
	descent_active = false
	tutorial_completed = false
	bound_blueprints.clear()
	darts = MAX_DARTS
	upgrade = ""
	expedition_index = 0
	docked = false
	dock_kind = "station"
	docked_pod = {}
	drifter_standing = 0
	alignment = 0
	faction_pirate_locked = false
	active_contracts.clear()
	agent_chains.clear()
	grudges.clear()
	last_damage_source = ""
	_next_item_uid = 1
	pilot_level = 1
	pilot_xp = 0
	pilot_unspent = 0
	pilot_attrs = {"hull": 0, "drive": 0, "sync": 0, "cognition": 0}
	skill_ranks.clear()
	synapse_points = {"weapons": 0, "armor": 0, "wildcard": 0}
	module_mastery.clear()
	bestiary_log.clear()
	ng_cycle = 0
	discovered_tiers = [1]
	defeated_warlords.clear()
	mindvirus_spores = 0
	voidic_gas = 0.0
	recursion_cube_unlocked = false
	singularity_drive_mk = 0
	hull_skin = "default"
	collected_figures.clear()
	unlocked_lore.clear()
	seed_defeated = false
	seed_defeated_count = 0
	aleph_clears = 0
	has_aleph_skin = false
	bestiary_riddle_flags.clear()
	singularity_spool_remaining_s = 0.0
	singularity_cd_remaining_s = 0.0
	pending_tier_warp = 0
	faction_standing = {"drifters": 0, "corsairs": 0, "recursive_dominion": 0, "null_covenant": 0, "voidbound_clans": 0}
	wanted_bounty = 0
	last_route = PackedVector2Array()
	last_deaths = PackedVector2Array()
	last_deposits = PackedVector2Array()
	build_disc(1, 1)
	_begin_expedition()
	save_slot(active_slot)
	qbits_changed.emit(qbits)
	wallet_changed.emit(wallet_qbits)
	contracts_changed.emit()
	inventory_changed.emit()
	artifact_changed.emit()
	pilot_changed.emit()


static func _persist_default() -> bool:
	var args := OS.get_cmdline_args()
	return not ("-s" in args or "--script" in args or "--no-persist" in OS.get_cmdline_user_args())


func save_slot(slot_idx: int = -1) -> bool:
	var s := active_slot if slot_idx < 1 else clampi(slot_idx, 1, NUM_SAVE_SLOTS)
	if s < 1 or not persist_enabled:
		return false
	active_slot = s
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var crystals_out := {}
	for k in data_crystals:
		crystals_out[str(k)] = int(data_crystals[k])
	var payload := {
		"version": 1,
		"slot": s,
		"timestamp": Time.get_datetime_string_from_system(),
		"world_seed": world_seed,
		"tide": tide,
		"current_tier": current_tier,
		"current_sublevel": current_sublevel,
		"qbits": qbits,
		"wallet_qbits": wallet_qbits,
		"cargo_minerals": cargo_minerals,
		"data_crystals": crystals_out,
		"equipped_weapon": equipped_weapon,
		"hull_id": hull_id,
		"owned_hulls": Array(owned_hulls),
		"fitted_modules": Array(fitted_modules),
		"fitted_items": fitted_items,
		"stored_modules": stored_modules,
		"stored_lemmas": Array(stored_lemmas),
		"stored_artifacts": stored_artifacts,
		"consumables": consumables,
		"tutorial_completed": tutorial_completed,
		"bound_blueprints": Array(bound_blueprints),
		"upgrade": upgrade,
		"expedition_index": expedition_index,
		"drifter_standing": drifter_standing,
		"alignment": alignment,
		"faction_pirate_locked": faction_pirate_locked,
		"active_contracts": active_contracts,
		"agent_chains": agent_chains,
		"grudges": grudges,
		"next_item_uid": _next_item_uid,
		"pilot_level": pilot_level,
		"pilot_xp": pilot_xp,
		"pilot_unspent": pilot_unspent,
		"pilot_attrs": pilot_attrs,
		"skill_ranks": skill_ranks,
		"synapse_points": synapse_points,
		"module_mastery": module_mastery,
		"bestiary_log": bestiary_log,
		"ng_cycle": ng_cycle,
		"discovered_tiers": Array(discovered_tiers),
		"defeated_warlords": Array(defeated_warlords),
		"mindvirus_spores": mindvirus_spores,
		"voidic_gas": voidic_gas,
		"recursion_cube_unlocked": recursion_cube_unlocked,
		"singularity_drive_mk": singularity_drive_mk,
		"hull_skin": hull_skin,
		"collected_figures": collected_figures.duplicate(true),
		"unlocked_lore": unlocked_lore.duplicate(true),
		"seed_defeated": seed_defeated,
		"seed_defeated_count": seed_defeated_count,
		"aleph_clears": aleph_clears,
		"has_aleph_skin": has_aleph_skin,
		"bestiary_riddle_flags": bestiary_riddle_flags.duplicate(true),
		"singularity_cd_remaining_s": singularity_cd_remaining_s,
		"faction_standing": faction_standing,
		"wanted_bounty": wanted_bounty,
		"charted_sectors": charted_sectors.duplicate(true),
		"chart_rewards_claimed": chart_rewards_claimed.duplicate(true),
		"crt_enabled": crt_enabled,
		"crt_intensity": crt_intensity,
		"screen_shake_enabled": screen_shake_enabled,
		"high_contrast_hud": high_contrast_hud,
		"font_scale": font_scale,
	}
	var path := _slot_path(s)
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.flush()
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path))
	if err != OK:
		var f2 := FileAccess.open(path, FileAccess.WRITE)
		if not f2:
			return false
		f2.store_string(JSON.stringify(payload, "  "))
	return true


func load_slot(slot_idx: int) -> bool:
	var s := clampi(slot_idx, 1, NUM_SAVE_SLOTS)
	var path := _slot_path(s)
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed
	active_slot = s
	world_seed = float(d.get("world_seed", 1337.0))
	tide = int(d.get("tide", 0))
	qbits = int(d.get("qbits", 0))
	wallet_qbits = int(d.get("wallet_qbits", 0))
	_clear_cargo()
	var cm: Variant = d.get("cargo_minerals", {})
	if cm is Dictionary:
		for mid in MineralDBScript.IDS:
			var q := int((cm as Dictionary).get(mid, 0))
			cargo_minerals[mid] = q
			cargo_ore += q
	data_crystals = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	var dc: Variant = d.get("data_crystals", {})
	if dc is Dictionary:
		for k in range(1, 6):
			data_crystals[k] = int((dc as Dictionary).get(str(k), (dc as Dictionary).get(k, 0)))
	equipped_weapon = str(d.get("equipped_weapon", "dart"))
	hull_id = str(d.get("hull_id", "diver_mk1"))
	owned_hulls.clear()
	for oh in d.get("owned_hulls", ["diver_mk1"]):
		owned_hulls.append(str(oh))
	if not owned_hulls.has("diver_mk1"):
		owned_hulls.append("diver_mk1")
	fitted_modules.clear()
	for fm in d.get("fitted_modules", []):
		fitted_modules.append(str(fm))
	fitted_items.clear()
	for fi in d.get("fitted_items", []):
		if fi is Dictionary:
			fitted_items.append(fi as Dictionary)
	stored_modules.clear()
	for sm in d.get("stored_modules", []):
		if sm is Dictionary:
			stored_modules.append(sm as Dictionary)
	stored_lemmas.clear()
	for sl in d.get("stored_lemmas", []):
		stored_lemmas.append(str(sl))
	stored_artifacts.clear()
	for sa in d.get("stored_artifacts", []):
		if sa is Dictionary:
			stored_artifacts.append((sa as Dictionary).duplicate(true))
	active_artifact.clear()
	artifact_stack.clear()
	restore_beacon.clear()
	artifact_entry_snapshot.clear()
	consumables = {"charge_cell": 1, "analysis_ping": 1, "temporal_anchor": 1}
	var cns: Variant = d.get("consumables", {})
	if cns is Dictionary:
		for ck in cns:
			consumables[str(ck)] = int((cns as Dictionary)[ck])
	tutorial_completed = bool(d.get("tutorial_completed", false))
	bound_blueprints.clear()
	for bp in d.get("bound_blueprints", []):
		bound_blueprints.append(str(bp))
	upgrade = str(d.get("upgrade", ""))
	expedition_index = int(d.get("expedition_index", 1))
	drifter_standing = int(d.get("drifter_standing", 0))
	alignment = int(d.get("alignment", 0))
	faction_pirate_locked = bool(d.get("faction_pirate_locked", false))
	active_contracts.clear()
	for ac in d.get("active_contracts", []):
		if ac is Dictionary:
			active_contracts.append(ac as Dictionary)
	agent_chains = d.get("agent_chains", {}).duplicate(true) if d.get("agent_chains") is Dictionary else {}
	grudges.clear()
	for gr in d.get("grudges", []):
		if gr is Dictionary:
			grudges.append(gr as Dictionary)
	_next_item_uid = maxi(1, int(d.get("next_item_uid", 1)))
	pilot_level = clampi(int(d.get("pilot_level", 1)), 1, PilotStatsScript.max_level(int(d.get("ng_cycle", 0))))
	pilot_xp = maxi(0, int(d.get("pilot_xp", 0)))
	pilot_unspent = maxi(0, int(d.get("pilot_unspent", 0)))
	pilot_attrs = PilotStatsScript.sanitize_attrs(d.get("pilot_attrs", {}))
	skill_ranks = (d.get("skill_ranks", {}) as Dictionary).duplicate(true) if d.get("skill_ranks") is Dictionary else {}
	synapse_points = {"weapons": 0, "armor": 0, "wildcard": 0}
	var sp_raw: Variant = d.get("synapse_points", {})
	if sp_raw is Dictionary:
		for sk in ["weapons", "armor", "wildcard"]:
			synapse_points[sk] = maxi(0, int((sp_raw as Dictionary).get(sk, 0)))
	module_mastery = (d.get("module_mastery", {}) as Dictionary).duplicate(true) if d.get("module_mastery") is Dictionary else {}
	bestiary_log = (d.get("bestiary_log", {}) as Dictionary).duplicate(true) if d.get("bestiary_log") is Dictionary else {}
	ng_cycle = maxi(0, int(d.get("ng_cycle", 0)))
	discovered_tiers.clear()
	for dt in d.get("discovered_tiers", [1]):
		var dt_i := maxi(1, int(dt))
		if not discovered_tiers.has(dt_i):
			discovered_tiers.append(dt_i)
	if not discovered_tiers.has(1):
		discovered_tiers.append(1)
	defeated_warlords.clear()
	for dw in d.get("defeated_warlords", []):
		defeated_warlords.append(str(dw))
	mindvirus_spores = maxi(0, int(d.get("mindvirus_spores", 0)))
	voidic_gas = maxf(0.0, float(d.get("voidic_gas", 0.0)))
	recursion_cube_unlocked = bool(d.get("recursion_cube_unlocked", false))
	singularity_drive_mk = maxi(0, int(d.get("singularity_drive_mk", 0)))
	var hs := str(d.get("hull_skin", "default"))
	hull_skin = hs if hs in ["default", "explorer", "outlaw", "aleph"] else "default"
	collected_figures = {}
	var cf_raw: Variant = d.get("collected_figures", {})
	if cf_raw is Dictionary:
		for fk in (cf_raw as Dictionary).keys():
			if bool((cf_raw as Dictionary)[fk]):
				collected_figures[str(fk)] = true
	unlocked_lore = {}
	var ul_raw: Variant = d.get("unlocked_lore", {})
	if ul_raw is Dictionary:
		for lk in (ul_raw as Dictionary).keys():
			if bool((ul_raw as Dictionary)[lk]):
				unlocked_lore[str(lk)] = true
	seed_defeated = bool(d.get("seed_defeated", false))
	seed_defeated_count = maxi(0, int(d.get("seed_defeated_count", 0)))
	aleph_clears = maxi(0, int(d.get("aleph_clears", 0)))
	has_aleph_skin = bool(d.get("has_aleph_skin", aleph_clears > 0 or hull_skin == "aleph"))
	bestiary_riddle_flags = (d.get("bestiary_riddle_flags", {}) as Dictionary).duplicate(true) if d.get("bestiary_riddle_flags") is Dictionary else {}
	singularity_spool_remaining_s = 0.0
	singularity_cd_remaining_s = maxf(0.0, float(d.get("singularity_cd_remaining_s", 0.0)))
	pending_tier_warp = 0
	faction_standing = {"drifters": drifter_standing, "corsairs": 0, "recursive_dominion": 0, "null_covenant": 0, "voidbound_clans": 0}
	var fs_raw: Variant = d.get("faction_standing", {})
	if fs_raw is Dictionary:
		for fk in faction_standing.keys():
			if (fs_raw as Dictionary).has(fk):
				faction_standing[fk] = clampi(int((fs_raw as Dictionary).get(fk, 0)), -100, 100)
	faction_standing["drifters"] = drifter_standing
	wanted_bounty = maxi(0, int(d.get("wanted_bounty", 0)))
	charted_sectors = (d.get("charted_sectors", {}) as Dictionary).duplicate(true) if d.get("charted_sectors") is Dictionary else {}
	chart_rewards_claimed = (d.get("chart_rewards_claimed", {}) as Dictionary).duplicate(true) if d.get("chart_rewards_claimed") is Dictionary else {}
	crt_enabled = bool(d.get("crt_enabled", true))
	crt_intensity = clampf(float(d.get("crt_intensity", 1.0)), 0.0, 1.0)
	screen_shake_enabled = bool(d.get("screen_shake_enabled", true))
	high_contrast_hud = bool(d.get("high_contrast_hud", false))
	font_scale = clampf(float(d.get("font_scale", 1.0)), 0.85, 1.35)
	docked = false
	dock_kind = "station"
	docked_pod = {}
	descent_active = false
	var target_t := int(d.get("current_tier", 1))
	var target_s := int(d.get("current_sublevel", 1))
	current_tier = target_t
	build_disc(target_t, target_s)
	_begin_expedition()
	qbits_changed.emit(qbits)
	wallet_changed.emit(wallet_qbits)
	contracts_changed.emit()
	inventory_changed.emit()
	artifact_changed.emit()
	pilot_changed.emit()
	return true


# ── Pilot XP, Attributes & Respec (GDD §14.8) ────────────────────────────────

func xp_to_next() -> int:
	return PilotStatsScript.xp_for_next_level(pilot_level)


## Grant pilot XP and apply any level-ups (+5 attribute points per level). Returns levels gained.
func add_xp(amount: int, _reason: String = "") -> int:
	if amount <= 0:
		return 0
	var cap := PilotStatsScript.max_level(0)
	if pilot_level >= cap:
		return 0
	pilot_xp += amount
	var gained := 0
	while pilot_level < cap:
		var need := PilotStatsScript.xp_for_next_level(pilot_level)
		if pilot_xp < need:
			break
		pilot_xp -= need
		pilot_level += 1
		pilot_unspent += PilotStatsScript.POINTS_PER_LEVEL
		gained += 1
	if stats.has("xp_earned"):
		stats["xp_earned"] = int(stats["xp_earned"]) + amount
	else:
		stats["xp_earned"] = amount
	if gained > 0:
		_sync_player_sub()
	pilot_changed.emit()
	return gained


## Spend `count` unspent attribute points on Hull, Drive, Sync, or Cognition.
func spend_attr(attr_id: String, count: int = 1) -> bool:
	if count <= 0 or not PilotStatsScript.ATTR_IDS.has(attr_id) or pilot_unspent < count:
		return false
	pilot_attrs[attr_id] = int(pilot_attrs.get(attr_id, 0)) + count
	pilot_unspent -= count
	_sync_player_sub()
	pilot_changed.emit()
	if docked and active_slot >= 1 and active_slot <= NUM_SAVE_SLOTS:
		save_slot(active_slot)
	return true


## Neural Recalibration (respec) at a Benthic Station: refund spent attribute points for Qbits.
func respec_pilot() -> Dictionary:
	if not at_station_bank():
		return {"ok": false, "reason": "Neural Recalibration is only available at a Benthic Station."}
	var spent := PilotStatsScript.total_spent(pilot_attrs)
	if spent <= 0:
		return {"ok": false, "reason": "No allocated pilot attribute points to reset."}
	var cost := PilotStatsScript.respec_cost(pilot_level)
	if qbits < cost:
		return {"ok": false, "reason": "Need %d Bank Qbits (have %d qb)." % [cost, qbits]}
	qbits -= cost
	pilot_attrs = {"hull": 0, "drive": 0, "sync": 0, "cognition": 0}
	pilot_unspent += spent
	_sync_player_sub()
	qbits_changed.emit(qbits)
	pilot_changed.emit()
	if active_slot >= 1 and active_slot <= NUM_SAVE_SLOTS:
		save_slot(active_slot)
	return {"ok": true, "cost": cost, "refunded": spent}


func _sync_player_sub() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var s := tree.get_first_node_in_group("player_sub")
	if s != null and s.has_method("refresh_fitting"):
		s.call("refresh_fitting")


func delete_slot(slot_idx: int) -> bool:
	var s := clampi(slot_idx, 1, NUM_SAVE_SLOTS)
	var path := _slot_path(s)
	if not persist_enabled or not FileAccess.file_exists(path):
		return false
	var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if active_slot == s:
		active_slot = 0
	return err == OK


func slot_summary(slot_idx: int) -> Dictionary:
	var s := clampi(slot_idx, 1, NUM_SAVE_SLOTS)
	var path := _slot_path(s)
	if not FileAccess.file_exists(path):
		return {"exists": false, "slot": s}
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {"exists": false, "slot": s}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return {"exists": false, "slot": s}
	var d: Dictionary = parsed
	var chains_done := 0
	var chains: Variant = d.get("agent_chains", {})
	if chains is Dictionary:
		for tkey in chains:
			var tdata: Variant = (chains as Dictionary)[tkey]
			if tdata is Dictionary:
				for role_list in ["specialists", "generalists"]:
					for ag in (tdata as Dictionary).get(role_list, []):
						if ag is Dictionary and bool((ag as Dictionary).get("completed", false)):
							chains_done += 1
	return {
		"exists": true,
		"slot": s,
		"world_seed": float(d.get("world_seed", 1337.0)),
		"tier": int(d.get("current_tier", 1)),
		"sublevel": int(d.get("current_sublevel", 1)),
		"hull_id": str(d.get("hull_id", "diver_mk1")),
		"qbits": int(d.get("qbits", 0)),
		"expedition": int(d.get("expedition_index", 1)),
		"tutorial_completed": bool(d.get("tutorial_completed", false)),
		"timestamp": str(d.get("timestamp", "")),
		"chains_done": chains_done,
	}


# ── Reliquary, Lore Archive, ALEPH-NULL, NG+ & Singularity Drive (GDD §18.2, §19) ──

## Collect a Cryptic Figure by ID (`"fig_000"`..`"fig_099"` or Seed aliases `"fig_seed_01..03"`). Returns true if newly collected.
func collect_figure(fid: String, silent := false) -> bool:
	var norm_id := fid
	match fid:
		"fig_seed_01":
			norm_id = "fig_097"
		"fig_seed_02":
			norm_id = "fig_098"
		"fig_seed_03":
			norm_id = "fig_099"
	if norm_id == "" or collected_figures.has(norm_id):
		return false
	if LoreReliquaryScript.get_figure(norm_id).is_empty():
		return false
	collected_figures[norm_id] = true
	if not silent:
		figure_collected.emit(norm_id, figure_count())
	return true


## Collect an uncollected Cryptic Figure in `category` (preferring `tier`). Returns its ID or "".
func collect_figure_by_category(category: String, tier: int = 1, rng_seed: int = 0) -> String:
	var figs := LoreReliquaryScript.CRYPTIC_FIGURES
	var target_t := 6 if category == "seed" else clampi(WorldLawsScript.tier_in_cycle(maxi(1, tier)), 1, 5)
	var exact: Array[Dictionary] = []
	var fallback: Array[Dictionary] = []
	for f in figs:
		var fid := str(f["id"])
		if collected_figures.has(fid):
			continue
		if str(f["category"]) != category:
			continue
		fallback.append(f)
		if int(f.get("tier", 0)) == target_t:
			exact.append(f)
	var pool: Array[Dictionary] = exact if not exact.is_empty() else ([] if category == "abyss" else fallback)
	if pool.is_empty():
		return ""
	var pick_idx := int(WorldLawsScript.u32_mix(rng_seed) % pool.size()) if rng_seed != 0 else (randi() % pool.size())
	var chosen_id := str(pool[pick_idx]["id"])
	if collect_figure(chosen_id):
		return chosen_id
	return ""


## Unlock a Lore Archive chip by ID (`"lore_01"`..`"lore_89"`). Returns true if newly unlocked.
func unlock_lore(lid: String, silent := false) -> bool:
	if lid == "" or unlocked_lore.has(lid):
		return false
	if LoreReliquaryScript.get_lore(lid).is_empty():
		return false
	unlocked_lore[lid] = true
	if not silent:
		lore_unlocked.emit(lid, lore_count())
	return true


## Unlock the next uncollected Lore Archive chip for `tier` (1..5 Abyss, 6 Seed). Returns ID or "".
func unlock_next_lore_for_tier(tier: int) -> String:
	var target_t := 6 if tier == 6 else WorldLawsScript.tier_in_cycle(maxi(1, tier))
	for c in LoreReliquaryScript.LORE_CHIPS:
		if int(c.get("tier", 0)) != target_t:
			continue
		var lid := str(c["id"])
		if not unlocked_lore.has(lid):
			if unlock_lore(lid):
				return lid
	return ""


func figure_count() -> int:
	return collected_figures.size()


func lore_count() -> int:
	return unlocked_lore.size()


func is_aleph_unlocked() -> bool:
	return figure_count() >= 100


func aleph_title() -> String:
	var names := ["NULL", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN"]
	var c := maxi(0, ng_cycle)
	if c < names.size():
		return "ALEPH-%s" % names[c]
	return "ALEPH-%d" % c


## Evaluate all 8 Riddle triggers and collect any newly satisfied Cryptic Figures.
func evaluate_riddle_unlocks() -> Array[String]:
	var newly := LoreReliquaryScript.check_riddle_unlocks(self)
	var granted: Array[String] = []
	for fid in newly:
		if collect_figure(fid):
			granted.append(fid)
	return granted


## Mark The Seed (10,000 m) defeated, grant remaining Seed figures and a Seed Lore chip.
func complete_seed_boss() -> Dictionary:
	seed_defeated = true
	seed_defeated_count += 1
	var granted_figs: Array[String] = []
	for f in LoreReliquaryScript.CRYPTIC_FIGURES:
		if str(f.get("category", "")) == "seed":
			var fid := str(f["id"])
			if collect_figure(fid):
				granted_figs.append(fid)
	var lore_id := unlock_next_lore_for_tier(6)
	pilot_changed.emit()
	if active_slot >= 1 and active_slot <= NUM_SAVE_SLOTS:
		save_slot(active_slot)
	return {
		"ok": true,
		"seed_defeated": seed_defeated,
		"seed_defeated_count": seed_defeated_count,
		"figures_granted": granted_figs,
		"lore_unlocked": lore_id,
		"ng_plus_ready": true,
	}


## Complete ALEPH-NULL / ALEPH-ONE+ run: upgrade Singularity Drive, grant blueprint, skin, Primeite^2 & Elite loot.
func complete_aleph_run() -> Dictionary:
	var first_clear := (aleph_clears == 0)
	var clear_title := aleph_title()
	aleph_clears += 1
	singularity_drive_mk = maxi(singularity_drive_mk, 1 + aleph_clears)
	has_aleph_skin = true
	hull_skin = "aleph"
	if not ("singularity_drive" in bound_blueprints):
		bound_blueprints.append("singularity_drive")
		blueprint_bound.emit("singularity_drive")
	var granted_items: Array[Dictionary] = []
	if first_clear:
		var drive_item := LootGenScript.craft_module("singularity_drive", 6, "Singularity Drive", 0)
		drive_item["rarity"] = "elite"
		drive_item["base_quality"] = "elite"
		granted_items.append(grant_module_item(drive_item))
	var reward_mod := LootGenScript.roll_module(5 + ng_cycle, "rare", true, 19000 + aleph_clears)
	reward_mod["rarity"] = "elite"
	reward_mod["base_quality"] = "elite"
	granted_items.append(grant_module_item(reward_mod))
	var lore_id := ""
	if first_clear and unlock_lore("lore_89"):
		lore_id = "lore_89"
	else:
		lore_id = unlock_next_lore_for_tier(6)
	var primeite_bonus := 10 * aleph_clears
	add_mineral("primeite", primeite_bonus)
	add_crystal(5, 2 + aleph_clears)
	voidic_gas += 5.0 * float(aleph_clears)
	pilot_changed.emit()
	inventory_changed.emit()
	standing_changed.emit()
	if active_slot >= 1 and active_slot <= NUM_SAVE_SLOTS:
		save_slot(active_slot)
	return {
		"ok": true,
		"first_clear": first_clear,
		"aleph_title": clear_title,
		"aleph_clears": aleph_clears,
		"singularity_drive_mk": singularity_drive_mk,
		"hull_skin": hull_skin,
		"has_aleph_skin": has_aleph_skin,
		"primeite_sq_bonus": primeite_bonus,
		"lore_unlocked": lore_id,
		"granted_items": granted_items,
	}


## Mineral Order (1 in Cycle 0, 2 for Primeite^2 in NG+1, etc.).
func mineral_order() -> int:
	return maxi(0, ng_cycle) + 1


## Display name for a mineral in the current NG+ cycle (e.g. "Primeite", "Primeite²").
func mineral_display_name(id: String) -> String:
	var base := MineralDBScript.name_for(id)
	var ord := mineral_order()
	if ord <= 1:
		return base
	if ord == 2:
		return "%s²" % base
	if ord == 3:
		return "%s³" % base
	return "%s^%d" % [base, ord]


## Effective Mindvirus spawn chance for `tier` in the current NG+ cycle (starts at T2 in NG+1, T1 in NG+2+).
func cycle_mindvirus_chance(tier: int = -1) -> float:
	var t := current_tier if tier < 1 else tier
	var k := WorldLawsScript.tier_in_cycle(t)
	return minf(0.20, maxf(0.0, 0.03 * float(k - 2 + maxi(0, ng_cycle))))


## Begin New Game+ cycle: preserve meta progression, Reliquary, 89 Lore & Singularity Drive; reset cycle tiers.
func start_ng_plus() -> Dictionary:
	ng_cycle += 1
	var next_seed_i := int(WorldLawsScript.u32_mix(int(world_seed) ^ (ng_cycle * 0x9e3779b1 + 0x517cc1b7)) % 899999) + 100000
	if float(next_seed_i) == world_seed:
		next_seed_i += 1
	world_seed = float(next_seed_i)
	tide = 0
	discovered_tiers = [1]
	current_tier = 1
	current_sublevel = 0
	pending_tier_warp = 0
	singularity_spool_remaining_s = 0.0
	singularity_cd_remaining_s = 0.0
	active_artifact.clear()
	artifact_stack.clear()
	restore_beacon.clear()
	artifact_entry_snapshot.clear()
	descent_active = false
	docked = false
	dock_kind = "station"
	docked_pod = {}
	active_contracts.clear()
	_clear_cargo()
	if aleph_clears > 0 or has_aleph_skin:
		hull_skin = "aleph"
	build_disc(1, 0)
	_begin_expedition()
	if active_slot >= 1 and active_slot <= NUM_SAVE_SLOTS:
		save_slot(active_slot)
	ng_plus_started.emit(ng_cycle)
	pilot_changed.emit()
	inventory_changed.emit()
	contracts_changed.emit()
	artifact_changed.emit()
	return {
		"ok": true,
		"ng_cycle": ng_cycle,
		"world_seed": world_seed,
		"world_tier": current_tier,
		"world_sublevel": current_sublevel,
		"discovered_tiers": discovered_tiers.duplicate(),
		"hull_skin": hull_skin,
		"recursion_bonus": recursion_bonus(),
		"mineral_order": mineral_order(),
		"primeite_label": mineral_display_name("primeite"),
		"mindvirus_start_tier": maxi(1, 3 - ng_cycle),
	}


func has_singularity_drive() -> bool:
	return singularity_drive_mk >= 1 or ("singularity_drive" in fitted_modules)


## Validate whether the Singularity Drive can initiate a tier/general warp right now (GDD §19.5, §24).
func can_singularity_warp() -> Dictionary:
	if not has_singularity_drive():
		return {"ok": false, "reason": "Singularity Drive is not unlocked or fitted."}
	if singularity_cd_remaining_s > 0.0:
		return {"ok": false, "reason": "Singularity Drive cooling down (%.1f s)." % singularity_cd_remaining_s, "cooldown_s": singularity_cd_remaining_s}
	if in_artifact():
		if bool(active_artifact.get("is_aleph", false)) or str(active_artifact.get("id", "")).begins_with("aleph"):
			return {"ok": false, "reason": "Singularity Drive cannot warp out of ALEPH-NULL."}
		if singularity_drive_mk < 2:
			return {"ok": false, "reason": "Cannot Singularity-warp out of an Artifact Dive before Mk II."}
	return {
		"ok": true,
		"mk": maxi(1, singularity_drive_mk),
		"spool_s": 5.0,
		"cooldown_s": 60.0,
		"fuel_cost": 0,
	}


## Warp to a discovered Abyss tier (GDD §19.5, §24: discovered_tiers only, 0 fuel, 60 s cooldown).
func singularity_warp_to_tier(target_tier: int) -> Dictionary:
	var chk := can_singularity_warp()
	if not bool(chk.get("ok", false)):
		return chk
	if not (target_tier in discovered_tiers):
		return {"ok": false, "reason": "Tier %d is not discovered in the current cycle." % target_tier}
	if in_artifact():
		extract_artifact(false)
	singularity_spool_remaining_s = 0.0
	singularity_cd_remaining_s = 60.0
	pending_tier_warp = target_tier
	current_tier = target_tier
	current_sublevel = 0
	build_disc(target_tier, 0)
	singularity_warped.emit("tier", target_tier)
	return {
		"ok": true,
		"dest_type": "tier",
		"target": target_tier,
		"world_tier": current_tier,
		"world_sublevel": current_sublevel,
		"cooldown_s": singularity_cd_remaining_s,
		"fuel_cost": 0,
	}


## Warp directly to a held/discovered Artifact (banking any active run without returning to station, 60 s cooldown).
func singularity_warp_to_artifact(art_idx: int) -> Dictionary:
	if not has_singularity_drive():
		return {"ok": false, "reason": "Singularity Drive is not unlocked or fitted."}
	if singularity_cd_remaining_s > 0.0:
		return {"ok": false, "reason": "Singularity Drive cooling down (%.1f s)." % singularity_cd_remaining_s, "cooldown_s": singularity_cd_remaining_s}
	if in_artifact() and (bool(active_artifact.get("is_aleph", false)) or str(active_artifact.get("id", "")).begins_with("aleph")):
		return {"ok": false, "reason": "Singularity Drive cannot jump out of ALEPH-NULL."}
	if art_idx < 0 or art_idx >= stored_artifacts.size():
		return {"ok": false, "reason": "Invalid artifact index %d." % art_idx}
	var ret_pos := station_pos
	var sub := _sub()
	if in_artifact():
		ret_pos = Vector2(
			float(active_artifact.get("return_pos_x", station_pos.x)),
			float(active_artifact.get("return_pos_y", station_pos.y))
		)
		extract_artifact(false)
	elif sub != null:
		ret_pos = sub.position
	var res := enter_artifact(art_idx, ret_pos, false)
	if not bool(res.get("ok", false)):
		return res
	singularity_spool_remaining_s = 0.0
	singularity_cd_remaining_s = 60.0
	singularity_warped.emit("artifact", art_idx)
	return {
		"ok": true,
		"dest_type": "artifact",
		"target": art_idx,
		"artifact": active_artifact,
		"cooldown_s": singularity_cd_remaining_s,
		"fuel_cost": 0,
	}


# ── M7 Abyss Charting (50%/100%), Accessibility & Module Hotkeys ─────────────

const CHART_ANGULAR_BINS := 12
const CHART_RADIAL_BINS := 4
const CHART_TOTAL_PER_DISC := CHART_ANGULAR_BINS * CHART_RADIAL_BINS


func record_chart_sample(tier_i: int, sub_i: int, world_pos: Vector2) -> Dictionary:
	if in_artifact() or tier_i < 1:
		return {"pct": tier_chart_pct(tier_i), "milestone": 0}
	var disc_key := "%d_%d" % [tier_i, sub_i]
	if not charted_sectors.has(disc_key) or not (charted_sectors[disc_key] is Dictionary):
		charted_sectors[disc_key] = {}
	var disc_map := charted_sectors[disc_key] as Dictionary
	var dist_m := world_pos.length() / PX
	var r_bin := clampi(int(floor(dist_m / (AbyssField.MAP_RADIUS_M / float(CHART_RADIAL_BINS)))), 0, CHART_RADIAL_BINS - 1)
	var ang := fposmod(world_pos.angle(), TAU)
	var a_bin := clampi(int(floor(ang / (TAU / float(CHART_ANGULAR_BINS)))), 0, CHART_ANGULAR_BINS - 1)
	var cell_key := "%d,%d" % [a_bin, r_bin]
	# Sonar paint covers current cell + immediate angular neighbor for natural sweep feel.
	var prev_a := wrapi(a_bin - 1, 0, CHART_ANGULAR_BINS)
	var next_a := wrapi(a_bin + 1, 0, CHART_ANGULAR_BINS)
	disc_map[cell_key] = true
	disc_map["%d,%d" % [prev_a, r_bin]] = true
	disc_map["%d,%d" % [next_a, r_bin]] = true

	var pct := tier_chart_pct(tier_i)
	var milestone := 0
	var k50 := "t%d_50" % tier_i
	if pct >= 50.0 and not bool(chart_rewards_claimed.get(k50, false)):
		chart_rewards_claimed[k50] = true
		milestone = 50
		var bp_pool := ["plasma_lance", "julia_projector", "sonic_emitter", "pulse_laser", "qad_drive", "wormhole_gen", "neural_firewall"]
		for bp in bp_pool:
			if not (bp in bound_blueprints):
				bound_blueprints.append(bp)
				blueprint_bound.emit(bp)
				break
		chart_milestone_unlocked.emit(tier_i, 50)
	var k100 := "t%d_100" % tier_i
	if pct >= 100.0 and not bool(chart_rewards_claimed.get(k100, false)):
		chart_rewards_claimed[k100] = true
		milestone = 100
		var reward := LootGenScript.roll_module(mini(5, tier_i + 1), "rare", true, int(world_seed) + tier_i * 71)
		grant_module_item(reward)
		chart_milestone_unlocked.emit(tier_i, 100)
	return {"pct": pct, "milestone": milestone}


func tier_chart_pct(tier_i: int) -> float:
	var n_sub := WorldLawsScript.sublevel_count(maxi(1, tier_i))
	var total := n_sub * CHART_TOTAL_PER_DISC
	if total <= 0:
		return 0.0
	var hit := 0
	for s in n_sub:
		var disc_key := "%d_%d" % [maxi(1, tier_i), s]
		var dm: Variant = charted_sectors.get(disc_key, {})
		if dm is Dictionary:
			hit += mini(CHART_TOTAL_PER_DISC, (dm as Dictionary).size())
	return clampf(100.0 * float(hit) / float(total), 0.0, 100.0)


func set_accessibility(key: String, val: Variant) -> void:
	match key:
		"crt_enabled":
			crt_enabled = bool(val)
		"crt_intensity":
			crt_intensity = clampf(float(val), 0.0, 1.0)
		"screen_shake_enabled":
			screen_shake_enabled = bool(val)
		"high_contrast_hud":
			high_contrast_hud = bool(val)
		"font_scale":
			font_scale = clampf(float(val), 0.85, 1.35)
		_:
			return
	accessibility_changed.emit()


func activate_module_hotkey(slot_num: int, toggle_overdrive: bool = false) -> Dictionary:
	var s := clampi(slot_num, 1, 5)
	if toggle_overdrive:
		var nxt := not bool(overdrive_slots.get(s, false))
		overdrive_slots[s] = nxt
		var info_od := {"slot": s, "overdrive": nxt, "module": ""}
		if s - 1 < fitted_modules.size():
			info_od["module"] = str(fitted_modules[s - 1])
		module_hotkey_activated.emit(s, true, info_od)
		return info_od
	var mod_id := str(fitted_modules[s - 1]) if s - 1 < fitted_modules.size() else ""
	var sub_n := _sub()
	if mod_id == "" and s == 1 and int(consumables.get("charge_cell", 0)) > 0 and sub_n != null:
		consumables["charge_cell"] = int(consumables.get("charge_cell", 0)) - 1
		sub_n.set("charge", float(sub_n.get("max_charge")))
		inventory_changed.emit()
		mod_id = "charge_cell"
	elif sub_n != null and mod_id in ["nanoweave_repairer", "shield_booster", "overdrive_cap"]:
		if float(sub_n.get("charge")) >= 10.0:
			var boost_mult := 1.35 if bool(overdrive_slots.get(s, false)) else 1.0
			sub_n.set("charge", maxf(0.0, float(sub_n.get("charge")) - 10.0))
			if mod_id == "shield_booster":
				var m_sh := float(sub_n.call("_effective_max_shield")) if sub_n.has_method("_effective_max_shield") else 100.0
				sub_n.set("shield", minf(m_sh, float(sub_n.get("shield")) + 45.0 * boost_mult))
			else:
				var m_ar := float(sub_n.call("_effective_max_armor")) if sub_n.has_method("_effective_max_armor") else 100.0
				sub_n.set("armor", minf(m_ar, float(sub_n.get("armor")) + 35.0 * boost_mult))
	var info := {"slot": s, "overdrive": bool(overdrive_slots.get(s, false)), "module": mod_id}
	module_hotkey_activated.emit(s, false, info)
	return info


func _write_log(summary: Dictionary) -> void:
	if not persist_enabled:
		return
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
