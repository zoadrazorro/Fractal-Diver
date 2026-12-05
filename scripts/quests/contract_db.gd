class_name ContractDB
extends RefCounted
## Contract & Quest Chain definitions for Station Agents, Honor Guard, and Drifters:
##   - 4 procedural Specialist Agents (5 missions each, seed + tier deterministic)
##   - 2 hand-authored Generalist Agents (5 missions each, bespoke Tier I arcs + TII+ stubs)
##   - 1 Honor Guard Agent (cross-tier main expedition arc; triggers Faction Enforcement)
##   - Procedural Drifter Contractor contracts for roaming Tier I interactions

const SPECIALIST_DEFS := [
	{"id": "spec_mining", "name": "Foreman Kestrel", "title": "Extraction Specialist", "kind": "mining"},
	{"id": "spec_combat", "name": "Tactical Orlova", "title": "Suppressive Specialist", "kind": "combat"},
	{"id": "spec_survey", "name": "Surveyor Nori", "title": "Telemetry Specialist", "kind": "survey"},
	{"id": "spec_salvage", "name": "Salvager Rook", "title": "Logistics Specialist", "kind": "salvage"},
]

const GENERALIST_DEFS := [
	{"id": "gen_quartermaster", "name": "QM Corin", "title": "Station Quartermaster"},
	{"id": "gen_archivist", "name": "Archivist Maren", "title": "Abyssal Cartographer"},
]


static func _tier_scale(tier: int) -> float:
	return pow(1.55, float(maxi(0, tier - 1)))


## Generate the 5-step quest chain for one procedural Specialist Agent at (tier, w_seed).
static func build_specialist_chain(agent_id: String, tier: int, w_seed: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w_seed) ^ agent_id.hash() ^ (tier * 7919)
	var mult := _tier_scale(tier)
	var chain: Array[Dictionary] = []

	for step in 5:
		var stage := step + 1
		var is_finale := (stage == 5)
		var qb_reward := int(round((85.0 + float(stage) * 55.0 + (180.0 if is_finale else 0.0)) * mult))
		var crystal_reward := 1 if (stage >= 4) else 0
		var standing := 6 if not is_finale else 14
		var obj := {}

		match agent_id:
			"spec_mining":
				var targets := [6, 10, 2, 16, 24]
				if stage == 3:
					obj = {"type": "locks", "target": targets[step], "title": "Deep Resonance %d/5" % stage,
						"desc": "Complete %d Phase-Lock extractions on Tier %d." % [targets[step], tier]}
				else:
					var qty := int(targets[step]) + (rng.randi() % 3)
					obj = {"type": "mine_ore", "target": qty, "title": "Primeite Quota %d/5" % stage,
						"desc": "Extract %d ore units to feed Station fabricators." % qty}
			"spec_combat":
				if is_finale:
					obj = {"type": "kill_grouper", "target": 1, "title": "Cull the Apex %d/5" % stage,
						"desc": "Hunt down and destroy 1 Apollonian Grouper miniboss."}
				elif stage == 3:
					var j_cnt := 2 + (rng.randi() % 2)
					obj = {"type": "kill_jelly", "target": j_cnt, "title": "Split Purge %d/5" % stage,
						"desc": "Destroy %d Cantor Jellies drifting in the outer channels." % j_cnt}
				else:
					var k_cnt := 3 + stage * 2 + (rng.randi() % 2)
					obj = {"type": "kill_hostile", "target": k_cnt, "title": "Swarm Sweep %d/5" % stage,
						"desc": "Eliminate %d hostile Abyssal creatures." % k_cnt}
			"spec_survey":
				if stage == 1:
					obj = {"type": "sonar", "target": 4, "title": "Acoustic Ping %d/5" % stage,
						"desc": "Emit 4 sonar sweeps to refresh channel signatures."}
				elif stage == 2 or stage == 4:
					var locks_t := stage
					obj = {"type": "locks", "target": locks_t, "title": "Seam Sampling %d/5" % stage,
						"desc": "Verify seam harmonic telemetry via %d Phase-Locks." % locks_t}
				elif stage == 3:
					obj = {"type": "explore_dist", "target": 650, "title": "Long-Range Telemetry 3/5",
						"desc": "Reach 650 m or further from Benthic Station." }
				else:
					obj = {"type": "sonar", "target": 8, "title": "Full Shelf Sweep 5/5",
						"desc": "Run 8 sonar pings across the tier to lock sector charts."}
			_:   # spec_salvage
				if is_finale:
					obj = {"type": "kill_hostile", "target": 8, "title": "Salvage Corridor 5/5",
						"desc": "Clear 8 hostiles blocking salvage lanes & gather field drops."}
				elif stage == 2:
					obj = {"type": "pick_drop", "target": 1, "title": "Beacon Pickup %d/5" % stage,
						"desc": "Recover 1 glowing field module or Qbit drop from a hostile."}
				else:
					var q := 5 + stage * 4 + (rng.randi() % 3)
					obj = {"type": "mine_ore", "target": q, "title": "Bulk Ore Hauling %d/5" % stage,
						"desc": "Mine %d ore units for emergency hull stockpiles." % q}

		chain.append({
			"id": "%s_t%d_s%d" % [agent_id, tier, stage],
			"agent_id": agent_id,
			"stage": stage,
			"total_stages": 5,
			"tier": tier,
			"cross_tier": false,
			"is_finale": is_finale,
			"type": str(obj.type),
			"target": int(obj.target),
			"progress": 0,
			"title": str(obj.title),
			"desc": str(obj.desc),
			"reward_qb": qb_reward,
			"reward_crystals": crystal_reward,
			"reward_standing": standing,
			"reward_loot_rarity": "magic" if is_finale else ("uncommon" if stage == 3 else ""),
		})
	return chain


