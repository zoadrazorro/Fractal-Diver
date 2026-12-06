extends Node2D
## Shared base class for Tier I+ vector enemy managers (GDD §2, §16, §20).
## Handles GDD §20 runtime scaling, Depth.flow_at advection, reef-safe spawning,
## shared projectile management, Contract D targeting/damage API, and the
## invariant thin additive vector lines radiating from an always-amber fractal core.

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")
const StationAgentsScript := preload("res://data/station_agents.gd")

const DESPAWN_DIST := 2650.0
const DEFAULT_HIT_RADIUS := 16.0
const SUB_HIT_RADIUS := 16.0
const MINDVIRUS_MAGENTA := Color("#ff2e88")
const MINDVIRUS_GLYPHS := ["¿", "¤", "§"]
const FIREWALL_COOLDOWN_MS := 300000
const ENEMY_AFFIXES := ["Swift", "Brutal", "Shell-Plated", "Branching", "Vampiric", "Charge-Burn"]
const UNIQUE_ADJECTIVES := ["Gnarled", "Abyssal", "Echoing", "Trenchborn", "Phase-Bent", "Recursive"]
const UNIQUE_EPITHETS := ["the Unbending", "the Cold", "the Sharp", "the Mirror-Eye", "the Endless"]

var sub: Node2D
var lock: Node
var loot_drops: Node2D
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var _ambient_t := 5.0
var _step_entity_ref: Dictionary = {}


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	Game.tide_turned.connect(_on_world_reset)
	Depth.sublevel_changed.connect(_on_sublevel_changed)


func _on_world_reset(_tide: int) -> void:
	enemies.clear()
	projectiles.clear()


func _on_sublevel_changed(_t: int, _s: int, _b: RefCounted) -> void:
	enemies.clear()
	projectiles.clear()


# ── Subclass configuration hooks ─────────────────────────────────────────────

func enemy_id() -> String:
	return "enemy"


func enemy_id_for_entity(_e: Dictionary) -> String:
	return enemy_id()


func is_mindvirus_innate() -> bool:
	return false


func is_miniboss() -> bool:
	return false


func is_boss() -> bool:
	return false


func is_boss_entity(_e: Dictionary) -> bool:
	return is_boss()


func is_miniboss_entity(_e: Dictionary) -> bool:
	return is_miniboss()


func base_hp() -> float:
	return 20.0


func base_damage() -> float:
	return 8.0


func min_tier() -> int:
	return 1


func max_local_cap() -> int:
	return 5


func ambient_interval() -> float:
	return 14.0


func spawn_dist_range() -> Vector2:
	return Vector2(780.0, 1180.0)


func flow_factor() -> float:
	return 40.0


func hit_radius() -> float:
	return DEFAULT_HIT_RADIUS


## False for enemies that only appear when something calls them (e.g. drilling noise).
func ambient_spawns() -> bool:
	return true


# ── GDD §20 Runtime Scaling ──────────────────────────────────────────────────

func active_tier() -> int:
	return maxi(1, Depth.current_tier)


func scaled_hp(tier: int = -1) -> float:
	var t := active_tier() if tier < 1 else tier
	return base_hp() * WorldLawsScript.enemy_hp_mult(t)


func scaled_damage(tier: int = -1) -> float:
	var t := active_tier() if tier < 1 else tier
	return base_damage() * WorldLawsScript.enemy_damage_mult(t)


func count_cap(tier: int = -1) -> int:
	var t := active_tier() if tier < 1 else tier
	return mini(max_local_cap(), WorldLawsScript.enemy_count_cap(t))


## GDD §7.3 & §20: Mindvirus frequency max(0, 0.03 * (k - 2 + c)), x3 under mindvirus_bloom.
func mindvirus_chance(tier: int = -1) -> float:
	var t := active_tier() if tier < 1 else tier
	var chance := WorldLawsScript.mindvirus_chance(t)
	if Game.has_method("in_artifact") and Game.in_artifact():
		var art: Dictionary = Game.active_artifact
		var mods: Variant = art.get("modifiers", [])
		var summary: Variant = art.get("mods_summary", {})
		var mult := 1.0
		if summary is Dictionary:
			if bool((summary as Dictionary).get("all_mindvirus", false)):
				return 1.0
			mult = maxf(mult, float((summary as Dictionary).get("mindvirus_mult", 1.0)))
		if mods is Array:
			var mod_arr := mods as Array
			if "the_infection" in mod_arr:
				return 1.0
			if "mindvirus_bloom" in mod_arr:
				mult = maxf(mult, 3.0)
		chance = minf(0.60, chance * mult)
	return chance


