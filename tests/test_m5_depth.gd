extends SceneTree
## End-to-end M5 integration gate (GDD §7.3, §11-17, §20.4):
##   - Hull classes (Corvette/Frigate/Cruiser), Core slots, dynamic silhouettes
##   - Skill Trees, Module Mastery XP -> Synapse Points -> Fitting/Sub refresh
##   - Uniques, Sets, Theorems (Pythagorean), Recursion Cube & Forge
##   - Full Bestiary managers (#7-#19 + T2-T4 Cryptids), Voidwhale Voidic Gas siphon
##   - Tier II-III+ Corsairs, Warlords, Alignment, and Mindvirus Hull Devour

var _f := 0
var _fails := 0
var _main: Node2D


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		return false
	if _f < 4:
		return false
	if _f > 4:
		quit(1)
		return true

	var game := root.get_node("Game")
	var fit_cls := load("res://scripts/fitting/fitting.gd")
	var hull_cls := load("res://scripts/fitting/hull_def.gd")
	var skills_cls := load("res://scripts/fitting/skill_trees.gd")
	var loot_cls := load("res://scripts/economy/loot_gen.gd")

	# 1. Hull classes & Core slots
	var cruiser: Resource = hull_cls.call("get_hull", "cruiser_mk1")
	_check("Cruiser Mk I loads with 2 Core slots & 3 Graft slots", cruiser != null and int(cruiser.get("core_slots")) == 2 and int(cruiser.get("graft_slots")) == 3)
	game.hull_id = "cruiser_mk1"
	_main.sub.call("refresh_fitting")
	_check("AsciiSub switches cleanly to Cruiser silhouette", float(_main.sub.call("_effective_max_shield")) >= 1000.0)

	# 2. Mastery XP -> Synapse Points -> Skill Node unlock -> Fitting/Sub refresh
	var mres: Dictionary = game.grant_mastery_xp("pulse_laser", 200)
	_check("grant_mastery_xp grants Synapse Points in weapons tree (%s, %s)" % [str(mres), str(game.synapse_points)], int(game.synapse_points.get("weapons", 0)) >= 1)
	var ures: Dictionary = game.unlock_skill_node("weapons", "ordnance", 1)
	var unlocked := bool(ures.get("ok", false))
	_check("unlock_skill_node succeeds cleanly (%s)" % str(ures), unlocked and bool(game.has_skill_node("weapons", "ordnance", 1)))
	var fit_m: Variant = fit_cls.call("from_ids", "cruiser_mk1", ["pulse_laser", "qad_drive"], game.pilot_attrs, game.skill_ranks, game.module_mastery, game.ng_cycle)
	_check("Fitting evaluates skill_ranks & Dictionary module_mastery & Core Bay", fit_m != null and bool(fit_m.get("has_qad")))
	_main.sub.call("refresh_fitting")
	_check("AsciiSub.refresh_fitting succeeds cleanly with Dictionary module_mastery", _main.sub.get("fitting") != null)

	# 3. Weapons catalog & toggle + Voidic Siphon
	game.fitted_modules.append("plasma_lance")
	game.fitted_modules.append("voidic_siphon")
	var avail: Array = game.available_weapons()
	_check("Game.available_weapons exposes plasma_lance & voidic_siphon when fitted", avail.has("plasma_lance") and avail.has("voidic_siphon"))

	# 4. Theorem assembly (Pythagorean = √ 2 = in 3-socket base) & Recursion Forge
	var base3 := loot_cls.call("craft_module", "ablative_plating", 1, "Ablative Lattice Plating", 120) as Dictionary
	base3["sockets_max"] = 3
	base3["sockets"] = []
	for ax in ["√", "2", "="]:
		loot_cls.call("apply_axiom", base3, ax)
	_check("Pythagorean Theorem recognized on √ 2 = order", str(base3.get("rarity", "")) == "theorem" and str(base3.get("theorem_id", "")) == "pythagorean")
	var retiered: Dictionary = loot_cls.call("re_tier_module", base3, 6)
	_check("Recursion Forge re-tiers module to T6 preserving sockets", int(retiered.get("tier", 1)) == 6 and (retiered.get("sockets", []) as Array).size() == 3)

	# 5. Deep Bestiary + Boss managers + Voidwhale gas siphon
	_check("All 12+ enemy managers wired in main.gd", _main.enemy_nodes.size() >= 12)
	_main.deep_bosses.enemies.clear()
	_main.deep_bosses.call("spawn_voidwhale_pod", _main.sub.position + Vector2(120, 0), 5)
	var bh: Dictionary = _main.deep_bosses.call("nearest_blowhole", _main.sub.position, 2200.0)
	var siph_res: Dictionary = _main.deep_bosses.call("siphon_blowhole", bh.get("entity", {}), 2.5, true) if not bh.is_empty() else {}
	_check("Voidwhale blowhole siphons Voidic Gas (%s)" % str(siph_res), bool(siph_res.get("extracted", false)) and game.voidic_gas > 0.0)

	# 6. Mindvirus hull devour vs fallback diver_mk1 + NPC Corsair / Warlord / Alignment
	game.owned_hulls.clear()
	game.owned_hulls.append("diver_mk1")
	game.owned_hulls.append("corvette_mk1")
	game.hull_id = "corvette_mk1"
	game.fitted_modules.clear()
	game.fitted_modules.append("pulse_laser")
	game.fitted_items.clear()
	game.fitted_items.append({"def_id": "pulse_laser", "tier": 1})
	game.last_damage_source = "mindvirus"
	var d_sum: Dictionary = game.finish_expedition("died")
	_check("Mindvirus death devours fitted hull & its modules per GDD §24", bool(d_sum.get("hull_devoured", false)) and not ("corvette_mk1" in game.owned_hulls) and game.hull_id == "diver_mk1" and game.fitted_modules.is_empty())

	game.alignment = 0
	game.adjust_alignment(70)
	_check("Outlaw alignment rank triggered cleanly at +70", game.alignment_rank() == "Outlaw")
	_main.npc_divers.call("spawn_warband_patrol", 4, "recursive_dominion", _main.sub.position + Vector2(400, 0))
	_check("Tier IV Warband & Radiant Warlord spawn cleanly", not (_main.npc_divers.get("divers") as Array).is_empty())

	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
