class_name PilotStats
extends RefCounted
## Pilot Level, XP curve, 4 core attributes, and derived character sheet math (GDD §14.8).

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const POINTS_PER_LEVEL := 5
const BASE_CRIT_CHANCE := 0.05
const CRIT_MULTIPLIER := 1.75
const HULL_STRUCT_PER_PT := 3.0
const HULL_ARMOR_PER_PT := 2.0
const DRIVE_KIN_EXP_PER_PT := 0.01
const DRIVE_PG_PER_PT := 0.2
const SYNC_TRACK_PER_PT := 0.01
const SYNC_SPEED_PER_PT := 0.004
const SYNC_CRIT_PER_PT := 0.002
const SYNC_LOCK_BAND_PER_PT := 0.001
const COG_CHARGE_PER_PT := 2.0
const COG_LOGIC_PER_PT := 0.5
const COG_ELEM_RES_PER_PT := 0.01

const ATTR_IDS := ["hull", "drive", "sync", "cognition"]

const ATTR_SPECS := {
	"hull": {
		"name": "HULL",
		"role": "Vitality",
		"desc": "+3 Structure, +2 Armour per point",
	},
	"drive": {
		"name": "DRIVE",
		"role": "Strength",
		"desc": "+1% Kinetic & Explosive Dmg, +0.2 MW Power Grid per point",
	},
	"sync": {
		"name": "SYNC",
		"role": "Dexterity",
		"desc": "+1% Tracking, +0.4% Speed, +0.2% Crit, +0.1% Phase-Lock Band per point",
	},
	"cognition": {
		"name": "COGNITION",
		"role": "Energy",
		"desc": "+2 Engine Charge, +0.5 Logic, +1% Thermal/Ionic/Resonance Dmg per point",
	},
}


## XP needed to advance from `level` to `level + 1`: 120 * L^2.4 (GDD §14.8).
static func xp_for_next_level(level: int) -> int:
	var l := maxi(1, level)
	return maxi(120, roundi(120.0 * pow(float(l), 2.4)))


## Pilot level cap: 50 + 25*(c + 1) = 75 in Cycle 0, +25 per NG+ cycle (GDD §14.8).
static func max_level(ng_cycle: int = 0) -> int:
	return 50 + 25 * (maxi(0, ng_cycle) + 1)


## Neural Recalibration (respec) cost at a Benthic Station.
static func respec_cost(level: int) -> int:
	return maxi(150, maxi(1, level) * 60)


## Return a sanitized integer attribute Dictionary covering all 4 pilot stats.
static func sanitize_attrs(raw: Variant) -> Dictionary:
	var out := {"hull": 0, "drive": 0, "sync": 0, "cognition": 0}
	if raw is Dictionary:
		var d := raw as Dictionary
		for k in ATTR_IDS:
			out[k] = maxi(0, int(d.get(k, 0)))
	return out


## Total attribute points currently allocated.
static func total_spent(attrs: Dictionary) -> int:
	var clean := sanitize_attrs(attrs)
	var sum := 0
	for k in ATTR_IDS:
		sum += int(clean[k])
	return sum


## Compute flat & multiplicative pilot bonuses from the 4 core attributes.
static func compute_bonuses(attrs: Dictionary) -> Dictionary:
	var clean := sanitize_attrs(attrs)
	var h := int(clean["hull"])
	var d := int(clean["drive"])
	var sy := int(clean["sync"])
	var c := int(clean["cognition"])
	return {
		"hull": h,
		"drive": d,
		"sync": sy,
		"cognition": c,
		"struct_bonus": float(h) * HULL_STRUCT_PER_PT,
		"armor_bonus": float(h) * HULL_ARMOR_PER_PT,
		"kin_dmg_mult": 1.0 + float(d) * DRIVE_KIN_EXP_PER_PT,
		"pg_bonus": float(d) * DRIVE_PG_PER_PT,
		"tracking_bonus": float(sy) * SYNC_TRACK_PER_PT,
		"speed_mult": 1.0 + float(sy) * SYNC_SPEED_PER_PT,
		"crit_chance": clampf(BASE_CRIT_CHANCE + float(sy) * SYNC_CRIT_PER_PT, 0.0, 0.75),
		"lock_band_mult": 1.0 + float(sy) * SYNC_LOCK_BAND_PER_PT,
		"charge_flat_bonus": float(c) * COG_CHARGE_PER_PT,
		"logic_bonus": float(c) * COG_LOGIC_PER_PT,
		"energy_dmg_mult": 1.0 + float(c) * COG_ELEM_RES_PER_PT,
	}


## Diminishing-returns Salvage Find per GDD §14.9.
static func effective_salvage_find(sf_points: float, target_rarity: String = "rare") -> float:
	var sf := maxf(0.0, sf_points)
	if sf <= 0.0:
		return 0.0
	if target_rarity == "set" or target_rarity == "unique":
		return (sf * 100.0) / (sf + 100.0)
	return (sf * 250.0) / (sf + 250.0)


## Abyssal resistance penalty per tier above I within the cycle (0% at T1, -40% at T5).
static func abyssal_resist_penalty(tier: int) -> float:
	var k: int = WorldLawsScript.tier_in_cycle(tier)
	return -0.10 * float(clampi(k - 1, 0, 4))


