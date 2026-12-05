class_name LootGen
extends RefCounted
## Field & Station Loot Generator (GDD §14.1–14.4).
## Tier I live rarities: Standard, Uncommon (1 affix), Magic (1-2 affixes, ??? ID).
## Tier II+ rarities (Rare, Set, Unique, Theorem, Corrupted) are stubbed below.

const BASE_IDS := [
	"drill2", "pulse_laser", "sonic_emitter", "drone",
	"shield_booster", "pressure_bulkhead", "overdrive_cap",
]

const PREFIXES := [
	{"name": "Plated", "stat": "shield_bonus", "val": 0.10, "desc": "+10% Shield"},
	{"name": "Overclocked", "stat": "weapon_dmg_bonus", "val": 0.12, "desc": "+12% Weapon Dmg"},
	{"name": "Hydro", "stat": "speed_bonus", "val": 0.08, "desc": "+8% Speed"},
	{"name": "Charged", "stat": "charge_bonus", "val": 0.12, "desc": "+12% Charge Pool"},
	{"name": "Resonant", "stat": "stun_bonus", "val": 0.22, "desc": "+22% Stun"},
	{"name": "Scavenging", "stat": "salvage_find", "val": 18.0, "desc": "+18% Salvage Find"},
]

const SUFFIXES := [
	{"name": "of Haste", "stat": "speed_bonus", "val": 0.06, "desc": "+6% Speed"},
	{"name": "of the Deep", "stat": "pressure_bonus", "val": 1, "desc": "+1 Pressure"},
	{"name": "of Storms", "stat": "weapon_dmg_bonus", "val": 0.10, "desc": "+10% Weapon Dmg"},
	{"name": "of Cavitation", "stat": "shield_bonus", "val": 0.12, "desc": "+12% Shield"},
	{"name": "of Echoes", "stat": "aoe_bonus", "val": 0.22, "desc": "+22% AoE Radius"},
	{"name": "of Salvage", "stat": "salvage_find", "val": 24.0, "desc": "+24% Salvage Find"},
	{"name": "of Fortune", "stat": "qbit_find", "val": 20.0, "desc": "+20% Qbit Find"},
]

const RARE_TITLE_A := ["Cantor", "Hadal", "Sierpinski", "Benthic", "Prime", "Fourier"]
const RARE_TITLE_B := ["Loop", "Spiral", "Lattice", "Beacon", "Core", "Matrix"]

## Tier I Socket Lemmas (customizable inserts for crafted socketed modules, GDD §14.7).
## Tier II+ Fibonite/Eulerium/Mandelbrite/Zetacite Lemmas & Axiom Theorems are stubbed below.
const LEMMA_SPECS := {
	"primeite_edge": {"code": "W", "name": "Primeite Edge Lemma", "stat": "weapon_dmg_bonus", "val": 0.10, "desc": "+10% Weapon Dmg"},
	"cavitation_gel": {"code": "S", "name": "Cavitation Mesh Lemma", "stat": "shield_bonus", "val": 0.12, "desc": "+12% Shield"},
	"thruster_coil": {"code": "V", "name": "Venturi Flow Lemma", "stat": "speed_bonus", "val": 0.08, "desc": "+8% Speed"},
	"capacitor_core": {"code": "C", "name": "Capacitor Core Lemma", "stat": "charge_bonus", "val": 0.12, "desc": "+12% Charge Pool"},
	"pressure_seal": {"code": "P", "name": "Trench Seal Lemma", "stat": "pressure_bonus", "val": 1, "desc": "+1 Pressure"},
	"sonic_coil": {"code": "R", "name": "Resonance Coil Lemma", "stat": "stun_bonus", "val": 0.20, "desc": "+20% Stun"},
}
# M4/M5 STUB: AXIOM_THEOREMS = {"√ 2 =": "Pythagorean", "φ 1 φ": "Golden Section", "∫ ∂": "Fundamental Theorem"}


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon":
			return Palette.TEAL
		"magic":
			return Color(0.31, 0.70, 1.0)   # GDD §14.2 Signal Blue #4fb3ff
		# ── Tier II+ Rarity Color Stubs ───────────────────────────────────────
		"rare":
			return Color(1.0, 0.82, 0.25)   # GDD §14.2 Lumen Yellow #ffd23f
		# ── Tier III+ Rarity Color Stubs ───────────────────────────────────────
		"set":
			return Color(0.36, 1.0, 0.48)   # Kelp Green #5dff7a (stub)
		"unique":
			return Color(1.0, 0.55, 0.10)   # Molten Orange #ff8c1a (stub)
		_:
			return Palette.FOAM


