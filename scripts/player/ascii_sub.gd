extends Node2D
## The ASCII submarine: a fragile, human-readable terminal cursor diving into
## raw geometry. Twin-stick: left stick / WASD moves, mouse / right stick aims.

signal hull_changed(integrity: float)
signal charge_changed(current: float, maximum: float)
signal rim_crossed(chirality: float)
signal lethal_saved(kind: String)
signal died

const ArtifactLayoutScript := preload("res://scripts/world/artifact_layout.gd")

# Facing right. '*' = animated propeller, 'o' = the tiny pilot.
const HULL := [
	"    __/^\\__     ",
	"*=[==(o)====]=> ",
	"    '-\\_/-'     ",
]
const HULL_SILHOUETTES := {
	"diver": [
		"    __/^\\__     ",
		"*=[==(o)====]=> ",
		"    '-\\_/-'     ",
	],
	"corvette": [
		"      ___/=\\___       ",
		"*=<[===(o)======]>==> ",
		"  \\__/^\\__/^\\__/      ",
		"    '  '   '          ",
	],
	"frigate": [
		"       ____/[##]\\____       ",
		"  *==<[====(o)========]>===>",
		"       \\==|==|==|==|=/      ",
		"        \\_/  \\_/  \\_/       ",
	],
	"cruiser": [
		"        _______/[###]\\_______         ",
		"   ___/====[]=====[]=====[]==\\___     ",
		"*=<[=====(o)=================]>=====> ",
		"   \\==[]=====[]=====[]=====[]==/      ",
		"     \\__/ \\__/ \\__/ \\__/ \\__/         ",
		"       ¨    ¨    ¨    ¨    ¨          ",
	],
}
const DENSE := "@#W%"
const SPARSE := ":.-"
const CORRUPT := "░▒▓?"
const PROP := "-\\|/"
const MIRROR := {">": "<", "<": ">", "[": "]", "]": "[", "(": ")", ")": "(", "/": "\\", "\\": "/"}
const FONT_SIZE := 24
const AMBIENT := 0.6
const KEY_LIGHT_DIR := Vector2(-0.6, -0.8)   # weak light from up-left
const KEY_LIGHT := 0.28

@export var max_speed := 560.0       # px/s (18 px = 1 m → ~31 m/s)
@export var boost_mult := 1.75
@export var accel := 1500.0
@export var current_push := 110.0

var velocity := Vector2.ZERO
var aim_dir := Vector2.RIGHT
var aim_point := Vector2.ZERO
var facing := 1.0
var tilt := 0.0
var thrust := 0.0
var hull_integrity := 1.0
# Diver Mk I defence layers (GDD §11): shield → armour → structure.
const MAX_SHIELD := 150.0
const MAX_ARMOR := 200.0
const MAX_STRUCT := 200.0
const SHIELD_REGEN := 11.2      # per s, before fitting; was 14 (M2 playtest 2026-12-05: -20%)
const SHIELD_DELAY := 3.0
const BOOST_CHARGE_COST := 14.0
var shield := MAX_SHIELD
var armor := MAX_ARMOR
var structure := MAX_STRUCT
# Engine Charge & Pressure (GDD §4.3, §10)
var max_charge := 100.0
var charge := 100.0
var charge_regen := 16.0
var hull_rating := 1
var fitting: Fitting
var _since_hit := 99.0
var _hit_flash := 0.0
var _contact_t := 0.0
var _pressure_over := 0
var _pressure_sfx_cd := 0.0
var _squeeze := 1.0      # collision hull scale; shrinks while wedged so you can always escape
var _stuck_t := 0.0
var _pen_here := -1.0   # cached overlap at the current pose (-1 = unknown)
## Collision probes in hull-local space (bow toward +x), matching _draw_backing per hull class.
const HULL_PROBES := [
	Vector2(0, 0), Vector2(86, 0), Vector2(-86, 0),
	Vector2(45, -13), Vector2(45, 13), Vector2(-45, -15), Vector2(-45, 15),
	Vector2(-15, -32), Vector2(-15, 32),
]
const HULL_PROBES_BY_CLASS := {
	"diver": [
		Vector2(0, 0), Vector2(86, 0), Vector2(-86, 0),
		Vector2(45, -13), Vector2(45, 13), Vector2(-45, -15), Vector2(-45, 15),
		Vector2(-15, -32), Vector2(-15, 32),
	],
	"corvette": [
		Vector2(0, 0), Vector2(120, 0), Vector2(-120, 0),
		Vector2(65, -18), Vector2(65, 18), Vector2(-65, -20), Vector2(-65, 20),
		Vector2(-15, -40), Vector2(-15, 40),
	],
	"frigate": [
		Vector2(0, 0), Vector2(152, 0), Vector2(-152, 0),
		Vector2(95, -20), Vector2(95, 20), Vector2(-95, -22), Vector2(-95, 22),
		Vector2(35, -28), Vector2(35, 28), Vector2(-35, -30), Vector2(-35, 30),
		Vector2(-5, -44), Vector2(-5, 44),
	],
	"cruiser": [
		Vector2(0, 0), Vector2(205, 0), Vector2(-205, 0),
		Vector2(140, -28), Vector2(140, 28), Vector2(-140, -28), Vector2(-140, 28),
		Vector2(70, -40), Vector2(70, 40), Vector2(-70, -40), Vector2(-70, 40),
		Vector2(0, -64), Vector2(0, 64),
		Vector2(105, 0), Vector2(-105, 0),
	],
}
var _contact_dir := Vector2.RIGHT
## +1 = original handedness, -1 = mirror image (after crossing the rim).
var chirality := 1.0
# Artifact Dive chamber state (GDD §4.5, §5.5).
var artifact_radius_px := 0.0
var artifact_topology := "sphere"
var artifact_mods: Dictionary = {}

