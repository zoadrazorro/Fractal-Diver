class_name ContractDB
extends RefCounted
## Contract & Quest Chain definitions for Station Agents, Honor Guard, and Drifters:
##   - 4 Specialist Agents per station (5 missions each, rolled from seed + tier)
##   - 2 hand-written Generalist Agents per station (5 missions each)
##   - 1 Honor Guard Agent (cross-tier main expedition arc; triggers Faction Enforcement)
##   - Procedural Drifter Contractor contracts for roaming interactions
##
## Station Primus (cycle tier 1) uses SPECIALIST_DEFS / GENERALIST_DEFS below. Fibonacci,
## Euler, Mandel and Riemann (cycle tiers 2-5) get their own agents and chains from
## data/station_agents.gd. NG+ tiers reuse the station of their cycle tier.

const StationAgentsScript := preload("res://data/station_agents.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const MineralDBScript := preload("res://scripts/economy/mineral_db.gd")

## Bumped when roster content changes; AgentSystem rebuilds older saved rosters.
const ROSTER_VERSION := 2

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


## The 4 Specialist defs (id, name, title, kind) staffing the station at `tier`.
static func specialist_defs(tier: int) -> Array:
	var r := StationAgentsScript.roster_for(WorldLawsScript.tier_in_cycle(tier))
	return SPECIALIST_DEFS if r.is_empty() else (r.specialists as Array)


## The 2 Generalist defs (id, name, title[, missions]) staffing the station at `tier`.
static func generalist_defs(tier: int) -> Array:
	var r := StationAgentsScript.roster_for(WorldLawsScript.tier_in_cycle(tier))
	return GENERALIST_DEFS if r.is_empty() else (r.generalists as Array)


## The 5-mission chain for a Specialist def at `tier`.
static func specialist_chain(def: Dictionary, tier: int, w_seed: int) -> Array[Dictionary]:
	var k := WorldLawsScript.tier_in_cycle(tier)
	if k <= 1:
		return build_specialist_chain(str(def.id), tier, w_seed)
	return _build_deep_specialist_chain(def, tier, k, w_seed)


## The 5-mission chain for a Generalist def at `tier`.
static func generalist_chain(def: Dictionary, tier: int) -> Array[Dictionary]:
	if def.has("missions"):
		return _materialize_bespoke(str(def.id), tier, _tier_scale(tier), def.missions as Array)
	return build_generalist_chain(str(def.id), tier)


## Specialist chains for Fibonacci, Euler, Mandel and Riemann. Objectives come from the
## station's PROFILE (signature mineral, local fauna, miniboss), so every stage can be
## finished on that tier's own discs; targets and wording vary with the seed.
static func _build_deep_specialist_chain(def: Dictionary, tier: int, k: int, w_seed: int) -> Array[Dictionary]:
	var agent_id := str(def.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w_seed) ^ agent_id.hash() ^ (tier * 7919)
	var mult := _tier_scale(tier)
	var prof: Dictionary = StationAgentsScript.PROFILES[k]
	var station := str(StationAgentsScript.roster_for(k).get("station", "")).capitalize()
	var min_id := str(prof.mineral)
	var min_name := MineralDBScript.name_for(min_id)
	var fauna: Array = prof.fauna
	var f0 := str(fauna[0])
	var f1 := str(fauna[1])
	var f2 := str(fauna[2])
	var boss := str(prof.miniboss)
	var chain: Array[Dictionary] = []

	for step in 5:
		var stage := step + 1
		var is_finale := (stage == 5)
		var o := {}
		match str(def.kind):
			"mining":
				match stage:
					1:
						var q := 8 + k + rng.randi_range(0, 3)
						o = {"type": "mine_mineral", "subject": min_id, "target": q, "title": "%s Quota" % min_name,
							"desc": "Extract %d %s to feed %s's fabricators." % [q, min_name, station]}
					2:
						o = {"type": "locks", "target": 3, "title": "Deep Resonance",
							"desc": "Complete 3 Phase-Lock extractions on %s's seams." % station}
					3:
						o = {"type": "perfect_locks", "target": 1, "title": "Clean Cut",
							"desc": "Land 1 perfect Phase-Lock: hold the band without slipping."}
					4:
						var q4 := 16 + 2 * k + rng.randi_range(0, 4)
						o = {"type": "mine_mineral", "subject": min_id, "target": q4, "title": "%s Stockpile" % min_name,
							"desc": "Mine %d %s to rebuild the station's reserve." % [q4, min_name]}
					_:
						var q5 := 24 + 3 * k + rng.randi_range(0, 5)
						o = {"type": "mine_mineral", "subject": min_id, "target": q5, "title": "Mother Lode",
							"desc": "Haul %d %s home in one long shift." % [q5, min_name]}
			"combat":
				match stage:
					1:
						var n1 := 3 + rng.randi_range(0, 1)
						o = {"type": "kill_enemy", "subject": f0, "target": n1, "title": "Cull Order",
							"desc": "Destroy %d %s near %s's approaches." % [n1, StationAgentsScript.fauna_name(f0), station]}
					2:
						var n2 := 8 + k + rng.randi_range(0, 2)
						o = {"type": "kill_hostile", "target": n2, "title": "Swarm Sweep",
							"desc": "Eliminate %d hostile creatures of any kind." % n2}
					3:
						var n3 := 2 + rng.randi_range(0, 1)
						o = {"type": "kill_enemy", "subject": f1, "target": n3, "title": "Priority Target",
							"desc": "Kill %d %s marked by station sonar." % [n3, StationAgentsScript.fauna_name(f1)]}
					4:
						if bool(prof.mindvirus):
							var n4 := k - 1
							o = {"type": "kill_mindvirus", "target": n4, "title": "Quarantine Line",
								"desc": "Destroy %d Mindvirus-infected creatures (magenta glitch) before they spread." % n4}
						else:
							o = {"type": "kill_enemy", "subject": f2, "target": 3, "title": "Lane Clearance",
								"desc": "Clear 3 %s drifting into the mining lanes." % StationAgentsScript.fauna_name(f2)}
					_:
						if boss != "":
							o = {"type": "kill_miniboss", "subject": boss, "target": 1, "title": "Cull the Apex",
								"desc": "Hunt down and destroy the %s." % StationAgentsScript.fauna_name(boss)}
						else:
							o = {"type": "kill_miniboss", "target": 1, "title": "Cull the Apex",
								"desc": "Hunt down and destroy 1 miniboss: a Peano Hydra, Collatz Cuttlefish or Weierstrass Hammerhead."}
			"survey":
				match stage:
					1:
						o = {"type": "sonar", "target": 4 + k, "title": "Acoustic Ping",
							"desc": "Emit %d sonar sweeps to refresh channel signatures." % (4 + k)}
					2:
						var dist := mini(1100, 600 + 100 * k)
						o = {"type": "explore_dist", "target": dist, "title": "Long-Range Telemetry",
							"desc": "Reach %d m or further from %s." % [dist, station]}
					3:
						o = {"type": "locks", "target": 2, "title": "Seam Sampling",
							"desc": "Verify seam harmonics with 2 Phase-Locks."}
					4:
						o = {"type": "descent", "target": 1, "title": "Trench Sounding",
							"desc": "Dive a Trench and finish the Descent to log the shaft's profile."}
					_:
						var pings := 8 + 2 * k
						o = {"type": "sonar", "target": pings, "title": "Full Sweep",
							"desc": "Run %d sonar pings to lock %s's sector charts." % [pings, station]}
			_:   # salvage
				match stage:
					1:
						o = {"type": "pick_drop", "target": 1, "title": "Beacon Pickup",
							"desc": "Recover 1 field drop (module, Qbits or crystal) from a fallen hostile."}
					2:
						var q2 := 10 + 2 * k + rng.randi_range(0, 3)
						o = {"type": "mine_ore", "target": q2, "title": "Bulk Ore Hauling",
							"desc": "Mine %d ore units of any kind for emergency hull stockpiles." % q2}
					3:
						var n3s := 10 + k
						o = {"type": "kill_hostile", "target": n3s, "title": "Salvage Corridor",
							"desc": "Clear %d hostiles blocking the salvage lanes." % n3s}
					4:
						o = {"type": "pick_drop", "target": 2, "title": "Field Recovery",
							"desc": "Recover 2 field drops from the wreck lanes."}
					_:
						var n5 := 4 + rng.randi_range(0, 1)
						o = {"type": "kill_enemy", "subject": f2, "target": n5, "title": "Escort the Haul",
							"desc": "Kill %d %s preying on salvage convoys." % [n5, StationAgentsScript.fauna_name(f2)]}

		chain.append({
			"id": "%s_t%d_s%d" % [agent_id, tier, stage],
			"agent_id": agent_id,
			"stage": stage,
			"total_stages": 5,
			"tier": tier,
			"cross_tier": false,
			"is_finale": is_finale,
			"type": str(o.type),
			"subject": str(o.get("subject", "")),
			"target": int(o.target),
			"progress": 0,
			"title": "%s %d/5" % [str(o.title), stage],
			"desc": str(o.desc),
			"reward_qb": int(round((85.0 + float(stage) * 55.0 + (180.0 if is_finale else 0.0)) * mult)),
			"reward_crystals": 1 if stage >= 4 else 0,
			"reward_standing": 14 if is_finale else 6,
			"reward_loot_rarity": ("rare" if k >= 4 else "magic") if is_finale else ("uncommon" if stage == 3 else ""),
		})
	return chain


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
			"subject": str(r.get("subject", "")),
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
			"title": "Honor Guard III: Midnight Descent",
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
			"title": "Honor Guard IV: Into the Halls",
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