static func _empty_bonus() -> Dictionary:
	return {
		"shield_bonus": 0.0,
		"speed_bonus": 0.0,
		"weapon_dmg_bonus": 0.0,
		"charge_bonus": 0.0,
		"pressure_bonus": 0,
		"aoe_bonus": 0.0,
		"stun_bonus": 0.0,
		"salvage_find": 0.0,
		"qbit_find": 0.0,
	}


static func _eff_sf_rare(salvage_find: float) -> float:
	var sf := maxf(0.0, salvage_find)
	return (sf * 250.0) / (sf + 250.0) if sf > 0.0 else 0.0


static func roll_tier1_rarity(
	rng: RandomNumberGenerator,
	min_rarity: String = "",
	salvage_find: float = 0.0,
	tier: int = 1
) -> String:
	var eff_sf := _eff_sf_rare(salvage_find)
	if min_rarity == "rare":
		return "rare"
	if min_rarity == "magic":
		var rare_up := 0.14 + eff_sf * 0.002 + (0.08 if tier >= 2 else 0.0)
		return "rare" if rng.randf() < rare_up else "magic"
	if min_rarity == "uncommon":
		var r_u := rng.randf()
		var r_ch := 0.08 + eff_sf * 0.0015
		if r_u < r_ch:
			return "rare"
		if r_u < r_ch + 0.35 + eff_sf * 0.0015:
			return "magic"
		return "uncommon"
	var rare_ch := (0.07 if tier >= 2 else 0.025) + eff_sf * 0.0016
	var magic_ch := 0.22 + eff_sf * 0.0018
	var unc_ch := 0.36
	var r := rng.randf()
	if r < rare_ch:
		return "rare"
	if r < rare_ch + magic_ch:
		return "magic"
	if r < rare_ch + magic_ch + unc_ch:
		return "uncommon"
	return "standard"


static func _apply_affix(bonus: Dictionary, affix: Dictionary, mult: float, notes: Array[String]) -> void:
	var stat := str(affix.stat)
	if stat == "pressure_bonus":
		bonus["pressure_bonus"] = int(bonus["pressure_bonus"]) + int(affix.val)
	else:
		bonus[stat] = float(bonus.get(stat, 0.0)) + float(affix.val) * mult
	notes.append(str(affix.desc))


static func _roll_affixes_for_rarity(
	rng: RandomNumberGenerator,
	rarity: String,
	base_name: String,
	tier: int,
	default_desc: String
) -> Dictionary:
	var mult := pow(1.22, float(maxi(0, tier - 1)))
	var prefix := ""
	var suffix := ""
	var bonus := _empty_bonus()
	var affix_notes: Array[String] = []
	var full_name := base_name

	if rarity == "uncommon" or rarity == "magic":
		var p: Dictionary = PREFIXES[rng.randi() % PREFIXES.size()]
		prefix = str(p.name)
		_apply_affix(bonus, p, mult, affix_notes)
		if rarity == "magic" and rng.randf() < 0.78:
			var s: Dictionary = SUFFIXES[rng.randi() % SUFFIXES.size()]
			suffix = str(s.name)
			_apply_affix(bonus, s, mult, affix_notes)
		if prefix != "":
			full_name = "%s %s" % [prefix, full_name]
		if suffix != "":
			full_name = "%s %s" % [full_name, suffix]
	elif rarity == "rare":
		# Rare modules carry 3-4 distinct affixes and a generated two-word Rare title.
		var p_pool := PREFIXES.duplicate()
		var s_pool := SUFFIXES.duplicate()
		var p1 := p_pool[rng.randi() % p_pool.size()] as Dictionary
		p_pool.erase(p1)
		var p2 := p_pool[rng.randi() % p_pool.size()] as Dictionary
		var s1 := s_pool[rng.randi() % s_pool.size()] as Dictionary
		s_pool.erase(s1)
		_apply_affix(bonus, p1, mult, affix_notes)
		_apply_affix(bonus, p2, mult, affix_notes)
		_apply_affix(bonus, s1, mult, affix_notes)
		if rng.randf() < 0.65:
			var s2 := s_pool[rng.randi() % s_pool.size()] as Dictionary
			_apply_affix(bonus, s2, mult, affix_notes)
		prefix = RARE_TITLE_A[rng.randi() % RARE_TITLE_A.size()]
		suffix = RARE_TITLE_B[rng.randi() % RARE_TITLE_B.size()]
		full_name = "%s %s %s" % [prefix, suffix, base_name]

	if tier > 1:
		full_name = "[T%d] %s" % [tier, full_name]

	var base_price := 140.0
	match rarity:
		"uncommon":
			base_price = 230.0
		"magic":
			base_price = 340.0
		"rare":
			base_price = 540.0
	var buy_price := int(round(base_price * pow(1.55, float(maxi(0, tier - 1)))))
	return {
		"name": full_name,
		"prefix": prefix,
		"suffix": suffix,
		"bonus": bonus,
		"affix_desc": ", ".join(affix_notes) if not affix_notes.is_empty() else default_desc,
		"value_qb": buy_price,
		"sell_qb": maxi(20, int(round(float(buy_price) * 0.25))),
	}