# ── Contract D Target & Spawn API ────────────────────────────────────────────

func spawn_near(center: Vector2, n: int) -> void:
	var t := active_tier()
	var cap := count_cap(t)
	var dist_range := spawn_dist_range()
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.15
	for i in n:
		if enemies.size() >= cap:
			return
		var pos := _pick_open_spawn(center, dist_range, station_safe_r)
		enemies.append(_make_entity(pos, t))


## Spawn a Champion pack or Named Unique enemy with GDD §14.9 mods & loot multipliers.
func spawn_variant(center: Vector2, rarity: String, count: int = 1) -> Array[Dictionary]:
	var t := active_tier()
	var dist_range := spawn_dist_range()
	var station_safe_r := Game.STATION_COVE_M * Game.PX * 1.15
	var anchor := _pick_open_spawn(center, dist_range, station_safe_r)
	var pack_affix := str(ENEMY_AFFIXES[randi() % ENEMY_AFFIXES.size()])
	var out: Array[Dictionary] = []
	var n := maxi(1, count)
	for i in n:
		var pos := anchor + Vector2(randf_range(-56.0, 56.0), randf_range(-56.0, 56.0))
		var e := _make_entity(pos, t)
		if rarity == "champion":
			_apply_variant_mods(e, "champion", t, [pack_affix])
		elif rarity == "unique":
			var pool := ENEMY_AFFIXES.duplicate()
			pool.shuffle()
			_apply_variant_mods(e, "unique", t, [str(pool[0]), str(pool[1])])
		enemies.append(e)
		out.append(e)
	return out


func _apply_variant_mods(e: Dictionary, rarity: String, tier: int, affixes: Array) -> void:
	if str(e.get("kind", "")) == "circle_fish":
		return
	var aff_list: Array[String] = []
	for a in affixes:
		aff_list.append(str(a))
	e["rarity"] = rarity
	e["affixes"] = aff_list
	var hp_mult := 1.75 if rarity == "champion" else 3.1
	var dmg_mult := 1.25 if rarity == "champion" else 1.45
	if "Brutal" in aff_list:
		dmg_mult *= 1.30
	e["hp"] = float(e.get("hp", scaled_hp(tier))) * hp_mult
	e["max_hp"] = float(e.get("max_hp", scaled_hp(tier))) * hp_mult
	e["dmg_mult"] = dmg_mult
	var base_name := enemy_id().replace("_", " ").capitalize()
	if rarity == "champion":
		e["variant_name"] = "Champion %s" % base_name
	elif rarity == "unique":
		var adj := str(UNIQUE_ADJECTIVES[randi() % UNIQUE_ADJECTIVES.size()])
		var epi := str(UNIQUE_EPITHETS[randi() % UNIQUE_EPITHETS.size()])
		e["variant_name"] = "%s %s %s" % [adj, base_name, epi]