var _font: Font
var _cell := Vector2(11, 19)
var _corrupt := {}
var _corrupt_timer := 0.0
var _prop_phase := 0.0
var _using_stick := false
var _scrape_cooldown := 0.0
var _firewall_cd := 0.0
var _last_bulkhead_used := false
var _recursion_used := false
var _nanoweave_used := false
var _penrose_stacks: Dictionary = {}
var _display_rows: Array[String] = []


func _ready() -> void:
	_font = Palette.mono_font
	var sz := _font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	_cell = Vector2(sz.x, FONT_SIZE * 1.05)
	add_to_group("player_sub")
	refresh_fitting()
	repair_full()
	position = Game.station_pos + Vector2(0, 14.0 * AbyssField.PX_PER_M)   # just below Station
	aim_point = position + Vector2(200, 0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_using_stick = false


func _process(delta: float) -> void:
	var in_descent := _is_descent_active()
	_firewall_cd = maxf(0.0, _firewall_cd - delta)
	if Game.docked:
		reset_run_saves()
	_tick_pressure(delta)
	_tick_charge(delta, in_descent)
	if not in_descent:
		_handle_movement(delta)
	_handle_aim(delta)
	Depth.dive_input = Input.get_axis("ascend", "dive")

	if Input.is_action_just_pressed("debug_hurt"):
		take_damage(80.0, "debug")
	if Input.is_action_just_pressed("debug_repair"):
		reset_run_saves()
		repair_full()
	_since_hit += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_contact_t = maxf(0.0, _contact_t - delta)
	if _since_hit > SHIELD_DELAY:
		var s_regen_mult := fitting.shield_mult * float(fitting.skill_bonuses.get("shield_regen_mult", 1.0)) * fitting.recursion_mult if fitting else 1.0
		var s_regen := SHIELD_REGEN * s_regen_mult
		shield = minf(_effective_max_shield(), shield + s_regen * delta)

	_prop_phase += delta * (4.0 + thrust * 20.0)
	_tick_corruption(delta)
	queue_redraw()


func reset_run_saves() -> void:
	_last_bulkhead_used = false
	_nanoweave_used = false
	_recursion_used = false
	_penrose_stacks.clear()


func lethal_save_status() -> Dictionary:
	return {
		"firewall_ready": fitting != null and fitting.has_neural_firewall and _firewall_cd <= 0.0,
		"firewall_cd": _firewall_cd,
		"last_bulkhead_ready": fitting != null and bool(fitting.skill_bonuses.get("last_bulkhead", false)) and not _last_bulkhead_used,
		"recursion_ready": fitting != null and fitting.has_recursion_engine and not _recursion_used,
		"nanoweave_ready": fitting != null and bool(fitting.skill_bonuses.get("nanoweave_resurrection", false)) and not _nanoweave_used,
	}


func _is_descent_active() -> bool:
	return bool(Game.get("descent_active"))


## Re-read Game.hull_id, Game.fitted_items, Game.fitted_modules, pilot_attrs,
## and optional skill_ranks/module_mastery/ng_cycle into active ship stats.
func refresh_fitting() -> void:
	var raw_hull: Variant = Game.get("hull_id")
	var h_id: String = str(raw_hull) if raw_hull != null and str(raw_hull) != "" else "diver_mk1"
	var raw_items: Variant = Game.get("fitted_items")
	var raw_mods: Variant = Game.get("fitted_modules")
	var raw_attrs: Variant = Game.get("pilot_attrs")
	var raw_skills: Variant = Game.get("skill_ranks")
	var raw_mastery: Variant = Game.get("module_mastery")
	var raw_cycle: Variant = Game.get("ng_cycle")
	var attrs: Dictionary = raw_attrs if raw_attrs is Dictionary else {}
	var skills: Dictionary = raw_skills if raw_skills is Dictionary else {}
	var mastery: Dictionary = raw_mastery if raw_mastery is Dictionary else {}
	var ng_c: int = int(raw_cycle) if raw_cycle != null else 0
	var m_ids: Array = raw_mods if raw_mods is Array else []
	if raw_items is Array and not (raw_items as Array).is_empty() and (raw_items as Array).size() == m_ids.size():
		apply_fitting_items(h_id, raw_items as Array, attrs, skills, mastery, ng_c)
	else:
		apply_fitting(h_id, m_ids, attrs, skills, mastery, ng_c)


## Apply a HullDef + module id array + pilot attributes/skills to charge, rating, and defence caps.
func apply_fitting(
	hull_id: String,
	module_ids: Array,
	p_attrs: Dictionary = {},
	p_skill_ranks: Dictionary = {},
	p_module_mastery: Dictionary = {},
	p_ng_cycle: int = 0
) -> void:
	fitting = Fitting.from_ids(hull_id, module_ids, p_attrs, p_skill_ranks, p_module_mastery, p_ng_cycle)
	_sync_fitting_stats()


## Apply a HullDef + rich item Dictionaries + pilot attributes/skills (crafted sockets, Lemmas, affixes).
func apply_fitting_items(
	hull_id: String,
	items: Array,
	p_attrs: Dictionary = {},
	p_skill_ranks: Dictionary = {},
	p_module_mastery: Dictionary = {},
	p_ng_cycle: int = 0
) -> void:
	fitting = Fitting.from_items(hull_id, items, p_attrs, p_skill_ranks, p_module_mastery, p_ng_cycle)
	_sync_fitting_stats()


func _sync_fitting_stats() -> void:
	var rec := fitting.recursion_mult if fitting else 1.0
	max_charge = (fitting.hull.max_charge * fitting.charge_mult + fitting.pilot_charge_flat) * rec
	charge_regen = fitting.hull.charge_regen * fitting.charge_mult * rec
	var sk_press := int(fitting.skill_bonuses.get("pressure_headroom", 0)) if fitting else 0
	hull_rating = fitting.hull.rating + fitting.pressure_bonus + sk_press
	if fitting.hull.max_speed > 0.0:
		max_speed = fitting.hull.max_speed
	charge = minf(charge, max_charge)
	shield = minf(shield, _effective_max_shield())
	armor = minf(armor, _effective_max_armor())
	structure = minf(structure, _effective_max_struct())
	_rebuild_display_rows()


func _effective_max_shield() -> float:
	var base := fitting.hull.max_shield if fitting and fitting.hull else MAX_SHIELD
	if fitting:
		return (base * fitting.shield_mult + fitting.shield_flat) * fitting.recursion_mult
	return base


func _effective_max_armor() -> float:
	var base := fitting.hull.max_armor if fitting and fitting.hull else MAX_ARMOR
	if fitting:
		return (base * fitting.armor_mult + fitting.armor_flat + fitting.pilot_armor_bonus) * fitting.recursion_mult
	return base


func _effective_max_struct() -> float:
	var base := fitting.hull.max_struct if fitting and fitting.hull else MAX_STRUCT
	if fitting:
		return (base * fitting.struct_mult + fitting.struct_flat + fitting.pilot_struct_bonus) * fitting.recursion_mult
	return base


func _effective_max_speed() -> float:
	var base := fitting.hull.max_speed if fitting and fitting.hull and fitting.hull.max_speed > 0.0 else max_speed
	var mult := fitting.speed_mult if fitting else 1.0
	var pilot_spd := fitting.pilot_speed_mult if fitting else 1.0
	var rec := fitting.recursion_mult if fitting else 1.0
	var abyssal_keel := fitting != null and bool(fitting.skill_bonuses.get("abyssal_keel", false))
	var pressure_pen := 0.9 if (_pressure_over >= 1 and not (_pressure_over == 1 and abyssal_keel)) else 1.0
	var veil_mult := 1.0
	if fitting and bool(fitting.skill_bonuses.get("supercavitation_veil", false)) and shield >= _effective_max_shield() - 1e-3:
		veil_mult = 1.20
	return base * mult * pilot_spd * rec * pressure_pen * veil_mult


func _effective_agility() -> float:
	if fitting and fitting.hull:
		return maxf(0.15, fitting.hull.agility * fitting.agility_mult)
	return 1.0


## Roll weapon critical strike multiplier from PilotStats Sync + Gunnery/Set crit chance.
func roll_crit_mult() -> float:
	var ch := (fitting.pilot_crit_chance + fitting.crit_chance_bonus) if fitting else 0.05
	return PilotStats.CRIT_MULTIPLIER if randf() < clampf(ch, 0.0, 0.95) else 1.0


## Current Engine Charge fraction in [0, 1].
func charge_ratio() -> float:
	return clampf(charge / max_charge, 0.0, 1.0) if max_charge > 0.0 else 0.0


## Spend `amt` Engine Charge if available; returns true when deducted.
func consume_charge(amt: float) -> bool:
	if amt <= 0.0:
		return true
	if charge + 1e-5 < amt:
		return false
	charge = maxf(0.0, charge - amt)
	charge_changed.emit(charge, max_charge)
	return true


## Visibility multiplier from active Artifact Dive modifiers (1.0 outside Artifacts).
func effective_visibility_mult() -> float:
	if not Game.in_artifact() or artifact_mods.is_empty():
		return 1.0
	return float(artifact_mods.get("vis_mult", 1.0))


## Desperation Curve (GDD §10.3): 1.0 at >=50% charge, scaling smoothly to 1.85+ at 0%.
func desperation_mult() -> float:
	var r := charge_ratio()
	var full_desp := fitting != null and bool(fitting.theorem_flags.get("desperation_at_full", false))
	var t := 0.0
	if full_desp:
		t = clampf(r, 0.0, 1.0)
	else:
		if r >= 0.5:
			return 1.0
		t = clampf((0.5 - r) / 0.5, 0.0, 1.0)
	var desp_scale := float(artifact_mods.get("desp_mult", 1.0)) if Game.in_artifact() and not artifact_mods.is_empty() else 1.0
	var max_bonus := 0.85 + (fitting.desperation_max_bonus if fitting else 0.0)
	var exp_val := fitting.desperation_exponent if fitting else 1.5
	return 1.0 + max_bonus * pow(t, exp_val) * desp_scale


func _tick_charge(delta: float, in_descent: bool) -> void:
	if Game.docked:
		charge = max_charge
		return
	var in_art := Game.in_artifact() and not artifact_mods.is_empty()
	var regen_mult := float(artifact_mods.get("charge_regen_mult", 1.0)) if in_art else 1.0
	var boosting := not in_descent and Input.is_action_pressed("boost") and charge > 0.0
	if boosting:
		charge = maxf(0.0, charge - BOOST_CHARGE_COST * delta)
	elif not Input.is_action_pressed("boost") or in_descent:
		charge = minf(max_charge, charge + charge_regen * regen_mult * delta)
	if in_art and bool(artifact_mods.get("voidic_storm", false)):
		charge = maxf(0.0, charge - 1.5 * delta)
	charge_changed.emit(charge, max_charge)


func _tick_pressure(delta: float) -> void:
	_pressure_over = maxi(0, Depth.current_tier - hull_rating)
	var abyssal_keel := fitting != null and bool(fitting.skill_bonuses.get("abyssal_keel", false))
	if abyssal_keel and _pressure_over == 1:
		_pressure_over = 0
	if Game.docked or structure <= 0.0:
		return
	var max_s := _effective_max_struct()
	var dmg := 0.0
	if _pressure_over >= 2:
		var rate := 0.015 if _pressure_over == 2 else 0.05
		dmg += max_s * rate * delta
	if Game.in_artifact() and not artifact_mods.is_empty():
		var p_tick := float(artifact_mods.get("pressure_tick_per_s", 0.0))
		if p_tick > 0.0:
			dmg += p_tick * 0.005 * max_s * delta
		if bool(artifact_mods.get("temporal_fray_overtime", false)):
			dmg += 0.005 * max_s * delta
	if dmg <= 0.0:
		return
	Game.note_damage(dmg, "pressure")
	var rem := dmg
	if fitting and bool(fitting.skill_bonuses.get("armor_absorbs_pressure", false)) and armor > 0.0:
		var a_abs := minf(armor, rem)
		armor -= a_abs
		rem -= a_abs
	structure = maxf(0.0, structure - rem)
	_pressure_sfx_cd = maxf(0.0, _pressure_sfx_cd - delta)
	if _pressure_sfx_cd <= 0.0:
		_pressure_sfx_cd = 1.2
		_hit_flash = maxf(_hit_flash, 0.08)
		Audio.play_sfx("hull_hit", 0.08, -6.0)
	_resolve_lethal_saves("pressure")
	set_integrity(structure / max_s)
	if structure <= 0.0:
		died.emit()


func take_damage(amount: float, source: String) -> void:
	if Game.docked or structure <= 0.0:
		return
	var eff_amt := amount
	if fitting:
		if source == "mindvirus" or "mindvirus" in source:
			eff_amt *= fitting.mindvirus_dmg_mult
		if bool(fitting.skill_bonuses.get("shoal_mind", false)) and fitting.has_drones:
			eff_amt *= 0.85
		if bool(fitting.skill_bonuses.get("penrose_plating", false)):
			var stacks := int(_penrose_stacks.get(source, 0))
			eff_amt *= (1.0 - 0.03 * float(stacks))
			_penrose_stacks[source] = mini(10, stacks + 1)
	Game.note_damage(eff_amt, source)
	_since_hit = 0.0
	_hit_flash = 0.12
	var had_shield := shield > 0.0
	var had_armor := armor > 0.0
	var rest := eff_amt
	var s_used := minf(shield, rest)
	shield -= s_used
	rest -= s_used
	var a_used := minf(armor, rest)
	armor -= a_used
	rest -= a_used
	if had_armor and armor <= 0.0 and not _nanoweave_used and fitting and bool(fitting.skill_bonuses.get("nanoweave_resurrection", false)):
		_nanoweave_used = true
		var refill := _effective_max_armor() * 0.50
		var absorb := minf(rest, refill)
		armor = refill - absorb
		rest -= absorb
	structure = maxf(0.0, structure - rest)
	var saved := _resolve_lethal_saves(source)
	if not saved and structure > 0.0:
		if had_shield and shield <= 0.0:
			Audio.play_sfx("shield_break", 0.03, 0.0)
		elif a_used > 0.0 or rest > 0.0 or source == "reef":
			Audio.play_sfx("hull_hit", 0.06, -1.0)
		elif s_used > 0.0:
			Audio.play_sfx("hull_hit", 0.06, -7.0)
	set_integrity(structure / _effective_max_struct())
	if structure <= 0.0:
		died.emit()


## Apply Neural Firewall (Mindvirus), Last Bulkhead (dock cycle), and Recursion Engine (full revive).
func _resolve_lethal_saves(source: String) -> bool:
	if structure > 0.0 or not fitting:
		return false
	if fitting.has_neural_firewall and _firewall_cd <= 0.0 and (source == "mindvirus" or "mindvirus" in source):
		structure = 1.0
		_firewall_cd = 300.0 * fitting.firewall_cd_mult
		_hit_flash = 0.25
		Audio.play_sfx("shield_break", 0.05, 0.0)
		lethal_saved.emit("neural_firewall")
		return true
	if bool(fitting.skill_bonuses.get("last_bulkhead", false)) and not _last_bulkhead_used:
		_last_bulkhead_used = true
		structure = 1.0
		_hit_flash = 0.25
		Audio.play_sfx("hull_hit", 0.05, 0.0)
		lethal_saved.emit("last_bulkhead")
		return true
	if fitting.has_recursion_engine and not _recursion_used:
		_recursion_used = true
		shield = _effective_max_shield()
		armor = _effective_max_armor()
		structure = _effective_max_struct()
		charge = max_charge
		_firewall_cd = 0.0
		_scrape_cooldown = 0.0
		_pressure_sfx_cd = 0.0
		_hit_flash = 0.35
		Audio.play_sfx("rim_flip", 0.04, 0.0)
		lethal_saved.emit("recursion_engine")
		return true
	return false


func repair_full() -> void:
	shield = _effective_max_shield()
	armor = _effective_max_armor()
	structure = _effective_max_struct()
	charge = max_charge
	set_integrity(1.0)


func respawn_at(pos: Vector2) -> void:
	position = pos
	velocity = Vector2.ZERO
	_pen_here = -1.0
	_firewall_cd = 0.0
	reset_run_saves()
	repair_full()


func set_integrity(v: float) -> void:
	hull_integrity = clampf(v, 0.0, 1.0)
	if hull_integrity >= 1.0:
		_corrupt.clear()
	hull_changed.emit(hull_integrity)


func _active_hull_class() -> String:
	if fitting and fitting.hull and HULL_SILHOUETTES.has(fitting.hull.hull_class):
		return fitting.hull.hull_class
	return "diver"


func _active_hull_rows() -> Array:
	if not _display_rows.is_empty():
		return _display_rows
	return HULL_SILHOUETTES.get(_active_hull_class(), HULL) as Array


func _active_hull_probes() -> Array:
	return HULL_PROBES_BY_CLASS.get(_active_hull_class(), HULL_PROBES) as Array


func _is_aleph_skin() -> bool:
	var a: Variant = Game.get("aleph_skin")
	var b: Variant = Game.get("aleph_cleared")
	return (a is bool and bool(a)) or (b is bool and bool(b))


func _is_outlaw_skin() -> bool:
	var hs: Variant = Game.get("hull_skin")
	if hs != null and str(hs) == "outlaw":
		return true
	var al: Variant = Game.get("alignment")
	return al != null and int(al) >= 61


func _is_explorer_skin() -> bool:
	var hs: Variant = Game.get("hull_skin")
	if hs != null and str(hs) == "explorer":
		return true
	var al: Variant = Game.get("alignment")
	return al != null and int(al) <= -61


func _weapon_hardpoint_glyph(m: ModuleDef) -> String:
	if not m or m.slot != "high":
		return ""
	if m.mod_type in ["torpedo", "kinetic", "ordnance", "harpoon"] or m.id in ["dart_torpedo", "lattice_torpedo", "railspike_driver", "depth_charge", "harpoon_gun"]:
		return "[>]"
	if m.mod_type == "energy_weapon" or m.id in ["pulse_laser", "plasma_lance", "julia_projector"]:
		return "[~]"
	if m.mod_type in ["arc_weapon", "resonance_weapon", "entropic_weapon"] or m.id in ["sonic_emitter", "arc_tether", "resonance_cannon", "entropy_ray", "recursion_cannon"]:
		return "[*]"
	return ""


func _rebuild_display_rows() -> void:
	var base_rows: Array = HULL_SILHOUETTES.get(_active_hull_class(), HULL) as Array
	_display_rows.clear()
	for r in base_rows:
		_display_rows.append(str(r))
	if not fitting:
		return
	var glyphs: Array[String] = []
	for m in fitting.modules:
		var g := _weapon_hardpoint_glyph(m)
		if g != "":
			glyphs.append(g)
	if glyphs.is_empty():
		return
	var gi := 0
	# First fill explicit []= / =[] hardpoint bays (Cruiser dorsal/ventral ribs).
	for r_idx in _display_rows.size():
		while gi < glyphs.size():
			var row: String = _display_rows[r_idx]
			var pos := row.find("[]=")
			if pos >= 0:
				_display_rows[r_idx] = row.substr(0, pos) + glyphs[gi] + row.substr(pos + 3)
				gi += 1
				continue
			pos = row.find("=[]")
			if pos >= 0:
				_display_rows[r_idx] = row.substr(0, pos) + glyphs[gi] + row.substr(pos + 3)
				gi += 1
				continue
			break
	# Then mount remaining weapons onto hull body / wing segments (keeping exact width).
	for token in ["==|"]:
		for r_idx in _display_rows.size():
			while gi < glyphs.size():
				var row: String = _display_rows[r_idx]
				var pos := row.find(token)
				if pos >= 0:
					_display_rows[r_idx] = row.substr(0, pos) + glyphs[gi] + row.substr(pos + 3)
					gi += 1
					continue
				break
	for r_idx in _display_rows.size():
		while gi < glyphs.size():
			var row: String = _display_rows[r_idx]
			var pos := row.find("====")
			if pos >= 0:
				_display_rows[r_idx] = row.substr(0, pos) + glyphs[gi] + "=" + row.substr(pos + 4)
				gi += 1
				continue
			pos = row.find("===")
			if pos >= 0:
				_display_rows[r_idx] = row.substr(0, pos) + glyphs[gi] + row.substr(pos + 3)
				gi += 1
				continue
			break


## World-space point behind the propeller (for bubbles).
func exhaust_point() -> Vector2:
	var rows := _active_hull_rows()
	var back := Vector2(-facing * (str(rows[0]).length() * 0.5 + 0.5) * _cell.x, 0)
	return position + back.rotated(tilt * facing)


func _handle_movement(delta: float) -> void:
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var eff_speed := _effective_max_speed()
	var can_boost := Input.is_action_pressed("boost") and charge > 0.0
	var top := eff_speed * (boost_mult if can_boost else 1.0)
	var target := move * top
	var ag_factor := 0.6 + 0.4 * _effective_agility()
	var rate := (accel if move != Vector2.ZERO else accel * 0.35) * ag_factor   # glide when idle
	velocity = velocity.move_toward(target, rate * delta)
	thrust = clampf(velocity.length() / maxf(1.0, eff_speed), 0.0, 2.0)

	var current := Depth.flow_at(position) * current_push
	_scrape_cooldown -= delta

	# Reef collision. Rule: a step may never increase how deep the hull sits
	# in the reef. Free moves are taken whole; blocked moves slide along the
	# wall; anything that reduces overlap is always allowed, so the sub can't
	# get wedged. (Rotation obeys the same rule in _handle_aim.)
	var step := (velocity + current) * delta
	var start_pos := position
	_pen_here = -1.0   # reef breathes over time: always measure fresh
	var pen0 := _pen_at_pose()
	if step.length_squared() > 1e-4:
		var p_full := _penetration(position + step, facing, tilt)
		if p_full <= pen0 + 1e-5:
			position += step
			_pen_here = p_full
		else:
			var n := _pen_normal(position + step * 0.5)
			if n != Vector2.ZERO:
				var slide := step - n * step.dot(n)
				if slide.length_squared() > 0.01:
					var p_slide := _penetration(position + slide, facing, tilt)
					if p_slide <= pen0 + 1e-5:
						position += slide
						_pen_here = p_slide
			_touch(n)

	# Escape assist: pushing but barely moving -> shrink the collision hull
	# toward its centre; regrow when free (only as far as it stays clear).
	var wants := Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.3
	var progress := position.distance_to(start_pos)
	if wants and progress < max_speed * delta * 0.15:
		_stuck_t += delta
	else:
		_stuck_t = maxf(0.0, _stuck_t - delta * 2.0)
	if _stuck_t > 0.4:
		_squeeze = move_toward(_squeeze, 0.35, delta * 1.5)
		_pen_here = -1.0
	elif _squeeze < 1.0:
		var grown := move_toward(_squeeze, 1.0, delta * 0.8)
		var keep := _squeeze
		_squeeze = grown
		if _penetration(position, facing, tilt) > 1e-5:
			_squeeze = keep
		_pen_here = -1.0

	# Already inside (the reef breathes with the current and the Tide):
	# ease out along the overlap gradient.
	if _pen_here > 0.0:
		var n := _pen_normal(position)
		if n != Vector2.ZERO:
			position -= n * minf(_pen_here * 9000.0 + 40.0, 600.0) * delta
			_touch(n)
		_pen_here = -1.0

	# Artifact Dive chamber wrap (GDD §4.5) or Abyss Disc projective wrap.
	if Game.in_artifact() and artifact_radius_px > 0.0:
		var wrapped: Dictionary = ArtifactLayoutScript.wrap_topology(position, artifact_radius_px, artifact_topology, velocity)
		position = wrapped.get("pos", position)
		velocity = wrapped.get("vel", velocity)
		if bool(wrapped.get("chirality_flip", false)):
			chirality = -chirality
			rim_crossed.emit(chirality)
			Audio.play_sfx("rim_flip", 0.03, 0.0)
	elif position.length() > AbyssField.MAP_RADIUS_PX:
		var at_rim := position
		position = AbyssField.wrap_disc(position, AbyssField.MAP_RADIUS_PX)
		velocity = AbyssField.mirror_velocity(velocity, at_rim)
		chirality = -chirality
		rim_crossed.emit(chirality)


func _pen_at_pose() -> float:
	if _pen_here < 0.0:
		_pen_here = _penetration(position, facing, tilt)
	return _pen_here


## Total reef overlap of the hull probes at a given pose (0 = clear).
func _penetration(pos: Vector2, fac: float, tl: float) -> float:
	var thr := Depth.reef_threshold
	var rot := tl * fac
	var total := 0.0
	for lp in _active_hull_probes():
		var wp := pos + Vector2(lp.x * signf(fac), lp.y * chirality).rotated(rot) * _squeeze
		total += maxf(0.0, Depth.density_at(wp) - thr)
	return total


## Unit direction in which overlap increases fastest (points INTO the reef).
func _pen_normal(pos: Vector2) -> Vector2:
	var e := 8.0
	var g := Vector2(_penetration(pos + Vector2(e, 0), facing, tilt) - _penetration(pos - Vector2(e, 0), facing, tilt),
			_penetration(pos + Vector2(0, e), facing, tilt) - _penetration(pos - Vector2(0, e), facing, tilt))
	return g.normalized() if g.length_squared() > 1e-12 else Vector2.ZERO


## Reef contact: kill velocity into the wall, scrape damage on hard hits, flare.
func _touch(n: Vector2) -> void:
	if n == Vector2.ZERO:
		return
	_contact_t = 0.25
	_contact_dir = n
	var into := velocity.dot(n)
	if into > 0.0:
		if into > 260.0 and _scrape_cooldown <= 0.0:
			take_damage(10.0, "reef")
			_scrape_cooldown = 0.5
		velocity -= n * into * 1.15   # stop, with a slight bounce


func _handle_aim(delta: float) -> void:
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick.length() > 0.3:
		_using_stick = true
		aim_dir = stick.normalized()
		aim_point = position + aim_dir * 240.0
	elif not _using_stick:
		aim_point = get_global_mouse_position()
		var to := aim_point - position
		if to.length() > 4.0:
			aim_dir = to.normalized()
	# Turning obeys the collision rule too: never swing the hull deeper into reef.
	var new_facing := facing
	if absf(aim_dir.x) > 0.15:
		new_facing = signf(aim_dir.x)
	var target_tilt := atan2(aim_dir.y, absf(aim_dir.x))   # full rotation: -PI/2 (up) .. PI/2 (down)
	var new_tilt := lerpf(tilt, target_tilt, 1.0 - exp(-10.0 * _effective_agility() * delta))
	if _is_descent_active():
		facing = new_facing
		tilt = new_tilt
	elif new_facing == facing and absf(new_tilt - tilt) < 0.0005:
		tilt = new_tilt   # settled: no turn worth testing
	else:
		var pen_now := _pen_at_pose()
		var p_new := _penetration(position, new_facing, new_tilt)
		if p_new <= pen_now + 1e-5:
			facing = new_facing
			tilt = new_tilt
			_pen_here = p_new
		elif new_facing == facing:
			# Partial turn toward the target if the full one is blocked.
			var half := lerpf(tilt, new_tilt, 0.5)
			var p_half := _penetration(position, facing, half)
			if p_half <= pen_now + 1e-5:
				tilt = half
				_pen_here = p_half


func _tick_corruption(delta: float) -> void:
	if hull_integrity >= 1.0:
		return
	_corrupt_timer -= delta
	if _corrupt_timer > 0.0:
		return
	_corrupt_timer = 0.08
	var chance := (1.0 - hull_integrity) * 0.55
	var rows := _active_hull_rows()
	for r in rows.size():
		var row: String = str(rows[r])
		for c in row.length():
			if row[c] == " ":
				continue
			var key := Vector2i(c, r)
			if randf() < chance:
				_corrupt[key] = CORRUPT[randi() % CORRUPT.length()]
			elif randf() < 0.5:
				_corrupt.erase(key)


func _light_at(n_world: Vector2) -> float:
	var l := AMBIENT + KEY_LIGHT * n_world.dot(KEY_LIGHT_DIR.normalized())
	for src in get_tree().get_nodes_in_group("abyss_light"):
		var lp: Vector2 = src.call("light_position")
		var radius: float = src.call("light_radius")
		var energy: float = src.call("light_energy")
		var to := lp - position
		var dist := to.length()
		if dist < radius and dist > 0.001:
			var att := 1.0 - dist / radius
			l += energy * att * att * maxf(0.0, n_world.dot(to / dist)) * 1.6
			l += energy * att * 0.15
	return l


func _draw() -> void:
	# Aim reticle (unrotated).
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var rp := to_local(aim_point)
	draw_string(_font, rp + Vector2(-_cell.x * 0.5, FONT_SIZE * 0.35), "+",
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE + 4, Palette.AMBER)
	for k in 4:
		var o := Vector2.RIGHT.rotated(k * PI * 0.5 + Depth.time * 1.5) * 14.0
		draw_string(_font, rp + o + Vector2(-3, 4), ".", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
				Color(Palette.AMBER, 0.7))

	# Reef contact flare (world-aligned): amber arc + sparks on the side touching reef.
	if _contact_t > 0.0:
		var a0 := _contact_dir.angle()
		var k := _contact_t / 0.25
		draw_arc(Vector2.ZERO, 58.0, a0 - 0.7, a0 + 0.7, 16, Color(Palette.AMBER, 0.85 * k), 3.0, true)
		for j in 3:
			var sp := _contact_dir.rotated((j - 1) * 0.45) * (64.0 + (1.0 - k) * 26.0)
			draw_string(_font, sp + Vector2(-5, 6), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.AMBER, k))

	# Hull.
	var rot := tilt * facing
	draw_set_transform(Vector2.ZERO, rot, Vector2(1.0, chirality))
	var rows := _active_hull_rows()
	var w: int = str(rows[0]).length()
	var h: int = rows.size()
	_draw_backing(w, h)
	var prop_ch := PROP[int(_prop_phase) % PROP.length()]
	var is_aleph := _is_aleph_skin()
	var is_outlaw := _is_outlaw_skin()
	var is_explorer := _is_explorer_skin()
	for r in h:
		var row: String = str(rows[r])
		for c in w:
			var src_c := c if facing > 0.0 else w - 1 - c
			var ch := row[src_c]
			if ch == " ":
				continue
			if facing < 0.0 and MIRROR.has(ch):
				ch = MIRROR[ch]
			var in_hardpoint := (src_c > 0 and src_c + 1 < row.length() and row[src_c - 1] == "[" and row[src_c + 1] == "]")
			var local := Vector2((c - (w - 1) * 0.5) * _cell.x, (r - (h - 1) * 0.5) * _cell.y)
			var col: Color
			var key := Vector2i(src_c, r)
			if is_aleph:
				ch = "ℵ"
				col = Palette.AMBER if row[src_c] == "o" else Palette.VIOLET.lerp(Palette.FOAM, 0.55)
			elif ch == "o":
				col = Palette.AMBER
			elif ch == "*" and src_c <= 2:
				ch = prop_ch
				col = Palette.FOAM.lerp(Palette.AMBER, 0.3)
			elif _corrupt.has(key):
				ch = _corrupt[key]
				col = Palette.AMBER if randf() < 0.7 else Palette.FOAM
			else:
				var n_local := Vector2(local.x / (w * 0.5 * _cell.x), local.y / (h * 0.5 * _cell.y) * 1.6)
				var n_world := n_local.normalized().rotated(rot)
				var l := _light_at(n_world)
				var hsh := (src_c * 7 + r * 13) % 4
				if is_outlaw and in_hardpoint:
					ch = "☠"
					col = Palette.AMBER
				else:
					if not in_hardpoint:
						if l > 0.82:
							ch = DENSE[hsh % DENSE.length()]
						elif l < 0.36:
							ch = SPARSE[hsh % SPARSE.length()]
					if is_outlaw:
						col = Palette.TEAL.darkened(0.25).lerp(Palette.VIOLET, 0.35 + clampf(1.0 - l, 0.0, 0.4))
					elif is_explorer:
						col = Palette.FOAM.lerp(Palette.TEAL, clampf(0.45 - l * 0.35, 0.0, 0.45))
					else:
						col = Palette.TEAL.darkened(0.35).lerp(Palette.FOAM, clampf((l - 0.35) / 0.7, 0.0, 1.0))
				if _pressure_over >= 3 and randf() < 0.22:
					ch = CORRUPT[randi() % CORRUPT.length()]
					col = Palette.AMBER if randf() < 0.6 else Palette.VIOLET
				elif _pressure_over >= 1 and randf() < (0.08 if _pressure_over == 1 else 0.14):
					col = col.lerp(Palette.AMBER, 0.45)
					col.a *= 0.65
			draw_string(_font, local + Vector2(-_cell.x * 0.5, FONT_SIZE * 0.35), ch,
					HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)


