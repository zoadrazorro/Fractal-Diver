class_name ArtifactSystem
extends RefCounted
## M4 Artifact Keys, Run Modifiers, Substation Services, and Restore Beacon Snapshots
## (GDD §5, §6.2, §7.2, §7.4).

const LootGenScript := preload("res://scripts/economy/loot_gen.gd")
const MineralDBScript := preload("res://scripts/economy/mineral_db.gd")
const ModuleDefScript := preload("res://scripts/fitting/module_def.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const FRACTAL_FAMILIES := [
	"Koch", "Julia", "Menger", "Sierpinski", "Dragon",
	"Apollonian", "Hilbert", "Lorenz", "Penrose", "Cantor",
]

const FORMATIONS := ["CATACOMB", "GROTTO", "TRENCH", "SHOALS", "HALL", "LABYRINTH"]

const TOPOLOGIES := ["torus", "klein_bottle", "mobius", "sphere"]

const TIER_RARITIES := ["common", "uncommon", "rare", "epic", "legendary"]

const RUN_DEPTHS_M := [1000, 1800, 3000, 4500, 7000]

const MAX_DARTS := 40

## Pool of all 9 GDD §6.2 Substation services with relative roll weights.
const SUBSTATION_SERVICES := [
	{"id": "repair_dock", "name": "Repair Dock", "weight": 3, "min_tier": 1, "desc": "Restore hull, armor & shield integrity"},
	{"id": "trading_post", "name": "Trading Post", "weight": 3, "min_tier": 1, "desc": "Fence carried minerals into wallet Qbits"},
	{"id": "munitions_depot", "name": "Munitions Depot", "weight": 3, "min_tier": 1, "desc": "Restock darts & field consumables"},
	{"id": "upgrade_bench", "name": "Upgrade Bench", "weight": 2, "min_tier": 1, "desc": "Reroll & upgrade a carried module"},
	{"id": "charge_well", "name": "Charge Well", "weight": 2, "min_tier": 1, "desc": "Refill Engine Charge & +1 Charge Cell"},
	{"id": "beacon_shrine", "name": "Beacon Shrine", "weight": 2, "min_tier": 1, "desc": "Plant Restore Beacon snapshot on this stratum"},
	{"id": "blueprint_archive", "name": "Blueprint Archive", "weight": 1, "min_tier": 1, "desc": "Bind an unbound blueprint at 25% crystal discount"},
	{"id": "black_market", "name": "Black Market", "weight": 1, "min_tier": 3, "desc": "Purchase Mindvirus-tainted module (+40% stats)"},
	{"id": "refit_cradle", "name": "Refit Cradle", "weight": 1, "min_tier": 1, "desc": "Synchronize fitting & stabilize hull"},
]

