extends SceneTree
## Station Contract Boards (GDD §6.1): every Benthic Station staffs its own 4 Specialists
## + 2 Generalists with 5-mission chains, and every objective can be finished on that
## station's own tier.
##   - Roster shape and unique agents per station (Tiers I-V, plus NG+ Tier VII)
##   - Completability: kill targets spawn ambiently at that tier, mineral targets are
##     the tier's signature ore, Mindvirus objectives only where Mindvirus appears
##   - Event routing: subject matching, enemy aliases, spawnlings don't count
##   - Old saves: rosters cloned from Primus upgrade in place and keep progress
##   - Portraits: deeper-station agents get their own glyph face, not Vesper's

const ContractDBScript := preload("res://scripts/quests/contract_db.gd")
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")
const StationAgentsScript := preload("res://data/station_agents.gd")
const MineralDBScript := preload("res://scripts/economy/mineral_db.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const KNOWN_TYPES := ["mine_ore", "mine_mineral", "locks", "perfect_locks", "sonar", "explore_dist",
		"pick_drop", "descent", "kill_hostile", "kill_enemy", "kill_miniboss", "kill_mindvirus",
		"kill_jelly", "kill_grouper", "reach_tier"]

var _f := 0
var _fails := 0
var _main: Node2D


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


## Ambient enemy managers that can spawn `subject` on absolute tier `t`.
func _spawners(subject: String, t: int) -> Array:
	var out := []
	for m in _main.enemy_nodes:
		if not _ambient_at(m, t):
			continue
		var ids: Array = [StationAgentsScript.canonical_enemy(str(m.call("enemy_id")))]
		var sp: Variant = m.get("SPECIES")
		if sp is Array:
			ids.append_array(sp as Array)
		if subject in ids:
			out.append(m)
	return out


## True for an enemy_base manager that spawns on its own at tier `t` (the krill swarm and
## other non-enemy_base managers only spawn when called, so they never qualify).
func _ambient_at(m: Node, t: int) -> bool:
	return m.has_method("min_tier") and bool(m.call("ambient_spawns")) and int(m.call("min_tier")) <= t


