extends Node2D
## Player bow weapons & harvesters (GDD §12.1, §12.2, §12.4, §14.5–14.7, §15):
##   Ammunition (§12.1): "dart", "lattice_torpedo", "railspike_driver", "depth_charge", "harpoon_gun"
##   Energy (§12.2): "pulse_laser", "sonic_emitter", "plasma_lance", "julia_projector",
##                   "resonance_cannon", "arc_tether", "entropy_ray", "recursion_cannon"
##   Harvester (§12.4): "voidic_siphon"
## Press [V] or change Game.equipped_weapon to switch active bow weapon.

const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")

const COOLDOWN := 0.35
const SPEED := 950.0
const LIFE := 1.6
const DAMAGE := 8.0
const SPLASH_R := 52.0
const SPLASH_DMG := 4.0
const HOMING_R := 320.0

const LASER_COOLDOWN := 0.25
const LASER_RANGE := 680.0
const LASER_STEP := 20.0
const LASER_HIT_R := 26.0
const LASER_DAMAGE := 11.0
const LASER_CHARGE := 8.0
const BEAM_LIFE := 0.16
const SONIC_PULSE_LIFE := 0.38

const WEAPON_ORDER: Array[String] = [
	"dart",
	"pulse_laser",
	"sonic_emitter",
	"lattice_torpedo",
	"railspike_driver",
	"depth_charge",
	"harpoon_gun",
	"plasma_lance",
	"julia_projector",
	"resonance_cannon",
	"arc_tether",
	"entropy_ray",
	"recursion_cannon",
	"voidic_siphon",
]

var sub: Node2D
var krill: Node2D
var enemy_nodes: Array[Node2D] = []
var npc_divers: Node2D
var deposits: Node2D

var _cd: float = 0.0
var _weapon_mode: String = "dart"
var _last_game_weapon: String = ""
var _switch_toast_t: float = 0.0
var _switch_label: String = ""

var darts: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var depth_charges: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var beams: Array[Dictionary] = []
var sonic_pulses: Array[Dictionary] = []
var sonic_cones: Array[Dictionary] = []
var arc_bolts: Array[Dictionary] = []
var tethers: Array[Dictionary] = []

var _torpedo_shot_count: int = 0
var _fractal_focus_stacks: int = 0
var _plasma_ramp_t: float = 0.0
var _siphon_beam: Dictionary = {}


func _active_enemies() -> Array[Node2D]:
	var list: Array[Node2D] = []
	if not enemy_nodes.is_empty():
		for m in enemy_nodes:
			if m != null and is_instance_valid(m) and not (m in list):
				list.append(m)
	elif krill != null and is_instance_valid(krill):
		list.append(krill)
	if npc_divers != null and is_instance_valid(npc_divers) and not (npc_divers in list):
		list.append(npc_divers)
	var p := get_parent()
	if p != null:
		var p_nodes: Variant = p.get("enemy_nodes")
		if p_nodes is Array:
			for m2 in (p_nodes as Array):
				if m2 is Node2D and is_instance_valid(m2) and not (m2 in list):
					list.append(m2 as Node2D)
		for ch in p.get_children():
			if ch is Node2D and is_instance_valid(ch) and not (ch in list):
				if ch.has_method("nearest") and (ch.has_method("damage_area") or ch.has_method("damage_area_typed") or ch.has_method("nearest_blowhole")):
					list.append(ch as Node2D)
	return list


func _active_deposits() -> Node2D:
	if deposits != null and is_instance_valid(deposits):
		return deposits
	var p := get_parent()
	if p != null:
		var dep: Variant = p.get("deposits")
		if dep is Node2D and is_instance_valid(dep):
			deposits = dep as Node2D
			return deposits
	return null


func _is_auto_targetable(cand: Dictionary) -> bool:
	if cand.is_empty() or not cand.has("pos"):
		return false
	if cand.has("hostile") and not bool(cand.get("hostile", false)):
		return false
	return true


func _nearest_enemy(at: Vector2, max_dist: float, hostile_only: bool = false) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = max_dist
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr) or not mgr.has_method("nearest"):
			continue
		var cand: Dictionary = mgr.call("nearest", at, bd)
		if not cand.is_empty() and cand.has("pos"):
			if hostile_only and not _is_auto_targetable(cand):
				continue
			var d: float = at.distance_to(cand.pos as Vector2)
			if d < bd:
				bd = d
				best = cand
	return best


func _collect_enemies_in_radius(at: Vector2, radius: float, hostile_only: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr):
			continue
		var list_var: Variant = mgr.get("enemies")
		if list_var is Array:
			for raw in (list_var as Array):
				if raw is Dictionary:
					var e := raw as Dictionary
					if float(e.get("hp", 0.0)) <= 0.0:
						continue
					if hostile_only and e.has("hostile") and not bool(e.get("hostile", false)):
						continue
					if at.distance_to(e.pos as Vector2) <= radius + float(e.get("hit_radius", 16.0)):
						out.append({"mgr": mgr, "entity": e, "pos": e.pos as Vector2})
		var krill_var: Variant = mgr.get("krill")
		if krill_var is Array:
			for raw_k in (krill_var as Array):
				if raw_k is Dictionary:
					var k := raw_k as Dictionary
					if float(k.get("hp", 0.0)) <= 0.0:
						continue
					if at.distance_to(k.pos as Vector2) <= radius + 12.0:
						out.append({"mgr": mgr, "entity": k, "pos": k.pos as Vector2})
		var div_var: Variant = mgr.get("divers")
		if div_var is Array:
			for raw_d in (div_var as Array):
				if raw_d is Dictionary:
					var d := raw_d as Dictionary
					if float(d.get("hp", 0.0)) <= 0.0:
						continue
					if hostile_only and not bool(d.get("hostile", false)):
						continue
					if at.distance_to(d.pos as Vector2) <= radius + 28.0:
						out.append({"mgr": mgr, "entity": d, "pos": d.pos as Vector2})
	return out


func _damage_manager(mgr: Node2D, at: Vector2, radius: float, amount: float, dmg_type: String = "") -> int:
	if mgr == null or not is_instance_valid(mgr):
		return 0
	if mgr.has_method("damage_area_typed"):
		return int(mgr.call("damage_area_typed", at, radius, amount, dmg_type))
	if mgr.has_method("damage_area"):
		return int(mgr.call("damage_area", at, radius, amount))
	return 0


func _damage_all_enemies(at: Vector2, radius: float, amount: float, dmg_type: String = "") -> int:
	var kills: int = 0
	for mgr in _active_enemies():
		kills += _damage_manager(mgr, at, radius, amount, dmg_type)
	return kills


func _stun_all_enemies(at: Vector2, radius: float, duration: float) -> int:
	var stunned: int = 0
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr) or not mgr.has_method("stun_area"):
			continue
		stunned += int(mgr.call("stun_area", at, radius, duration))
	return stunned


func _anchor_all_enemies(at: Vector2, radius: float, duration: float, target_dict: Dictionary = {}) -> int:
	var locked: int = 0
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr) or not mgr.has_method("anchor_lock"):
			continue
		var argc: int = mgr.get_method_argument_count("anchor_lock")
		if argc >= 3:
			locked += int(mgr.call("anchor_lock", at, radius, duration))
		elif argc == 2 and not target_dict.is_empty():
			locked += int(mgr.call("anchor_lock", target_dict, duration))
		else:
			locked += int(mgr.call("anchor_lock", at, radius))
	return locked


func _equipped_weapon() -> String:
	var gw: Variant = Game.get("equipped_weapon")
	if gw is String and gw != "":
		if gw != _last_game_weapon:
			_last_game_weapon = gw
			if gw != _weapon_mode:
				_weapon_mode = gw
				_show_switch_toast(gw)
	return _weapon_mode


func _available_weapons_list() -> Array[String]:
	var list: Array[String] = []
	if Game.has_method("available_weapons"):
		for w in (Game.call("available_weapons") as Array):
			var ws := str(w)
			if not (ws in list):
				list.append(ws)
	else:
		list = ["dart", "pulse_laser"]
	var fitted: Variant = Game.get("fitted_modules")
	if fitted is Array:
		for raw in (fitted as Array):
			var mid := str(raw)
			if mid in WEAPON_ORDER and not (mid in list):
				list.append(mid)
	var eq: String = _equipped_weapon()
	if eq != "" and eq in WEAPON_ORDER and not (eq in list):
		list.append(eq)
	return list