func nearest(at: Vector2, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_dist
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var d: float = at.distance_to(e.pos)
		if d < bd:
			bd = d
			best = e
	return best


func _infer_damage_type(radius: float, dmg_type: String) -> String:
	if dmg_type != "":
		return dmg_type.to_lower()
	var eq: Variant = Game.get("equipped_weapon")
	if eq is String:
		if eq == "sonic_emitter":
			return "resonance"
		if eq == "pulse_laser":
			return "thermal"
		if eq == "dart":
			return "kinetic"
	if radius >= 90.0:
		return "aoe"
	return "kinetic"


func _effective_damage(e: Dictionary, amount: float, _dmg_type: String, _hit_pos: Vector2) -> float:
	var eff_dmg := amount
	var aff: Array = e.get("affixes", [])
	if "Shell-Plated" in aff:
		eff_dmg *= 0.75
	return eff_dmg


func damage_area(at: Vector2, radius: float, amount: float) -> int:
	return damage_area_typed(at, radius, amount, "")


func damage_area_typed(at: Vector2, radius: float, amount: float, dmg_type: String = "") -> int:
	var kills := 0
	var resolved_type := _infer_damage_type(radius, dmg_type)
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var eff_r := radius + float(e.get("hit_radius", hit_radius()))
		if at.distance_to(e.pos) <= eff_r:
			var eff_dmg := _effective_damage(e, amount, resolved_type, at)
			if eff_dmg <= 0.0:
				continue
			e.hp -= eff_dmg
			e.hit = 0.16
			_on_damaged(e, eff_dmg)
			if e.hp <= 0.0:
				kills += 1
	return kills


## Stun enemies within `radius` of `at` for `duration` seconds; returns count stunned.
func stun_area(at: Vector2, radius: float, duration: float) -> int:
	if duration <= 0.0:
		return 0
	var count := 0
	for e in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var eff_r := radius + float(e.get("hit_radius", hit_radius()))
		if at.distance_to(e.pos) <= eff_r:
			e["stun_t"] = maxf(float(e.get("stun_t", 0.0)), duration)
			e["hit"] = maxf(float(e.get("hit", 0.0)), 0.14)
			count += 1
	return count


func _pick_open_spawn(center: Vector2, dist_range: Vector2, station_safe_r: float) -> Vector2:
	var candidate := center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(dist_range.x, dist_range.y)
	for _attempt in 6:
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		var p := center + dir * randf_range(dist_range.x, dist_range.y)
		candidate = p
		if p.distance_to(Game.station_pos) < station_safe_r:
			continue
		if Depth.density_at(p) < Depth.reef_threshold - 0.02:
			return p
	return candidate


func _make_entity(pos: Vector2, tier: int) -> Dictionary:
	var mv := is_mindvirus_innate() or (randf() < mindvirus_chance(tier))
	return {
		"pos": pos,
		"vel": Vector2.ZERO,
		"hp": scaled_hp(tier),
		"max_hp": scaled_hp(tier),
		"hit_radius": hit_radius(),
		"phase": randf() * TAU,
		"hit": 0.0,
		"stun_t": 0.0,
		"cd": randf_range(0.6, 1.6),
		"state": "idle",
		"state_t": 0.0,
		"rarity": "normal",
		"affixes": [],
		"dmg_mult": 1.0,
		"variant_name": "",
		"mindvirus": mv,
	}


func _on_damaged(_e: Dictionary, _amount: float) -> void:
	pass


func _on_killed(_e: Dictionary) -> void:
	pass


func _grant_mindvirus_spores(count: int) -> void:
	if count <= 0:
		return
	if "mindvirus_spores" in Game:
		Game.mindvirus_spores = int(Game.mindvirus_spores) + count
		Game.inventory_changed.emit()
	elif Game.has_method("add_exotic"):
		Game.call("add_exotic", "mindvirus_spores", count)
	elif Game.has_method("add_mindvirus_spores"):
		Game.call("add_mindvirus_spores", count)
	elif Game.get("consumables") is Dictionary:
		Game.consumables["mindvirus_spores"] = int(Game.consumables.get("mindvirus_spores", 0)) + count
		Game.inventory_changed.emit()


func _grant_voidic_gas(count: int) -> void:
	if count <= 0:
		return
	if "voidic_gas" in Game:
		Game.voidic_gas = float(Game.voidic_gas) + float(count)
		Game.inventory_changed.emit()
	elif Game.has_method("add_exotic"):
		Game.call("add_exotic", "voidic_gas", count)
	elif Game.has_method("add_voidic_gas"):
		Game.call("add_voidic_gas", count)
	elif Game.get("consumables") is Dictionary:
		Game.consumables["voidic_gas"] = int(Game.consumables.get("voidic_gas", 0)) + count
		Game.inventory_changed.emit()


func _drop_special_loot(_e: Dictionary, _tier: int) -> void:
	pass


## Contract events for a kill (GDD §6.1 station chains). Spawnlings (Grouper circle-fish,
## minions, Cantor fragments) don't count as the species they came from.
func _record_contract_kill(e: Dictionary, eid: String, mini_flag: bool) -> void:
	var spawnling := str(e.get("kind", "")) == "circle_fish" or bool(e.get("is_minion", false)) or bool(e.get("is_fragment", false))
	if spawnling:
		return
	var subject := StationAgentsScript.canonical_enemy(eid)
	AgentSystemScript.record_event("kill_enemy", 1, false, subject)
	if mini_flag or subject == "apollonian_grouper":
		AgentSystemScript.record_event("kill_miniboss", 1, false, subject)
	if bool(e.get("mindvirus", false)):
		AgentSystemScript.record_event("kill_mindvirus", 1)


func _record_kill_and_loot(e: Dictionary, tier: int) -> void:
	var eid := enemy_id_for_entity(e)
	var rarity := str(e.get("rarity", "normal"))
	var mini_flag := is_miniboss_entity(e) or bool(e.get("is_miniboss", false))
	var boss_flag := is_boss_entity(e) or bool(e.get("is_boss", false))
	AgentSystemScript.record_event("kill_hostile", 1)
	if Game.has_method("record_bestiary") and not bool(e.get("skip_bestiary", false)):
		Game.call("record_bestiary", eid, false, true)
	if bool(e.get("mindvirus", false)) and not bool(e.get("skip_spores", false)):
		var spore_cnt := 2 if (mini_flag or boss_flag or eid == "mindvirus_lamprey") else 1
		_grant_mindvirus_spores(spore_cnt)
	if boss_flag:
		Game.add_xp(360 * tier, "kill_boss_" + eid)
	elif eid == "apollonian_grouper" and str(e.get("kind", "")) != "circle_fish":
		Game.add_xp(110 * tier, "kill_grouper")
	elif mini_flag:
		Game.add_xp(140 * tier, "kill_miniboss_" + eid)
	elif str(e.get("kind", "")) == "circle_fish" or bool(e.get("is_minion", false)):
		Game.add_xp(10 * tier, "kill_minion")
	elif rarity == "unique":
		Game.add_xp(135 * tier, "kill_unique")
	elif rarity == "champion":
		Game.add_xp(60 * tier, "kill_champion")
	else:
		Game.add_xp(24 * tier, "kill_" + eid)
	if eid == "cantor_jelly" and not bool(e.get("is_fragment", false)):
		AgentSystemScript.record_event("kill_jelly", 1)
	elif eid == "apollonian_grouper" and str(e.get("kind", "")) != "circle_fish":
		AgentSystemScript.record_event("kill_grouper", 1)
	_record_contract_kill(e, eid, mini_flag)
	if loot_drops == null or not is_instance_valid(loot_drops):
		_drop_special_loot(e, tier)
		return
	if boss_flag:
		loot_drops.call("spawn_qbits", e.pos, 75 + tier * 24)
		loot_drops.call("spawn_crystal", e.pos, tier, 2)
		loot_drops.call("spawn_module", e.pos, tier, "rare", false, "rare")
		if loot_drops.has_method("spawn_artifact"):
			loot_drops.call("spawn_artifact", e.pos + Vector2(24.0, 0.0), tier, true)
		if loot_drops.has_method("spawn_cryptic_figure"):
			loot_drops.call("spawn_cryptic_figure", e.pos + Vector2(-28.0, 14.0), "", tier, "bestiary")
		if loot_drops.has_method("spawn_lore_chip"):
			loot_drops.call("spawn_lore_chip", e.pos + Vector2(0.0, -28.0), tier)
		_drop_special_loot(e, tier)
		return
	if mini_flag or (eid == "apollonian_grouper" and str(e.get("kind", "")) != "circle_fish"):
		loot_drops.call("spawn_qbits", e.pos, 26 + tier * 10)
		loot_drops.call("spawn_crystal", e.pos, tier, 1)
		loot_drops.call("spawn_module", e.pos, tier, "uncommon", false, "uncommon")
		if loot_drops.has_method("spawn_artifact"):
			loot_drops.call("spawn_artifact", e.pos + Vector2(20, 0), tier, false)
		if loot_drops.has_method("spawn_lore_chip") and randf() < 0.70:
			loot_drops.call("spawn_lore_chip", e.pos + Vector2(-20.0, 12.0), tier)
		if loot_drops.has_method("spawn_cryptic_figure") and randf() < 0.55:
			loot_drops.call("spawn_cryptic_figure", e.pos + Vector2(12.0, -22.0), "", tier, "bestiary")
		_drop_special_loot(e, tier)
		return
	if rarity == "unique":
		loot_drops.call("spawn_qbits", e.pos, randi_range(18, 32) * tier)
		loot_drops.call("spawn_module", e.pos, tier, "", false, "magic")
		if loot_drops.has_method("spawn_artifact") and LootDrops.roll(0.55):
			loot_drops.call("spawn_artifact", e.pos + Vector2(20, 0), tier, randf() < 0.15)
		if Depth.current_sublevel >= 2 or tier >= 2 or randf() < 0.45:
			loot_drops.call("spawn_crystal", e.pos, tier, 1)
		return
	if rarity == "champion":
		loot_drops.call("spawn_qbits", e.pos, randi_range(9, 18) * tier)
		if LootDrops.roll(0.85):
			loot_drops.call("spawn_module", e.pos, tier, "", false, "uncommon")
		return
	if LootDrops.roll(0.55):
		loot_drops.call("spawn_qbits", e.pos, randi_range(5, 12) * tier)
	if LootDrops.roll(0.22):
		loot_drops.call("spawn_module", e.pos, tier, "", false)
	_drop_special_loot(e, tier)


# ── Main Simulation Loop ─────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if not sub or Game.docked or bool(Game.get("descent_active")):
		return

	var tier := active_tier()
	if tier >= min_tier() and ambient_spawns():
		_ambient_t = minf(_ambient_t, ambient_interval()) - delta
		if _ambient_t <= 0.0:
			_ambient_t = ambient_interval()
			var cap := count_cap(tier)
			if enemies.size() < cap:
				var deep_zone := Depth.current_sublevel >= 2 or tier >= 2
				var r_var := randf()
				var u_ch := 0.08 if deep_zone else 0.03
				var c_ch := 0.20 if deep_zone else 0.10
				if enemy_id() != "apollonian_grouper" and r_var < u_ch:
					spawn_variant(sub.position, "unique", 1)
				elif enemy_id() != "apollonian_grouper" and r_var < u_ch + c_ch and cap - enemies.size() >= 2:
					spawn_variant(sub.position, "champion", mini(3, cap - enemies.size()))
				else:
					spawn_near(sub.position, 1)

	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if float(e.get("hp", 0.0)) <= 0.0:
			_on_killed(e)
			Game.note("krill_killed")
			_record_kill_and_loot(e, tier)
			if Game.has_method("in_artifact") and Game.in_artifact() and not bool(e.get("is_echo", false)):
				var mods: Variant = Game.active_artifact.get("modifiers", [])
				if mods is Array and ("recursive_echo" in (mods as Array)) and randf() < 0.25:
					for dx: float in [-20.0, 20.0]:
						var echo := _make_entity(e.pos + Vector2(dx, 0.0), tier)
						echo["hp"] = float(echo.hp) * 0.5
						echo["max_hp"] = echo.hp
						echo["is_echo"] = true
						enemies.append(echo)
			Audio.play_sfx("krill_pop", 0.08, -3.0)
			enemies.remove_at(i)
			continue
		e.hit = maxf(0.0, float(e.get("hit", 0.0)) - delta)
		if not is_boss_entity(e) and not bool(e.get("is_boss", false)) and sub.position.distance_to(e.pos) > DESPAWN_DIST:
			enemies.remove_at(i)
			continue
		var stun_t := float(e.get("stun_t", 0.0))
		if stun_t > 0.0:
			e["stun_t"] = maxf(0.0, stun_t - delta)
			e.vel = (e.vel as Vector2).lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
			e.pos = _advect_move(e.pos, e.vel, delta, true)
			if e.has("segments"):
				_relax_stunned_segments(e, delta)
		else:
			_step_entity_ref = e
			var alive := _step_entity(e, delta, tier)
			_step_entity_ref = {}
			if not alive:
				enemies.remove_at(i)
				continue
			if "Swift" in (e.get("affixes", []) as Array):
				e.pos = _advect_move(e.pos, (e.vel as Vector2) * 0.35, delta, true)

	_step_projectiles(delta)
	queue_redraw()


func _step_entity(_e: Dictionary, _delta: float, _tier: int) -> bool:
	return true


func _relax_stunned_segments(e: Dictionary, delta: float) -> void:
	var segs: Array = e.get("segments", [])
	if segs.size() < 2:
		return
	segs[0] = e.pos
	for j in range(1, segs.size()):
		var prev: Vector2 = segs[j - 1]
		var cur: Vector2 = segs[j] + Depth.flow_at(segs[j]) * 10.0 * delta
		var diff := cur - prev
		var d := diff.length()
		if d > 0.001:
			segs[j] = prev + (diff / d) * 14.0


func _step_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		p.life = float(p.life) - delta
		if p.life <= 0.0:
			projectiles.remove_at(i)
			continue
		if p.get("kind", "bolt") == "ring":
			var max_r: float = float(p.get("max_radius", 110.0))
			var progress := 1.0 - float(p.life) / maxf(float(p.max_life), 0.01)
			var r := lerpf(float(p.get("min_radius", 20.0)), max_r, progress)
			p.radius = r
			p.pos = p.pos + Depth.flow_at(p.pos) * 32.0 * delta
			var dist := sub.position.distance_to(p.pos)
			if not bool(p.get("hit_done", false)) and absf(dist - r) <= float(p.get("thickness", 12.0)) + SUB_HIT_RADIUS * 0.5:
				p.hit_done = true
				_damage_sub_resolved(float(p.dmg), "krill_bite", bool(p.get("mindvirus", false)), str(p.get("eid", enemy_id())))
		else:
			p.pos = p.pos + (p.vel as Vector2) * delta + Depth.flow_at(p.pos) * 16.0 * delta
			if sub.position.distance_to(p.pos) <= float(p.get("radius", 8.0)) + SUB_HIT_RADIUS:
				_damage_sub_resolved(float(p.dmg), "krill_bite", bool(p.get("mindvirus", false)), str(p.get("eid", enemy_id())))
				projectiles.remove_at(i)
				continue
			if Depth.density_at(p.pos) >= Depth.reef_threshold + 0.03:
				projectiles.remove_at(i)


## Apply flow advection and gently deflect away from dense reef interiors.
func _advect_move(pos: Vector2, vel: Vector2, delta: float, avoid_reef: bool = true) -> Vector2:
	var flow := Depth.flow_at(pos) * flow_factor()
	var next := pos + (vel + flow) * delta
	if not avoid_reef:
		return next
	if Depth.density_at(next) < Depth.reef_threshold:
		return next
	# Slide along reef tangent using central-difference gradient.
	var eps := 14.0
	var gx := Depth.density_at(pos + Vector2(eps, 0.0)) - Depth.density_at(pos - Vector2(eps, 0.0))
	var gy := Depth.density_at(pos + Vector2(0.0, eps)) - Depth.density_at(pos - Vector2(0.0, eps))
	var normal := Vector2(gx, gy)
	if normal.length_squared() > 1e-6:
		normal = normal.normalized()
		var pushed := pos - normal * 42.0 * delta
		if Depth.density_at(pushed) < Depth.density_at(pos):
			return pushed
	return pos + flow * 0.25 * delta


func _is_sub_mindvirus_immune() -> bool:
	if sub == null:
		return false
	if sub.has_method("is_mindvirus_immune") and sub.call("is_mindvirus_immune") == true:
		return true
	if sub.get("mindvirus_immune") == true or Game.get("mindvirus_immune") == true:
		return true
	return false


func _apply_mindvirus_hit(amount: float, is_mv: bool, base_source: String) -> Dictionary:
	if not is_mv or _is_sub_mindvirus_immune():
		return {"amount": amount, "source": base_source}
	var eff_amt := amount
	if sub != null and sub.get("structure") != null:
		var total_hp := maxf(0.0, float(sub.get("shield"))) + maxf(0.0, float(sub.get("armor"))) + maxf(0.0, float(sub.get("structure")))
		if eff_amt >= total_hp:
			var saved := false
			if sub.has_method("try_neural_firewall") and bool(sub.call("try_neural_firewall")):
				saved = true
			elif Game.has_method("try_neural_firewall") and bool(Game.call("try_neural_firewall")):
				saved = true
			else:
				var fitted: Variant = Game.get("fitted_modules")
				if fitted is Array and ("neural_firewall" in (fitted as Array)):
					var now_ms := Time.get_ticks_msec()
					var ready_ms := int(Game.get_meta("_neural_firewall_ready_ms", 0))
					if now_ms >= ready_ms:
						Game.set_meta("_neural_firewall_ready_ms", now_ms + FIREWALL_COOLDOWN_MS)
						saved = true
			if saved:
				eff_amt = maxf(0.0, total_hp - 1.0)
	return {"amount": eff_amt, "source": "mindvirus"}


func _damage_sub_resolved(amount: float, sfx: String, is_mv: bool, base_source: String) -> void:
	if not sub or Game.docked:
		return
	var res := _apply_mindvirus_hit(amount, is_mv, base_source)
	sub.call("take_damage", float(res.amount), str(res.source))
	Audio.play_sfx(sfx, 0.06, -1.5)


func _damage_sub(amount: float, sfx: String = "krill_bite", entity_ref: Dictionary = {}) -> void:
	if not sub or Game.docked:
		return
	var ref := entity_ref if not entity_ref.is_empty() else _step_entity_ref
	var eff_amt := amount * float(ref.get("dmg_mult", 1.0))
	var aff: Array = ref.get("affixes", [])
	if "Vampiric" in aff and not ref.is_empty():
		var mhp := float(ref.get("max_hp", 20.0))
		ref["hp"] = minf(mhp, float(ref.get("hp", mhp)) + mhp * 0.12)
	if "Charge-Burn" in aff and sub.has_method("consume_charge"):
		sub.call("consume_charge", 10.0)
	var base_src := enemy_id_for_entity(ref) if not ref.is_empty() else enemy_id()
	_damage_sub_resolved(eff_amt, sfx, bool(ref.get("mindvirus", false)), base_src)


func _spawn_projectile(pos: Vector2, vel: Vector2, dmg: float, life: float, radius: float, kind: String, col: Color) -> void:
	var eff_dmg := dmg * float(_step_entity_ref.get("dmg_mult", 1.0))
	var is_mv := bool(_step_entity_ref.get("mindvirus", false))
	var eid := enemy_id_for_entity(_step_entity_ref) if not _step_entity_ref.is_empty() else enemy_id()
	var aff: Array = _step_entity_ref.get("affixes", [])
	if "Branching" in aff and kind != "ring":
		for ang: float in [-0.20, 0.20]:
			var v2 := vel.rotated(ang)
			projectiles.append({
				"pos": pos, "vel": v2, "dmg": eff_dmg * 0.72, "life": life, "max_life": life,
				"radius": radius, "kind": kind, "rot": v2.angle() if v2.length_squared() > 1e-4 else 0.0,
				"col": MINDVIRUS_MAGENTA if is_mv else col, "mindvirus": is_mv, "eid": eid,
			})
		return
	projectiles.append({
		"pos": pos,
		"vel": vel,
		"dmg": eff_dmg,
		"life": life,
		"max_life": life,
		"radius": radius,
		"kind": kind,
		"rot": vel.angle() if vel.length_squared() > 1e-4 else 0.0,
		"col": MINDVIRUS_MAGENTA if is_mv else col,
		"mindvirus": is_mv,
		"eid": eid,
	})


# ── Strict Palette & Amber Fractal Core Drawing ──────────────────────────────

func _draw() -> void:
	for p in projectiles:
		_draw_projectile(p)
	for e in enemies:
		_draw_variant_outline(e)
		_draw_entity(e)
		if bool(e.get("mindvirus", false)):
			_draw_mindvirus_overlay(e)
		if float(e.get("stun_t", 0.0)) > 0.0:
			_draw_stun_halo(e)


func _draw_mindvirus_overlay(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var r := float(e.get("hit_radius", hit_radius())) + 5.0
	var t := Depth.time
	var col := Color(MINDVIRUS_MAGENTA, 0.88)
	var pts := PackedVector2Array()
	for k in 7:
		var a := t * 4.5 + TAU * float(k % 6) / 6.0
		var jit := sin(t * 43.0 + float(k) * 2.7 + pos.x * 0.07) * 4.2
		pts.append(pos + Vector2.RIGHT.rotated(a) * (r + jit))
	draw_polyline(pts, col, 1.35, true)
	for b in 3:
		var ba := -t * 3.1 + float(b) * (TAU / 3.0)
		var p0 := pos + Vector2.RIGHT.rotated(ba) * (r * 0.65)
		var p1 := pos + Vector2.RIGHT.rotated(ba + sin(t * 29.0 + float(b)) * 0.25) * (r + 8.0)
		var p2 := p1 + Vector2.RIGHT.rotated(ba + 0.65) * 6.5
		draw_polyline(PackedVector2Array([p0, p1, p2]), Color(MINDVIRUS_MAGENTA, 0.75), 1.1, true)
	var font := Palette.mono_font
	if font != null:
		for g in 3:
			var ga := t * 3.8 + float(g) * (TAU / 3.0)
			var gr := r + 9.0 + 3.0 * sin(t * 21.0 + float(g) * 1.9)
			var gp := pos + Vector2.RIGHT.rotated(ga) * gr + Vector2(-4.0, 4.0)
			var idx := (int(floor(t * 14.0)) + g) % MINDVIRUS_GLYPHS.size()
			draw_string(font, gp, MINDVIRUS_GLYPHS[idx], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(MINDVIRUS_MAGENTA, 0.92))


func _draw_variant_outline(e: Dictionary) -> void:
	var rar := str(e.get("rarity", "normal"))
	if rar != "champion" and rar != "unique":
		return
	var pos: Vector2 = e.pos
	var r := float(e.get("hit_radius", hit_radius())) + 7.0
	var col := Color(0.31, 0.70, 1.0, 0.88) if rar == "champion" else Color(1.0, 0.82, 0.25, 0.94)
	draw_arc(pos, r, 0.0, TAU, 24, col, 1.8, true)
	if rar == "unique":
		draw_arc(pos, r + 4.5, Depth.time * 0.8, Depth.time * 0.8 + PI * 1.4, 18, Color(Palette.AMBER, 0.7), 1.3, true)
	var font := Palette.mono_font
	if font != null:
		var lbl := str(e.get("variant_name", rar.to_upper()))
		var affs: Array = e.get("affixes", [])
		if not affs.is_empty():
			lbl += " [%s]" % "/".join(affs)
		draw_string(font, pos + Vector2(-56.0, -r - 8.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)


func _draw_stun_halo(e: Dictionary) -> void:
	var pos: Vector2 = e.pos
	var r := float(e.get("hit_radius", hit_radius())) + 8.0 + 3.0 * sin(Depth.time * 16.0)
	for s in 4:
		var a0 := Depth.time * 3.5 + TAU * float(s) / 4.0
		draw_arc(pos, r, a0, a0 + TAU * 0.14, 6, Color(Palette.FOAM, 0.85), 1.4, true)


func _draw_entity(_e: Dictionary) -> void:
	pass


func _draw_projectile(p: Dictionary) -> void:
	var alpha := clampf(float(p.life) / maxf(float(p.max_life), 0.01), 0.0, 1.0)
	var col := Color(p.col as Color, 0.9 * alpha)
	var pos: Vector2 = p.pos
	var rot: float = float(p.get("rot", 0.0))
	var r: float = float(p.get("radius", 8.0))
	match p.get("kind", "bolt"):
		"chevron":
			var fwd := Vector2.RIGHT.rotated(rot)
			var side := fwd.orthogonal()
			draw_polyline(PackedVector2Array([
				pos - fwd * r * 0.9 + side * r * 0.75,
				pos + fwd * r * 1.1,
				pos - fwd * r * 0.9 - side * r * 0.75,
			]), col, 1.5, true)
			draw_circle(pos, 1.8, Color(Palette.AMBER, 0.85 * alpha))
		"pulse_sq":
			var pts := PackedVector2Array()
			for j in 5:
				pts.append(pos + Vector2.RIGHT.rotated(rot + TAU * float(j % 4) / 4.0 + PI * 0.25) * r)
			draw_polyline(pts, col, 1.4, true)
			draw_circle(pos, 2.0, Color(Palette.AMBER, 0.85 * alpha))
		"ring":
			var segs := 8
			for s in segs:
				var a0 := rot + TAU * float(s) / float(segs)
				var a1 := a0 + TAU / float(segs) * 0.62
				draw_arc(pos, r, a0, a1, 5, col, 1.6, true)
		_:
			draw_circle(pos, r * 0.4, col)


## Always-amber fractal core: thin recursive star & inner core disc in Palette.AMBER.
func _draw_amber_core(center: Vector2, radius: float, hit_t: float, spin: float = 0.0, pulse_speed: float = 4.5) -> void:
	var pulse := 1.0 + 0.14 * sin(Depth.time * pulse_speed + spin)
	var r := radius * pulse * (1.18 if hit_t > 0.0 else 1.0)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 7:
		var a := spin + TAU * float(i % 6) / 6.0
		var b := a + TAU / 12.0
		outer.append(center + Vector2.RIGHT.rotated(a) * r)
		if i < 6:
			outer.append(center + Vector2.RIGHT.rotated(b) * (r * 0.48))
		inner.append(center + Vector2.RIGHT.rotated(-spin * 1.5 + TAU * float(i % 3) / 3.0) * (r * 0.65))
	draw_polyline(outer, Color(Palette.AMBER, 0.92), 1.15, true)
	draw_polyline(PackedVector2Array([inner[0], inner[1], inner[2], inner[0]]), Color(Palette.AMBER, 0.85), 1.1, true)
	draw_circle(center, maxf(2.0, radius * 0.34), Color(Palette.AMBER, 0.98))