## Hand-authored 5-mission chains for the 2 Generalist Agents (with Tier II+ scaled variants).
static func build_generalist_chain(agent_id: String, tier: int) -> Array[Dictionary]:
	var mult := _tier_scale(tier)
	if agent_id == "gen_quartermaster":
		var raw := [
			{"type": "mine_ore", "target": 6, "title": "QM: Primeite Intake 1/5",
				"desc": "Mine 6 ore units so Primus fabricators can keep torches lit.", "qb": 110, "cr": 0, "rar": ""},
			{"type": "kill_hostile", "target": 5, "title": "QM: Lane Defense 2/5",
				"desc": "Clear 5 hostiles harassing mining lanes.", "qb": 150, "cr": 0, "rar": ""},
			{"type": "locks", "target": 3, "title": "QM: Precision Cuts 3/5",
				"desc": "Complete 3 Phase-Lock extractions on active seams.", "qb": 210, "cr": 0, "rar": "uncommon"},
			{"type": "mine_ore", "target": 18, "title": "QM: Convoy Reserves 4/5",
				"desc": "Extract 18 ore to fortify Station stockpiles.", "qb": 280, "cr": 1, "rar": ""},
			{"type": "kill_grouper", "target": 1, "title": "QM Finale: Apollonian Threat 5/5",
				"desc": "Slay 1 Apollonian Grouper threatening Station approaches.", "qb": 450, "cr": 1, "rar": "magic"},
		]
		return _materialize_bespoke(agent_id, tier, mult, raw)

	# gen_archivist
	var raw_arch := [
		{"type": "sonar", "target": 4, "title": "Archivist: First Echoes 1/5",
			"desc": "Ping sonar 4 times to map nearby lattice walls.", "qb": 100, "cr": 0, "rar": ""},
		{"type": "kill_jelly", "target": 2, "title": "Archivist: Cantor Fission 2/5",
			"desc": "Destroy 2 Cantor Jellies to record fractal fragmentation data.", "qb": 160, "cr": 0, "rar": ""},
		{"type": "explore_dist", "target": 600, "title": "Archivist: Rim Bearing 3/5",
			"desc": "Pilot your sub 600 m away from Station into deeper reefs.", "qb": 210, "cr": 0, "rar": "uncommon"},
		{"type": "locks", "target": 4, "title": "Archivist: Crystal Harmonics 4/5",
			"desc": "Finish 4 Phase-Lock extractions to calibrate resonance tables.", "qb": 270, "cr": 1, "rar": ""},
		{"type": "kill_grouper", "target": 1, "title": "Archivist Finale: Core Specimen 5/5",
			"desc": "Defeat 1 Apollonian Grouper & recover its circle-core telemetry.", "qb": 460, "cr": 2, "rar": "magic"},
	]
	return _materialize_bespoke(agent_id, tier, mult, raw_arch)