func _weapon_display_label(mode: String) -> String:
	match mode:
		"lattice_torpedo":
			return "Lattice Torpedo (Sierpinski)"
		"railspike_driver":
			return "Railspike Driver (Kinetic)"
		"depth_charge":
			return "Depth Charge Rack (AoE)"
		"harpoon_gun":
			return "Harpoon Gun (Anchor)"
		"plasma_lance":
			return "Plasma Lance (Thermal)"
		"julia_projector":
			return "Julia Projector (Spread)"
		"resonance_cannon":
			return "Resonance Cannon (Cone)"
		"arc_tether":
			return "Arc Tether (Ionic Chain)"
		"entropy_ray":
			return "Entropy Ray (Entropic)"
		"recursion_cannon":
			return "Recursion Cannon (Split)"
		"voidic_siphon":
			return "Voidic Siphon (Harvester)"
		_:
			return Game.weapon_label(mode) if Game.has_method("weapon_label") else mode.capitalize()


func _show_switch_toast(mode: String) -> void:
	_switch_label = _weapon_display_label(mode).to_upper()
	_switch_toast_t = 1.4


func _unhandled_input(event: InputEvent) -> void:
	if Game.docked or not sub or bool(Game.get("descent_active")):
		return
	if event.is_action_pressed("toggle_weapon"):
		var avail := _available_weapons_list()
		var nxt := ""
		if avail.size() > 3:
			var cur := _equipped_weapon()
			var idx := avail.find(cur)
			nxt = avail[(idx + 1) % avail.size()] if idx >= 0 else avail[0]
			Game.set("equipped_weapon", nxt)
		else:
			nxt = Game.toggle_weapon() if Game.has_method("toggle_weapon") else ("pulse_laser" if _equipped_weapon() == "dart" else "dart")
		_weapon_mode = nxt
		_last_game_weapon = nxt
		_show_switch_toast(nxt)
		get_viewport().set_input_as_handled()


func _fitting() -> Variant:
	return sub.get("fitting") if sub else null


func _skill_bonuses() -> Dictionary:
	var fit: Variant = _fitting()
	if fit != null and fit.get("skill_bonuses") is Dictionary:
		return fit.get("skill_bonuses") as Dictionary
	return {}


func _theorem_flags() -> Dictionary:
	var fit: Variant = _fitting()
	if fit != null and fit.get("theorem_flags") is Dictionary:
		return fit.get("theorem_flags") as Dictionary
	return {}


func _unique_flags() -> Dictionary:
	var fit: Variant = _fitting()
	if fit != null and fit.get("unique_flags") is Dictionary:
		return fit.get("unique_flags") as Dictionary
	return {}


func _artifact_mods() -> Dictionary:
	if Game.has_method("in_artifact") and Game.in_artifact():
		if sub != null and sub.get("artifact_mods") is Dictionary:
			var sm := sub.get("artifact_mods") as Dictionary
			if not sm.is_empty():
				return sm
		var art: Variant = Game.get("active_artifact")
		if art is Dictionary:
			var summary: Variant = (art as Dictionary).get("mods_summary", {})
			if summary is Dictionary and not (summary as Dictionary).is_empty():
				return summary as Dictionary
			var mods: Variant = (art as Dictionary).get("modifiers", [])
			if mods is Array:
				return ArtifactSystemScript.modifier_summary(mods as Array)
	return {}


func _fit_damage_mult() -> float:
	if not sub:
		return 1.0
	var fit: Variant = _fitting()
	var base := 1.0
	if fit != null and fit.get("weapon_damage_mult") != null:
		base = float(fit.get("weapon_damage_mult"))
	else:
		var m: Variant = sub.get("weapon_damage_mult")
		base = float(m) if (m is float or m is int) else 1.0
	var art_mods := _artifact_mods()
	if not art_mods.is_empty():
		base *= float(art_mods.get("module_stat_mult", 1.0))
	return base


func _pilot_kin_mult() -> float:
	if sub:
		var fit: Variant = _fitting()
		if fit != null and fit.get("pilot_kin_mult") != null:
			return float(fit.get("pilot_kin_mult"))
	return 1.0


func _pilot_energy_mult() -> float:
	if sub:
		var fit: Variant = _fitting()
		if fit != null and fit.get("pilot_energy_mult") != null:
			return float(fit.get("pilot_energy_mult"))
	return 1.0


func _type_damage_mult(dmg_type: String, is_torpedo: bool = false) -> float:
	var fit: Variant = _fitting()
	var mult := 1.0
	if fit != null:
		if is_torpedo and fit.get("torpedo_dmg_mult") != null:
			mult *= float(fit.get("torpedo_dmg_mult"))
		match dmg_type:
			"kinetic":
				if fit.get("kinetic_dmg_mult") != null:
					mult *= float(fit.get("kinetic_dmg_mult"))
			"thermal":
				if fit.get("thermal_dmg_mult") != null:
					mult *= float(fit.get("thermal_dmg_mult"))
				if fit.get("energy_dmg_mult") != null:
					mult *= float(fit.get("energy_dmg_mult"))
			"resonance":
				if fit.get("resonance_dmg_mult") != null:
					mult *= float(fit.get("resonance_dmg_mult"))
			"ionic":
				if fit.get("ionic_dmg_mult") != null:
					mult *= float(fit.get("ionic_dmg_mult"))
			"entropic":
				if fit.get("entropic_dmg_mult") != null:
					mult *= float(fit.get("entropic_dmg_mult"))
				if fit.get("energy_dmg_mult") != null:
					mult *= float(fit.get("energy_dmg_mult"))
		if fit.get("recursion_mult") != null:
			mult *= float(fit.get("recursion_mult"))
	var mastery := _mastery_mult(dmg_type)
	return mult * mastery


func _mastery_mult(mode_or_type: String) -> float:
	var fit: Variant = _fitting()
	if fit != null:
		var sk := _skill_bonuses()
		var mm: Variant = sk.get("mastery_mults", {})
		if mm is Dictionary and (mm as Dictionary).has(mode_or_type):
			return float((mm as Dictionary)[mode_or_type])
	return 1.0


func _weapon_profile(mode: String) -> Dictionary:
	var tier: int = 1
	var wsize: String = "light"
	var fit: Variant = _fitting()
	var voidic_gated: bool = bool(fit.get("voidic_gated")) if fit != null and fit.get("voidic_gated") != null else false
	var has_reactor: bool = bool(fit.get("has_voidic_reactor")) if fit != null and fit.get("has_voidic_reactor") != null else false
	if fit != null and fit.get("modules") is Array:
		for m in (fit.get("modules") as Array):
			if m is ModuleDef and (m as ModuleDef).id == mode:
				var md := m as ModuleDef
				var raw_t: int = int(md.get_meta("item_tier", maxi(1, md.rating)))
				if raw_t >= 5 and voidic_gated and not has_reactor:
					raw_t = 4
				tier = maxi(tier, raw_t)
				if md.weapon_size != "":
					wsize = md.weapon_size
	var fitted_items: Variant = Game.get("fitted_items")
	if fitted_items is Array:
		for it in (fitted_items as Array):
			if it is Dictionary and str((it as Dictionary).get("def_id", "")) == mode:
				var it_t := maxi(1, int((it as Dictionary).get("tier", 1)))
				if it_t >= 5 and voidic_gated and not has_reactor:
					it_t = 4
				tier = maxi(tier, it_t)
	var mod_def := ModuleDef.get_module(mode)
	if mod_def != null:
		if tier == 1:
			tier = maxi(1, mod_def.rating)
		if wsize == "light" and mod_def.weapon_size != "":
			wsize = mod_def.weapon_size
	var size_dps: float = 1.0
	var size_range: float = 1.0
	var size_track: float = 1.0
	match wsize:
		"medium":
			size_dps = 2.2
			size_range = 1.3
			size_track = 0.75
		"heavy":
			size_dps = 4.0
			size_range = 1.6
			size_track = 0.50
	var tier_mult := pow(1.25, float(maxi(0, tier - 1)))
	var mode_mastery := _mastery_mult(mode)
	return {
		"tier": tier,
		"size": wsize,
		"tier_mult": tier_mult,
		"size_dps": size_dps,
		"size_range": size_range,
		"size_track": size_track,
		"mode_mastery": mode_mastery,
	}


func _roll_crit() -> float:
	var art_mods := _artifact_mods()
	if not art_mods.is_empty():
		var c_mult := float(art_mods.get("crit_chance_mult", 1.0))
		var d_mult := float(art_mods.get("crit_dmg_mult", 1.0))
		if not is_equal_approx(c_mult, 1.0) or not is_equal_approx(d_mult, 1.0):
			var fit: Variant = _fitting()
			var base_ch: float = (float(fit.get("pilot_crit_chance")) + float(fit.get("crit_chance_bonus"))) if fit != null else 0.05
			var eff_ch: float = clampf(base_ch * c_mult, 0.0, 0.95)
			return (2.0 * d_mult) if randf() < eff_ch else 1.0
	if sub and sub.has_method("roll_crit_mult"):
		return float(sub.call("roll_crit_mult"))
	return 1.0


