class_name NpcDiver
extends Node2D
## Unified NPC Diver Manager (GDD §17.1–17.7):
##   - Tier I+: Friendly Drifters — Peddler, Contractor, Wanderer (+ Tier II+ Surveyor & Salvager)
##   - Tier II–III: Brine Corsairs — Pirate bands, Champion Pirate Captains, Kelp Nets, Ink Clouds,
##     Cargo Siphon tethers (5%/s), Parley hails, and Pirate Havens
##   - Tier IV–V+: Warbands & Radiant Named Warlords (Recursive Dominion, Null Covenant, Voidbound Clans)
##   - Grudge Hunters (GDD §17.5), Bounty Hunters (GDD §17.7), and Player Piracy / Siphon actions.

signal hail_requested(diver: Dictionary)

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const ContractDBScript := preload("res://scripts/quests/contract_db.gd")
const LootGenScript := preload("res://scripts/economy/loot_gen.gd")

const HULL_GLYPHS := [
	"   _/^\\_   ",
	"*=[=(d)=]=>",
	"   '-_-'   ",
]
const CORSAIR_GLYPHS := [
	"  _/^\\x_   ",
	"x=[=(x)=]=>",
	"  '-_x-'   ",
]
const WARLORD_GLYPHS := [
	"  __/\\==/\\__  ",
	"<=*=[=W=]=*==>",
	"  '--\\/==\\/--'",
]

const HAIL_RANGE := 250.0
const LOCK_DURATION := 45.0
const DRIFTER_SPEED := 145.0
const HOSTILE_SPEED := 260.0
const MAX_TIER1_DRIFTERS := 4
const BOLT_SPEED := 520.0
const SIPHON_RATE_PER_S := 0.05
const SIPHON_ATTACH_RANGE := 240.0
const SIPHON_BREAK_RANGE := 340.0

const WARBAND_FACTIONS := ["recursive_dominion", "null_covenant", "voidbound_clans"]

const PIRATE_CAPTAIN_NAMES := [
	"Captain Oona \"Saltglass\" Rhee",
	"Captain Varek \"Kelp-Blade\" Thorne",
	"Captain Mira \"Tide-Lock\" Solis",
	"Captain Dax \"Brine-Eye\" Vance",
]

const WARLORD_TITLES := {
	"recursive_dominion": [
		"Admiral Vex Halvorsen, the Unbounded Spiral",
		"Strategos Kaelen Voss, Iron Lattice",
	],
	"null_covenant": [
		"Matron Ilka Draye of the Null",
		"Cantor Soren Null-Born, Voice of Static",
	],
	"voidbound_clans": [
		"Harpooner Korr Vane, the Void-Skinned",
		"Whale-Speaker Talia Ash, Ender of Pods",
	],
}

const ENEMY_AFFIXES := [
	"Swift", "Brutal", "Shell-Plated", "Branching",
	"Thermal-Enchanted", "Ionic-Enchanted", "Resonance-Enchanted",
	"Charge-Burn", "Vampiric", "Recursive", "Mindvirus",
]

var sub: Node2D
var sonar: Node2D
var loot_drops: Node2D
var grouper_node: Node2D

var divers: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var havens: Array[Dictionary] = []
var ink_clouds: Array[Dictionary] = []
var kelp_nets: Array[Dictionary] = []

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
	havens.clear()
	ink_clouds.clear()
	kelp_nets.clear()

	var tier := maxi(1, Depth.current_tier)
	var roles := ["peddler", "contractor", "wanderer"]
	if tier >= 2:
		roles.append("surveyor")
		roles.append("salvager")

	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.disc_seed) ^ 0x55a1c9
	var count := mini(MAX_TIER1_DRIFTERS + (1 if tier >= 2 else 0), roles.size())
	var center := Game.station_pos if (Game.layout == null or Game.layout.has_station) else Vector2.ZERO
	for i in count:
		var role: String = roles[i % roles.size()]
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.35, 0.35)
		var dist := rng.randf_range(340.0, 960.0) * AbyssField.PX_PER_M * 0.45
		var pos := _clear_water_pos(center, ang, clampf(dist, 480.0, 1450.0))
		spawn_drifter(role, pos)

	if tier >= 2:
		_spawn_pirate_havens(tier, rng, center)
		spawn_corsair_band(tier, _clear_water_pos(center, rng.randf_range(0.0, TAU), 1200.0))
	if tier >= 4:
		var fac: String = WARBAND_FACTIONS[(tier + int(Game.current_sublevel)) % WARBAND_FACTIONS.size()]
		spawn_warband_patrol(tier, fac, _clear_water_pos(center, rng.randf_range(0.0, TAU), 1550.0))
	if int(Game.wanted_bounty) > 0:
		spawn_bounty_hunter(tier, _clear_water_pos(center, rng.randf_range(0.0, TAU), 1100.0))
	_spawn_grudge_hunters(tier, rng, center)
	queue_redraw()