## Compute full derived character sheet readouts combining Fitting + PilotStats.
static func derived_sheet(
	fit: Variant,
	attrs: Dictionary,
	tier: int = 1,
	upgrade_id: String = "",
	sub_charge_ratio: float = 1.0
) -> Dictionary:
	var b := compute_bonuses(attrs)
	var hull_name := "Diver Mk I"
	var pg_max := 40.0 + float(b["pg_bonus"])
	var pg_used := 0.0
	var lu_max := 25.0 + float(b["logic_bonus"])
	var lu_used := 0.0
	var ec_max := 100.0 + float(b["charge_flat_bonus"])
	var ec_regen := 16.0
	var sh_max := 150.0
	var ar_max := 200.0 + float(b["armor_bonus"])
	var st_max := 200.0 + float(b["struct_bonus"])
	var speed_px := 560.0 * float(b["speed_mult"])
	var w_mult := 1.0
	var pressure_rating := 1
	var sf := 0.0
	var qf := 0.0
	var sonic_st := {"active": false, "radius": 230.0, "stun_s": 0.90, "cooldown_s": 1.02, "damage": 7.5}

	if fit != null and fit.get("hull") != null:
		var h: Variant = fit.get("hull")
		hull_name = str(h.get("name"))
		pg_max = float(h.get("pg")) + float(b["pg_bonus"])
		pg_used = float(fit.get("pg_used"))
		lu_max = float(h.get("logic")) + float(b["logic_bonus"])
		lu_used = float(fit.get("logic_used"))
		var ch_mult := float(fit.get("charge_mult"))
		ec_max = float(h.get("max_charge")) * ch_mult + float(b["charge_flat_bonus"])
		ec_regen = float(h.get("charge_regen")) * ch_mult
		sh_max = float(h.get("max_shield")) * float(fit.get("shield_mult"))
		ar_max = float(h.get("max_armor")) + float(b["armor_bonus"])
		st_max = float(h.get("max_struct")) + float(b["struct_bonus"])
		speed_px = float(h.get("max_speed")) * float(fit.get("speed_mult")) * float(b["speed_mult"])
		w_mult = float(fit.get("weapon_dmg_mult"))
		pressure_rating = int(h.get("rating")) + int(fit.get("pressure_bonus"))
		if fit.get("salvage_find") != null:
			sf = float(fit.get("salvage_find"))
		if fit.get("qbit_find") != null:
			qf = float(fit.get("qbit_find"))
		if fit.has_method("sonic_stats"):
			sonic_st = fit.call("sonic_stats") as Dictionary

	var crit := float(b["crit_chance"])
	var crit_avg_mult := 1.0 + crit * (CRIT_MULTIPLIER - 1.0)
	var desp := 1.0
	if sub_charge_ratio < 0.5:
		var tt := clampf((0.5 - sub_charge_ratio) / 0.5, 0.0, 1.0)
		desp = 1.0 + 0.85 * pow(tt, 1.5)

	var kin_dps := (8.0 * w_mult * float(b["kin_dmg_mult"]) * crit_avg_mult) / 0.35
	var laser_dps := (11.0 * desp * w_mult * float(b["energy_dmg_mult"]) * crit_avg_mult) / 0.25
	var sonic_dmg := float(sonic_st.get("damage", 7.5)) * float(b["energy_dmg_mult"]) * crit_avg_mult
	var sonic_dps := sonic_dmg / maxf(0.1, float(sonic_st.get("cooldown_s", 1.02)))
	var lock_band_bonus_pct := ((float(b["lock_band_mult"]) * (1.35 if upgrade_id == "drill2" else 1.0)) - 1.0) * 100.0
	var pressure_headroom := (pressure_rating + 1) - maxi(1, tier)

	return {
		"hull_name": hull_name,
		"pg_max": pg_max,
		"pg_headroom": pg_max - pg_used,
		"lu_max": lu_max,
		"lu_headroom": lu_max - lu_used,
		"ec_max": ec_max,
		"ec_regen": ec_regen,
		"shield_max": sh_max,
		"armor_max": ar_max,
		"struct_max": st_max,
		"ehp_total": sh_max + ar_max + st_max,
		"speed_mps": speed_px / 18.0,
		"kin_dmg_mult": w_mult * float(b["kin_dmg_mult"]),
		"energy_dmg_mult": w_mult * float(b["energy_dmg_mult"]),
		"kin_dps": kin_dps,
		"laser_dps": laser_dps,
		"sonic_dps": sonic_dps,
		"sonic_active": bool(sonic_st.get("active", false)),
		"crit_chance_pct": crit * 100.0,
		"crit_mult": CRIT_MULTIPLIER,
		"tracking_pct": float(b["tracking_bonus"]) * 100.0,
		"lock_band_bonus_pct": lock_band_bonus_pct,
		"pressure_rating": pressure_rating,
		"pressure_headroom": pressure_headroom,
		"salvage_find_pct": sf,
		"effective_rare_sf": effective_salvage_find(sf, "rare"),
		"qbit_find_pct": qf,
		"abyssal_resist_penalty_pct": abyssal_resist_penalty(tier) * 100.0,
	}
