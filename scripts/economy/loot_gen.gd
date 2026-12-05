class_name LootGen
extends RefCounted
## Field & Station Loot Generator (GDD §14.1–14.4).
## Tier I live rarities: Standard, Uncommon (1 affix), Magic (1-2 affixes, ??? ID).
## Tier II+ rarities (Rare, Set, Unique, Theorem, Corrupted) are stubbed below.

const BASE_IDS := [
	"drill2", "pulse_laser", "drone",
	"shield_booster", "pressure_bulkhead", "overdrive_cap",
]

const PREFIXES := [
	{"name": "Plated", "stat": "shield_bonus", "val": 0.10, "desc": "+10% Shield"},
	{"name": "Overclocked", "stat": "weapon_dmg_bonus", "val": 0.12, "desc": "+12% Weapon Dmg"},
	{"name": "Hydro", "stat": "speed_bonus", "val": 0.08, "desc": "+8% Speed"},
	{"name": "Charged", "stat": "charge_bonus", "val": 0.12, "desc": "+12% Charge Pool"},
]

const SUFFIXES := [
	{"name": "of Haste", "stat": "speed_bonus", "val": 0.06, "desc": "+6% Speed"},
	{"name": "of the Deep", "stat": "pressure_bonus", "val": 1, "desc": "+1 Pressure"},
	{"name": "of Storms", "stat": "weapon_dmg_bonus", "val": 0.10, "desc": "+10% Weapon Dmg"},
	{"name": "of Cavitation", "stat": "shield_bonus", "val": 0.12, "desc": "+12% Shield"},
]

## Tier I Socket Lemmas (customizable inserts for crafted socketed modules, GDD §14.7).
## Tier II+ Fibonite/Eulerium/Mandelbrite/Zetacite Lemmas & Axiom Theorems are stubbed below.
const LEMMA_SPECS := {
	"primeite_edge": {"code": "W", "name": "Primeite Edge Lemma", "stat": "weapon_dmg_bonus", "val": 0.10, "desc": "+10% Weapon Dmg"},
	"cavitation_gel": {"code": "S", "name": "Cavitation Mesh Lemma", "stat": "shield_bonus", "val": 0.12, "desc": "+12% Shield"},
	"thruster_coil": {"code": "V", "name": "Venturi Flow Lemma", "stat": "speed_bonus", "val": 0.08, "desc": "+8% Speed"},
	"capacitor_core": {"code": "C", "name": "Capacitor Core Lemma", "stat": "charge_bonus", "val": 0.12, "desc": "+12% Charge Pool"},
	"pressure_seal": {"code": "P", "name": "Trench Seal Lemma", "stat": "pressure_bonus", "val": 1, "desc": "+1 Pressure"},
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
			return Color(1.0, 0.82, 0.25)   # Lumen Yellow #ffd23f (stub)
		"set":
			return Color(0.36, 1.0, 0.48)   # Kelp Green #5dff7a (stub)
		"unique":
			return Color(1.0, 0.55, 0.10)   # Molten Orange #ff8c1a (stub)
		_:
			return Palette.FOAM


static func roll_tier1_rarity(rng: RandomNumberGenerator, min_rarity: String = "") -> String:
	if min_rarity == "magic":
		return "magic"
	if min_rarity == "uncommon":
		return "magic" if rng.randf() < 0.35 else "uncommon"
	var r := rng.randf()
	if r < 0.22:
		return "magic"
	if r < 0.58:
		return "uncommon"
	return "standard"


static func roll_module(tier: int, forced_rarity: String = "", identified: bool = false, seed_val: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed_val if seed_val != 0 else int(Time.get_ticks_usec())) ^ (tier * 4099)
	var def_id: String = BASE_IDS[rng.randi() % BASE_IDS.size()]
	var spec: Dictionary = ModuleDef.MODULE_SPECS.get(def_id, {})
	var rarity := forced_rarity if forced_rarity != "" else roll_tier1_rarity(rng)
	if tier >= 2 and rarity == "magic" and rng.randf() < 0.20:
		# M4/M5 STUB: Tier II+ rolls Rare affixes here; keep within Magic/Rare schema.
		pass

	var mult := pow(1.22, float(maxi(0, tier - 1)))
	var prefix := ""
	var suffix := ""
	var bonus := {
		"shield_bonus": 0.0,
		"speed_bonus": 0.0,
		"weapon_dmg_bonus": 0.0,
		"charge_bonus": 0.0,
		"pressure_bonus": 0,
	}
	var affix_notes: Array[String] = []

	if rarity == "uncommon" or rarity == "magic":
		var p: Dictionary = PREFIXES[rng.randi() % PREFIXES.size()]
		prefix = str(p.name)
		bonus[str(p.stat)] = float(bonus[str(p.stat)]) + float(p.val) * mult
		affix_notes.append(str(p.desc))
	if rarity == "magic" and rng.randf() < 0.78:
		var s: Dictionary = SUFFIXES[rng.randi() % SUFFIXES.size()]
		suffix = str(s.name)
		if str(s.stat) == "pressure_bonus":
			bonus["pressure_bonus"] = int(bonus["pressure_bonus"]) + int(s.val)
		else:
			bonus[str(s.stat)] = float(bonus[str(s.stat)]) + float(s.val) * mult
		affix_notes.append(str(s.desc))

	var base_name := str(spec.get("name", def_id))
	var full_name := base_name
	if prefix != "":
		full_name = "%s %s" % [prefix, full_name]
	if suffix != "":
		full_name = "%s %s" % [full_name, suffix]
	if tier > 1:
		full_name = "[T%d] %s" % [tier, full_name]

	var is_id := identified or rarity == "standard"
	var buy_price := int(round((140.0 if rarity == "standard" else (230.0 if rarity == "uncommon" else 340.0)) * pow(1.55, float(maxi(0, tier - 1)))))
	return {
		"def_id": def_id,
		"tier": tier,
		"rarity": rarity,
		"identified": is_id,
		"crafted": false,
		"sockets_max": 0,
		"sockets": [],
		"name": full_name,
		"base_name": base_name,
		"prefix": prefix,
		"suffix": suffix,
		"affix_desc": ", ".join(affix_notes) if not affix_notes.is_empty() else str(spec.get("desc", "")),
		"bonus": bonus,
		"value_qb": buy_price,
		"sell_qb": maxi(20, int(round(float(buy_price) * 0.25))),
	}


## Build a fixed (0-socket) module sold directly on the Station Market (no blueprint needed).
static func market_fixed_module(def_id: String, tier: int = 1) -> Dictionary:
	var spec: Dictionary = ModuleDef.MODULE_SPECS.get(def_id, {})
	var base_name := str(spec.get("name", def_id))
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
		"affix_desc": str(spec.get("desc", "")),
		"bonus": {
			"shield_bonus": 0.0,
			"speed_bonus": 0.0,
			"weapon_dmg_bonus": 0.0,
			"charge_bonus": 0.0,
			"pressure_bonus": 0,
		},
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