func _clear_water_pos(center: Vector2, ang: float, dist: float) -> Vector2:
	var pos := center + Vector2.RIGHT.rotated(ang) * dist
	if Depth.density_at(pos) >= Depth.reef_threshold - 0.02:
		pos = center + Vector2.RIGHT.rotated(ang) * 420.0
	return pos


func spawn_drifter(role: String, pos: Vector2) -> Dictionary:
	var tier := maxi(1, Depth.current_tier)
	var tol := _rng.randi_range(2, 4)
	var hp := 42.0 * WorldLawsScript.enemy_hp_mult(tier)
	var d := {
		"uid": _uid,
		"role": role,
		"faction": "drifter",
		"hull_class": "diver",
		"rank": "normal",
		"affixes": [],
		"pos": pos,
		"vel": Vector2.ZERO,
		"heading": _rng.randf_range(0.0, TAU),
		"facing": 1.0,
		"hp": hp,
		"max_hp": hp,
		"tolerance": tol,
		"hits_taken": 0,
		"hostile": false,
		"fleeing": Game.alignment_rank() == "Outlaw" or int(Game.drifter_standing) <= -50,
		"locked_on": false,
		"locked_t": 0.0,
		"ping_pulse": 0.0,
		"ping_cd": _rng.randf_range(3.5, 8.0),
		"fire_cd": 1.0,
		"warn_t": 0.0,
		"warn_text": "",
		"rumor_given": false,
		"cargo_ore": _rng.randi_range(8, 20),
		"wallet_qb": 40 * tier,
		"contract": ContractDBScript.roll_drifter_contract(tier, int(Game.disc_seed) + _uid * 97) if role == "contractor" else {},
		"stock_item": LootGenScript.roll_module(tier, "uncommon", true, int(Game.disc_seed) + _uid * 31) if role == "peddler" else {},
		"survey_data": {"chunk": [tier, int(Game.current_sublevel)], "lore_hint": "Cryptic signature detected at rim sector."} if role == "surveyor" else {},
		"identify_fee": 25 * tier,
		"hit": 0.0,
		"stun_t": 0.0,
		"siphoning": false,
		"stolen_ore": 0,
		"stolen_minerals": {},
		"siphon_accum": 0.0,
	}
	_uid += 1
	divers.append(d)
	return d


## Spawn a Tier II-III Brine Corsair pirate band (2-4 at T2, 3-6 at T3) with optional Champion Captain.
func spawn_corsair_band(tier: int, center_pos: Vector2) -> Array[Dictionary]:
	var t := maxi(2, tier)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.disc_seed) ^ int(center_pos.x) ^ (t * 3137)
	var band_size := rng.randi_range(2, 4) if t == 2 else rng.randi_range(3, 6)
	var has_captain := (t >= 3) or (rng.randf() < 0.5)
	var friendly_to_pirate := Game.alignment_rank() in ["Corsair", "Outlaw"]
	var spawned: Array[Dictionary] = []

	for i in band_size:
		var is_cap := has_captain and i == 0
		var ang := TAU * float(i) / float(band_size)
		var pos := center_pos + Vector2.RIGHT.rotated(ang) * (0.0 if is_cap else 95.0)
		var rank := "champion" if is_cap else "normal"
		var hp_mult := 1.75 if is_cap else 1.15
		var hp := 48.0 * WorldLawsScript.enemy_hp_mult(t) * hp_mult
		var affixes: Array[String] = []
		if is_cap:
			var af_cnt := 2 if t >= 3 else 1
			var pool := ["Swift", "Brutal", "Shell-Plated", "Branching", "Thermal-Enchanted", "Ionic-Enchanted"]
			for _k in af_cnt:
				var pick: String = pool[rng.randi() % pool.size()]
				pool.erase(pick)
				affixes.append(pick)
		var cap_name: String = PIRATE_CAPTAIN_NAMES[rng.randi() % PIRATE_CAPTAIN_NAMES.size()] if is_cap else "Brine Raider"
		var gear_rar := "rare" if (is_cap and t >= 3) else ("magic" if is_cap else "uncommon")
		var d := {
			"uid": _uid,
			"role": "pirate_captain" if is_cap else "corsair",
			"faction": "corsairs",
			"display_name": cap_name,
			"hull_class": "frigate" if (is_cap and t >= 3) else ("corvette" if is_cap or i % 2 == 1 else "diver"),
			"rank": rank,
			"affixes": affixes,
			"pos": pos,
			"vel": Vector2.ZERO,
			"heading": rng.randf_range(0.0, TAU),
			"facing": 1.0,
			"hp": hp,
			"max_hp": hp,
			"tolerance": 1,
			"hits_taken": 0,
			"hostile": not friendly_to_pirate,
			"parley_ready": true,
			"parley_paid": false,
			"locked_on": false,
			"locked_t": 0.0,
			"ping_pulse": 0.0,
			"ping_cd": 6.0,
			"fire_cd": 0.9,
			"tactic_cd": rng.randf_range(2.0, 5.0),
			"warn_t": 0.0,
			"warn_text": "",
			"cargo_ore": rng.randi_range(12, 30),
			"wallet_qb": 80 * t,
			"stock_item": LootGenScript.roll_module(t, gear_rar, true, int(Game.disc_seed) + _uid * 47),
			"bounty_qb": int(round((180.0 if is_cap else 75.0) * WorldLawsScript.price_mult(t))),
			"hit": 0.0,
			"stun_t": 0.0,
			"siphoning": false,
			"stolen_ore": 0,
			"stolen_minerals": {},
			"siphon_accum": 0.0,
		}
		_uid += 1
		divers.append(d)
		spawned.append(d)
	return spawned