func _missions(roster: Dictionary) -> Array:
	var out := []
	for group in ["specialists", "generalists"]:
		for ag in roster[group]:
			out.append_array(ag.missions)
	return out


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		return false
	if _f < 4:
		return false
	var game := root.get_node("Game")
	game.agent_chains.clear()
	game.active_contracts.clear()

	# 1. Roster shape & identity per station
	var primus_ids := []
	for ag in ContractDBScript.SPECIALIST_DEFS + ContractDBScript.GENERALIST_DEFS:
		primus_ids.append(str(ag.id))
	var all_deep_ids := {}
	for t in [1, 2, 3, 4, 5, 7]:
		var k := WorldLawsScript.tier_in_cycle(t)
		var roster := AgentSystemScript.ensure_station_roster(t)
		var specs: Array = roster.specialists
		var gens: Array = roster.generalists
		var shape_ok := specs.size() == 4 and gens.size() == 2
		var mids := {}
		for m in _missions(roster):
			mids[str(m.id)] = true
		for ag in specs + gens:
			shape_ok = shape_ok and (ag.missions as Array).size() == 5
		_check("T%d %s: 4 Specialists + 2 Generalists, 5 missions each, unique mission ids" % [t, WorldLawsScript.station_name(t)],
				shape_ok and mids.size() == 30 and int(roster.get("version", 0)) == ContractDBScript.ROSTER_VERSION)
		if k >= 2:
			var own := true
			for ag in specs + gens:
				own = own and not (str(ag.id) in primus_ids)
				if t <= 5:
					own = own and not all_deep_ids.has(str(ag.id))
					all_deep_ids[str(ag.id)] = true
			_check("T%d staffs its own agents (none borrowed from Primus or another station)" % t, own)

	# 2. Every objective can be finished on that station's own tier
	for t in [2, 3, 4, 5, 7]:
		var k := WorldLawsScript.tier_in_cycle(t)
		var prof: Dictionary = StationAgentsScript.PROFILES[k]
		var problems: Array[String] = []
		for m in _missions(AgentSystemScript.ensure_station_roster(t)):
			var ty := str(m.type)
			var subj := str(m.get("subject", ""))
			if not (ty in KNOWN_TYPES):
				problems.append("%s: unknown type %s" % [m.id, ty])
			match ty:
				"mine_mineral":
					if subj != str(prof.mineral) or MineralDBScript.id_for_tier(t) != subj:
						problems.append("%s: mineral %s isn't the tier's signature ore" % [m.id, subj])
				"kill_enemy":
					if _spawners(subj, t).is_empty():
						problems.append("%s: no ambient spawner for %s at T%d" % [m.id, subj, t])
				"kill_miniboss":
					var any_boss := false
					for mgr in _main.enemy_nodes:
						if _ambient_at(mgr, t) and (bool(mgr.call("is_miniboss")) or str(mgr.call("enemy_id")) == "apollonian_grouper"):
							any_boss = true
					if (subj != "" and _spawners(subj, t).is_empty()) or (subj == "" and not any_boss):
						problems.append("%s: miniboss %s can't spawn at T%d" % [m.id, subj, t])
				"kill_mindvirus":
					if k < 3:
						problems.append("%s: Mindvirus objective before Tier III" % m.id)
				"kill_jelly", "kill_grouper":
					problems.append("%s: Primus-only objective %s" % [m.id, ty])
				"explore_dist":
					if int(m.target) > 1100:
						problems.append("%s: %d m is past the disc's reach" % [m.id, int(m.target)])
			if "Primus" in str(m.desc) or "Primeite" in str(m.title):
				problems.append("%s: Primus text at %s" % [m.id, WorldLawsScript.station_name(t)])
		if not problems.is_empty():
			print("  ", "\n  ".join(problems))
		_check("T%d: all 30 missions are completable on the tier's own discs" % t, problems.is_empty())

	# 3. Event routing
	var fib := AgentSystemScript.ensure_station_roster(2)
	var fib_mine: Dictionary = (fib.specialists[0].missions as Array)[0]
	AgentSystemScript.accept_contract(fib_mine)
	var live: Dictionary = game.active_contracts[0]
	AgentSystemScript.record_event("mine_mineral", 3, false, "primeite")
	var after_wrong := int(live.progress)
	AgentSystemScript.record_event("mine_mineral", 3, false, "fibonite")
	_check("mine_mineral advances only on the matching ore", str(live.type) == "mine_mineral" and after_wrong == 0 and int(live.progress) == 3)

	game.active_contracts.clear()
	var eul := AgentSystemScript.ensure_station_roster(3)
	var quarantine: Dictionary = eul.generalists[0]
	var angler_m: Dictionary = (quarantine.missions as Array)[1]
	AgentSystemScript.accept_contract(angler_m)
	live = game.active_contracts[0]
	var angler_mgr: Node = null
	var grouper_mgr: Node = null
	for mgr in _main.enemy_nodes:
		if not mgr.has_method("enemy_id"):
			continue
		match str(mgr.call("enemy_id")):
			"julia_angler":
				angler_mgr = mgr
			"apollonian_grouper":
				grouper_mgr = mgr
	angler_mgr.call("_record_contract_kill", {"pos": Vector2.ZERO}, "julia_angler", false)
	_check("legacy julia_angler kills count for julia_anglerfish contracts", str(live.get("subject", "")) == "julia_anglerfish" and int(live.progress) == 1)

	game.active_contracts.clear()
	fib.generalists[0]["step"] = 4   # stages 1-4 already turned in
	var harbor_finale: Dictionary = (fib.generalists[0].missions as Array)[4]
	AgentSystemScript.accept_contract(harbor_finale)
	live = game.active_contracts[0]
	grouper_mgr.call("_record_contract_kill", {"kind": "circle_fish"}, "apollonian_grouper", false)
	var after_minion := int(live.progress)
	grouper_mgr.call("_record_contract_kill", {"kind": "grouper"}, "apollonian_grouper", false)
	_check("Grouper circle-fish don't count; the Grouper itself completes kill_miniboss", after_minion == 0 and int(live.progress) == 1)

	game.qbits = 0
	var res: Dictionary = AgentSystemScript.turn_in_contract(str(live.id))
	_check("Turning in a Fibonacci Generalist finale pays scaled Qbits and completes the chain",
			bool(res.ok) and int(res.qb) == int(round(520.0 * 1.55)) and bool(fib.generalists[0].completed))

	# 4. Old saves: a Primus-cloned Tier II roster upgrades and keeps progress
	var old := {
		"tier": 2,
		"specialists": [
			{"id": "spec_mining", "step": 2, "completed": false, "missions": []},
			{"id": "spec_combat", "step": 5, "completed": true, "missions": []},
		],
		"generalists": [{"id": "gen_quartermaster", "step": 1, "completed": false, "missions": []}],
		"vip_unlocked": false,
		"honor_guard": {"id": "honor_guard", "step": 1, "completed": false, "missions": []},
	}
	game.agent_chains["2"] = old
	var up := AgentSystemScript.ensure_station_roster(2)
	_check("Old Tier II roster upgrades to Fibonacci's agents, keeping each slot's progress",
			str(up.specialists[0].id) == "fib_mining" and int(up.specialists[0].step) == 2
			and bool(up.specialists[1].completed) and int(up.specialists[1].step) == 5
			and str(up.generalists[0].id) == "fib_harbor" and int(up.generalists[0].step) == 1
			and int(up.honor_guard.step) == 1 and int(up.version) == ContractDBScript.ROSTER_VERSION
			and game.agent_chains["2"] == up)

	# 5. Portraits (loaded here, not preloaded: it needs the Palette autoload to compile)
	var AsciiPortraitScript: GDScript = load("res://scripts/ui/ascii_portrait.gd")
	var cart: Dictionary = AsciiPortraitScript.role_config("eul_cartographer")
	var unknown: Dictionary = AsciiPortraitScript.role_config("not_an_agent")
	_check("Deeper-station agents get their own glyph portrait; unknown roles fall back to Vesper",
			str(cart.tag) == "CARTOGRAPHER VELL" and str(AsciiPortraitScript.role_config("spec_mining").tag) == "FOREMAN KESTREL"
			and str(unknown.tag) == "VESPER" and AsciiPortraitScript.portrait_rows("rie_oracle").size() == 11)

	print("DONE fails=%d" % _fails)
	quit(0 if _fails == 0 else 1)
	return true
