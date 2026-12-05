class_name AgentSystem
extends Node
## Station Agents, Honor Guard, VIP Trading Hub, and Contract Progress Tracker.
## Maintains standard station rosters (4 Specialists + 2 Generalists + Honor Guard),
## enforces the 7-contract active cap, and tracks live combat/mining/survey progress.

const ContractDBScript := preload("res://scripts/quests/contract_db.gd")
const LootGenScript := preload("res://scripts/economy/loot_gen.gd")

signal contract_progressed(contract: Dictionary)
signal contract_ready_to_turn_in(contract: Dictionary)
signal vip_unlocked(tier: int)
signal honor_guard_unlocked(tier: int)

const HONOR_GUARD_CHAINS_REQUIRED := 3


static func _game() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("Game")
	return null


static func _depth() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("Depth")
	return null


static func _tier_key(tier: int) -> String:
	return str(maxi(1, tier))


## Ensure persistent state for all 6 Station Agents + Honor Guard exists for `tier`.
static func ensure_station_roster(tier: int) -> Dictionary:
	var g := _game()
	var t := maxi(1, tier)
	var key := _tier_key(t)
	if g != null:
		var chains: Dictionary = g.get("agent_chains")
		if chains.has(key) and chains[key] is Dictionary:
			return chains[key] as Dictionary

	var w_seed := int(g.get("world_seed")) if g != null else 1337
	var specs: Array[Dictionary] = []
	for sd in ContractDBScript.SPECIALIST_DEFS:
		specs.append({
			"id": str(sd.id),
			"name": str(sd.name),
			"title": str(sd.title),
			"kind": "specialist",
			"step": 0,
			"completed": false,
			"missions": ContractDBScript.build_specialist_chain(str(sd.id), t, w_seed),
		})
	var gens: Array[Dictionary] = []
	for gd in ContractDBScript.GENERALIST_DEFS:
		gens.append({
			"id": str(gd.id),
			"name": str(gd.name),
			"title": str(gd.title),
			"kind": "generalist",
			"step": 0,
			"completed": false,
			"missions": ContractDBScript.build_generalist_chain(str(gd.id), t),
		})

	var roster := {
		"tier": t,
		"specialists": specs,
		"generalists": gens,
		"vip_unlocked": false,
		"honor_guard": {
			"id": "honor_guard",
			"name": "Vanguard Kael",
			"title": "Honor Guard Envoy",
			"step": 0,
			"completed": false,
			"missions": ContractDBScript.build_honor_guard_chain(),
		},
	}
	if g != null:
		(g.get("agent_chains") as Dictionary)[key] = roster
	return roster


## Count completed 5-mission agent chains at `tier` (0..6).
static func completed_chains_count(tier: int) -> int:
	var roster := ensure_station_roster(tier)
	var done := 0
	for group_key in ["specialists", "generalists"]:
		for ag in roster.get(group_key, []):
			if ag is Dictionary and bool((ag as Dictionary).get("completed", false)):
				done += 1
	return done


static func is_vip_unlocked(tier: int) -> bool:
	var roster := ensure_station_roster(tier)
	return bool(roster.get("vip_unlocked", false)) or completed_chains_count(tier) >= 6


static func is_honor_guard_unlocked(tier: int) -> bool:
	var g := _game()
	var locked := bool(g.get("faction_pirate_locked")) if g != null else false
	return completed_chains_count(tier) >= HONOR_GUARD_CHAINS_REQUIRED or locked


static func is_contract_active(contract_id: String) -> bool:
	var g := _game()
	if g == null:
		return false
	for c in g.get("active_contracts"):
		if str(c.get("id", "")) == contract_id:
			return true
	return false


static func can_accept_more() -> bool:
	var g := _game()
	if g == null:
		return false
	return (g.get("active_contracts") as Array).size() < int(g.get("MAX_CONTRACTS"))


## Accept a specific contract dict into Game.active_contracts (up to 7).
static func accept_contract(contract: Dictionary) -> Dictionary:
	var g := _game()
	var d := _depth()
	if g == null or contract.is_empty():
		return {"ok": false, "reason": "No mission available."}
	var cid := str(contract.get("id", ""))
	if is_contract_active(cid):
		return {"ok": false, "reason": "Already tracking this contract."}
	var ac: Array = g.get("active_contracts")
	var max_c := int(g.get("MAX_CONTRACTS"))
	if ac.size() >= max_c:
		return {"ok": false, "reason": "Contract cap reached (%d / %d)." % [ac.size(), max_c]}
	if str(contract.get("agent_id", "")) == "honor_guard":
		# Faction Enforcement rule: initiating Honor Guard main chain locks out Piracy / Outlaw.
		g.set("faction_pirate_locked", true)
		if int(g.get("alignment")) > 0:
			g.set("alignment", 0)
		g.emit_signal("standing_changed")

	var inst := contract.duplicate(true)
	var cur_tier := int(d.get("current_tier")) if d != null else 1
	if str(inst.get("type", "")) == "reach_tier" and cur_tier >= int(inst.get("target", 999)):
		inst["progress"] = int(inst.get("target", 1))
	ac.append(inst)
	g.emit_signal("contracts_changed")
	return {"ok": true, "contract": inst}