func _spawn_pirate_havens(tier: int, rng: RandomNumberGenerator, center: Vector2) -> void:
	var h_pos := _clear_water_pos(center, rng.randf_range(0.0, TAU), 1350.0)
	var bm_item := LootGenScript.roll_module(tier, "corrupted", true, int(Game.disc_seed) ^ 0x9931)
	var cache_item := LootGenScript.roll_module(tier, "rare" if tier >= 3 else "magic", true, int(Game.disc_seed) ^ 0x4412)
	havens.append({
		"id": "haven_t%d_s%d" % [tier, int(Game.current_sublevel)],
		"name": "Brine Corsair Haven",
		"tier": tier,
		"pos": h_pos,
		"black_market_item": bm_item,
		"cache_item": cache_item,
		"cache_looted": false,
	})


## Spawn a Tier IV-V Warband patrol + Radiant Named Warlord (if stronghold not yet liberated).
func spawn_warband_patrol(tier: int, faction_id: String = "", center_pos: Vector2 = Vector2.ZERO) -> Array[Dictionary]:
	var t := maxi(4, tier)
	var fac: String = faction_id if faction_id in WARBAND_FACTIONS else str(WARBAND_FACTIONS[t % WARBAND_FACTIONS.size()])
	var warlord_id := "warlord_t%d_%s" % [t, fac]
	var liberated := warlord_id in Game.defeated_warlords
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Game.disc_seed) ^ fac.hash() ^ (t * 8191)
	var band_size := rng.randi_range(5, 8)
	var truce := int(Game.faction_standing.get(fac, 0)) >= 50
	var spawned: Array[Dictionary] = []

	for i in band_size:
		var is_warlord := (i == 0) and not liberated
		var is_lt := (i == 1 or i == 2)
		var ang := TAU * float(i) / float(band_size)
		var pos := center_pos + Vector2.RIGHT.rotated(ang) * (0.0 if is_warlord else 140.0)
		var role := "warlord" if is_warlord else ("warlord_lieutenant" if is_lt else ("warband_frigate" if i % 2 == 0 else "warband_escort"))
		var hull_cls := "cruiser" if is_warlord else ("frigate" if (is_lt or i % 2 == 0) else "corvette")
		var rank := "warlord" if is_warlord else ("unique" if is_lt else "normal")
		var hp_mult := 5.2 if is_warlord else (2.6 if is_lt else 1.35)
		var ng_mult := 1.0 + 0.18 * float(Game.ng_cycle)
		var hp := 65.0 * WorldLawsScript.enemy_hp_mult(t) * hp_mult * ng_mult
		var affixes: Array[String] = []
		if is_warlord or is_lt:
			var af_pool := ENEMY_AFFIXES.duplicate()
			if fac == "null_covenant":
				affixes.append("Mindvirus")
				af_pool.erase("Mindvirus")
			var target_cnt := (4 if t >= 5 else 3) if is_warlord else 2
			while affixes.size() < target_cnt and not af_pool.is_empty():
				var p_af: String = af_pool[rng.randi() % af_pool.size()]
				af_pool.erase(p_af)
				affixes.append(p_af)

		var titles: Array = WARLORD_TITLES.get(fac, ["Warlord"])
		var w_name: String = str(titles[rng.randi() % titles.size()]) if is_warlord else ("%s Lieutenant" % fac.capitalize() if is_lt else "%s Escort" % fac.capitalize())
		var drop_item := {}
		if is_warlord:
			var roll_t := rng.randi() % 3
			if roll_t == 0:
				drop_item = LootGenScript.roll_unique(t, int(Game.disc_seed) + _uid * 101)
			elif roll_t == 1:
				drop_item = LootGenScript.roll_set_piece(t, int(Game.disc_seed) + _uid * 101)
			else:
				drop_item = LootGenScript.roll_module(t, "rare", true, int(Game.disc_seed) + _uid * 101)
				if fac == "null_covenant":
					drop_item = LootGenScript.corrupt_item(drop_item)
		else:
			drop_item = LootGenScript.roll_module(t, "rare" if is_lt else "magic", true, int(Game.disc_seed) + _uid * 53)

		var d := {
			"uid": _uid,
			"role": role,
			"faction": fac,
			"warlord_id": warlord_id if is_warlord else "",
			"display_name": w_name,
			"hull_class": hull_cls,
			"rank": rank,
			"affixes": affixes,
			"phase": "standard",
			"pos": pos,
			"vel": Vector2.ZERO,
			"heading": rng.randf_range(0.0, TAU),
			"facing": 1.0,
			"hp": hp,
			"max_hp": hp,
			"tolerance": 1,
			"hits_taken": 0,
			"hostile": not truce,
			"locked_on": false,
			"locked_t": 0.0,
			"ping_pulse": 0.0,
			"ping_cd": 6.0,
			"fire_cd": 0.75,
			"tactic_cd": 3.0,
			"warn_t": 0.0,
			"warn_text": "",
			"cargo_ore": rng.randi_range(20, 45),
			"wallet_qb": 180 * t,
			"stock_item": drop_item,
			"bounty_qb": int(round((850.0 if is_warlord else 220.0) * WorldLawsScript.price_mult(t))),
			"damage_source": "mindvirus" if (fac == "null_covenant" or "Mindvirus" in affixes) else "npc_diver",
			"hit": 0.0,
			"stun_t": 0.0,
			"siphoning": false,
			"stolen_ore": 0,
			"stolen_minerals": {},
			"siphon_accum": 0.0,
		}
		_uid += 1
		divers.append(d)
		spawned.append(d)
	return spawned