## Vector shading behind the glyphs: a filled hull silhouette (body under the
## middle row, sail under the top row, keel under the bottom row) with a soft
## halo, so the ASCII sub reads solidly against the reef. Built from the glyph
## grid so it always covers the characters.
func _draw_backing(w: int, h: int) -> void:
	var cx := func(c: float) -> float: return (c - (w - 1) * 0.5) * _cell.x * signf(facing)
	var ry := func(r: float) -> float: return (r - (h - 1) * 0.5) * _cell.y
	var stern: float = cx.call(-0.6)
	var bow: float = cx.call(float(w) - 0.6)
	var body_h := _cell.y * (0.78 if h <= 3 else (0.95 if h <= 4 else 1.25))
	# Body: blunt rounded stern, long taper to a pointed bow.
	var body := PackedVector2Array()
	var n := 24
	for i in n + 1:            # top edge, stern -> bow
		var u := float(i) / n
		var x := lerpf(stern, bow, u)
		var taper := 1.0 - pow(maxf(0.0, (u - 0.55) / 0.45), 1.6)
		var round_s := sqrt(clampf(u / 0.08, 0.0, 1.0))
		body.append(Vector2(x, -body_h * taper * round_s))
	for i in range(n, -1, -1):  # bottom edge, bow -> stern
		var u := float(i) / n
		var x := lerpf(stern, bow, u)
		var taper := 1.0 - pow(maxf(0.0, (u - 0.55) / 0.45), 1.6)
		var round_s := sqrt(clampf(u / 0.08, 0.0, 1.0))
		body.append(Vector2(x, body_h * taper * round_s))
	var top: float = ry.call(0.0)
	var bot: float = ry.call(float(h - 1))
	var fw := float(w)
	var sail := PackedVector2Array([
		Vector2(cx.call(fw * 0.225), -body_h * 0.6),
		Vector2(cx.call(fw * 0.275), top - _cell.y * 0.62),
		Vector2(cx.call(fw * 0.6125), top - _cell.y * 0.62),
		Vector2(cx.call(fw * 0.70), -body_h * 0.6),
	])
	var keel := PackedVector2Array([
		Vector2(cx.call(fw * 0.2125), body_h * 0.6),
		Vector2(cx.call(fw * 0.2875), bot + _cell.y * 0.55),
		Vector2(cx.call(fw * 0.60), bot + _cell.y * 0.55),
		Vector2(cx.call(fw * 0.675), body_h * 0.6),
	])
	var lit := 1.0 + _hit_flash * 5.0
	# Halo: enlarged soft fills behind everything.
	for g in 3:
		var sc := 1.0 + 0.16 * (3 - g)
		var a := 0.06 * (g + 1) * lit
		for poly in [body, sail, keel]:
			var big := PackedVector2Array()
			for p in poly:
				big.append(Vector2(p.x * (1.0 + (sc - 1.0) * 0.35), p.y * sc))
			draw_colored_polygon(big, Color(Palette.TEAL.lerp(Palette.NAVY, 0.55), a))
	var fill := Color(Palette.NAVY.lerp(Palette.VIOLET_DEEP, 0.45), 0.93)
	draw_colored_polygon(sail, fill)
	draw_colored_polygon(keel, fill)
	draw_colored_polygon(body, fill)
	# Shading: lighter dorsal band (key light from above), darker belly.
	var dorsal := PackedVector2Array()
	for i in n + 1:
		dorsal.append(body[i])
	for i in range(n, -1, -1):
		dorsal.append(Vector2(body[i].x, body[i].y * 0.35))
	draw_colored_polygon(dorsal, Color(Palette.VIOLET, 0.45))
	var edge := Palette.AMBER if _hit_flash > 0.0 else Palette.TEAL
	var ol := body.duplicate()
	ol.append(body[0])
	draw_polyline(ol, Color(edge, 0.8), 1.8, true)
	draw_polyline(sail, Color(edge, 0.65), 1.5, true)
	draw_polyline(keel, Color(edge, 0.5), 1.3, true)
	# Shield bubble when charged.
	if shield > 1.0:
		var sr := Color(Palette.TEAL, 0.10 + 0.12 * shield / maxf(1.0, _effective_max_shield()) + _hit_flash)
		draw_arc(Vector2.ZERO, absf(bow - stern) * 0.62, 0.0, TAU, 48, sr, 1.2, true)