## All 16 GDD §5.5 Run Modifiers applied to Artifact keys.
const RUN_MODIFIERS := {
	"voidic_tide": {
		"name": "Voidic Tide",
		"min_tier": 1,
		"hostile": true,
		"desc": "Currents +50%, enemy density +25%, loot +20%",
		"effects": {"current_mult": 1.5, "enemy_mult": 1.25, "loot_mult": 1.2},
	},
	"strange_attractor": {
		"name": "Strange Attractor",
		"min_tier": 1,
		"hostile": true,
		"desc": "Enemy aggro range +50%, density +15%, loot +20%",
		"effects": {"aggro_mult": 1.5, "enemy_mult": 1.15, "loot_mult": 1.2},
	},
	"bioluminescent_bloom": {
		"name": "Bioluminescent Bloom",
		"min_tier": 1,
		"hostile": false,
		"desc": "Visibility +40%, sonar cooldown -25%",
		"effects": {"vis_mult": 1.4, "sonar_cd_mult": 0.75},
	},
	"lightless": {
		"name": "Lightless",
		"min_tier": 1,
		"hostile": true,
		"desc": "Visibility -55%, sonar cooldown +25%, loot +30%",
		"effects": {"vis_mult": 0.45, "sonar_cd_mult": 1.25, "loot_mult": 1.3},
	},
	"prime_vein": {
		"name": "Prime Vein",
		"min_tier": 1,
		"hostile": false,
		"desc": "Mineral yield +50%, phase-lock window -15%",
		"effects": {"yield_mult": 1.5, "lock_timer_mult": 0.85},
	},
	"brittle_lattice": {
		"name": "Brittle Lattice",
		"min_tier": 2,
		"hostile": false,
		"desc": "Crit chance +40%, crit damage +35%",
		"effects": {"crit_chance_mult": 1.4, "crit_dmg_mult": 1.35},
	},
	"golden_ratio": {
		"name": "Golden Ratio",
		"min_tier": 2,
		"hostile": false,
		"desc": "Yield +35%, loot +35%, module stats +15%",
		"effects": {"yield_mult": 1.35, "loot_mult": 1.35, "module_stat_mult": 1.15},
	},
	"recursive_echo": {
		"name": "Recursive Echo",
		"min_tier": 2,
		"hostile": true,
		"desc": "25% recursive echo split chance, loot +20%",
		"effects": {"echo_split_chance": 0.25, "loot_mult": 1.2},
	},
	"overpressure": {
		"name": "Overpressure",
		"min_tier": 2,
		"hostile": true,
		"desc": "Ambient pressure tick +1.5/s, loot +30%",
		"effects": {"pressure_tick_per_s": 1.5, "loot_mult": 1.3},
	},
	"entropic_drift": {
		"name": "Entropic Drift",
		"min_tier": 2,
		"hostile": true,
		"desc": "Charge regen -35%, Desperation Curve +35%",
		"effects": {"charge_regen_mult": 0.65, "desp_mult": 1.35},
	},
	"siren_song": {
		"name": "Siren Song",
		"min_tier": 3,
		"hostile": true,
		"desc": "Julia Angler lures everywhere, hidden caches x3",
		"effects": {"cache_mult": 3.0, "aggro_mult": 1.3},
	},
	"kelp_labyrinth": {
		"name": "Kelp Labyrinth",
		"min_tier": 3,
		"hostile": false,
		"desc": "Reef density +30%, hidden caches x2, visibility -15%",
		"effects": {"cache_mult": 2.0, "vis_mult": 0.85},
	},
	"mindvirus_bloom": {
		"name": "Mindvirus Bloom",
		"min_tier": 3,
		"hostile": true,
		"desc": "Mindvirus-enchanted enemies x3, loot +40%",
		"effects": {"mindvirus_mult": 3.0, "loot_mult": 1.4},
	},
	"silent_running": {
		"name": "Silent Running",
		"min_tier": 3,
		"hostile": true,
		"desc": "Enemy detection scales with sub speed",
		"effects": {"silent_running": true, "aggro_mult": 1.2},
	},
	"temporal_fray": {
		"name": "Temporal Fray",
		"min_tier": 4,
		"hostile": true,
		"desc": "Restore Beacons free, 1-min stratum timer",
		"effects": {"temporal_fray": true},
	},
	"voidic_storm": {
		"name": "Voidic Storm",
		"min_tier": 5,
		"hostile": true,
		"desc": "Violent voidic currents, pressure surges, +40% loot",
		"effects": {"voidic_storm": true, "current_mult": 1.35, "enemy_mult": 1.3, "pressure_tick_per_s": 1.0, "loot_mult": 1.4},
	},
}

const ARCHIVE_BLUEPRINTS := [
	{"id": "diver_mk2", "name": "Diver Mk II Hull (Rating 2)", "tier": 1, "crystals": 3},
	{"id": "drill2", "name": "Lattice Drill Mk II", "tier": 1, "crystals": 1},
	{"id": "pulse_laser", "name": "Pulse Laser", "tier": 1, "crystals": 1},
	{"id": "sonic_emitter", "name": "Sonic Emitter", "tier": 1, "crystals": 1},
	{"id": "drone", "name": "Pilotfish Drone", "tier": 1, "crystals": 1},
	{"id": "shield_booster", "name": "Cavitation Shield Booster", "tier": 1, "crystals": 1},
	{"id": "pressure_bulkhead", "name": "Pressure Bulkhead", "tier": 1, "crystals": 1},
	{"id": "overdrive_cap", "name": "Overdrive Capacitor", "tier": 1, "crystals": 1},
	{"id": "diver_mk3", "name": "Diver Mk III Hull (Rating 3)", "tier": 2, "crystals": 4},
	{"id": "diver_mk4", "name": "Diver Mk IV Hull (Rating 4)", "tier": 3, "crystals": 4},
	{"id": "diver_mk5", "name": "Diver Mk V Hull (Rating 5)", "tier": 4, "crystals": 5},
	{"id": "void_theorem", "name": "Void Theorem Matrix", "tier": 5, "crystals": 6},
]


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon":
			return Color(0.20, 0.85, 0.72)
		"rare":
			return Color(1.0, 0.82, 0.25)
		"epic":
			return Color(0.76, 0.42, 1.0)
		"legendary":
			return Color(1.0, 0.55, 0.12)
		"elite":
			return Color(1.0, 0.28, 0.45)
		_:
			return Color(0.85, 0.94, 0.96)