## Spawn a Bounty Hunter when player has an active Wanted Bounty (GDD §17.7).
func spawn_bounty_hunter(tier: int, pos: Vector2) -> Dictionary:
	var t := maxi(1, tier)
	var hp := 55.0 * WorldLawsScript.enemy_hp_mult(t) * 1.9
	var d := {
		"uid": _uid,
		"role": "bounty_hunter",
		"faction": "bounty_hunter",
		"display_name": "Guild Bounty Hunter",
		"hull_class": "frigate" if t >= 3 else "corvette",
		"rank": "champion",
		"affixes": ["Swift", "Brutal"],
		"pos": pos,
		"vel": Vector2.ZERO,
		"heading": _rng.randf_range(0.0, TAU),
		"facing": 1.0,
		"hp": hp,
		"max_hp": hp,
		"tolerance": 1,
		"hits_taken": 0,
		"hostile": true,
		"locked_on": false,
		"locked_t": 0.0,
		"ping_pulse": 0.0,
		"ping_cd": 6.0,
		"fire_cd": 0.7,
		"warn_t": 0.0,
		"warn_text": "",
		"cargo_ore": 10,
		"wallet_qb": 120 * t,
		"stock_item": LootGenScript.roll_module(t, "rare" if t >= 2 else "magic", true, int(Game.disc_seed) + _uid * 67),
		"bounty_qb": int(round(240.0 * WorldLawsScript.price_mult(t))),
		"hit": 0.0,
		"stun_t": 0.0,
		"siphoning": false,
		"stolen_ore": 0,
		"stolen_minerals": {},
		"siphon_accum": 0.0,
	}
	_uid += 1
	divers.append(d)
	return d


func _spawn_grudge_hunters(tier: int, rng: RandomNumberGenerator, center: Vector2) -> void:
	for idx in Game.grudges.size():
		var gr: Variant = Game.grudges[idx]
		if not (gr is Dictionary):
			continue
		var gdict := gr as Dictionary
		var mod_id := str(gdict.get("module_id", ""))
		var g_tier := maxi(tier, int(gdict.get("tier", tier)))
		var pos := _clear_water_pos(center, rng.randf_range(0.0, TAU), 1050.0)
		var hp := 52.0 * WorldLawsScript.enemy_hp_mult(g_tier) * 1.85
		var d := {
			"uid": _uid,
			"role": "grudge_hunter",
			"faction": "corsairs",
			"display_name": "[GRUDGE: %s]" % mod_id,
			"grudge_index": idx,
			"grudge_module_id": mod_id,
			"bounty_qb": int(gdict.get("bounty_qb", 150)),
			"hull_class": "corvette",
			"rank": "named",
			"affixes": ["Brutal"],
			"pos": pos,
			"vel": Vector2.ZERO,
			"heading": rng.randf_range(0.0, TAU),
			"facing": 1.0,
			"hp": hp,
			"max_hp": hp,
			"tolerance": 1,
			"hits_taken": 0,
			"hostile": true,
			"locked_on": false,
			"locked_t": 0.0,
			"ping_pulse": 0.0,
			"ping_cd": 6.0,
			"fire_cd": 0.8,
			"warn_t": 0.0,
			"warn_text": "",
			"cargo_ore": 15,
			"wallet_qb": int(gdict.get("bounty_qb", 150)),
			"stock_item": LootGenScript.roll_module(g_tier, "magic", true, int(Game.disc_seed) + _uid * 71),
			"hit": 0.0,
			"stun_t": 0.0,
			"siphoning": false,
			"stolen_ore": 0,
			"stolen_minerals": {},
			"siphon_accum": 0.0,
		}
		_uid += 1
		divers.append(d)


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