static func roll_module(
	tier: int,
	forced_rarity: String = "",
	identified: bool = false,
	seed_val: int = 0,
	salvage_find: float = 0.0,
	min_rarity: String = ""
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed_val if seed_val != 0 else int(Time.get_ticks_usec())) ^ (tier * 4099)
	var def_id: String = BASE_IDS[rng.randi() % BASE_IDS.size()]
	var spec := ModuleDef.get_module(def_id)
	var rarity := forced_rarity if forced_rarity != "" else roll_tier1_rarity(rng, min_rarity, salvage_find, tier)
	var base_name := spec.name if spec else def_id
	var rolled := _roll_affixes_for_rarity(rng, rarity, base_name, tier, spec.desc if spec else "")
	var is_id := identified or rarity == "standard"
	return {
		"def_id": def_id,
		"tier": tier,
		"rarity": rarity,
		"identified": is_id,
		"crafted": false,
		"sockets_max": 0,
		"sockets": [],
		"name": rolled.name,
		"base_name": base_name,
		"prefix": rolled.prefix,
		"suffix": rolled.suffix,
		"affix_desc": rolled.affix_desc,
		"bonus": rolled.bonus,
		"value_qb": rolled.value_qb,
		"sell_qb": rolled.sell_qb,
	}


## Reroll a stored module's affixes on the Fabricator Upgrade Bench (optionally upgrading rarity
## one tier: standard -> uncommon -> magic -> rare), preserving crafted sockets and inserted Lemmas.
static func reroll_module(item: Dictionary, upgrade_rarity: bool = true, seed_val: int = 0) -> Dictionary:
	var def_id := str(item.get("def_id", ""))
	if def_id == "":
		return item
	var tier := maxi(1, int(item.get("tier", 1)))
	var cur_r := str(item.get("rarity", "standard"))
	var next_r := cur_r
	if upgrade_rarity:
		match cur_r:
			"standard":
				next_r = "uncommon"
			"uncommon":
				next_r = "magic"
			"magic":
				next_r = "rare"
			_:
				next_r = "rare"
	var spec := ModuleDef.get_module(def_id)
	var base_name := str(item.get("base_name", spec.name if spec else def_id))
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed_val if seed_val != 0 else int(Time.get_ticks_usec())) ^ (tier * 7919)
	var rolled := _roll_affixes_for_rarity(rng, next_r, base_name, tier, spec.desc if spec else "")
	var out := item.duplicate(true)
	out["rarity"] = next_r
	out["identified"] = true
	out["name"] = rolled.name
	out["prefix"] = rolled.prefix
	out["suffix"] = rolled.suffix
	out["affix_desc"] = rolled.affix_desc
	out["value_qb"] = rolled.value_qb
	out["sell_qb"] = rolled.sell_qb
	var bonus: Dictionary = (rolled.bonus as Dictionary).duplicate(true)
	var socks: Array = out.get("sockets", [])
	for lid in socks:
		var lsp: Dictionary = LEMMA_SPECS.get(str(lid), {})
		if lsp.is_empty():
			continue
		var st := str(lsp.get("stat", ""))
		if st == "pressure_bonus":
			bonus["pressure_bonus"] = int(bonus["pressure_bonus"]) + int(lsp.get("val", 0))
		else:
			bonus[st] = float(bonus.get(st, 0.0)) + float(lsp.get("val", 0.0))
	out["bonus"] = bonus
	return out


