extends SceneTree
## Verifies Sonic Weapons (sonic_emitter module):
##   - ModuleDef + Fitting stat scaling across tiers, affixes, and Lemma sockets
##   - Weapon cycle unlocking when fitted
##   - Radial AoE pulse damage + stunlock on Abyss enemies & Descent cryptids

var _f := 0
var _main: Node2D
var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS " + msg)
	else:
		print("FAIL " + msg)
		_fails += 1


func _process(_delta: float) -> bool:
	_f += 1
	if _f == 1:
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		return false
	if _f < 3:
		return false

	var game := root.get_node("Game")
	var sub := _main.get("sub") as Node2D
	var weapons := _main.get("weapons") as Node2D
	var krill := _main.get("krill") as Node2D
	var enemy_nodes: Array = _main.get("enemy_nodes")
	var depth := root.get_node("Depth")

	# 1. ModuleDef & Fitting scaling across stats, affixes, Lemmas, and tiers.
	var mod := ModuleDef.get_module("sonic_emitter")
	_check(mod != null and mod.slot == "high" and mod.aoe_radius > 0.0 and mod.stun_duration > 0.0,
		"sonic_emitter ModuleDef loaded with AoE & stun base stats")

	var base_item := LootGen.market_fixed_module("sonic_emitter", 1)
	var base_fit := Fitting.from_items("diver_mk1", [base_item])
	var st_base := base_fit.sonic_stats()
	_check(bool(st_base.active) and base_fit.valid, "base T1 sonic_emitter fits Diver Mk I")
	_check(not bool(st_base.stunlock_capable), "un-affixed T1 base has brief gap (not solo stunlock)")

	var crafted := LootGen.craft_module("sonic_emitter", 1, "Sonic Emitter", 115)
	var sock_res := LootGen.socket_lemma(crafted, "sonic_coil")
	_check(bool(sock_res.ok), "Resonance Coil Lemma sockets into crafted sonic_emitter")
	var sock_fit := Fitting.from_items("diver_mk1", [crafted])
	var st_sock := sock_fit.sonic_stats()
	_check(float(st_sock.stun_s) > float(st_base.stun_s), "socketed Lemma increases stun duration")
	_check(bool(st_sock.stunlock_capable), "socketed sonic_emitter reaches stunlock threshold")

	var t3_item := LootGen.roll_module(3, "magic", true, 4242)
	t3_item["def_id"] = "sonic_emitter"
	t3_item["bonus"] = {
		"shield_bonus": 0.0, "speed_bonus": 0.0, "weapon_dmg_bonus": 0.15,
		"charge_bonus": 0.18, "pressure_bonus": 0, "aoe_bonus": 0.28, "stun_bonus": 0.30,
	}
	var t3_fit := Fitting.from_items("diver_mk1", [t3_item])
	var st_t3 := t3_fit.sonic_stats()
	_check(float(st_t3.radius) > float(st_base.radius) and float(st_t3.damage) > float(st_base.damage),
		"T3 affixed sonic_emitter scales AoE radius & damage")
	_check(bool(st_t3.stunlock_capable) and float(st_t3.cooldown_s) < float(st_base.cooldown_s),
		"T3 affixed sonic_emitter lowers cooldown and stunlocks")

	# 2. Weapon toggle gates sonic_emitter behind fitting.
	game.fitted_modules.clear()
	game.fitted_items.clear()
	game.equipped_weapon = "dart"
	_check(not ("sonic_emitter" in game.available_weapons()), "sonic_emitter locked until fitted")

	game.fitted_modules.append("sonic_emitter")
	game.fitted_items.append(crafted)
	sub.call("refresh_fitting")
	_check("sonic_emitter" in game.available_weapons(), "sonic_emitter unlocked when fitted")
	game.equipped_weapon = "sonic_emitter"

	# 3. Radial AoE pulse damages & stunlocks nearby enemies, leaving far enemies untouched.
	game.docked = false
	paused = false
	sub.set("charge", float(sub.get("max_charge")))
	var st_live: Dictionary = sub.get("fitting").sonic_stats()
	var pulse_r := float(st_live.radius)

	krill.get("krill").clear()
	krill.call("spawn_near", sub.position, 2)
	var krill_list: Array = krill.get("krill")
	krill_list[0].pos = sub.position + Vector2(pulse_r * 0.5, 0.0)
	krill_list[1].pos = sub.position + Vector2(pulse_r + 180.0, 0.0)
	var hp_far_before := float(krill_list[1].hp)

	# Also test a bestiary enemy manager (Cantor Jelly) and Bayesian Barracuda.
	var jelly_mgr := enemy_nodes[1] as Node2D
	jelly_mgr.get("enemies").clear()
	jelly_mgr.call("spawn_near", sub.position, 1)
	var j_list: Array = jelly_mgr.get("enemies")
	j_list[0].pos = sub.position + Vector2(0.0, pulse_r * 0.6)
	var j_hp_before := float(j_list[0].hp)

	weapons.call("_fire_sonic_pulse", 1.0)
	_check((weapons.get("sonic_pulses") as Array).size() == 1, "sonic pulse ring emitted")
	_check(float(krill_list[0].get("stun_t")) > 0.8 and float(krill_list[0].hp) < 8.0,
		"near krill damaged and stunned")
	_check(float(krill_list[1].get("stun_t")) == 0.0 and float(krill_list[1].hp) == hp_far_before,
		"far krill outside AoE unaffected")
	_check(float(j_list[0].get("stun_t")) > 0.8 and float(j_list[0].hp) < j_hp_before,
		"Cantor Jelly damaged and stunned by AoE pulse")

	# Verify stunned enemy remains frozen across ticks until stun decays, then can be re-stunned (stunlock).
	var pos_before: Vector2 = j_list[0].pos
	j_list[0].vel = Vector2.ZERO
	jelly_mgr._process(0.4)
	_check(float(j_list[0].get("stun_t")) > 0.35 and (j_list[0].pos as Vector2).distance_to(pos_before) < 25.0,
		"stunned enemy AI frozen during stun window")
	weapons.call("_fire_sonic_pulse", 1.0)
	_check(float(j_list[0].get("stun_t")) >= float(st_live.stun_s) * 0.95,
		"second pulse refreshes stun before expiry (stunlock)")

	# 4. DescentMode Sonic Pulse stuns Descent Cryptids.
	var tr: Dictionary = game.layout.dive_trenches[0]
	var trench_markers := _main.get("trench_markers") as Node2D
	var descent := _main.get("descent_mode") as Node2D
	var portal: Dictionary = trench_markers.call("nearest_portal", (tr.mouth as Vector2) * AbyssField.PX_PER_M)
	descent.call("start_descent", portal, depth.current_tier, depth.current_sublevel)
	var cryptids := descent.get("cryptids") as Node2D
	var c: Dictionary = cryptids.call("spawn_cryptid", "depth_lamprey", Vector2(40.0, 0.0), -10.0, 1)
	c["latch_t"] = 0.4
	descent.call("_fire_descent_sonic", 1.0, 1.0)
	_check(float(c.get("stun_t")) > 0.8 and float(c.get("latch_t")) == 0.0,
		"Descent sonic pulse stuns cryptid and breaks lamprey latch")

	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