static func roll_artifact(tier: int, elite: bool = false, seed_val: int = 0, forced_rarity: String = "") -> Dictionary:
	var t := clampi(tier, 1, 5)
	var actual_seed := seed_val if seed_val != 0 else (int(Time.get_ticks_usec()) ^ (t * 8191))
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldLawsScript.u32_mix(actual_seed ^ (t * 0x9e3779b1))

	var is_elite := elite or forced_rarity == "elite"
	var rarity: String = forced_rarity if forced_rarity != "" else ("elite" if is_elite else str(TIER_RARITIES[t - 1]))
	var family: String = FRACTAL_FAMILIES[rng.randi() % FRACTAL_FAMILIES.size()]
	var formation: String = FORMATIONS[rng.randi() % FORMATIONS.size()]
	var topology: String = TOPOLOGIES[rng.randi() % TOPOLOGIES.size()]
	var strata_count := 3 + t
	var run_depth_m: int = RUN_DEPTHS_M[t - 1]

	var eligible: Array[String] = []
	var eligible_hostile: Array[String] = []
	for mod_id in RUN_MODIFIERS.keys():
		var spec: Dictionary = RUN_MODIFIERS[mod_id]
		if int(spec.get("min_tier", 1)) <= t:
			eligible.append(str(mod_id))
			if bool(spec.get("hostile", false)):
				eligible_hostile.append(str(mod_id))

	var base_count := 1
	match t:
		1:
			base_count = 1
		2:
			base_count = 1 + (rng.randi() % 2)
		3:
			base_count = 2
		4:
			base_count = 2 + (rng.randi() % 2)
		5:
			base_count = 3

	var mods: Array[String] = []
	var pool := eligible.duplicate()
	while mods.size() < base_count and not pool.is_empty():
		var pick_idx := rng.randi() % pool.size()
		mods.append(pool[pick_idx])
		pool.remove_at(pick_idx)

	if t >= 5:
		var hostile_pool: Array[String] = []
		for hid in eligible_hostile:
			if not (hid in mods):
				hostile_pool.append(hid)
		if not hostile_pool.is_empty():
			mods.append(hostile_pool[rng.randi() % hostile_pool.size()])

	var title := "%s %s" % [family.to_upper(), formation]
	var art := {
		"id": "art_t%d_%d" % [t, abs(actual_seed) % 100000],
		"title": title,
		"tier": t,
		"rarity": rarity,
		"elite": is_elite,
		"re_diveable": is_elite,
		"fractal_family": family,
		"formation": formation,
		"topology": topology,
		"strata_count": strata_count,
		"run_depth_m": run_depth_m,
		"modifiers": mods,
		"seed_val": actual_seed,
	}
	art["sonar_summary"] = sonar_modifier_summary(mods)
	art["label"] = describe_artifact(art)
	return art


static func sonar_modifier_summary(mods: Array) -> String:
	if mods.is_empty():
		return "None"
	var parts: Array[String] = []
	for raw in mods:
		var mid := str(raw.get("id", "")) if raw is Dictionary else str(raw)
		if RUN_MODIFIERS.has(mid):
			var spec: Dictionary = RUN_MODIFIERS[mid]
			parts.append("%s (%s)" % [str(spec.get("name", mid)), str(spec.get("desc", ""))])
		elif mid != "":
			parts.append(mid)
	return " | ".join(parts)


static func describe_artifact(art: Dictionary) -> String:
	var t := clampi(int(art.get("tier", 1)), 1, 5)
	var rarity := str(art.get("rarity", TIER_RARITIES[t - 1])).to_upper()
	var title := str(art.get("title", "UNKNOWN ARTIFACT"))
	var topo := str(art.get("topology", "klein_bottle"))
	var strata := int(art.get("strata_count", 3 + t))
	var depth_m := int(art.get("run_depth_m", RUN_DEPTHS_M[t - 1]))
	var elite_tag := " · RE-DIVEABLE" if bool(art.get("elite", false)) else ""
	var mods: Array = art.get("modifiers", [])
	var mod_txt := sonar_modifier_summary(mods)
	return "[T%d %s%s] %s (%s · %d strata · %dm) :: %s" % [t, rarity, elite_tag, title, topo, strata, depth_m, mod_txt]