func _desperation() -> float:
	if sub and sub.has_method("desperation_mult"):
		return float(sub.call("desperation_mult"))
	return 1.0


func _consume_charge(cost: float) -> bool:
	if cost <= 0.0:
		return true
	var fit: Variant = _fitting()
	if fit != null and bool(fit.get("set_euler_zero_charge")):
		return true
	var th := _theorem_flags()
	var refund := float(th.get("charge_refund_frac", 0.0))
	var eff_cost := cost * (1.0 - clampf(refund, 0.0, 0.9))
	if sub and sub.has_method("consume_charge"):
		return bool(sub.call("consume_charge", eff_cost))
	return true


func _consume_voidic_gas_or_ec(gas_cost: float, ec_fallback: float) -> bool:
	var cur_gas: float = float(Game.get("voidic_gas")) if Game.get("voidic_gas") != null else 0.0
	if cur_gas + 1e-5 >= gas_cost:
		Game.set("voidic_gas", maxf(0.0, cur_gas - gas_cost))
		return true
	var cons: Variant = Game.get("consumables")
	if cons is Dictionary:
		var stock := float((cons as Dictionary).get("voidic_gas", 0))
		if stock >= 1.0 and gas_cost > 0.0:
			var new_pool := stock - gas_cost
			(cons as Dictionary)["voidic_gas"] = int(floor(new_pool))
			Game.set("voidic_gas", maxf(0.0, new_pool - floor(new_pool)))
			return true
	return _consume_charge(ec_fallback)


func _grant_mastery(mode: String, xp: int, tree: String = "") -> void:
	if xp <= 0:
		return
	if Game.has_method("grant_mastery_xp"):
		Game.call("grant_mastery_xp", mode, xp, tree)


func _fractal_focus_mult(is_core_hit: bool, did_hit: bool) -> float:
	var sk := _skill_bonuses()
	if not bool(sk.get("fractal_focus", false)):
		return 1.0
	if not did_hit:
		_fractal_focus_stacks = 0
		return 1.0
	var mult := 1.0 + 0.05 * float(_fractal_focus_stacks)
	if is_core_hit:
		_fractal_focus_stacks = mini(10, _fractal_focus_stacks + 1)
	return mult


func _momentum_transfer_mult() -> float:
	var sk := _skill_bonuses()
	if not bool(sk.get("momentum_transfer", false)) or not sub:
		return 1.0
	var vel_v: Variant = sub.get("velocity")
	var vel_len: float = (vel_v as Vector2).length() if vel_v is Vector2 else 0.0
	var max_spd: float = float(sub.call("_effective_max_speed")) if sub.has_method("_effective_max_speed") else float(sub.get("max_speed"))
	if max_spd > 1.0 and vel_len / max_spd >= 0.80:
		return 1.40
	return 1.0


func _core_hit_mult(is_core: bool) -> float:
	if not is_core:
		return 1.0
	var sk := _skill_bonuses()
	return float(sk.get("core_hit_dmg_mult", 1.0))


func _ouroboros_mult() -> float:
	var uq := _unique_flags()
	if not bool(uq.get("low_charge_dmg_convert", false)) or not sub:
		return 1.0
	if sub.has_method("charge_ratio"):
		var r := float(sub.call("charge_ratio"))
		return 1.0 + 0.35 * (1.0 - r)
	return 1.0


func _maybe_echo_split_projectile(p: Dictionary) -> void:
	if bool(p.get("is_echo", false)):
		return
	var art_mods := _artifact_mods()
	var chance := float(art_mods.get("echo_split_chance", 0.0))
	if chance <= 0.0 or randf() >= chance:
		return
	for s: float in [-0.18, 0.18]:
		var echo := p.duplicate(true)
		echo["is_echo"] = true
		echo["vel"] = (p.vel as Vector2).rotated(s)
		echo["dmg"] = float(p.get("dmg", 8.0)) * 0.50
		echo["life"] = float(p.get("life", 0.6)) * 0.75
		projectiles.append(echo)


func _trigger_arc_chain(start_pos: Vector2, chain_range: float, dmg: float, max_jumps: int, stun_dur: float, mode_for_xp: String = "arc_tether") -> void:
	var cur_pos := start_pos
	var visited: Array[Dictionary] = []
	var jumps := maxi(1, max_jumps)
	for _j in jumps:
		var cands := _collect_enemies_in_radius(cur_pos, chain_range, true)
		var best_entry: Dictionary = {}
		var best_d := chain_range
		for item in cands:
			var ent := item["entity"] as Dictionary
			if ent in visited:
				continue
			var d := cur_pos.distance_to(item["pos"] as Vector2)
			if d < best_d:
				best_d = d
				best_entry = item
		if best_entry.is_empty():
			break
		var target_pos := best_entry["pos"] as Vector2
		var target_mgr := best_entry["mgr"] as Node2D
		var target_ent := best_entry["entity"] as Dictionary
		visited.append(target_ent)
		_damage_manager(target_mgr, target_pos, 14.0, dmg, "ionic")
		if stun_dur > 0.0 and target_mgr.has_method("stun_area"):
			target_mgr.call("stun_area", target_pos, 16.0, stun_dur)
		arc_bolts.append({"from": cur_pos, "to": target_pos, "t": 0.0})
		bursts.append({"pos": target_pos, "t": 0.0, "color": Palette.FOAM, "radius": 20.0})
		_grant_mastery(mode_for_xp, 3)
		cur_pos = target_pos


func _post_hit_effects(hit_pos: Vector2, dmg_type: String, kills: int, crit_mult: float, base_dmg: float) -> void:
	var sk := _skill_bonuses()
	if dmg_type == "resonance" and kills > 0 and bool(sk.get("harmonic_cascade", false)):
		var chain_cnt := 2 + int(sk.get("arc_chain_bonus", 0))
		_trigger_arc_chain(hit_pos, 290.0, base_dmg * 0.65, chain_cnt, 0.35 + float(sk.get("arc_stun_s", 0.0)), "arc_tether")
	var th := _theorem_flags()
	if crit_mult > 1.0 and bool(th.get("arc_nova_on_crit", false)):
		_trigger_arc_chain(hit_pos, 260.0, base_dmg * 0.5, 3, 0.25, "arc_tether")


func _consume_ammo_shot() -> bool:
	var sk := _skill_bonuses()
	_torpedo_shot_count += 1
	if bool(sk.get("swarm_doctrine", false)) and (_torpedo_shot_count % 5) == 0:
		return true
	if Game.darts > 0:
		Game.darts -= 1
		return true
	return false


func _fire_dart(dir: Vector2) -> void:
	var sk := _skill_bonuses()
	_torpedo_shot_count += 1
	var is_swarm_free: bool = bool(sk.get("swarm_doctrine", false)) and (_torpedo_shot_count % 5) == 0
	if not is_swarm_free and Game.darts <= 0:
		return
	_cd = COOLDOWN
	if not is_swarm_free:
		Game.darts -= 1
	Game.note("darts_fired")
	var vel_mult := float(sk.get("projectile_vel_mult", 1.0))
	var shot_count := 1 + (1 if int(sk.get("torpedoes_in_flight_bonus", 0)) > 0 else 0)
	for idx in shot_count:
		var ang_off := 0.0 if shot_count == 1 else (float(idx) - 0.5) * 0.14
		var fdir := dir.rotated(ang_off)
		darts.append({
			"pos": sub.position + fdir * 60.0,
			"vel": fdir * SPEED * vel_mult + (sub.get("velocity") as Vector2) * 0.3,
			"life": LIFE,
			"swarm_core": is_swarm_free,
		})
	_play_sfx("dart_fire", 0.06, -2.0)