## Build a fixed (0-socket) module sold directly on the Station Market (no blueprint needed).
static func market_fixed_module(def_id: String, tier: int = 1) -> Dictionary:
	var spec := ModuleDef.get_module(def_id)
	var base_name := spec.name if spec else def_id
	var buy_price := int(round(190.0 * pow(1.55, float(maxi(0, tier - 1)))))
	return {
		"def_id": def_id,
		"tier": tier,
		"rarity": "standard",
		"identified": true,
		"crafted": false,
		"sockets_max": 0,
		"sockets": [],
		"name": base_name if tier <= 1 else "[T%d] %s" % [tier, base_name],
		"base_name": base_name,
		"prefix": "",
		"suffix": "",
		"affix_desc": spec.desc if spec else "",
		"bonus": _empty_bonus(),
		"value_qb": buy_price,
		"sell_qb": maxi(25, int(round(float(buy_price) * 0.25))),
	}


## Build a crafted module from the Neural Fabricator: cheaper and includes 2 customizable sockets!
static func craft_module(def_id: String, tier: int = 1, name_override: String = "", craft_qb: int = 100) -> Dictionary:
	var item := market_fixed_module(def_id, tier)
	if name_override != "":
		item["name"] = name_override
		item["base_name"] = name_override
	item["crafted"] = true
	item["sockets_max"] = 2   # Tier I crafted modules get 2 customizable sockets (3+ in deeper tiers/Recursion Cube)
	item["sockets"] = []
	item["value_qb"] = craft_qb
	item["sell_qb"] = maxi(20, int(round(float(craft_qb) * 0.35)))
	return item


## Insert a Lemma into an open socket on a crafted module (bought fixed modules reject socketing).
static func socket_lemma(item: Dictionary, lemma_id: String) -> Dictionary:
	var max_s := int(item.get("sockets_max", 0))
	if max_s <= 0:
		return {"ok": false, "reason": "Bought/fixed module has 0 sockets. Craft at Fabricator for customizable sockets."}
	var socks: Array = item.get("sockets", [])
	if socks.size() >= max_s:
		return {"ok": false, "reason": "All %d sockets already filled." % max_s}
	if not LEMMA_SPECS.has(lemma_id):
		return {"ok": false, "reason": "Unknown Lemma '%s'." % lemma_id}
	var spec: Dictionary = LEMMA_SPECS[lemma_id]
	socks.append(lemma_id)
	item["sockets"] = socks
	var bonus: Dictionary = item.get("bonus", {})
	var st := str(spec.stat)
	if st == "pressure_bonus":
		bonus[st] = int(bonus.get(st, 0)) + int(spec.val)
	else:
		bonus[st] = float(bonus.get(st, 0.0)) + float(spec.val)
	item["bonus"] = bonus
	var parts := PackedStringArray()
	var old_desc := str(item.get("affix_desc", ""))
	if old_desc != "":
		parts.append(old_desc)
	parts.append("[%s]" % str(spec.desc))
	item["affix_desc"] = " ".join(parts)
	return {"ok": true, "lemma": spec}


static func socket_tag(item: Dictionary) -> String:
	var max_s := int(item.get("sockets_max", 0))
	if max_s <= 0:
		return "[FIXED]"
	var socks: Array = item.get("sockets", [])
	var out := ""
	for i in max_s:
		if i < socks.size():
			var lid := str(socks[i])
			var code := str((LEMMA_SPECS.get(lid, {}) as Dictionary).get("code", "+"))
			out += "[%s]" % code
		else:
			out += "[o]"
	return out


static func display_name(item: Dictionary) -> String:
	if bool(item.get("identified", true)):
		return "%s %s" % [str(item.get("name", item.get("def_id", "Module"))), socket_tag(item)]
	return "??? (%s · %s)" % [str(item.get("rarity", "magic")).to_upper(), str(item.get("base_name", "Module"))]


static func identify_item(item: Dictionary) -> bool:
	if bool(item.get("identified", true)):
		return false
	item["identified"] = true
	return true