static func modifier_summary(mods: Array) -> Dictionary:
	var out := {
		"loot_mult": 1.0,
		"enemy_mult": 1.0,
		"current_mult": 1.0,
		"aggro_mult": 1.0,
		"vis_mult": 1.0,
		"sonar_cd_mult": 1.0,
		"yield_mult": 1.0,
		"lock_timer_mult": 1.0,
		"crit_chance_mult": 1.0,
		"crit_dmg_mult": 1.0,
		"echo_split_chance": 0.0,
		"module_stat_mult": 1.0,
		"pressure_tick_per_s": 0.0,
		"charge_regen_mult": 1.0,
		"desp_mult": 1.0,
		"cache_mult": 1.0,
		"mindvirus_mult": 1.0,
		"silent_running": false,
		"temporal_fray": false,
		"voidic_storm": false,
	}
	for raw in mods:
		var mid := str(raw.get("id", "")) if raw is Dictionary else str(raw)
		if not RUN_MODIFIERS.has(mid):
			continue
		var eff: Dictionary = (RUN_MODIFIERS[mid] as Dictionary).get("effects", {})
		for k in eff.keys():
			var val: Variant = eff[k]
			if val is bool:
				out[k] = bool(out.get(k, false)) or bool(val)
			elif k == "echo_split_chance" or k == "pressure_tick_per_s":
				out[k] = float(out.get(k, 0.0)) + float(val)
			else:
				out[k] = float(out.get(k, 1.0)) * float(val)
	out["echo_split_chance"] = clampf(float(out["echo_split_chance"]), 0.0, 0.95)
	return out


static func roll_substation_services(tier: int, seed_val: int, modifiers: Array = []) -> Array[Dictionary]:
	var t := maxi(1, tier)
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldLawsScript.u32_mix(seed_val ^ 0x51a7b001 ^ (t * 3571))
	var has_temporal_fray := false
	for m in modifiers:
		var mid := str(m.get("id", "")) if m is Dictionary else str(m)
		if mid == "temporal_fray":
			has_temporal_fray = true
			break

	var pool: Array[Dictionary] = []
	for svc: Dictionary in SUBSTATION_SERVICES:
		if int(svc.get("min_tier", 1)) <= t:
			var copy := svc.duplicate(true)
			if str(copy.get("id", "")) == "beacon_shrine" and has_temporal_fray:
				copy["weight"] = int(copy.get("weight", 2)) * 4
				copy["free"] = true
			pool.append(copy)

	var out: Array[Dictionary] = []
	var count := 2 + (rng.randi() % 2)
	while out.size() < count and not pool.is_empty():
		var total_w := 0
		for svc in pool:
			total_w += maxi(1, int(svc.get("weight", 1)))
		var roll := rng.randi_range(0, total_w - 1)
		var acc := 0
		var chosen_idx := 0
		for i in pool.size():
			acc += maxi(1, int(pool[i].get("weight", 1)))
			if roll < acc:
				chosen_idx = i
				break
		out.append(pool[chosen_idx])
		pool.remove_at(chosen_idx)
	return out


static func make_restore_snapshot(game_node: Node, stratum: int, sub_pos: Vector2, free_shrine: bool = false) -> Dictionary:
	if game_node == null:
		return {
			"implemented": true,
			"stratum": stratum,
			"pos_x": sub_pos.x,
			"pos_y": sub_pos.y,
			"free_shrine": free_shrine,
		}
	var cargo_raw: Variant = game_node.get("cargo_minerals")
	var crystals_raw: Variant = game_node.get("data_crystals")
	var fitted_mods_raw: Variant = game_node.get("fitted_modules")
	var fitted_items_raw: Variant = game_node.get("fitted_items")
	var stored_mods_raw: Variant = game_node.get("stored_modules")
	var stored_lemmas_raw: Variant = game_node.get("stored_lemmas")
	var owned_hulls_raw: Variant = game_node.get("owned_hulls")
	var consumables_raw: Variant = game_node.get("consumables")
	var blueprints_raw: Variant = game_node.get("bound_blueprints")
	return {
		"implemented": true,
		"stratum": stratum,
		"pos_x": sub_pos.x,
		"pos_y": sub_pos.y,
		"free_shrine": free_shrine,
		"tier": int(game_node.get("current_tier")),
		"sublevel": int(game_node.get("current_sublevel")),
		"qbits": int(game_node.get("qbits")),
		"wallet_qbits": int(game_node.get("wallet_qbits")),
		"cargo_ore": int(game_node.get("cargo_ore")),
		"cargo_minerals": (cargo_raw as Dictionary).duplicate(true) if cargo_raw is Dictionary else {},
		"data_crystals": (crystals_raw as Dictionary).duplicate(true) if crystals_raw is Dictionary else {1: 0, 2: 0, 3: 0, 4: 0, 5: 0},
		"hull_id": str(game_node.get("hull_id")),
		"owned_hulls": (owned_hulls_raw as Array).duplicate() if owned_hulls_raw is Array else ["diver_mk1"],
		"equipped_weapon": str(game_node.get("equipped_weapon")),
		"fitted_modules": (fitted_mods_raw as Array).duplicate() if fitted_mods_raw is Array else [],
		"fitted_items": (fitted_items_raw as Array).duplicate(true) if fitted_items_raw is Array else [],
		"stored_modules": (stored_mods_raw as Array).duplicate(true) if stored_mods_raw is Array else [],
		"stored_lemmas": (stored_lemmas_raw as Array).duplicate() if stored_lemmas_raw is Array else [],
		"consumables": (consumables_raw as Dictionary).duplicate(true) if consumables_raw is Dictionary else {},
		"bound_blueprints": (blueprints_raw as Array).duplicate() if blueprints_raw is Array else [],
		"darts": int(game_node.get("darts")),
		"next_item_uid": maxi(1, int(game_node.get("_next_item_uid"))),
	}