## Stun hostile NPC Divers within radius of `at`; returns count stunned and severs Cargo Siphons.
func stun_area(at: Vector2, radius: float, duration: float) -> int:
	if duration <= 0.0:
		return 0
	var count := 0
	for d in divers:
		if float(d.get("hp", 0.0)) <= 0.0 or not bool(d.hostile):
			continue
		if at.distance_to(d.pos as Vector2) <= radius + 28.0:
			d["stun_t"] = maxf(float(d.get("stun_t", 0.0)), duration)
			d["siphoning"] = false
			d.hit = maxf(float(d.hit), 0.14)
			count += 1
	return count


## Break all active Corsair Cargo Siphon tethers (called by Burst Ballast / Arc Tether).
func break_siphon_tethers() -> int:
	var broken := 0
	for d in divers:
		if bool(d.get("siphoning", false)):
			d["siphoning"] = false
			broken += 1
	return broken


## Parley resolution for Brine Corsair hails (GDD §17.3).
func resolve_parley(d: Dictionary, choice: String) -> Dictionary:
	var tier := maxi(1, Depth.current_tier)
	match choice:
		"pay_toll":
			var toll := maxi(40, roundi(float(Game.total_cargo_value()) * 0.20) + 40 * tier)
			if not Game.spend_wallet_qbits(toll):
				return {"ok": false, "reason": "Need %d Wallet Qbits for Corsair toll." % toll}
			d["hostile"] = false
			d["parley_paid"] = true
			d["siphoning"] = false
			Game.adjust_faction_standing("corsairs", 5)
			return {"ok": true, "toll": toll, "message": "Paid Corsair toll (-%d qb). Safe passage granted." % toll}
		"refuse":
			d["hostile"] = true
			return {"ok": true, "hostile": true, "message": "Refused toll! Corsairs opening fire."}
		"open_fire":
			d["hostile"] = true
			Game.adjust_alignment(-4)
			return {"ok": true, "hostile": true, "message": "Opened fire on Corsairs."}
		"buy_stolen":
			var stock: Dictionary = d.get("stock_item", {})
			if stock.is_empty():
				return {"ok": false, "reason": "No stolen goods left."}
			var price := int(stock.get("value_qb", 180))
			if not Game.spend_wallet_qbits(price):
				return {"ok": false, "reason": "Need %d Wallet Qbits." % price}
			Game.grant_module_item(stock)
			d["stock_item"] = {}
			Game.adjust_alignment(4)
			Game.adjust_faction_standing("corsairs", 6)
			return {"ok": true, "item": stock, "price": price, "message": "Bought stolen %s." % LootGenScript.display_name(stock)}
		_:
			return {"ok": false, "reason": "Unknown parley choice."}


## Player Piracy: harpoon & siphon cargo (5%/s) from an NPC Diver, pushing Outlaw alignment & Wanted bounty.
func player_siphon_cargo(d: Dictionary, duration_s: float = 1.0) -> Dictionary:
	if d.is_empty() or float(d.get("hp", 0.0)) <= 0.0:
		return {"ok": false, "reason": "Invalid target."}
	var tier := maxi(1, Depth.current_tier)
	var avail_ore := int(d.get("cargo_ore", 0))
	var taken := mini(avail_ore, maxi(1, roundi(float(avail_ore) * SIPHON_RATE_PER_S * maxf(0.5, duration_s)))) if avail_ore > 0 else 0
	if taken > 0:
		d["cargo_ore"] = avail_ore - taken
		Game.add_ore(taken)
	var qb_taken := mini(int(d.get("wallet_qb", 0)), maxi(5, roundi(float(d.get("wallet_qb", 0)) * SIPHON_RATE_PER_S * maxf(0.5, duration_s))))
	if qb_taken > 0:
		d["wallet_qb"] = int(d.get("wallet_qb", 0)) - qb_taken
		Game.add_wallet_qbits(qb_taken)
	d["hostile"] = true
	d["locked_on"] = false
	d["warn_t"] = 3.0
	d["warn_text"] = "CARGO SIPHONED! HOSTILE!"
	var fac := str(d.get("faction", "drifter"))
	var target_standing_key := "drifters" if fac == "drifter" else fac
	Game.adjust_faction_standing(target_standing_key, -15)
	var new_rank := Game.adjust_alignment(12)
	var bounty_add := int(round(180.0 * WorldLawsScript.price_mult(tier)))
	var total_bounty := Game.add_wanted_bounty(bounty_add)
	return {
		"ok": true,
		"ore_siphoned": taken,
		"qbits_siphoned": qb_taken,
		"alignment_rank": new_rank,
		"wanted_bounty": total_bounty,
	}