func _fire_pulse_laser(dir: Vector2, fit_mult: float) -> void:
	if not _consume_charge(LASER_CHARGE):
		return
	_cd = LASER_COOLDOWN
	var desp := _desperation()
	var crit := _roll_crit()
	var dmg := LASER_DAMAGE * desp * fit_mult * _pilot_energy_mult() * crit * _ouroboros_mult()
	var muzzle: Vector2 = sub.position + dir * 60.0
	var end_pos: Vector2 = muzzle + dir * LASER_RANGE
	var hit_kind := ""
	var steps := int(LASER_RANGE / LASER_STEP)
	for s in range(1, steps + 1):
		var p: Vector2 = muzzle + dir * (float(s) * LASER_STEP)
		if Depth.density_at(p) > Depth.reef_threshold:
			end_pos = p
			hit_kind = "reef"
			break
		var target := _nearest_enemy(p, LASER_HIT_R)
		if not target.is_empty():
			end_pos = target.pos as Vector2
			hit_kind = "enemy"
			var ff := _fractal_focus_mult(crit > 1.0, true)
			var kills := _damage_all_enemies(end_pos, LASER_HIT_R, dmg * ff, "thermal")
			_grant_mastery("pulse_laser", 4)
			_post_hit_effects(end_pos, "thermal", kills, crit, dmg)
			break
	if hit_kind != "enemy":
		_fractal_focus_mult(false, false)
	beams.append({
		"from": muzzle,
		"to": end_pos,
		"t": 0.0,
		"desp": desp,
		"hit": hit_kind != "",
		"col_outer": Palette.TEAL,
		"col_inner": Palette.FOAM,
	})
	if hit_kind != "":
		bursts.append({"pos": end_pos, "t": 0.0, "color": Palette.FOAM, "radius": 24.0})
	Game.note("laser_shots_fired")
	_play_sfx("laser_pulse", 0.05, -2.0)


func _sonic_stats(fit_mult: float) -> Dictionary:
	if sub:
		var fit: Variant = _fitting()
		if fit != null and fit.has_method("sonic_stats"):
			return fit.call("sonic_stats") as Dictionary
	return {
		"active": false,
		"tier": 1,
		"radius": 230.0,
		"stun_s": 0.90,
		"cooldown_s": 1.02,
		"damage": 7.5 * fit_mult,
		"charge_cost": 11.0,
	}


func _fire_sonic_pulse(fit_mult: float) -> void:
	var st := _sonic_stats(fit_mult)
	var charge_cost := float(st.get("charge_cost", 11.0))
	if not _consume_charge(charge_cost):
		return
	_cd = float(st.get("cooldown_s", 1.02))
	var desp := _desperation()
	var radius := float(st.get("radius", 230.0))
	var stun_s := float(st.get("stun_s", 0.90)) * (1.0 + 0.25 * maxf(0.0, desp - 1.0))
	var crit := _roll_crit()
	var dmg := float(st.get("damage", 7.5)) * desp * _pilot_energy_mult() * crit * _ouroboros_mult()
	_stun_all_enemies(sub.position, radius, stun_s)
	var kills := _damage_all_enemies(sub.position, radius, dmg, "resonance")
	_grant_mastery("sonic_emitter", 5)
	_post_hit_effects(sub.position, "resonance", kills, crit, dmg)
	sonic_pulses.append({
		"pos": sub.position,
		"t": 0.0,
		"radius": radius,
		"desp": desp,
	})
	Game.note("sonic_pulses_fired")
	_play_sfx("sonic_pulse", 0.05, -1.5)


func _fire_lattice_torpedo(dir: Vector2, fit_mult: float) -> void:
	var sk := _skill_bonuses()
	_torpedo_shot_count += 1
	var is_swarm_free: bool = bool(sk.get("swarm_doctrine", false)) and (_torpedo_shot_count % 5) == 0
	if not is_swarm_free and Game.darts > 0:
		Game.darts -= 1
	_cd = 0.55
	var prof := _weapon_profile("lattice_torpedo")
	var tier: int = int(prof.tier)
	var vel_mult := float(sk.get("projectile_vel_mult", 1.0))
	var crit := _roll_crit()
	var dmg: float = 16.0 * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * fit_mult * _pilot_kin_mult() * _type_damage_mult("kinetic", true) * crit
	if is_swarm_free:
		dmg *= _core_hit_mult(true)
	var split_depth := 1
	if tier >= 3 or int(sk.get("lattice_split_depth_bonus", 0)) > 0:
		split_depth = 2
	var shot_count := 1 + (1 if int(sk.get("torpedoes_in_flight_bonus", 0)) > 0 else 0)
	for idx in shot_count:
		var ang_off := 0.0 if shot_count == 1 else (float(idx) - 0.5) * 0.16
		var fdir := dir.rotated(ang_off)
		var p := {
			"kind": "lattice_torpedo",
			"mode": "lattice_torpedo",
			"pos": sub.position + fdir * 60.0,
			"vel": fdir * (780.0 * vel_mult) + (sub.get("velocity") as Vector2) * 0.25,
			"speed": 780.0 * vel_mult,
			"life": 1.35 * float(prof.size_range),
			"dmg": dmg,
			"dmg_type": "aoe",
			"radius": 22.0,
			"splash_r": 58.0,
			"homing_r": 300.0 * float(prof.size_track) * (1.8 if is_swarm_free else 1.0),
			"pierce": 0,
			"split_depth": split_depth,
			"split_count": 3,
			"generation": 0,
			"hit_targets": [],
			"swarm_core": is_swarm_free,
			"col": Palette.AMBER,
		}
		projectiles.append(p)
		_maybe_echo_split_projectile(p)
	Game.note("darts_fired")
	_play_sfx("dart_fire", 0.08, -1.5)


func _fire_railspike_driver(dir: Vector2, fit_mult: float) -> void:
	if Game.darts > 0:
		Game.darts -= 1
	_cd = 0.65
	var prof := _weapon_profile("railspike_driver")
	var sk := _skill_bonuses()
	var th := _theorem_flags()
	var tier: int = int(prof.tier)
	var vel_mult := float(sk.get("projectile_vel_mult", 1.0))
	var crit := _roll_crit()
	var dmg: float = 24.0 * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * fit_mult * _pilot_kin_mult() * _type_damage_mult("kinetic") * _momentum_transfer_mult() * crit
	var pierce_cnt := 1 + int(tier / 2) + int(sk.get("railspike_pierce_bonus", 0))
	if bool(th.get("pierce_all", false)):
		pierce_cnt = 99
	var spd := 1650.0 * vel_mult
	var p := {
		"kind": "railspike",
		"mode": "railspike_driver",
		"pos": sub.position + dir * 64.0,
		"vel": dir * spd,
		"speed": spd,
		"life": (1400.0 * float(prof.size_range)) / spd,
		"dmg": dmg,
		"dmg_type": "kinetic",
		"radius": 18.0,
		"splash_r": 0.0,
		"homing_r": 0.0,
		"pierce": pierce_cnt,
		"split_depth": 0,
		"split_count": 0,
		"generation": 0,
		"hit_targets": [],
		"col": Palette.FOAM,
	}
	projectiles.append(p)
	_maybe_echo_split_projectile(p)
	Game.note("darts_fired")
	_play_sfx("dart_fire", 0.03, -0.5)


func _fire_depth_charge(dir: Vector2, fit_mult: float) -> void:
	var sk := _skill_bonuses()
	_torpedo_shot_count += 1
	var is_swarm_free: bool = bool(sk.get("swarm_doctrine", false)) and (_torpedo_shot_count % 5) == 0
	if not is_swarm_free and Game.darts > 0:
		Game.darts -= 1
	_cd = 0.72
	var prof := _weapon_profile("depth_charge")
	var crit := _roll_crit()
	var fit: Variant = _fitting()
	var aoe_mult := float(fit.get("aoe_mult")) if fit != null and fit.get("aoe_mult") != null else 1.0
	var dmg: float = 30.0 * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * fit_mult * _pilot_kin_mult() * _type_damage_mult("kinetic", true) * crit
	var back := -dir
	depth_charges.append({
		"pos": sub.position + back * 46.0,
		"vel": back * 95.0,
		"fuse": 1.25,
		"arm_t": 0.30,
		"radius": 135.0 * aoe_mult,
		"dmg": dmg,
		"homes": bool(sk.get("depth_charges_home", false)),
		"crit": crit,
	})
	Game.note("darts_fired")
	_play_sfx("dart_fire", 0.12, -3.0)


