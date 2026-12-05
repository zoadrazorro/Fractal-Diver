extends SceneTree
## Verifies M3.2a Pilot Stats, XP curve, 4 core attributes, respec, and derived character sheet.
##   $GODOT --headless --path . -s tests/test_pilot_stats.gd   -> "DONE fails=0"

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
	_check("XP L1->L2 formula is 120", PilotStats.xp_for_next_level(1) == 120)
	_check("XP L2->L3 formula follows 120*2^2.4", PilotStats.xp_for_next_level(2) == roundi(120.0 * pow(2.0, 2.4)))
	_check("Base max level cap is 75", PilotStats.max_level(0) == 75 and PilotStats.max_level(1) == 100)

	game.pilot_level = 1
	game.pilot_xp = 0
	game.pilot_unspent = 0
	game.pilot_attrs = {"hull": 0, "drive": 0, "sync": 0, "cognition": 0}

	var gained := int(game.add_xp(130, "test"))
	_check("add_xp(130) levels up to Lv 2 (+5 pts, 10 remainder XP)", gained == 1 and game.pilot_level == 2 and game.pilot_xp == 10 and game.pilot_unspent == 5)

	var ok_spend := bool(game.spend_attr("hull", 2)) and bool(game.spend_attr("drive", 1)) and bool(game.spend_attr("sync", 1)) and bool(game.spend_attr("cognition", 1))
	_check("spend_attr allocates all 5 points cleanly", ok_spend and game.pilot_unspent == 0)
	_check("spend_attr blocks overspend when 0 pts left", not game.spend_attr("hull", 1))

	var fit := Fitting.from_ids("diver_mk1", ["overdrive_cap"], game.pilot_attrs)
	_check("Drive adds +0.2 MW PG headroom per pt", is_equal_approx(fit.pilot_pg_bonus, 0.2))
	_check("Cognition adds +0.5 LU and +2 Charge per pt", is_equal_approx(fit.pilot_logic_bonus, 0.5) and is_equal_approx(fit.pilot_charge_flat, 2.0))
	_check("Hull adds +3 Struct and +2 Armour per pt", is_equal_approx(fit.pilot_struct_bonus, 6.0) and is_equal_approx(fit.pilot_armor_bonus, 4.0))
	_check("Sync boosts crit chance (+0.2%/pt) and Phase-Lock band (+0.1%/pt)", is_equal_approx(fit.pilot_crit_chance, 0.052) and is_equal_approx(fit.pilot_lock_band_mult, 1.001))

	var sub: Node = _main.sub
	sub.refresh_fitting()
	var sfit: Fitting = sub.get("fitting")
	_check("AsciiSub syncs pilot Charge/Armour/Struct", sub.max_charge > sfit.hull.max_charge * sfit.charge_mult and sub._effective_max_armor() > sfit.hull.max_armor and sub._effective_max_struct() > sfit.hull.max_struct)
	var base_band := 0.30
	_check("PhaseLock band_width scales by pilot_lock_band_mult", _main.phase_lock.band_width() > base_band)

	# Station respec check
	game.qbits = 500
	game.docked = false
	var fail_respec: Dictionary = game.respec_pilot()
	_check("Respec rejected away from Benthic Station", not bool(fail_respec.get("ok", false)))
	game.docked = true
	game.dock_kind = "station"
	var ok_respec: Dictionary = game.respec_pilot()
	_check("Respec at station refunds spent pts for Qbits", bool(ok_respec.get("ok", false)) and game.pilot_unspent == 5 and PilotStats.total_spent(game.pilot_attrs) == 0 and game.qbits < 500)

	# Derived character sheet + SF curve + Abyssal resist penalty check
	var sheet := PilotStats.derived_sheet(fit, {"hull": 5, "drive": 10, "sync": 10, "cognition": 10}, 5, "drill2", 1.0)
	_check("Tier 5 abyssal resist penalty is -40%", is_equal_approx(float(sheet["abyssal_resist_penalty_pct"]), -40.0))
	_check("Derived sheet calculates SF diminished returns", is_equal_approx(PilotStats.effective_salvage_find(250.0, "rare"), 125.0))

	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