## Accept the next uncompleted mission for a station Agent ("spec_mining", "gen_quartermaster", "honor_guard", etc.).
static func accept_agent_next(tier: int, agent_id: String) -> Dictionary:
	var roster := ensure_station_roster(tier)
	var agent := _find_agent(roster, agent_id)
	if agent.is_empty():
		return {"ok": false, "reason": "Agent not found."}
	if bool(agent.get("completed", false)):
		return {"ok": false, "reason": "Quest chain completed."}
	if agent_id == "honor_guard" and not is_honor_guard_unlocked(tier):
		return {"ok": false, "reason": "Complete %d full agent chains first (%d/%d)." % [
			HONOR_GUARD_CHAINS_REQUIRED, completed_chains_count(tier), HONOR_GUARD_CHAINS_REQUIRED
		]}
	var step := int(agent.get("step", 0))
	var missions: Array = agent.get("missions", [])
	if step < 0 or step >= missions.size():
		return {"ok": false, "reason": "All stages finished."}
	return accept_contract(missions[step] as Dictionary)


## Turn in any ready active contract (`progress >= target`), paying out Banked Qbits + Crystals + Loot.
static func turn_in_contract(contract_id: String, to_wallet: bool = false) -> Dictionary:
	var g := _game()
	var d := _depth()
	if g == null:
		return {"ok": false, "reason": "Game not ready."}
	var ac: Array = g.get("active_contracts")
	var found_idx := -1
	for i in ac.size():
		if str(ac[i].get("id", "")) == contract_id:
			found_idx = i
			break
	if found_idx == -1:
		return {"ok": false, "reason": "Contract not active."}
	var c: Dictionary = ac[found_idx]
	if int(c.get("progress", 0)) < int(c.get("target", 1)):
		return {"ok": false, "reason": "Objective incomplete (%d/%d)." % [int(c.get("progress", 0)), int(c.get("target", 1))]}

	ac.remove_at(found_idx)
	var cur_tier := int(d.get("current_tier")) if d != null else 1
	var qb := int(c.get("reward_qb", 0))
	if to_wallet:
		g.call("add_wallet_qbits", qb)
	else:
		g.set("qbits", int(g.get("qbits")) + qb)
		g.emit_signal("qbits_changed", int(g.get("qbits")))
	var cr := int(c.get("reward_crystals", 0))
	if cr > 0:
		g.call("add_crystal", int(c.get("tier", cur_tier)), cr)
	var st := int(c.get("reward_standing", 5))
	g.call("adjust_standing", st, -st)

	var reward_item := {}
	var rar := str(c.get("reward_loot_rarity", ""))
	if rar != "":
		reward_item = LootGenScript.roll_module(int(c.get("tier", cur_tier)), rar, true, int(Time.get_ticks_usec()))
		g.call("grant_module_item", reward_item)

	var ag_id := str(c.get("agent_id", ""))
	var t := int(c.get("tier", cur_tier))
	var roster := ensure_station_roster(t)
	var ag := _find_agent(roster, ag_id)
	if not ag.is_empty():
		var next_step := int(ag.get("step", 0)) + 1
		ag["step"] = next_step
		var missions: Array = ag.get("missions", [])
		if next_step >= missions.size():
			ag["completed"] = true
			if completed_chains_count(t) >= 6:
				roster["vip_unlocked"] = true

	g.emit_signal("contracts_changed")
	return {
		"ok": true,
		"qb": qb,
		"crystals": cr,
		"item": reward_item,
		"vip_now": is_vip_unlocked(t),
	}


static func _find_agent(roster: Dictionary, agent_id: String) -> Dictionary:
	for k in ["specialists", "generalists"]:
		for ag in roster.get(k, []):
			if ag is Dictionary and str((ag as Dictionary).get("id", "")) == agent_id:
				return ag as Dictionary
	var hg: Variant = roster.get("honor_guard", {})
	if hg is Dictionary and str((hg as Dictionary).get("id", "")) == agent_id:
		return hg as Dictionary
	return {}


## Advance all active contracts matching `ev_type` by `amt` (or max-clamp for distance/tier).
static func record_event(ev_type: String, amt: int = 1, set_max: bool = false) -> Array[Dictionary]:
	var newly_ready: Array[Dictionary] = []
	var g := _game()
	if g == null:
		return newly_ready
	var ac: Array = g.get("active_contracts")
	if ac.is_empty():
		return newly_ready
	var changed := false
	for c in ac:
		if str(c.get("type", "")) != ev_type:
			continue
		var tgt := int(c.get("target", 1))
		var cur := int(c.get("progress", 0))
		if cur >= tgt:
			continue
		var nxt := mini(tgt, maxi(cur, amt)) if set_max else mini(tgt, cur + amt)
		if nxt != cur:
			c["progress"] = nxt
			changed = true
			if nxt >= tgt:
				newly_ready.append(c)
	if changed:
		g.emit_signal("contracts_changed")
	return newly_ready