static func restore_snapshot_to_game(game_node: Node, snap: Dictionary) -> bool:
	if game_node == null or snap.is_empty():
		return false
	if snap.has("wallet_qbits"):
		game_node.set("wallet_qbits", int(snap.get("wallet_qbits", 0)))
	if snap.has("cargo_minerals") and snap["cargo_minerals"] is Dictionary:
		var cm: Dictionary = (snap["cargo_minerals"] as Dictionary).duplicate(true)
		var total_ore := 0
		for mid in MineralDBScript.IDS:
			total_ore += int(cm.get(mid, 0))
		game_node.set("cargo_minerals", cm)
		game_node.set("cargo_ore", maxi(int(snap.get("cargo_ore", 0)), total_ore) if total_ore == 0 else total_ore)
	elif snap.has("cargo_ore"):
		game_node.set("cargo_ore", int(snap.get("cargo_ore", 0)))
	if snap.has("data_crystals") and snap["data_crystals"] is Dictionary:
		var dc_in := snap["data_crystals"] as Dictionary
		var dc_out := {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
		for k in range(1, 6):
			dc_out[k] = int(dc_in.get(k, dc_in.get(str(k), 0)))
		game_node.set("data_crystals", dc_out)
	if snap.has("hull_id"):
		game_node.set("hull_id", str(snap.get("hull_id", "diver_mk1")))
	if snap.has("equipped_weapon"):
		game_node.set("equipped_weapon", str(snap.get("equipped_weapon", "dart")))
	if snap.has("fitted_modules") and snap["fitted_modules"] is Array:
		var fm: Array[String] = []
		for v in snap["fitted_modules"]:
			fm.append(str(v))
		game_node.set("fitted_modules", fm)
	if snap.has("fitted_items") and snap["fitted_items"] is Array:
		var fi: Array[Dictionary] = []
		for v in snap["fitted_items"]:
			if v is Dictionary:
				fi.append((v as Dictionary).duplicate(true))
		game_node.set("fitted_items", fi)
	if snap.has("stored_modules") and snap["stored_modules"] is Array:
		var sm: Array[Dictionary] = []
		for v in snap["stored_modules"]:
			if v is Dictionary:
				sm.append((v as Dictionary).duplicate(true))
		game_node.set("stored_modules", sm)
	if snap.has("stored_lemmas") and snap["stored_lemmas"] is Array:
		var sl: Array[String] = []
		for v in snap["stored_lemmas"]:
			sl.append(str(v))
		game_node.set("stored_lemmas", sl)
	if snap.has("consumables") and snap["consumables"] is Dictionary:
		game_node.set("consumables", (snap["consumables"] as Dictionary).duplicate(true))
	if snap.has("darts"):
		game_node.set("darts", int(snap.get("darts", MAX_DARTS)))
	if snap.has("next_item_uid"):
		game_node.set("_next_item_uid", maxi(1, int(snap.get("next_item_uid", 1))))
	if game_node.has_method("_sync_player_sub"):
		game_node.call("_sync_player_sub")
	return true


static func _pay_qbits(game_node: Node, cost: int) -> bool:
	if cost <= 0:
		return true
	var wallet := int(game_node.get("wallet_qbits"))
	var bank := int(game_node.get("qbits"))
	if wallet + bank < cost:
		return false
	var from_wallet := mini(wallet, cost)
	var from_bank := cost - from_wallet
	if from_wallet > 0:
		game_node.set("wallet_qbits", wallet - from_wallet)
		if game_node.has_signal("wallet_changed"):
			game_node.emit_signal("wallet_changed", wallet - from_wallet)
	if from_bank > 0:
		game_node.set("qbits", bank - from_bank)
		if game_node.has_signal("qbits_changed"):
			game_node.emit_signal("qbits_changed", bank - from_bank)
	return true


static func _taint_module(item: Dictionary) -> Dictionary:
	var out := item.duplicate(true)
	var spec := ModuleDefScript.get_module(str(out.get("def_id", "")))
	var bonus: Dictionary = (out.get("bonus", {}) as Dictionary).duplicate(true)
	for stat_key in bonus.keys():
		if stat_key == "pressure_bonus":
			var p_val := int(bonus.get(stat_key, 0))
			if p_val > 0:
				bonus[stat_key] = maxi(p_val + 1, roundi(float(p_val) * 1.4))
		else:
			var f_val := float(bonus.get(stat_key, 0.0))
			if absf(f_val) > 1e-6:
				bonus[stat_key] = f_val * 1.40
	if spec != null:
		if spec.shield_bonus > 0.0:
			bonus["shield_bonus"] = float(bonus.get("shield_bonus", 0.0)) + spec.shield_bonus * 0.40
		if spec.speed_bonus > 0.0:
			bonus["speed_bonus"] = float(bonus.get("speed_bonus", 0.0)) + spec.speed_bonus * 0.40
		if spec.weapon_dmg_bonus > 0.0:
			bonus["weapon_dmg_bonus"] = float(bonus.get("weapon_dmg_bonus", 0.0)) + spec.weapon_dmg_bonus * 0.40
		if spec.charge_bonus > 0.0:
			bonus["charge_bonus"] = float(bonus.get("charge_bonus", 0.0)) + spec.charge_bonus * 0.40
		if spec.aoe_bonus > 0.0:
			bonus["aoe_bonus"] = float(bonus.get("aoe_bonus", 0.0)) + spec.aoe_bonus * 0.40
		if spec.stun_bonus > 0.0:
			bonus["stun_bonus"] = float(bonus.get("stun_bonus", 0.0)) + spec.stun_bonus * 0.40
		if spec.pressure_bonus > 0:
			bonus["pressure_bonus"] = int(bonus.get("pressure_bonus", 0)) + maxi(1, roundi(float(spec.pressure_bonus) * 0.40))
	out["bonus"] = bonus
	out["tainted"] = true
	out["taint_stat_mult"] = 1.40
	out["name"] = "Tainted %s" % str(out.get("name", "Module"))
	var desc := str(out.get("affix_desc", ""))
	out["affix_desc"] = ("%s [MINDVIRUS +40%%]" % desc) if desc != "" else "[MINDVIRUS +40%]"
	return out


static func execute_substation_service(svc_id: String, game_node: Node, sub_node: Node, tier: int, free_flag: bool = false) -> Dictionary:
	if game_node == null:
		return {"ok": false, "svc_id": svc_id, "message": "Missing Game state."}
	var t := maxi(1, tier)
	var mult := pow(1.55, float(t - 1))

	match svc_id:
		"repair_dock":
			var cost := 0 if free_flag else roundi(45.0 * mult)
			if not _pay_qbits(game_node, cost):
				return {"ok": false, "svc_id": svc_id, "cost": cost, "message": "Need %d qb for Repair Dock." % cost}
			if sub_node != null and sub_node.has_method("repair_full"):
				sub_node.call("repair_full")
			return {"ok": true, "svc_id": svc_id, "cost": cost, "message": "Hull, armor, and shields fully repaired."}

		"trading_post":
			var cm: Variant = game_node.get("cargo_minerals")
			var cargo_ore := int(game_node.get("cargo_ore"))
			var sold := {}
			var tracked := 0
			var earned := 0
			if cm is Dictionary:
				for mid in MineralDBScript.IDS:
					var qty := int((cm as Dictionary).get(mid, 0))
					if qty > 0:
						sold[mid] = qty
						tracked += qty
						earned += qty * MineralDBScript.value_for(mid, t)
			var untracked := maxi(0, cargo_ore - tracked)
			if untracked > 0:
				sold["primeite"] = int(sold.get("primeite", 0)) + untracked
				earned += untracked * MineralDBScript.value_for("primeite", t)
			var total_units := tracked + untracked
			if total_units <= 0:
				return {"ok": false, "svc_id": svc_id, "earned": 0, "units": 0, "message": "Cargo hold is empty."}
			if game_node.has_method("_clear_cargo"):
				game_node.call("_clear_cargo")
			else:
				game_node.set("cargo_ore", 0)
			if game_node.has_method("add_wallet_qbits"):
				game_node.call("add_wallet_qbits", earned)
			if game_node.has_signal("cargo_changed"):
				game_node.emit_signal("cargo_changed", 0)
			return {"ok": true, "svc_id": svc_id, "earned": earned, "units": total_units, "sold": sold, "message": "Sold %d ore for +%d wallet qb." % [total_units, earned]}

		"munitions_depot":
			var cost := 0 if free_flag else roundi(50.0 * mult)
			if not _pay_qbits(game_node, cost):
				return {"ok": false, "svc_id": svc_id, "cost": cost, "message": "Need %d qb for Munitions Depot." % cost}
			game_node.set("darts", MAX_DARTS)
			var cons_raw: Variant = game_node.get("consumables")
			var cons: Dictionary = (cons_raw as Dictionary).duplicate(true) if cons_raw is Dictionary else {}
			cons["analysis_ping"] = int(cons.get("analysis_ping", 0)) + 1
			game_node.set("consumables", cons)
			if game_node.has_signal("inventory_changed"):
				game_node.emit_signal("inventory_changed")
			return {"ok": true, "svc_id": svc_id, "cost": cost, "darts": MAX_DARTS, "message": "Darts restocked (40) & +1 Analysis Ping."}

		"upgrade_bench":
			var stored_raw: Variant = game_node.get("stored_modules")
			if not (stored_raw is Array) or (stored_raw as Array).is_empty():
				return {"ok": false, "svc_id": svc_id, "message": "No stored modules to upgrade."}
			var cost := 0 if free_flag else roundi(120.0 * mult)
			if not _pay_qbits(game_node, cost):
				return {"ok": false, "svc_id": svc_id, "cost": cost, "message": "Need %d qb for Upgrade Bench." % cost}
			var stored: Array = stored_raw
			var target_idx := 0
			for i in stored.size():
				if str((stored[i] as Dictionary).get("rarity", "standard")) != "rare":
					target_idx = i
					break
			var upgraded := LootGenScript.reroll_module(stored[target_idx] as Dictionary, true, int(Time.get_ticks_usec()) ^ (t * 613))
			stored[target_idx] = upgraded
			if game_node.has_signal("inventory_changed"):
				game_node.emit_signal("inventory_changed")
			return {"ok": true, "svc_id": svc_id, "cost": cost, "item": upgraded, "message": "Upgraded %s (%s)." % [str(upgraded.name), str(upgraded.rarity).to_upper()]}

		"charge_well":
			var cost := 0 if free_flag else roundi(35.0 * mult)
			if not _pay_qbits(game_node, cost):
				return {"ok": false, "svc_id": svc_id, "cost": cost, "message": "Need %d qb for Charge Well." % cost}
			if sub_node != null:
				var max_c: Variant = sub_node.get("max_charge")
				if max_c != null:
					sub_node.set("charge", float(max_c))
			var cons_raw: Variant = game_node.get("consumables")
			var cons: Dictionary = (cons_raw as Dictionary).duplicate(true) if cons_raw is Dictionary else {}
			cons["charge_cell"] = int(cons.get("charge_cell", 0)) + 1
			game_node.set("consumables", cons)
			if game_node.has_signal("inventory_changed"):
				game_node.emit_signal("inventory_changed")
			return {"ok": true, "svc_id": svc_id, "cost": cost, "message": "Engine Charge refilled & +1 Charge Cell."}

		"beacon_shrine":
			var active_art: Variant = game_node.get("active_artifact")
			var mods: Array = (active_art as Dictionary).get("modifiers", []) if active_art is Dictionary else []
			var is_free := free_flag or bool(modifier_summary(mods).get("temporal_fray", false))
			var cost := 0 if is_free else roundi(100.0 * mult)
			if not _pay_qbits(game_node, cost):
				return {"ok": false, "svc_id": svc_id, "cost": cost, "message": "Need %d qb for Beacon Shrine." % cost}
			var stratum := int((active_art as Dictionary).get("current_stratum", 1)) if active_art is Dictionary else 1
			var sub_pos := (sub_node as Node2D).position if sub_node is Node2D else Vector2.ZERO
			var snap: Dictionary = {}
			if game_node.has_method("plant_restore_beacon"):
				var res: Dictionary = game_node.call("plant_restore_beacon", stratum, sub_pos, is_free)
				snap = res.get("beacon", {})
			else:
				snap = make_restore_snapshot(game_node, stratum, sub_pos, is_free)
				game_node.set("restore_beacon", snap)
			return {"ok": true, "svc_id": svc_id, "cost": cost, "free": is_free, "beacon": snap, "message": "Restore Beacon planted at stratum %d." % stratum}

		"blueprint_archive":
			var bound_raw: Variant = game_node.get("bound_blueprints")
			var bound: Array = bound_raw if bound_raw is Array else []
			var crystals_raw: Variant = game_node.get("data_crystals")
			var crystals: Dictionary = crystals_raw if crystals_raw is Dictionary else {}
			var best_bp: Dictionary = {}
			var best_cost := 0
			var fallback_bp: Dictionary = {}
			var fallback_cost := 0
			for bp: Dictionary in ARCHIVE_BLUEPRINTS:
				var bp_id := str(bp.id)
				if bp_id in bound:
					continue
				var bp_t := clampi(int(bp.tier), 1, 5)
				if bp_t > t:
					continue
				var base_c := int(bp.crystals)
				var disc_c := 0 if free_flag else maxi(1, int(floor(float(base_c) * 0.75)))
				if fallback_bp.is_empty():
					fallback_bp = bp
					fallback_cost = disc_c
				var avail := int(crystals.get(bp_t, crystals.get(str(bp_t), 0)))
				if avail >= disc_c:
					if best_bp.is_empty() or base_c > int(best_bp.get("crystals", 0)):
						best_bp = bp
						best_cost = disc_c
			if fallback_bp.is_empty():
				return {"ok": false, "svc_id": svc_id, "message": "No unbound blueprints available for Tier %d." % t}
			if best_bp.is_empty():
				return {"ok": false, "svc_id": svc_id, "blueprint_id": str(fallback_bp.id), "cost_crystals": fallback_cost, "base_crystals": int(fallback_bp.crystals), "discount": 0.25, "message": "Need %d T%d crystal(s) to bind %s." % [fallback_cost, int(fallback_bp.tier), str(fallback_bp.name)]}
			var bp_tier := clampi(int(best_bp.tier), 1, 5)
			var ok := bool(game_node.call("bind_blueprint", str(best_bp.id), bp_tier, best_cost)) if game_node.has_method("bind_blueprint") else false
			if not ok:
				return {"ok": false, "svc_id": svc_id, "message": "Failed to bind blueprint %s." % str(best_bp.id)}
			return {
				"ok": true,
				"svc_id": svc_id,
				"blueprint_id": str(best_bp.id),
				"tier": bp_tier,
				"base_crystals": int(best_bp.crystals),
				"cost_crystals": best_cost,
				"discount": 0.25,
				"message": "Bound %s (-%d T%d crystal, 25%% Archive discount)." % [str(best_bp.name), best_cost, bp_tier],
			}

		"black_market":
			if t < 3:
				return {"ok": false, "svc_id": svc_id, "message": "Black Market requires Tier III+."}
			var cost := 0 if free_flag else roundi(260.0 * mult)
			if not _pay_qbits(game_node, cost):
				return {"ok": false, "svc_id": svc_id, "cost": cost, "message": "Need %d qb for Black Market." % cost}
			var rarity := "rare" if t >= 4 else "magic"
			var rolled := LootGenScript.roll_module(t, rarity, true, int(Time.get_ticks_usec()) ^ (t * 1777))
			var tainted := _taint_module(rolled)
			var granted: Dictionary = game_node.call("grant_module_item", tainted) if game_node.has_method("grant_module_item") else tainted
			return {"ok": true, "svc_id": svc_id, "cost": cost, "item": granted, "message": "Acquired Mindvirus-tainted %s (+40%% stats)." % str(granted.name)}

		"refit_cradle":
			if sub_node != null and sub_node.has_method("refresh_fitting"):
				sub_node.call("refresh_fitting")
			if game_node.has_method("_sync_player_sub"):
				game_node.call("_sync_player_sub")
			if game_node.has_signal("inventory_changed"):
				game_node.emit_signal("inventory_changed")
			return {"ok": true, "svc_id": svc_id, "cost": 0, "message": "Refit Cradle online: fitting synchronized & hull stabilized."}

		_:
			return {"ok": false, "svc_id": svc_id, "message": "Unknown Substation service '%s'." % svc_id}