func _fire_harpoon_gun(dir: Vector2, fit_mult: float) -> void:
	_cd = 0.55
	var prof := _weapon_profile("harpoon_gun")
	var sk := _skill_bonuses()
	var crit := _roll_crit()
	var dmg: float = 12.0 * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * fit_mult * _pilot_kin_mult() * _type_damage_mult("kinetic") * _momentum_transfer_mult() * crit
	var max_tethers := int(sk.get("harpoon_targets", 1))
	var max_range := 500.0 * float(prof.size_range)
	var muzzle: Vector2 = sub.position + dir * 56.0
	var end_pos: Vector2 = muzzle + dir * max_range
	var tethered_cnt := 0
	var hit_entities: Array[Dictionary] = []

	var steps := int(max_range / 22.0)
	for s in range(1, steps + 1):
		var p: Vector2 = muzzle + dir * (float(s) * 22.0)
		if Depth.density_at(p) > Depth.reef_threshold:
			end_pos = p
			break
		var cand := _nearest_enemy(p, 38.0)
		if not cand.is_empty() and not (cand in hit_entities):
			hit_entities.append(cand)
			var tpos := cand.pos as Vector2
			end_pos = tpos
			_damage_all_enemies(tpos, 26.0, dmg, "harpoon")
			_anchor_all_enemies(tpos, 48.0, 3.0, cand)
			_stun_all_enemies(tpos, 32.0, 0.50)
			if cand.has("state") and str(cand.get("state", "")) in ["dash", "lunge", "telegraph", "charge", "dive_heal"]:
				cand["state"] = "recover"
				cand["state_t"] = 0.9
			var is_heavy := bool(cand.get("is_boss", false)) or bool(cand.get("is_miniboss", false)) or float(cand.get("max_hp", 0.0)) > 95.0
			tethers.append({
				"target": cand,
				"pos": tpos,
				"t": 0.0,
				"dur": 1.1,
				"is_heavy": is_heavy,
			})
			bursts.append({"pos": tpos, "t": 0.0, "color": Palette.AMBER, "radius": 24.0})
			_grant_mastery("harpoon_gun", 6)
			tethered_cnt += 1
			if tethered_cnt >= max_tethers:
				break
	if tethered_cnt == 0:
		beams.append({
			"from": muzzle,
			"to": end_pos,
			"t": 0.0,
			"desp": 1.0,
			"hit": false,
			"col_outer": Palette.TEAL,
			"col_inner": Palette.FOAM,
		})
	_play_sfx("dart_fire", 0.05, -2.0)


func _fire_plasma_lance(dir: Vector2, fit_mult: float) -> void:
	var tick_s := 0.10
	if not _consume_charge(6.0 * tick_s):
		_plasma_ramp_t = maxf(0.0, _plasma_ramp_t - tick_s)
		return
	_cd = tick_s
	var prof := _weapon_profile("plasma_lance")
	var sk := _skill_bonuses()
	var ramp_time := 3.0 * float(sk.get("plasma_ramp_mult", 1.0))
	_plasma_ramp_t = minf(ramp_time, _plasma_ramp_t + tick_s)
	var ramp_mult := 1.0 + 0.50 * clampf(_plasma_ramp_t / maxf(0.1, ramp_time), 0.0, 1.0)
	var desp := _desperation()
	var crit := _roll_crit()
	var dmg: float = (18.0 * tick_s) * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * ramp_mult * desp * fit_mult * _pilot_energy_mult() * _type_damage_mult("thermal") * crit * _ouroboros_mult()
	var max_range := 450.0 * float(prof.size_range)
	var muzzle: Vector2 = sub.position + dir * 60.0
	var end_pos: Vector2 = muzzle + dir * max_range
	var hit_kind := ""
	var steps := int(max_range / 20.0)
	for s in range(1, steps + 1):
		var p: Vector2 = muzzle + dir * (float(s) * 20.0)
		if Depth.density_at(p) > Depth.reef_threshold:
			end_pos = p
			hit_kind = "reef"
			break
		var target := _nearest_enemy(p, 28.0)
		if not target.is_empty():
			end_pos = target.pos as Vector2
			hit_kind = "enemy"
			var ff := _fractal_focus_mult(crit > 1.0, true)
			var kills := _damage_all_enemies(end_pos, 26.0, dmg * ff, "thermal")
			_grant_mastery("plasma_lance", 2)
			_post_hit_effects(end_pos, "thermal", kills, crit, dmg)
			break
	if hit_kind != "enemy":
		_plasma_ramp_t = maxf(0.0, _plasma_ramp_t - tick_s * 0.5)
		_fractal_focus_mult(false, false)
	beams.append({
		"from": muzzle,
		"to": end_pos,
		"t": 0.0,
		"desp": desp * ramp_mult,
		"hit": hit_kind != "",
		"col_outer": Palette.AMBER if ramp_mult > 1.3 else Palette.TEAL,
		"col_inner": Palette.FOAM,
	})
	Game.note("laser_shots_fired")
	_play_sfx("laser_pulse", 0.08, -5.0)


func _fire_julia_projector(dir: Vector2, fit_mult: float) -> void:
	if not _consume_charge(9.0):
		return
	_cd = 0.42
	var prof := _weapon_profile("julia_projector")
	var sk := _skill_bonuses()
	var desp := _desperation()
	var desp_t := clampf((desp - 1.0) / 0.72, 0.0, 1.0)
	var bolt_count := 3 + roundi(desp_t * 4.0) + int(sk.get("julia_bonus_bolts", 0))
	bolt_count = clampi(bolt_count, 3, 9)
	var crit := _roll_crit()
	var vel_mult := float(sk.get("projectile_vel_mult", 1.0))
	var spd := 860.0 * vel_mult
	var dmg: float = 8.5 * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * desp * fit_mult * _pilot_energy_mult() * _type_damage_mult("thermal") * crit * _ouroboros_mult()
	var spread := 0.52
	for j in bolt_count:
		var u := 0.0 if bolt_count <= 1 else (float(j) / float(bolt_count - 1) - 0.5)
		var bdir := dir.rotated(u * spread)
		var p := {
			"kind": "julia_bolt",
			"mode": "julia_projector",
			"pos": sub.position + bdir * 58.0,
			"vel": bdir * spd,
			"speed": spd,
			"life": (600.0 * float(prof.size_range)) / spd,
			"dmg": dmg,
			"dmg_type": "thermal",
			"radius": 18.0,
			"splash_r": 0.0,
			"homing_r": 0.0,
			"pierce": 0,
			"split_depth": 0,
			"split_count": 0,
			"generation": 0,
			"hit_targets": [],
			"col": Palette.TEAL.lerp(Palette.FOAM, 0.4),
		}
		projectiles.append(p)
		_maybe_echo_split_projectile(p)
	Game.note("laser_shots_fired")
	_play_sfx("laser_pulse", 0.06, -1.5)


func _fire_resonance_cannon(dir: Vector2, fit_mult: float) -> void:
	if not _consume_charge(14.0):
		return
	_cd = 0.65
	var prof := _weapon_profile("resonance_cannon")
	var sk := _skill_bonuses()
	var desp := _desperation()
	var crit := _roll_crit()
	var range_px := 350.0 * float(prof.size_range)
	var half_ang := 0.48 * float(sk.get("resonance_cone_mult", 1.0))
	var cos_lim := cos(half_ang)
	var base_dmg: float = 22.0 * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * desp * fit_mult * _pilot_energy_mult() * _type_damage_mult("resonance") * crit * _ouroboros_mult()
	var kills := 0
	var cands := _collect_enemies_in_radius(sub.position, range_px, true)
	for item in cands:
		var epos := item["pos"] as Vector2
		var to_e := epos - sub.position
		var dist := to_e.length()
		if dist > 1.0 and (to_e / dist).dot(dir) < cos_lim:
			continue
		var ent := item["entity"] as Dictionary
		var mgr := item["mgr"] as Node2D
		var eid := str(ent.get("species", ""))
		if eid == "" and mgr.has_method("enemy_id"):
			eid = str(mgr.call("enemy_id"))
		var aff: Array = ent.get("affixes", [])
		var shelled := ("Shell-Plated" in aff) or (eid in ["nautilus", "menger_cube", "menger_urchin", "penrose_crab", "cantor_jelly"])
		var eff_dmg := base_dmg * (1.50 if shelled else 1.0)
		kills += _damage_manager(mgr, epos, 10.0, eff_dmg, "resonance")
		bursts.append({"pos": epos, "t": 0.0, "color": Palette.FOAM, "radius": 24.0})
		_grant_mastery("resonance_cannon", 4)
	# Crack deposits in cone (+10% next Phase-Lock yield tag).
	var dep_node := _active_deposits()
	if dep_node != null and dep_node.get("deposits") is Array:
		for raw_d in (dep_node.get("deposits") as Array):
			if raw_d is Dictionary:
				var dep := raw_d as Dictionary
				if bool(dep.get("mined", false)):
					continue
				var to_d := (dep.pos as Vector2) - sub.position
				var dd := to_d.length()
				if dd <= range_px and (dd <= 1.0 or (to_d / dd).dot(dir) >= cos_lim):
					dep["cracked"] = true
	_post_hit_effects(sub.position + dir * (range_px * 0.5), "resonance", kills, crit, base_dmg)
	sonic_cones.append({
		"pos": sub.position + dir * 48.0,
		"dir": dir,
		"radius": range_px,
		"half_ang": half_ang,
		"t": 0.0,
	})
	Game.note("sonic_pulses_fired")
	_play_sfx("sonic_pulse", 0.05, -1.0)