## Player Piracy: hail a Drifter with weapons hot to demand a toll (Outlaw + Wanted).
func player_demand_toll(d: Dictionary) -> Dictionary:
	if d.is_empty() or float(d.get("hp", 0.0)) <= 0.0:
		return {"ok": false, "reason": "Invalid target."}
	var tier := maxi(1, Depth.current_tier)
	var qb := maxi(25, int(d.get("wallet_qb", 40)))
	d["wallet_qb"] = 0
	d["hostile"] = true
	Game.add_wallet_qbits(qb)
	Game.adjust_faction_standing("drifters", -12)
	var rank := Game.adjust_alignment(10)
	var bounty := Game.add_wanted_bounty(int(round(120.0 * WorldLawsScript.price_mult(tier))))
	return {"ok": true, "toll_taken": qb, "alignment_rank": rank, "wanted_bounty": bounty}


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
			_handle_diver_killed(d)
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

	_step_hazards(delta)
	_step_projectiles(delta)

	var h := nearest_hailable(sub.position)
	if not h.is_empty() and Input.is_action_just_pressed("interact"):
		hail_requested.emit(h)

	queue_redraw()


func _handle_diver_killed(d: Dictionary) -> void:
	var tier := maxi(1, Depth.current_tier)
	var fac := str(d.get("faction", "drifter"))
	var role := str(d.get("role", "peddler"))

	# Restore any cargo siphoned by this Corsair before death (GDD §17.3).
	var stolen_mins: Dictionary = d.get("stolen_minerals", {}) as Dictionary
	for mid in stolen_mins.keys():
		var amt := int(stolen_mins[mid])
		if amt > 0:
			Game.add_mineral(str(mid), amt)

	if fac == "drifter":
		Game.adjust_standing(-15, 25)
		Game.add_wanted_bounty(int(round(160.0 * WorldLawsScript.price_mult(tier))))
	elif role == "grudge_hunter":
		var g_idx := int(d.get("grudge_index", -1))
		var mod_id := str(d.get("grudge_module_id", ""))
		if mod_id != "":
			var restored := LootGenScript.market_fixed_module(mod_id, tier)
			Game.grant_module_item(restored)
		if g_idx >= 0 and g_idx < Game.grudges.size():
			Game.grudges.remove_at(g_idx)
		Game.add_wallet_qbits(int(d.get("bounty_qb", 150)))
		Game.adjust_alignment(-8)
	elif role == "warlord":
		var wid := str(d.get("warlord_id", ""))
		if wid != "" and not (wid in Game.defeated_warlords):
			Game.defeated_warlords.append(wid)
		Game.adjust_alignment(-18)
		Game.adjust_faction_standing(fac, -35)
		Game.add_wallet_qbits(int(d.get("bounty_qb", 850)))
		if fac == "null_covenant":
			Game.mindvirus_spores += 3
		elif fac == "voidbound_clans":
			Game.voidic_gas += 25.0
		var w_drop: Dictionary = d.get("stock_item", {}) as Dictionary
		if not w_drop.is_empty():
			Game.grant_module_item(w_drop)
	else:
		# Hostile Corsair, Pirate Captain, Warband escort/lieutenant, or Bounty Hunter
		Game.adjust_alignment(-6 if role != "pirate_captain" else -10)
		Game.adjust_faction_standing(fac, -12)
		if int(d.get("bounty_qb", 0)) > 0:
			Game.add_wallet_qbits(int(d.get("bounty_qb", 0)))
		if fac == "null_covenant":
			Game.mindvirus_spores += 1
		elif fac == "voidbound_clans":
			Game.voidic_gas += 8.0

	if loot_drops != null and is_instance_valid(loot_drops):
		loot_drops.call("spawn_qbits", d.pos, maxi(25 * tier, int(d.get("bounty_qb", 25 * tier))))
		var rar := "rare" if role in ["pirate_captain", "warlord_lieutenant", "bounty_hunter"] else ("unique" if role == "warlord" else "uncommon")
		loot_drops.call("spawn_module", d.pos, tier, rar, false)
	Audio.play_sfx("krill_pop", 0.04, -2.0)


func _step_hazards(delta: float) -> void:
	for i in range(ink_clouds.size() - 1, -1, -1):
		var c := ink_clouds[i]
		c.life = float(c.life) - delta
		if float(c.life) <= 0.0:
			ink_clouds.remove_at(i)
	for i in range(kelp_nets.size() - 1, -1, -1):
		var kn := kelp_nets[i]
		kn.life = float(kn.life) - delta
		if float(kn.life) <= 0.0:
			kelp_nets.remove_at(i)
		elif sub != null and sub.position.distance_to(kn.pos as Vector2) <= float(kn.radius):
			if sub.get("velocity") is Vector2:
				sub.set("velocity", (sub.get("velocity") as Vector2) * (1.0 - minf(0.85, 2.2 * delta)))


