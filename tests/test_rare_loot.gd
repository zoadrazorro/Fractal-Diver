extends SceneTree
## Verifies M3.2c Champion & Named Unique enemy variants, Rare multi-affix drops,
## Salvage Find / Qbit Find bonuses, and Fabricator Upgrade Bench rerolling.
##   $GODOT --headless --path . -s tests/test_rare_loot.gd   -> "DONE fails=0"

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
	if _f < 3:
		return false

	var game := root.get_node("Game")

	# 1. Rare module generation (3-4 affixes, two-word title, Lumen Yellow)
	var rare_item := LootGen.roll_module(1, "rare", true, 4242)
	var aff_cnt := str(rare_item.affix_desc).split(",", false).size()
	_check("Rare item generates 3-4 affixes (%d)" % aff_cnt, rare_item.rarity == "rare" and aff_cnt >= 3 and aff_cnt <= 4)
	var rcol := LootGen.rarity_color("rare")
	_check("Rare color is Lumen Yellow (r>0.9, g>0.75)", rcol.r > 0.9 and rcol.g > 0.75 and rcol.b < 0.4)

	# 2. Reroll preserves sockets & Lemmas while upgrading rarity
	var crafted := LootGen.craft_module("sonic_emitter", 1, "Sonic Emitter", 120)
	LootGen.socket_lemma(crafted, "sonic_coil")
	var up1 := LootGen.reroll_module(crafted, true, 101)
	var up2 := LootGen.reroll_module(up1, true, 202)
	var up3 := LootGen.reroll_module(up2, true, 303)
	_check("reroll_module upgrades standard -> uncommon -> magic -> rare", up1.rarity == "uncommon" and up2.rarity == "magic" and up3.rarity == "rare")
	_check("reroll_module preserves sockets and inserted Lemma", int(up3.sockets_max) == 2 and (up3.sockets as Array).has("sonic_coil"))
	_check("reroll_module keeps Lemma bonus stacked cleanly", float((up3.bonus as Dictionary).get("stun_bonus", 0.0)) >= 0.20 - 1e-4)

	# 3. Salvage Find & Qbit Find flow from fitted items -> LootDrops
	var sf_item := {"def_id": "overdrive_cap", "tier": 1, "bonus": {"salvage_find": 120.0, "qbit_find": 50.0}}
	_main.sub.apply_fitting_items("diver_mk1", [sf_item], game.pilot_attrs)
	_check("Fitting tracks Salvage Find & Qbit Find from item affixes", is_equal_approx(_main.sub.fitting.salvage_find, 120.0) and is_equal_approx(_main.sub.fitting.qbit_find, 50.0))
	_main.loot_drops.clear_drops()
	_main.loot_drops.spawn_qbits(_main.sub.position + Vector2(300, 0), 20)
	_check("Qbit drop scales with fitted Qbit Find (+50% -> 30)", int((_main.loot_drops.drops[0] as Dictionary).amount) == 30)

	# 4. Champion packs & Named Unique enemies + guaranteed Magic+ Unique drop
	var ray_mgr: Node2D = null
	for m in _main.enemy_nodes:
		if m != null and m.has_method("enemy_id") and str(m.call("enemy_id")) == "sierpinski_ray":
			ray_mgr = m
			break
	_check("Found sierpinski_ray manager", ray_mgr != null)
	if ray_mgr != null:
		ray_mgr.enemies.clear()
		var base_hp := float(ray_mgr.call("scaled_hp", 1))
		var champs: Array = ray_mgr.call("spawn_variant", _main.sub.position, "champion", 3)
		_check("Champion pack spawns 3 enemies with 1.75x HP & 1 shared affix", champs.size() == 3 and is_equal_approx(float((champs[0] as Dictionary).hp), base_hp * 1.75) and ((champs[0] as Dictionary).affixes as Array).size() == 1)
		var uniqs: Array = ray_mgr.call("spawn_variant", _main.sub.position, "unique", 1)
		var u: Dictionary = uniqs[0]
		_check("Named Unique spawns with 3.1x HP, 2 affixes & generated title", is_equal_approx(float(u.hp), base_hp * 3.1) and (u.affixes as Array).size() == 2 and str(u.variant_name).length() > 8)

		_main.loot_drops.clear_drops()
		ray_mgr.call("_record_kill_and_loot", u, 1)
		var has_magic_or_rare := false
		for d in _main.loot_drops.drops:
			if str((d as Dictionary).get("kind", "")) == "module":
				var r := str(((d as Dictionary).item as Dictionary).rarity)
				if r == "magic" or r == "rare":
					has_magic_or_rare = true
		_check("Named Unique kill drops guaranteed Magic+ module", has_magic_or_rare)

	# 5. DockScreen Upgrade Bench button hook
	game.qbits = 400
	game.add_crystal(1, 2)
	game.stored_modules.clear()
	game.grant_module_item(LootGen.craft_module("pulse_laser", 1, "Pulse Laser", 110))
	_main.dock_screen.visible = true
	_main.dock_screen.selected_socket_mod = 0
	game.docked = true
	_main.dock_screen.call("_reroll_selected_module")
	_main.dock_screen.visible = false
	game.docked = false
	var rerolled: Dictionary = game.stored_modules[0]
	_check("Fabricator Upgrade Bench upgrades module to uncommon (-120 qb, -1 crystal)", str(rerolled.rarity) == "uncommon" and game.qbits == 280 and int(game.data_crystals[1]) == 1)

	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