func _fire_arc_tether(dir: Vector2, fit_mult: float) -> void:
	var tick_s := 0.25
	if not _consume_charge(10.0 * tick_s):
		return
	_cd = tick_s
	var prof := _weapon_profile("arc_tether")
	var sk := _skill_bonuses()
	var fit: Variant = _fitting()
	var desp := _desperation()
	var crit := _roll_crit()
	var range_px := 400.0 * float(prof.size_range)
	var tier: int = int(prof.tier)
	var max_targets := 2 + int(tier / 2) + int(sk.get("arc_chain_bonus", 0))
	if fit != null and bool(fit.get("set_euler_chain_all")):
		max_targets += 4
	var stun_dur := 0.22 + float(sk.get("arc_stun_s", 0.0))
	var dmg: float = (16.0 * tick_s * 2.5) * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * desp * fit_mult * _pilot_energy_mult() * _type_damage_mult("ionic") * crit * _ouroboros_mult()
	var aim_probe := sub.position + dir * (range_px * 0.5)
	var first := _nearest_enemy(aim_probe, range_px * 0.75, true)
	if first.is_empty():
		first = _nearest_enemy(sub.position, range_px, true)
	if npc_divers != null and is_instance_valid(npc_divers) and npc_divers.has_method("break_siphon_tethers"):
		npc_divers.call("break_siphon_tethers")
	if not first.is_empty():
		var first_pos := first.pos as Vector2
		arc_bolts.append({"from": sub.position + dir * 52.0, "to": first_pos, "t": 0.0})
		_trigger_arc_chain(first_pos, 260.0, dmg, max_targets, stun_dur, "arc_tether")
	else:
		arc_bolts.append({"from": sub.position + dir * 52.0, "to": sub.position + dir * range_px, "t": 0.0})
	Game.note("laser_shots_fired")
	_play_sfx("pilotfish_zap", 0.06, -2.5)


func _fire_entropy_ray(dir: Vector2, fit_mult: float) -> void:
	var tick_s := 0.12
	if not _consume_voidic_gas_or_ec(0.2 * tick_s, 24.0 * tick_s):
		return
	_cd = tick_s
	var prof := _weapon_profile("entropy_ray")
	var sk := _skill_bonuses()
	var desp := _desperation()
	var crit := _roll_crit()
	var strip_bonus := 0.25 + float(sk.get("entropy_resist_strip_bonus", 0.0))
	var dmg: float = (40.0 * tick_s) * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * desp * fit_mult * _pilot_energy_mult() * _type_damage_mult("entropic") * crit * _ouroboros_mult()
	var max_range := 500.0 * float(prof.size_range)
	var muzzle: Vector2 = sub.position + dir * 60.0
	var end_pos: Vector2 = muzzle + dir * max_range
	var hit_kind := ""
	var steps := int(max_range / 20.0)
	for s in range(1, steps + 1):
		var p: Vector2 = muzzle + dir * (float(s) * 20.0)
		if Depth.density_at(p) > Depth.reef_threshold:
			end_pos = p
			hit_kind = "reef"
			break
		var target := _nearest_enemy(p, 28.0)
		if not target.is_empty():
			end_pos = target.pos as Vector2
			hit_kind = "enemy"
			var had_debuff := float(target.get("entropy_debuff_t", 0.0)) > 0.0
			target["entropy_debuff_t"] = 4.0
			var eff_dmg := dmg * (1.0 + strip_bonus if had_debuff else 1.0)
			var ff := _fractal_focus_mult(crit > 1.0, true)
			var kills := _damage_all_enemies(end_pos, 26.0, eff_dmg * ff, "entropic")
			_grant_mastery("entropy_ray", 3)
			_post_hit_effects(end_pos, "entropic", kills, crit, eff_dmg)
			break
	if hit_kind != "enemy":
		_fractal_focus_mult(false, false)
	beams.append({
		"from": muzzle,
		"to": end_pos,
		"t": 0.0,
		"desp": desp * 1.2,
		"hit": hit_kind != "",
		"col_outer": Palette.VIOLET,
		"col_inner": Palette.FOAM,
	})
	Game.note("laser_shots_fired")
	_play_sfx("laser_pulse", 0.08, -3.5)


func _fire_recursion_cannon(dir: Vector2, fit_mult: float) -> void:
	if not _consume_voidic_gas_or_ec(0.5, 36.0):
		return
	_cd = 0.62
	var prof := _weapon_profile("recursion_cannon")
	var sk := _skill_bonuses()
	var desp := _desperation()
	var crit := _roll_crit()
	var vel_mult := float(sk.get("projectile_vel_mult", 1.0))
	var spd := 820.0 * vel_mult
	var dmg: float = 36.0 * float(prof.tier_mult) * float(prof.size_dps) * float(prof.mode_mastery) * desp * fit_mult * _pilot_energy_mult() * _type_damage_mult("entropic") * crit * _ouroboros_mult()
	var p := {
		"kind": "recursion_orb",
		"mode": "recursion_cannon",
		"pos": sub.position + dir * 60.0,
		"vel": dir * spd,
		"speed": spd,
		"life": (650.0 * float(prof.size_range)) / spd,
		"dmg": dmg,
		"dmg_type": "entropic",
		"radius": 22.0,
		"splash_r": 44.0,
		"homing_r": 220.0,
		"pierce": 0,
		"split_depth": 2,
		"split_count": 3,
		"split_dmg_scale": 0.40,
		"generation": 0,
		"hit_targets": [],
		"col": Palette.VIOLET.lerp(Palette.FOAM, 0.45),
	}
	projectiles.append(p)
	_maybe_echo_split_projectile(p)
	Game.note("laser_shots_fired")
	_play_sfx("laser_pulse", 0.04, -1.0)


func _fire_voidic_siphon(delta: float) -> void:
	var sk := _skill_bonuses()
	var yield_mult := float(sk.get("voidic_siphon_yield_mult", 1.0))
	var steady := not Input.is_action_pressed("boost")
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr):
			continue
		if not mgr.has_method("nearest_blowhole") or not mgr.has_method("siphon_blowhole"):
			continue
		var bh: Dictionary = mgr.call("nearest_blowhole", sub.position, 420.0)
		if bh.is_empty():
			continue
		if bool(bh.get("enraged", false)) or int(bh.get("gas_remaining", 0)) <= 0:
			continue
		var ent := bh.get("entity", {}) as Dictionary
		var res: Dictionary = mgr.call("siphon_blowhole", ent, delta, steady)
		_siphon_beam = {
			"from": sub.position,
			"to": bh.get("pos", sub.position) as Vector2,
			"progress": float(res.get("progress", bh.get("progress", 0.0))),
			"stress": float(res.get("stress", 0.0)),
			"t": 0.15,
		}
		if bool(res.get("extracted", false)):
			var amt := float(res.get("voidic_gas", 1)) * yield_mult
			var cur := float(Game.get("voidic_gas")) if Game.get("voidic_gas") != null else 0.0
			Game.set("voidic_gas", cur + amt)
			bursts.append({"pos": bh.get("pos", sub.position) as Vector2, "t": 0.0, "color": Palette.FOAM, "radius": 28.0})
			_grant_mastery("voidic_siphon", 8, "wildcard")
			_play_sfx("crystal_drop", 0.05, -2.0)
		return


func _spawn_split_children(parent_p: Dictionary, hit_pos: Vector2) -> void:
	var gen := int(parent_p.get("generation", 0))
	var max_depth := int(parent_p.get("split_depth", 0))
	if gen >= max_depth:
		return
	var count := int(parent_p.get("split_count", 3))
	var dmg_scale := float(parent_p.get("split_dmg_scale", 0.50))
	var base_ang := (parent_p.vel as Vector2).angle()
	var child_spd := float(parent_p.get("speed", 600.0)) * 0.72
	for k in count:
		var ang := base_ang + TAU * float(k) / float(count)
		var cdir := Vector2.RIGHT.rotated(ang)
		projectiles.append({
			"kind": str(parent_p.get("kind", "bomblet")),
			"mode": str(parent_p.get("mode", "lattice_torpedo")),
			"pos": hit_pos + cdir * 16.0,
			"vel": cdir * child_spd,
			"speed": child_spd,
			"life": 0.42,
			"dmg": float(parent_p.get("dmg", 8.0)) * dmg_scale,
			"dmg_type": str(parent_p.get("dmg_type", "aoe")),
			"radius": 16.0,
			"splash_r": float(parent_p.get("splash_r", 42.0)) * 0.75,
			"homing_r": 160.0,
			"pierce": 0,
			"split_depth": max_depth,
			"split_count": count,
			"split_dmg_scale": dmg_scale,
			"generation": gen + 1,
			"hit_targets": parent_p.get("hit_targets", []).duplicate(),
			"col": parent_p.get("col", Palette.FOAM),
		})