func _step_ai(d: Dictionary, delta: float) -> void:
	var pos: Vector2 = d.pos
	var tier := maxi(1, Depth.current_tier)
	var role := str(d.get("role", "peddler"))
	var fac := str(d.get("faction", "drifter"))

	if role == "warlord":
		var hp_frac := float(d.hp) / maxf(1.0, float(d.max_hp))
		if hp_frac < 0.20:
			d["phase"] = "recursion_engine"
		elif hp_frac < 0.45:
			d["phase"] = "overdrive"
		elif hp_frac < 0.70:
			d["phase"] = "drone_surge"

	if bool(d.hostile):
		var to_sub := sub.position - pos
		var dist := to_sub.length()
		var dir := to_sub.normalized() if dist > 1.0 else Vector2.RIGHT
		var spd := HOSTILE_SPEED * (1.2 if "Swift" in (d.get("affixes", []) as Array) else 1.0)
		var want := dir * spd if dist > 210.0 else dir.orthogonal() * spd * 0.7
		d.vel = (d.vel as Vector2).lerp(want, 1.0 - exp(-3.0 * delta))
		d.facing = signf(dir.x) if absf(dir.x) > 0.1 else float(d.facing)

		# Brine Corsair tactics: Kelp Net, Ink Cloud & Cargo Siphon tether (5%/s).
		if fac == "corsairs" and not bool(d.get("parley_paid", false)):
			d["tactic_cd"] = float(d.get("tactic_cd", 3.0)) - delta
			if float(d["tactic_cd"]) <= 0.0 and dist < 420.0:
				d["tactic_cd"] = 6.5
				kelp_nets.append({"pos": sub.position, "radius": 85.0, "life": 4.0})
				ink_clouds.append({"pos": pos, "radius": 110.0, "life": 5.0})
			if dist <= SIPHON_ATTACH_RANGE:
				d["siphoning"] = true
			elif dist > SIPHON_BREAK_RANGE:
				d["siphoning"] = false
			if bool(d.get("siphoning", false)) and Game.cargo_ore > 0:
				var acc := float(d.get("siphon_accum", 0.0)) + float(Game.cargo_ore) * SIPHON_RATE_PER_S * delta
				var steal_n := int(floor(acc))
				d["siphon_accum"] = acc - float(steal_n)
				if steal_n > 0:
					_siphon_from_player(d, steal_n)

		d.fire_cd = float(d.fire_cd) - delta
		if float(d.fire_cd) <= 0.0 and dist < 680.0:
			var cd := 0.55 if (role == "warlord" and str(d.get("phase", "")) == "overdrive") else 0.85
			d.fire_cd = cd
			var dmg_src := str(d.get("damage_source", "npc_diver"))
			var dmg_mult := 1.25 if "Brutal" in (d.get("affixes", []) as Array) else 1.0
			projectiles.append({
				"pos": pos + dir * 32.0,
				"vel": dir * BOLT_SPEED,
				"dmg": 11.0 * WorldLawsScript.enemy_damage_mult(tier) * dmg_mult,
				"life": 1.6,
				"source": dmg_src,
			})
	elif bool(d.get("fleeing", false)) and sub != null and pos.distance_to(sub.position) < 420.0:
		var away := (pos - sub.position).normalized()
		d.vel = (d.vel as Vector2).lerp(away * DRIFTER_SPEED * 1.4, 1.0 - exp(-2.5 * delta))
		if absf((d.vel as Vector2).x) > 8.0:
			d.facing = signf((d.vel as Vector2).x)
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


func _siphon_from_player(d: Dictionary, amount: int) -> void:
	var rem := mini(amount, Game.cargo_ore)
	if rem <= 0:
		return
	var stolen_map: Dictionary = d.get("stolen_minerals", {}) as Dictionary
	for mid in Game.cargo_minerals.keys():
		if rem <= 0:
			break
		var have := int(Game.cargo_minerals.get(mid, 0))
		if have > 0:
			var take := mini(have, rem)
			Game.cargo_minerals[mid] = have - take
			Game.cargo_ore = maxi(0, Game.cargo_ore - take)
			stolen_map[mid] = int(stolen_map.get(mid, 0)) + take
			rem -= take
	if rem > 0 and Game.cargo_ore > 0:
		var take_extra := mini(Game.cargo_ore, rem)
		Game.cargo_ore -= take_extra
		stolen_map["primeite"] = int(stolen_map.get("primeite", 0)) + take_extra
	d["stolen_minerals"] = stolen_map
	d["stolen_ore"] = int(d.get("stolen_ore", 0)) + (amount - rem)
	Game.cargo_changed.emit(Game.cargo_ore)


func _step_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p := projectiles[i]
		p.life = float(p.life) - delta
		if float(p.life) <= 0.0:
			projectiles.remove_at(i)
			continue
		p.pos = (p.pos as Vector2) + (p.vel as Vector2) * delta
		if sub and sub.position.distance_to(p.pos as Vector2) <= 24.0:
			# NPC Diver damage uses "npc_diver" (or "mindvirus" for Null Covenant) so Grudge / Mindvirus rules invoke!
			sub.call("take_damage", float(p.dmg), str(p.get("source", "npc_diver")))
			projectiles.remove_at(i)
			continue
		if Depth.density_at(p.pos as Vector2) >= Depth.reef_threshold:
			projectiles.remove_at(i)