static func _materialize_bespoke(agent_id: String, tier: int, mult: float, rows: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in rows.size():
		var r: Dictionary = rows[i]
		var stage := i + 1
		var is_finale := (stage == rows.size())
		out.append({
			"id": "%s_t%d_s%d" % [agent_id, tier, stage],
			"agent_id": agent_id,
			"stage": stage,
			"total_stages": rows.size(),
			"tier": tier,
			"cross_tier": false,
			"is_finale": is_finale,
			"type": str(r.type),
			"target": int(r.target),
			"progress": 0,
			"title": str(r.title),
			"desc": str(r.desc),
			"reward_qb": int(round(float(r.qb) * mult)),
			"reward_crystals": int(r.cr),
			"reward_standing": 15 if is_finale else 7,
			"reward_loot_rarity": str(r.rar),
		})
	return out


## Honor Guard cross-tier main mission chain (unlocked after completing 3 station chains;
## accepting invokes Faction Enforcement lockout against piracy/Outlaw standing).
static func build_honor_guard_chain() -> Array[Dictionary]:
	return [
		{
			"id": "hg_main_1",
			"agent_id": "honor_guard",
			"stage": 1,
			"total_stages": 4,
			"tier": 1,
			"cross_tier": true,
			"is_finale": false,
			"type": "kill_grouper",
			"target": 1,
			"progress": 0,
			"title": "Honor Guard I: Prove the Hull",
			"desc": "Vanguard trial: defeat an Apollonian Grouper in Tier I without turning pirate.",
			"reward_qb": 400,
			"reward_crystals": 2,
			"reward_standing": 18,
			"reward_loot_rarity": "magic",
		},
		{
			"id": "hg_main_2",
			"agent_id": "honor_guard",
			"stage": 2,
			"total_stages": 4,
			"tier": 1,
			"cross_tier": true,
			"is_finale": false,
			"type": "reach_tier",
			"target": 2,
			"progress": 0,
			"title": "Honor Guard II: Breach to Fibonacci",
			"desc": "Dive a Tier I Trench to Cantor Drop, survive the Great Trench, and reach Tier II.",
			"reward_qb": 750,
			"reward_crystals": 2,
			"reward_standing": 25,
			"reward_loot_rarity": "magic",
		},
		# ── Tier III–V Main Story Chain Stubs (M5 Endgame Axis of Recursion) ──
		{
			"id": "hg_main_3",
			"agent_id": "honor_guard",
			"stage": 3,
			"total_stages": 4,
			"tier": 2,
			"cross_tier": true,
			"is_finale": false,
			"type": "reach_tier",
			"target": 3,
			"progress": 0,
			"title": "Honor Guard III [T3 STUB]: Midnight Descent",
			"desc": "Advance past Station Fibonacci to Station Euler (Tier III).",
			"reward_qb": 1400,
			"reward_crystals": 3,
			"reward_standing": 30,
			"reward_loot_rarity": "magic",
		},
		{
			"id": "hg_main_4",
			"agent_id": "honor_guard",
			"stage": 4,
			"total_stages": 4,
			"tier": 3,
			"cross_tier": true,
			"is_finale": true,
			"type": "reach_tier",
			"target": 4,
			"progress": 0,
			"title": "Honor Guard IV [T4-T5 STUB]: Into the Halls",
			"desc": "Reach Tier IV (Mandel) & confront deeper recursion anomalies.",
			"reward_qb": 2600,
			"reward_crystals": 4,
			"reward_standing": 40,
			"reward_loot_rarity": "magic",
		},
	]


## Roll a quick roaming contract offered by a Tier I Drifter Contractor.
static func roll_drifter_contract(tier: int, seed_val: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val ^ 0x2f1a9c33
	var mult := _tier_scale(tier)
	var pick := rng.randi() % 3
	var c := {}
	if pick == 0:
		var qty := 6 + (rng.randi() % 6)
		c = {"type": "mine_ore", "target": qty, "title": "Drifter Order: %d Ore" % qty,
			"desc": "Mine %d ore units on this disc before leaving the tier." % qty,
			"qb": int(round(95.0 * mult))}
	elif pick == 1:
		var kills := 4 + (rng.randi() % 4)
		c = {"type": "kill_hostile", "target": kills, "title": "Drifter Escort: %d Kills" % kills,
			"desc": "Thin out %d nearby hostiles threatening Drifter routes." % kills,
			"qb": int(round(115.0 * mult))}
	else:
		c = {"type": "sonar", "target": 3, "title": "Drifter Chart: 3 Pings",
			"desc": "Sweep nearby reef geometry with 3 sonar pulses.",
			"qb": int(round(75.0 * mult))}
	return {
		"id": "drifter_%d_%d" % [tier, abs(seed_val) % 10000],
		"agent_id": "contractor",
		"stage": 1,
		"total_stages": 1,
		"tier": tier,
		"cross_tier": false,
		"is_finale": false,
		"type": str(c.type),
		"target": int(c.target),
		"progress": 0,
		"title": str(c.title),
		"desc": str(c.desc),
		"reward_qb": int(c.qb),
		"reward_crystals": 0,
		"reward_standing": 6,
		"reward_loot_rarity": "",
	}