func _process(delta: float) -> void:
	if not sub or Game.docked or bool(Game.get("descent_active")):
		return
	var mode := _equipped_weapon()
	var fit_mult := _fit_damage_mult()
	_cd = maxf(0.0, _cd - delta)
	_switch_toast_t = maxf(0.0, _switch_toast_t - delta)
	if not _siphon_beam.is_empty():
		_siphon_beam["t"] = float(_siphon_beam.get("t", 0.0)) - delta
		if float(_siphon_beam["t"]) <= 0.0:
			_siphon_beam = {}

	if Input.is_action_pressed("fire"):
		if mode == "voidic_siphon":
			_fire_voidic_siphon(delta)
		elif _cd <= 0.0:
			var dir: Vector2 = sub.get("aim_dir")
			match mode:
				"pulse_laser":
					_fire_pulse_laser(dir, fit_mult)
				"sonic_emitter":
					_fire_sonic_pulse(fit_mult)
				"lattice_torpedo":
					_fire_lattice_torpedo(dir, fit_mult)
				"railspike_driver":
					_fire_railspike_driver(dir, fit_mult)
				"depth_charge":
					_fire_depth_charge(dir, fit_mult)
				"harpoon_gun":
					_fire_harpoon_gun(dir, fit_mult)
				"plasma_lance":
					_fire_plasma_lance(dir, fit_mult)
				"julia_projector":
					_fire_julia_projector(dir, fit_mult)
				"resonance_cannon":
					_fire_resonance_cannon(dir, fit_mult)
				"arc_tether":
					_fire_arc_tether(dir, fit_mult)
				"entropy_ray":
					_fire_entropy_ray(dir, fit_mult)
				"recursion_cannon":
					_fire_recursion_cannon(dir, fit_mult)
				_:
					_fire_dart(dir)
	else:
		_plasma_ramp_t = maxf(0.0, _plasma_ramp_t - delta * 1.5)

	# Step classic darts (preserved exact behavior for existing tests).
	for i in range(darts.size() - 1, -1, -1):
		var d := darts[i]
		d.life -= delta
		var h_r := HOMING_R * (1.8 if bool(d.get("swarm_core", false)) else 1.0)
		var target := _nearest_enemy(d.pos, h_r)
		if not target.is_empty():
			var want: Vector2 = (target.pos - d.pos).normalized() * SPEED
			d.vel = (d.vel as Vector2).lerp(want, 1.0 - exp(-4.0 * delta))
		var prev_pos: Vector2 = d.pos
		d.pos += d.vel * delta + Depth.flow_at(d.pos) * 35.0 * delta
		var hit := false
		var kin_mult := fit_mult * _pilot_kin_mult() * _type_damage_mult("kinetic", true) * _ouroboros_mult()
		if bool(d.get("swarm_core", false)):
			kin_mult *= _core_hit_mult(true)
		if not target.is_empty() and d.pos.distance_to(target.pos) < 20.0:
			var crit := _roll_crit()
			target.hp -= DAMAGE * kin_mult * crit
			target.hit = 0.15
			hit = true
			_grant_mastery("dart", 4)
		else:
			var mid_pos := prev_pos.lerp(d.pos, 0.5)
			if Depth.density_at(mid_pos) > Depth.reef_threshold:
				d.pos = mid_pos
				hit = true   # detonates on the reef
			elif Depth.density_at(d.pos) > Depth.reef_threshold:
				hit = true   # detonates on the reef
		if hit or d.life <= 0.0:
			_damage_all_enemies(d.pos, SPLASH_R, SPLASH_DMG * kin_mult, "aoe")
			bursts.append({"pos": d.pos, "t": 0.0, "color": Palette.AMBER, "radius": SPLASH_R})
			if hit:
				_play_sfx("dart_hit", 0.08, -2.0)
			darts.remove_at(i)

	# Step extended §12 projectiles (lattice_torpedo, railspike, julia, recursion).
	for i in range(projectiles.size() - 1, -1, -1):
		var p := projectiles[i]
		p.life = float(p.life) - delta
		var homing_r := float(p.get("homing_r", 0.0))
		if homing_r > 0.0:
			var tgt := _nearest_enemy(p.pos as Vector2, homing_r, true)
			if not tgt.is_empty():
				var want := ((tgt.pos as Vector2) - (p.pos as Vector2)).normalized() * float(p.get("speed", 700.0))
				p.vel = (p.vel as Vector2).lerp(want, 1.0 - exp(-4.5 * delta))
		var prev_p := p.pos as Vector2
		p.pos = prev_p + (p.vel as Vector2) * delta + Depth.flow_at(prev_p) * 28.0 * delta
		var hit_enemy := false
		var hit_reef := false
		var hit_targets: Array = p.get("hit_targets", [])
		var cand := _nearest_enemy(p.pos as Vector2, float(p.get("radius", 20.0)) + 10.0)
		if not cand.is_empty() and not (cand in hit_targets):
			hit_targets.append(cand)
			p["hit_targets"] = hit_targets
			hit_enemy = true
			var kills := _damage_all_enemies(p.pos as Vector2, float(p.get("radius", 20.0)), float(p.dmg), str(p.get("dmg_type", "kinetic")))
			_grant_mastery(str(p.get("mode", "dart")), 4)
			_post_hit_effects(p.pos as Vector2, str(p.get("dmg_type", "kinetic")), kills, 1.0, float(p.dmg))
		else:
			var mid_p := prev_p.lerp(p.pos as Vector2, 0.5)
			if Depth.density_at(mid_p) > Depth.reef_threshold:
				p.pos = mid_p
				hit_reef = true
			elif Depth.density_at(p.pos as Vector2) > Depth.reef_threshold:
				hit_reef = true

		var rem_pierce := int(p.get("pierce", 0))
		var should_remove := hit_reef or float(p.life) <= 0.0
		if hit_enemy:
			if rem_pierce > 0:
				p["pierce"] = rem_pierce - 1
				bursts.append({"pos": p.pos, "t": 0.0, "color": p.get("col", Palette.FOAM), "radius": 18.0})
			else:
				should_remove = true
		if should_remove:
			var sr := float(p.get("splash_r", 0.0))
			if sr > 0.0:
				_damage_all_enemies(p.pos as Vector2, sr, float(p.dmg) * 0.65, str(p.get("dmg_type", "aoe")))
			_spawn_split_children(p, p.pos as Vector2)
			bursts.append({"pos": p.pos, "t": 0.0, "color": p.get("col", Palette.FOAM), "radius": maxf(24.0, sr)})
			if hit_enemy or hit_reef:
				_play_sfx("dart_hit", 0.08, -2.5)
			projectiles.remove_at(i)

	# Step depth charges.
	for i in range(depth_charges.size() - 1, -1, -1):
		var dc := depth_charges[i]
		dc.fuse = float(dc.fuse) - delta
		dc.arm_t = maxf(0.0, float(dc.arm_t) - delta)
		if bool(dc.get("homes", false)):
			var tgt := _nearest_enemy(dc.pos as Vector2, 300.0, true)
			if not tgt.is_empty():
				var want := ((tgt.pos as Vector2) - (dc.pos as Vector2)).normalized() * 145.0
				dc.vel = (dc.vel as Vector2).lerp(want, 1.0 - exp(-3.0 * delta))
		dc.vel = (dc.vel as Vector2) * exp(-1.8 * delta)
		dc.pos = (dc.pos as Vector2) + (dc.vel as Vector2) * delta + Depth.flow_at(dc.pos as Vector2) * 24.0 * delta
		var prox := false
		if float(dc.arm_t) <= 0.0:
			var near_e := _nearest_enemy(dc.pos as Vector2, 54.0, true)
			prox = not near_e.is_empty()
		if prox or float(dc.fuse) <= 0.0:
			var r := float(dc.radius)
			var dmg := float(dc.dmg)
			var kills := _damage_all_enemies(dc.pos as Vector2, r, dmg, "aoe")
			_stun_all_enemies(dc.pos as Vector2, r * 0.8, 0.35)
			_grant_mastery("depth_charge", 5)
			_post_hit_effects(dc.pos as Vector2, "aoe", kills, float(dc.get("crit", 1.0)), dmg)
			bursts.append({"pos": dc.pos, "t": 0.0, "color": Palette.AMBER, "radius": r})
			_play_sfx("dart_hit", 0.05, 0.0)
			depth_charges.remove_at(i)

	# Step harpoon tethers.
	for i in range(tethers.size() - 1, -1, -1):
		var th := tethers[i]
		th.t = float(th.t) + delta
		var tgt: Dictionary = th.get("target", {})
		if tgt.is_empty() or float(tgt.get("hp", 0.0)) <= 0.0 or float(th.t) >= float(th.dur):
			tethers.remove_at(i)
			continue
		var tpos := tgt.pos as Vector2
		th["pos"] = tpos
		var diff := sub.position - tpos
		var dist := diff.length()
		if dist > 60.0:
			var d := diff / dist
			if bool(th.get("is_heavy", false)):
				var sv: Variant = sub.get("velocity")
				if sv is Vector2:
					sub.set("velocity", (sv as Vector2) - d * 240.0 * delta)
			else:
				tgt["pos"] = tpos + d * 280.0 * delta

	for i in range(beams.size() - 1, -1, -1):
		beams[i].t += delta
		if float(beams[i].t) > BEAM_LIFE:
			beams.remove_at(i)

	for i in range(arc_bolts.size() - 1, -1, -1):
		arc_bolts[i].t = float(arc_bolts[i].t) + delta
		if float(arc_bolts[i].t) > 0.18:
			arc_bolts.remove_at(i)

	for i in range(sonic_pulses.size() - 1, -1, -1):
		var sp := sonic_pulses[i]
		sp.t = float(sp.t) + delta
		sp.pos = (sp.pos as Vector2) + Depth.flow_at(sp.pos as Vector2) * 20.0 * delta
		if float(sp.t) > SONIC_PULSE_LIFE:
			sonic_pulses.remove_at(i)

	for i in range(sonic_cones.size() - 1, -1, -1):
		sonic_cones[i].t = float(sonic_cones[i].t) + delta
		if float(sonic_cones[i].t) > 0.28:
			sonic_cones.remove_at(i)

	for i in range(bursts.size() - 1, -1, -1):
		var b := bursts[i]
		b.t += delta
		b.pos = (b.pos as Vector2) + Depth.flow_at(b.pos as Vector2) * 20.0 * delta
		if float(b.t) > 0.35:
			bursts.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var font := Palette.mono_font
	for b in beams:
		var k: float = clampf(float(b.t) / BEAM_LIFE, 0.0, 1.0)
		var alpha := 1.0 - k
		var desp_w := clampf((float(b.desp) - 1.0) * 2.5, 0.0, 2.5)
		var c_out: Color = b.get("col_outer", Palette.TEAL)
		var c_in: Color = b.get("col_inner", Palette.FOAM)
		draw_line(b.from, b.to, Color(c_out, 0.45 * alpha), (5.0 + desp_w) * alpha, true)
		draw_line(b.from, b.to, Color(c_in, 0.95 * alpha), (2.0 + desp_w * 0.4) * alpha, true)
		if b.hit:
			draw_circle(b.to, (7.0 + desp_w) * alpha, Color(c_in, 0.65 * alpha))

	for ab in arc_bolts:
		var ka: float = clampf(float(ab.t) / 0.18, 0.0, 1.0)
		var aa := 1.0 - ka
		var p0 := ab.from as Vector2
		var p1 := ab.to as Vector2
		var mid := p0.lerp(p1, 0.5) + (p1 - p0).orthogonal().normalized() * sin(Depth.time * 42.0 + p0.x) * 14.0
		draw_polyline(PackedVector2Array([p0, mid, p1]), Color(Palette.TEAL, 0.55 * aa), 3.2 * aa, true)
		draw_polyline(PackedVector2Array([p0, mid, p1]), Color(Palette.FOAM, 0.95 * aa), 1.4 * aa, true)

	for th in tethers:
		var p0 := sub.position if sub else Vector2.ZERO
		var p1 := th.pos as Vector2
		draw_line(p0, p1, Color(Palette.TEAL, 0.82), 1.8, true)
		draw_arc(p1, 14.0, 0.0, TAU, 16, Color(Palette.AMBER, 0.85), 1.4, true)

	if not _siphon_beam.is_empty():
		var sb := _siphon_beam
		var p0 := sb.from as Vector2
		var p1 := sb.to as Vector2
		var prog := float(sb.get("progress", 0.0))
		draw_line(p0, p1, Color(Palette.VIOLET, 0.55), 3.6, true)
		draw_line(p0, p1, Color(Palette.TEAL, 0.90), 1.6, true)
		draw_arc(p1, 18.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(prog, 0.0, 1.0), 20, Color(Palette.FOAM, 0.92), 2.0, true)

	for d in darts:
		var v: Vector2 = d.vel
		draw_set_transform(d.pos, v.angle(), Vector2.ONE)
		draw_string(font, Vector2(-14, 6), "=>", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.AMBER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for p in projectiles:
		var v: Vector2 = p.vel
		var col: Color = p.get("col", Palette.FOAM)
		var glyph := "=>"
		match str(p.get("kind", "")):
			"railspike":
				glyph = "--->"
			"lattice_torpedo":
				glyph = "<*>"
			"julia_bolt":
				glyph = "~>"
			"recursion_orb":
				glyph = "<>"
		draw_set_transform(p.pos as Vector2, v.angle(), Vector2.ONE)
		draw_string(font, Vector2(-12, 5), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for dc in depth_charges:
		var blink := 0.55 + 0.45 * sin(Depth.time * 14.0)
		draw_circle(dc.pos as Vector2, 7.0, Color(Palette.AMBER, blink))
		draw_arc(dc.pos as Vector2, 13.0, 0.0, TAU, 16, Color(Palette.TEAL, 0.75), 1.4, true)

	for sp in sonic_pulses:
		var k_s: float = clampf(float(sp.t) / SONIC_PULSE_LIFE, 0.0, 1.0)
		var a_s := 1.0 - k_s
		var max_r: float = float(sp.radius)
		var r_outer := max_r * (1.0 - pow(1.0 - k_s, 2.0))
		var r_inner := r_outer * 0.68
		var center: Vector2 = sp.pos
		draw_arc(center, r_outer, 0.0, TAU, 48, Color(Palette.FOAM, 0.85 * a_s), 2.4 * a_s + 0.6, true)
		draw_arc(center, r_inner, 0.0, TAU, 36, Color(Palette.TEAL, 0.65 * a_s), 1.6 * a_s + 0.4, true)
		for j in 12:
			var ang := TAU * float(j) / 12.0 + k_s * 0.6
			var gp := center + Vector2.RIGHT.rotated(ang) * r_outer
			draw_string(font, gp + Vector2(-5, 5), "~", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.TEAL, 0.9 * a_s))

	for sc in sonic_cones:
		var kc: float = clampf(float(sc.t) / 0.28, 0.0, 1.0)
		var ac := 1.0 - kc
		var base_a := (sc.dir as Vector2).angle()
		var ha := float(sc.half_ang)
		var rc := float(sc.radius) * (0.25 + 0.75 * kc)
		draw_arc(sc.pos as Vector2, rc, base_a - ha, base_a + ha, 20, Color(Palette.FOAM, 0.9 * ac), 2.5 * ac + 0.6, true)
		draw_arc(sc.pos as Vector2, rc * 0.72, base_a - ha, base_a + ha, 16, Color(Palette.TEAL, 0.65 * ac), 1.6 * ac, true)

	for b in bursts:
		var k: float = float(b.t) / 0.35
		var bcol: Color = b.get("color", Palette.AMBER)
		var brad: float = float(b.get("radius", SPLASH_R))
		var n := 8
		for j in n:
			var p: Vector2 = (b.pos as Vector2) + Vector2.RIGHT.rotated(TAU * j / n) * brad * k
			draw_string(font, p + Vector2(-5, 6), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(bcol, 1.0 - k))

	if _switch_toast_t > 0.0 and sub:
		var k_t := clampf(_switch_toast_t / 1.4, 0.0, 1.0)
		draw_string(font, sub.position + Vector2(-56, -54), "[V] %s" % _switch_label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Palette.TEAL, k_t))


func _play_sfx(id: String, pitch_jitter: float, vol_db: float) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.call("play_sfx", id, pitch_jitter, vol_db)