func _draw() -> void:
	for c in ink_clouds:
		draw_circle(c.pos as Vector2, float(c.radius), Color(Palette.VIOLET_DEEP, 0.45))
	for kn in kelp_nets:
		draw_arc(kn.pos as Vector2, float(kn.radius), 0.0, TAU, 24, Color(Palette.TEAL, 0.55), 1.6, true)
	for h in havens:
		draw_circle(h.pos as Vector2, 44.0, Color(Palette.TEAL, 0.14))
		draw_string(_font, (h.pos as Vector2) + Vector2(-48.0, -48.0), "[CORSAIR HAVEN]", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Palette.TEAL)
	for p in projectiles:
		var pcol := Color(1.0, 0.18, 0.533) if str(p.get("source", "")) == "mindvirus" else Palette.AMBER
		draw_circle(p.pos as Vector2, 4.0, pcol)
	for d in divers:
		if bool(d.get("siphoning", false)) and sub != null:
			draw_line(d.pos as Vector2, sub.position, Color(Palette.TEAL, 0.75), 1.8, true)
		_draw_drifter(d)


func _draw_drifter(d: Dictionary) -> void:
	var pos: Vector2 = d.pos
	var hostile := bool(d.hostile)
	var hit_t := float(d.hit)
	var fac := str(d.get("faction", "drifter"))
	var role := str(d.get("role", "peddler"))
	var facing_x := float(d.facing)

	var hull_col := Palette.FOAM
	if fac == "corsairs":
		hull_col = Palette.TEAL
	elif fac in WARBAND_FACTIONS:
		hull_col = Palette.AMBER
	elif fac == "bounty_hunter":
		hull_col = Color(1.0, 0.35, 0.35)
	if hostile and fac == "drifter":
		hull_col = Palette.AMBER
	if hit_t > 0.0:
		hull_col = Palette.AMBER

	# Radiant Warlord rarity beam + gold plate (GDD §17.1, §17.4).
	if role == "warlord":
		var st_item: Dictionary = d.get("stock_item", {}) as Dictionary
		var beam_col := LootGenScript.rarity_color(str(st_item.get("rarity", "unique")))
		draw_line(pos + Vector2(0.0, 18.0), pos + Vector2(0.0, -110.0), Color(beam_col, 0.42), 3.0, true)

	draw_circle(pos, 26.0, Color(hull_col, 0.14))
	draw_rect(Rect2(pos - Vector2(38.0, 14.0), Vector2(76.0, 28.0)), Color(Palette.NAVY_DEEP, 0.85), true)
	draw_rect(Rect2(pos - Vector2(38.0, 14.0), Vector2(76.0, 28.0)), Color(hull_col, 0.65), false, 1.2)

	var glyphs := WARLORD_GLYPHS if role == "warlord" else (CORSAIR_GLYPHS if fac == "corsairs" else HULL_GLYPHS)
	for r in glyphs.size():
		var row: String = glyphs[r]
		var txt := row if facing_x >= 0.0 else row.reverse()
		var off := Vector2(-txt.length() * _cell.x * 0.42, (float(r) - 1.0) * _cell.y * 0.85 + 4.0)
		draw_string(_font, pos + off, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, hull_col)

	var pp := float(d.ping_pulse)
	if pp > 0.0:
		var rad := 26.0 + (1.0 - pp) * 75.0
		draw_arc(pos, rad, 0.0, TAU, 32, Color(Palette.TEAL, pp * 0.75), 1.4, true)

	if bool(d.locked_on) and not hostile:
		var br := 38.0 + 3.0 * sin(Depth.time * 5.0)
		draw_arc(pos, br, -0.5, 0.5, 8, Palette.AMBER, 2.0, true)
		draw_arc(pos, br, PI - 0.5, PI + 0.5, 8, Palette.AMBER, 2.0, true)
		draw_string(_font, pos + Vector2(-42.0, -34.0), "LOCKED [F] HAIL",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Palette.AMBER)

	var tag := str(d.get("display_name", str(d.role).to_upper()))
	if hostile and fac == "drifter":
		tag = "[HOSTILE]"
	var tag_col := Color(1.0, 0.82, 0.25) if role == "warlord" else (Palette.AMBER if hostile else Palette.TEAL)
	draw_string(_font, pos + Vector2(-46.0, -22.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tag_col)

	if float(d.get("stun_t", 0.0)) > 0.0:
		draw_arc(pos, 32.0, Depth.time * 4.0, Depth.time * 4.0 + PI, 10, Color(Palette.FOAM, 0.85), 1.5, true)
	if float(d.warn_t) > 0.0:
		draw_string(_font, pos + Vector2(-58.0, 32.0), str(d.warn_text),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.AMBER)
