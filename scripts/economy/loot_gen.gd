class_name LootGen
extends RefCounted
## Field & Station Loot Generator (GDD §14.1–14.7, §20.4).
## Supports Standard, Uncommon, Magic, Rare, Set, Unique, Theorem, Corrupted,
## Tuned/Elite base qualities, 24 Axioms, 8 Theorems, Recursion Cube & Forge.

const BASE_IDS := [
	"drill2", "pulse_laser", "sonic_emitter", "drone",
	"shield_booster", "pressure_bulkhead", "overdrive_cap",
]

const LEMMA_MINERALS := ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]
const LEMMA_GRADES := ["chipped", "flawed", "standard", "flawless", "perfect"]
const GRADE_MULT := {"chipped": 0.6, "flawed": 0.8, "standard": 1.0, "flawless": 1.3, "perfect": 1.7}

const BASE_QUALITY_MULT := {"standard": 1.0, "tuned": 1.12, "elite": 1.25}

const AXIOM_ORDER := [
	"∅", "1", "2", "+", "=", "−", "×", "÷",
	"√", "^", "!", "%", "π", "e", "i", "φ",
	"Σ", "∏", "∫", "∂", "∇", "∞", "ℵ", "Ω",
]

const AXIOM_SPECS := {
	"∅": {"index": 0, "name": "Null Axiom", "min_tier": 1, "stat": "charge_bonus", "val": 0.04, "desc": "+4% Charge Pool"},
	"1": {"index": 1, "name": "Unity Axiom", "min_tier": 1, "stat": "weapon_dmg_bonus", "val": 0.04, "desc": "+4% Weapon Dmg"},
	"2": {"index": 2, "name": "Duality Axiom", "min_tier": 1, "stat": "shield_bonus", "val": 0.05, "desc": "+5% Shield"},
	"+": {"index": 3, "name": "Sum Axiom", "min_tier": 1, "stat": "speed_bonus", "val": 0.03, "desc": "+3% Speed"},
	"=": {"index": 4, "name": "Equality Axiom", "min_tier": 1, "stat": "shield_bonus", "val": 0.06, "desc": "+6% Shield"},
	"−": {"index": 5, "name": "Difference Axiom", "min_tier": 1, "stat": "stun_bonus", "val": 0.08, "desc": "+8% Stun"},
	"×": {"index": 6, "name": "Product Axiom", "min_tier": 2, "stat": "weapon_dmg_bonus", "val": 0.06, "desc": "+6% Weapon Dmg"},
	"÷": {"index": 7, "name": "Quotient Axiom", "min_tier": 2, "stat": "aoe_bonus", "val": 0.08, "desc": "+8% AoE Radius"},
	"√": {"index": 8, "name": "Radical Axiom", "min_tier": 2, "stat": "pressure_bonus", "val": 1, "desc": "+1 Pressure"},
	"^": {"index": 9, "name": "Power Axiom", "min_tier": 2, "stat": "weapon_dmg_bonus", "val": 0.08, "desc": "+8% Weapon Dmg"},
	"!": {"index": 10, "name": "Factorial Axiom", "min_tier": 2, "stat": "qbit_find", "val": 10.0, "desc": "+10% Qbit Find"},
	"%": {"index": 11, "name": "Modulus Axiom", "min_tier": 2, "stat": "salvage_find", "val": 10.0, "desc": "+10% Salvage Find"},
	"π": {"index": 12, "name": "Circle Axiom", "min_tier": 3, "stat": "aoe_bonus", "val": 0.12, "desc": "+12% AoE Radius"},
	"e": {"index": 13, "name": "Euler Axiom", "min_tier": 3, "stat": "charge_bonus", "val": 0.10, "desc": "+10% Charge Pool"},
	"i": {"index": 14, "name": "Imaginary Axiom", "min_tier": 3, "stat": "stun_bonus", "val": 0.14, "desc": "+14% Stun"},
	"φ": {"index": 15, "name": "Golden Axiom", "min_tier": 3, "stat": "speed_bonus", "val": 0.08, "desc": "+8% Speed"},
	"Σ": {"index": 16, "name": "Series Axiom", "min_tier": 4, "stat": "salvage_find", "val": 16.0, "desc": "+16% Salvage Find"},
	"∏": {"index": 17, "name": "Product-Pi Axiom", "min_tier": 4, "stat": "qbit_find", "val": 16.0, "desc": "+16% Qbit Find"},
	"∫": {"index": 18, "name": "Integral Axiom", "min_tier": 4, "stat": "charge_bonus", "val": 0.14, "desc": "+14% Charge Pool"},
	"∂": {"index": 19, "name": "Partial Axiom", "min_tier": 4, "stat": "speed_bonus", "val": 0.10, "desc": "+10% Speed"},
	"∇": {"index": 20, "name": "Nabla Axiom", "min_tier": 5, "stat": "aoe_bonus", "val": 0.18, "desc": "+18% AoE Radius"},
	"∞": {"index": 21, "name": "Infinity Axiom", "min_tier": 5, "stat": "weapon_dmg_bonus", "val": 0.16, "desc": "+16% Weapon Dmg"},
	"ℵ": {"index": 22, "name": "Aleph Axiom", "min_tier": 5, "stat": "pressure_bonus", "val": 1, "desc": "+1 Pressure"},
	"Ω": {"index": 23, "name": "Omega Axiom", "min_tier": 5, "stat": "weapon_dmg_bonus", "val": 0.22, "desc": "+22% Weapon Dmg"},
}

const THEOREM_IDS := [
	"pythagorean", "golden_section", "fundamental_theorem", "eulers_identity",
	"cantors_theorem", "fermats_last", "zorns_lemma", "omega_point",
]

const THEOREM_SPECS := {
	"pythagorean": {
		"id": "pythagorean",
		"name": "Pythagorean",
		"axioms": ["√", "2", "="],
		"base": "Armour",
		"sockets": 3,
		"effect": "+25% all armour resists, +15% armour",
		"bonus": {"shield_bonus": 0.15, "pressure_bonus": 1},
	},
	"golden_section": {
		"id": "golden_section",
		"name": "Golden Section",
		"axioms": ["φ", "1", "φ"],
		"base": "Propulsion",
		"sockets": 3,
		"effect": "+38.2% speed, +61.8% agility",
		"bonus": {"speed_bonus": 0.382},
	},
	"fundamental_theorem": {
		"id": "fundamental_theorem",
		"name": "Fundamental Theorem",
		"axioms": ["∫", "∂"],
		"base": "Charge Regulator",
		"sockets": 2,
		"effect": "30% of Engine Charge spent is regenerated over 3 s",
		"bonus": {"charge_bonus": 0.30},
	},
	"eulers_identity": {
		"id": "eulers_identity",
		"name": "Euler's Identity",
		"axioms": ["e", "i", "π", "1", "∅"],
		"base": "Energy weapon",
		"sockets": 5,
		"effect": "+120% Thermal, Desperation bonus applies at full charge, Arc Nova on crit",
		"bonus": {"weapon_dmg_bonus": 1.20},
	},
	"cantors_theorem": {
		"id": "cantors_theorem",
		"name": "Cantor's Theorem",
		"axioms": ["ℵ", "∞", "∅", "ℵ"],
		"base": "Arc Tether / Resonance Cannon",
		"sockets": 4,
		"effect": "Every hit also strikes a copy of the target's resist-free 'power set' (+40% true damage)",
		"bonus": {"weapon_dmg_bonus": 0.40, "aoe_bonus": 0.25},
	},
	"fermats_last": {
		"id": "fermats_last",
		"name": "Fermat's Last",
		"axioms": ["^", "^", "^", "=", "!"],
		"base": "Railspike",
		"sockets": 5,
		"effect": "Shots can't be blocked or dodged, and the 'proof is too large for the margin': pierce all",
		"bonus": {"weapon_dmg_bonus": 0.65, "stun_bonus": 0.25},
	},
	"zorns_lemma": {
		"id": "zorns_lemma",
		"name": "Zorn's Lemma",
		"axioms": ["∏", "Σ", "Ω"],
		"base": "Graft",
		"sockets": 3,
		"effect": "+1 to all skill branches, +20% Salvage Find",
		"bonus": {"salvage_find": 20.0},
	},
	"omega_point": {
		"id": "omega_point",
		"name": "Omega Point",
		"axioms": ["Ω", "∞", "ℵ", "Ω", "∇", "∫"],
		"base": "Heavy weapon",
		"sockets": 6,
		"effect": "Cruiser-only endgame. Damage converts to Entropic, +200% damage, and kills implode into gravity wells.",
		"bonus": {"weapon_dmg_bonus": 2.00, "aoe_bonus": 0.50},
	},
}

const UNIQUE_IDS := [
	"zenos_last_step", "hilberts_hotel", "banach_tarski_cut", "godels_shroud",
	"schrodingers_spike", "planck_lance", "mobius_plating", "klein_bubble",
	"cantors_diagonal", "feigenbaum_engine", "riemanns_whisper", "ouroboros_coil",
]

const UNIQUE_SPECS := {
	"zenos_last_step": {
		"id": "zenos_last_step",
		"name": "Zeno's Last Step",
		"gdd_base": "Dart Torpedo Tube",
		"def_id": "pulse_laser",
		"min_tier": 2,
		"signature_effect": "Torpedoes halve their remaining distance each second and never quite arrive... until they do, for +250% damage",
		"bonus": {"weapon_dmg_bonus": 0.45, "speed_bonus": 0.08},
	},
	"hilberts_hotel": {
		"id": "hilberts_hotel",
		"name": "Hilbert's Hotel",
		"gdd_base": "Cargo Expansion Bay",
		"def_id": "overdrive_cap",
		"min_tier": 2,
		"signature_effect": "\"Always room for one more\": ore stacks never fill cargo slots (+100% ore capacity)",
		"bonus": {"charge_bonus": 0.15, "salvage_find": 35.0},
	},
	"banach_tarski_cut": {
		"id": "banach_tarski_cut",
		"name": "The Banach–Tarski Cut",
		"gdd_base": "Lattice Drill",
		"def_id": "drill2",
		"min_tier": 2,
		"signature_effect": "12% chance a mined unit duplicates",
		"bonus": {"salvage_find": 30.0, "qbit_find": 25.0},
	},
	"godels_shroud": {
		"id": "godels_shroud",
		"name": "Gödel's Shroud",
		"gdd_base": "Ink Cloud Launcher",
		"def_id": "sonic_emitter",
		"min_tier": 2,
		"signature_effect": "Enemies inside can't 'prove you exist': they lose the lock for 6 s and can't re-acquire you",
		"bonus": {"aoe_bonus": 0.35, "stun_bonus": 0.35},
	},
	"schrodingers_spike": {
		"id": "schrodingers_spike",
		"name": "Schrödinger's Spike",
		"gdd_base": "Railspike Driver",
		"def_id": "pulse_laser",
		"min_tier": 3,
		"signature_effect": "Every shot is 50/50: a x3 crit or nothing. You don't know until it hits.",
		"bonus": {"weapon_dmg_bonus": 0.50},
	},
	"planck_lance": {
		"id": "planck_lance",
		"name": "Planck Lance",
		"gdd_base": "Plasma Lance",
		"def_id": "pulse_laser",
		"min_tier": 3,
		"signature_effect": "Range -70%, damage x3, instant ramp",
		"bonus": {"weapon_dmg_bonus": 0.85},
	},
	"mobius_plating": {
		"id": "mobius_plating",
		"name": "Möbius Plating",
		"gdd_base": "Ablative Lattice Plating",
		"def_id": "pressure_bulkhead",
		"min_tier": 2,
		"signature_effect": "20% of incoming damage is reflected 'from the other side'",
		"bonus": {"pressure_bonus": 2, "shield_bonus": 0.25},
	},
	"klein_bubble": {
		"id": "klein_bubble",
		"name": "Klein Bubble",
		"gdd_base": "Bubble Membrane",
		"def_id": "shield_booster",
		"min_tier": 2,
		"signature_effect": "A shield with no inside: double effectiveness against AoE",
		"bonus": {"shield_bonus": 0.45},
	},
	"cantors_diagonal": {
		"id": "cantors_diagonal",
		"name": "Cantor's Diagonal",
		"gdd_base": "Arc Tether",
		"def_id": "sonic_emitter",
		"min_tier": 3,
		"signature_effect": "Chains infinitely, but each jump deals 2/3 of the last",
		"bonus": {"weapon_dmg_bonus": 0.30, "aoe_bonus": 0.40},
	},
	"feigenbaum_engine": {
		"id": "feigenbaum_engine",
		"name": "Feigenbaum Engine",
		"gdd_base": "Supercavitation Drive",
		"def_id": "overdrive_cap",
		"min_tier": 3,
		"signature_effect": "Speed doubles every 4.669 s, three times, then the engine flames out",
		"bonus": {"speed_bonus": 0.45, "charge_bonus": 0.20},
	},
	"riemanns_whisper": {
		"id": "riemanns_whisper",
		"name": "Riemann's Whisper",
		"gdd_base": "Sonar Array",
		"def_id": "sonic_emitter",
		"min_tier": 2,
		"signature_effect": "Pings mark Cryptic Figures and Lore chips within 2 km",
		"bonus": {"aoe_bonus": 0.50, "salvage_find": 40.0},
	},
	"ouroboros_coil": {
		"id": "ouroboros_coil",
		"name": "Ouroboros Coil",
		"gdd_base": "Charge Regulator",
		"def_id": "overdrive_cap",
		"min_tier": 3,
		"signature_effect": "Below 20% charge, regen runs backwards into damage: +1% weapon dmg per 1% charge missing",
		"bonus": {"charge_bonus": 0.30, "weapon_dmg_bonus": 0.25},
	},
}

const SET_IDS := [
	"fibonaccis_spiral", "eulers_path", "noethers_symmetry", "mandelbrots_bounds",
]

const SET_SPECS := {
	"fibonaccis_spiral": {
		"id": "fibonaccis_spiral",
		"name": "Fibonacci's Spiral",
		"hull_class": "Diver/Corvette",
		"pieces": [
			{"piece_id": "fib_dart_tube", "name": "Fibonacci Dart Tube", "gdd_base": "Dart Tube", "def_id": "pulse_laser", "bonus": {"weapon_dmg_bonus": 0.14}},
			{"piece_id": "fib_drive", "name": "Fibonacci Supercavitation Drive", "gdd_base": "Supercavitation Drive", "def_id": "overdrive_cap", "bonus": {"speed_bonus": 0.12}},
			{"piece_id": "fib_fin_graft", "name": "Fibonacci Spiral Fin Graft", "gdd_base": "Spiral Fin Graft", "def_id": "pressure_bulkhead", "bonus": {"speed_bonus": 0.08, "pressure_bonus": 1}},
			{"piece_id": "fib_charge_reg", "name": "Fibonacci Charge Regulator", "gdd_base": "Charge Regulator", "def_id": "overdrive_cap", "bonus": {"charge_bonus": 0.18}},
			{"piece_id": "fib_sonar", "name": "Fibonacci Sonar Array", "gdd_base": "Sonar Array", "def_id": "sonic_emitter", "bonus": {"aoe_bonus": 0.22}},
		],
		"bonuses": {
			2: "+1 / 1 / 2 / 3 / 5 % per piece to speed, crit, PG, charge and sonar (stacks per piece)",
			5: "Full set: every 5th torpedo spawns an 8-torpedo spiral.",
		},
	},
	"eulers_path": {
		"id": "eulers_path",
		"name": "Euler's Path",
		"hull_class": "Frigate",
		"pieces": [
			{"piece_id": "euler_lance", "name": "Euler Plasma Lance", "gdd_base": "Plasma Lance", "def_id": "pulse_laser", "bonus": {"weapon_dmg_bonus": 0.22}},
			{"piece_id": "euler_tether", "name": "Euler Arc Tether", "gdd_base": "Arc Tether", "def_id": "sonic_emitter", "bonus": {"aoe_bonus": 0.25, "stun_bonus": 0.20}},
			{"piece_id": "euler_heatsink", "name": "Euler Plasma Heatsink", "gdd_base": "Plasma Heatsink", "def_id": "overdrive_cap", "bonus": {"charge_bonus": 0.22}},
			{"piece_id": "euler_repairer", "name": "Euler Nanoweave Repairer", "gdd_base": "Nanoweave Repairer", "def_id": "shield_booster", "bonus": {"shield_bonus": 0.20}},
		],
		"bonuses": {
			2: "+15% energy dmg",
			3: "Arc chains visit every enemy exactly once",
			4: "Full set: at exactly 0% charge, the next shot is free and deals xe (2.718).",
		},
	},
	"noethers_symmetry": {
		"id": "noethers_symmetry",
		"name": "Noether's Symmetry",
		"hull_class": "any",
		"pieces": [
			{"piece_id": "noether_hardener", "name": "Noether Resonant Hardener", "gdd_base": "Resonant Hardener", "def_id": "shield_booster", "bonus": {"shield_bonus": 0.18}},
			{"piece_id": "noether_membrane", "name": "Noether Resonant Membrane", "gdd_base": "Resonant Membrane", "def_id": "shield_booster", "bonus": {"shield_bonus": 0.22}},
			{"piece_id": "noether_bulkhead", "name": "Noether Pressure Bulkhead", "gdd_base": "Pressure Bulkhead", "def_id": "pressure_bulkhead", "bonus": {"pressure_bonus": 1, "shield_bonus": 0.12}},
		],
		"bonuses": {
			2: "+10% all resists",
			3: "Full set: every resist equals your highest resist (conserved symmetry)",
		},
	},
	"mandelbrots_bounds": {
		"id": "mandelbrots_bounds",
		"name": "Mandelbrot's Bounds",
		"hull_class": "Cruiser",
		"pieces": [
			{"piece_id": "mandel_pilotfish", "name": "Mandelbrot Pilotfish Bay", "gdd_base": "Pilotfish bay", "def_id": "drone", "bonus": {"weapon_dmg_bonus": 0.18}},
			{"piece_id": "mandel_wrasse", "name": "Mandelbrot Wrasse Bay", "gdd_base": "Wrasse bay", "def_id": "drone", "bonus": {"shield_bonus": 0.18}},
			{"piece_id": "mandel_remora", "name": "Mandelbrot Remora Bay", "gdd_base": "Remora bay", "def_id": "drone", "bonus": {"salvage_find": 28.0}},
			{"piece_id": "mandel_graft", "name": "Mandelbrot Lattice Hull Graft", "gdd_base": "Lattice Hull Graft", "def_id": "pressure_bulkhead", "bonus": {"pressure_bonus": 2}},
			{"piece_id": "mandel_tagger", "name": "Mandelbrot Biolume Tagger", "gdd_base": "Biolume Tagger", "def_id": "sonic_emitter", "bonus": {"aoe_bonus": 0.30}},
		],
		"bonuses": {
			3: "+2 drone control",
			5: "Full set: drones that die respawn as two half-size drones, recursively (depth 3)",
		},
	},
}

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
	"primeite_edge": {"code": "W", "name": "Primeite Edge Lemma", "stat": "weapon_dmg_bonus", "val": 0.10, "desc": "+10% Weapon Dmg", "mineral": "primeite", "grade": "standard"},
	"cavitation_gel": {"code": "S", "name": "Cavitation Mesh Lemma", "stat": "shield_bonus", "val": 0.12, "desc": "+12% Shield", "mineral": "fibonite", "grade": "standard"},
	"thruster_coil": {"code": "V", "name": "Venturi Flow Lemma", "stat": "speed_bonus", "val": 0.08, "desc": "+8% Speed", "mineral": "fibonite", "grade": "standard"},
	"capacitor_core": {"code": "C", "name": "Capacitor Core Lemma", "stat": "charge_bonus", "val": 0.12, "desc": "+12% Charge Pool", "mineral": "eulerium", "grade": "standard"},
	"pressure_seal": {"code": "P", "name": "Trench Seal Lemma", "stat": "pressure_bonus", "val": 1, "desc": "+1 Pressure", "mineral": "mandelbrite", "grade": "standard"},
	"sonic_coil": {"code": "R", "name": "Resonance Coil Lemma", "stat": "stun_bonus", "val": 0.20, "desc": "+20% Stun", "mineral": "zetacite", "grade": "standard"},
}


static func normalize_axiom(sym: String) -> String:
	return "−" if sym == "-" else sym


static func lemma_spec(lemma_id: String) -> Dictionary:
	if LEMMA_SPECS.has(lemma_id):
		return LEMMA_SPECS[lemma_id] as Dictionary
	var parts := lemma_id.split(":", false)
	if parts.size() == 2:
		var mineral := parts[0].to_lower()
		var grade := parts[1].to_lower()
		if mineral in LEMMA_MINERALS and grade in LEMMA_GRADES:
			var mult := float(GRADE_MULT.get(grade, 1.0))
			var g_cap := grade.capitalize()
			var m_cap := mineral.capitalize()
			match mineral:
				"primeite":
					return {"code": "W", "name": "%s %s Lemma" % [g_cap, m_cap], "stat": "weapon_dmg_bonus", "val": 0.10 * mult, "desc": "+%d%% Weapon Dmg" % roundi(10.0 * mult), "mineral": mineral, "grade": grade}
				"fibonite":
					return {"code": "V", "name": "%s %s Lemma" % [g_cap, m_cap], "stat": "speed_bonus", "val": 0.08 * mult, "desc": "+%d%% Speed" % roundi(8.0 * mult), "mineral": mineral, "grade": grade}
				"eulerium":
					return {"code": "C", "name": "%s %s Lemma" % [g_cap, m_cap], "stat": "charge_bonus", "val": 0.12 * mult, "desc": "+%d%% Charge Pool" % roundi(12.0 * mult), "mineral": mineral, "grade": grade}
				"mandelbrite":
					var p_val := 1 + (1 if grade in ["flawless", "perfect"] else 0)
					return {"code": "P", "name": "%s %s Lemma" % [g_cap, m_cap], "stat": "pressure_bonus", "val": p_val, "desc": "+%d Pressure" % p_val, "mineral": mineral, "grade": grade}
				"zetacite":
					return {"code": "R", "name": "%s %s Lemma" % [g_cap, m_cap], "stat": "stun_bonus", "val": 0.20 * mult, "desc": "+%d%% Stun" % roundi(20.0 * mult), "mineral": mineral, "grade": grade}
	return {}


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon":
			return Palette.TEAL
		"magic":
			return Color(0.31, 0.70, 1.0)   # GDD §14.2 Signal Blue #4fb3ff
		"rare":
			return Color(1.0, 0.82, 0.25)   # GDD §14.2 Lumen Yellow #ffd23f
		"set":
			return Color(0.36, 1.0, 0.48)   # GDD §14.2 Kelp Green #5dff7a
		"unique":
			return Color(1.0, 0.55, 0.10)   # GDD §14.2 Molten Orange #ff8c1a
		"theorem":
			return Color(0.76, 0.56, 1.0)   # Theorem Violet-Gold
		"corrupted":
			return Color(1.0, 0.18, 0.533)  # GDD §14.2 Mindvirus Magenta #ff2e88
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


static func _eff_sf_unique(salvage_find: float) -> float:
	var sf := maxf(0.0, salvage_find)
	return (sf * 100.0) / (sf + 100.0) if sf > 0.0 else 0.0


static func roll_base_quality(rng: RandomNumberGenerator, tier: int) -> String:
	if tier >= 4:
		var r := rng.randf()
		var elite_ch := 0.15 if tier == 4 else 0.25
		if r < elite_ch:
			return "elite"
		if r < elite_ch + 0.30:
			return "tuned"
	elif tier == 3 and rng.randf() < 0.12:
		return "tuned"
	return "standard"


static func roll_rarity(
	rng: RandomNumberGenerator,
	min_rarity: String = "",
	salvage_find: float = 0.0,
	tier: int = 1
) -> String:
	if tier <= 1 or min_rarity in ["rare", "magic", "uncommon"]:
		return roll_tier1_rarity(rng, min_rarity, salvage_find, tier)
	var eff_uq := _eff_sf_unique(salvage_find)
	var uq_ch := 0.015 + 0.005 * float(mini(tier - 2, 4)) + eff_uq * 0.0005
	var set_ch := 0.025 + 0.006 * float(mini(tier - 2, 4)) + eff_uq * 0.0007
	var r := rng.randf()
	if r < uq_ch:
		return "unique"
	if r < uq_ch + set_ch:
		return "set"
	return roll_tier1_rarity(rng, min_rarity, salvage_find, tier)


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


static func _scale_bonus(bonus: Dictionary, mult: float) -> Dictionary:
	var out := _empty_bonus()
	for k in bonus.keys():
		if k == "pressure_bonus":
			out[k] = int(bonus.get(k, 0))
		else:
			out[k] = float(bonus.get(k, 0.0)) * mult
	return out


## Roll one of the 12 GDD §14.5 Unique modules.
static func roll_unique(tier: int, seed_val: int = 0, unique_id: String = "", identified: bool = true) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed_val if seed_val != 0 else int(Time.get_ticks_usec())) ^ (tier * 6131)
	var uid := unique_id
	if uid == "" or not UNIQUE_SPECS.has(uid):
		var eligible: Array[String] = []
		for k in UNIQUE_IDS:
			if int((UNIQUE_SPECS[k] as Dictionary).get("min_tier", 1)) <= maxi(1, tier):
				eligible.append(k)
		if eligible.is_empty():
			eligible = UNIQUE_IDS.duplicate()
		uid = eligible[rng.randi() % eligible.size()]
	var spec: Dictionary = UNIQUE_SPECS[uid]
	var mult := pow(1.22, float(maxi(0, tier - 1)))
	var bonus := _scale_bonus(spec.get("bonus", {}) as Dictionary, mult)
	var buy_price := int(round(1200.0 * pow(1.55, float(maxi(0, tier - 1)))))
	var nm := str(spec.name) if tier <= 1 else "[T%d] %s" % [tier, str(spec.name)]
	return {
		"def_id": str(spec.def_id),
		"unique_id": uid,
		"gdd_base": str(spec.gdd_base),
		"tier": tier,
		"rarity": "unique",
		"base_quality": "standard",
		"identified": identified,
		"crafted": false,
		"sockets_max": 0,
		"sockets": [],
		"name": nm,
		"base_name": str(spec.gdd_base),
		"prefix": "",
		"suffix": "",
		"signature_effect": str(spec.signature_effect),
		"affix_desc": str(spec.signature_effect),
		"bonus": bonus,
		"value_qb": buy_price,
		"sell_qb": maxi(50, int(round(float(buy_price) * 0.25))),
	}


## Roll a piece from one of the 4 GDD §14.6 Sets.
static func roll_set_piece(tier: int, seed_val: int = 0, set_id: String = "", piece_idx: int = -1, identified: bool = true) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed_val if seed_val != 0 else int(Time.get_ticks_usec())) ^ (tier * 5113)
	var sid: String = set_id if SET_SPECS.has(set_id) else str(SET_IDS[rng.randi() % SET_IDS.size()])
	var sspec: Dictionary = SET_SPECS[sid]
	var pieces: Array = sspec.pieces
	var pidx := piece_idx if (piece_idx >= 0 and piece_idx < pieces.size()) else (rng.randi() % pieces.size())
	var pspec: Dictionary = pieces[pidx]
	var mult := pow(1.22, float(maxi(0, tier - 1)))
	var bonus := _scale_bonus(pspec.get("bonus", {}) as Dictionary, mult)
	var buy_price := int(round(900.0 * pow(1.55, float(maxi(0, tier - 1)))))
	var nm := str(pspec.name) if tier <= 1 else "[T%d] %s" % [tier, str(pspec.name)]
	return {
		"def_id": str(pspec.def_id),
		"set_id": sid,
		"set_name": str(sspec.name),
		"piece_id": str(pspec.piece_id),
		"set_pieces_total": pieces.size(),
		"gdd_base": str(pspec.gdd_base),
		"tier": tier,
		"rarity": "set",
		"base_quality": "standard",
		"identified": identified,
		"crafted": false,
		"sockets_max": 0,
		"sockets": [],
		"name": nm,
		"base_name": str(pspec.gdd_base),
		"prefix": "",
		"suffix": "",
		"affix_desc": "%s (%s)" % [str(sspec.name), str(pspec.gdd_base)],
		"bonus": bonus,
		"value_qb": buy_price,
		"sell_qb": maxi(40, int(round(float(buy_price) * 0.25))),
	}


## Evaluate equipped Set piece counts and unlocked Set tier bonuses (GDD §14.6).
static func evaluate_set_bonuses(items: Array) -> Dictionary:
	var equipped_by_set: Dictionary = {}
	for raw in items:
		if not (raw is Dictionary):
			continue
		var it := raw as Dictionary
		var sid := str(it.get("set_id", ""))
		if sid == "" or not SET_SPECS.has(sid):
			continue
		if not equipped_by_set.has(sid):
			equipped_by_set[sid] = {}
		var pid := str(it.get("piece_id", it.get("name", "")))
		(equipped_by_set[sid] as Dictionary)[pid] = true

	var out := {}
	for sid in equipped_by_set.keys():
		var sspec: Dictionary = SET_SPECS[sid]
		var cnt := (equipped_by_set[sid] as Dictionary).size()
		var total := (sspec.pieces as Array).size()
		var bonuses_map: Dictionary = sspec.bonuses
		var active_tiers: Array[int] = []
		var active_descs: Array[String] = []
		for req in bonuses_map.keys():
			var r_int := int(req)
			if cnt >= r_int:
				active_tiers.append(r_int)
				active_descs.append(str(bonuses_map[req]))
		active_tiers.sort()
		out[sid] = {
			"name": str(sspec.name),
			"count": cnt,
			"total": total,
			"active_tiers": active_tiers,
			"full_set": cnt >= total,
			"bonuses": active_descs,
		}
	return out


## Apply Mindvirus Corruption (+40% primary stat, #ff2e88 Corrupted rarity) per GDD §7.3 & §14.2.
static func corrupt_item(item: Dictionary) -> Dictionary:
	var out := item.duplicate(true)
	var bonus: Dictionary = _empty_bonus()
	var old_bonus: Variant = out.get("bonus", {})
	if old_bonus is Dictionary:
		for k in (old_bonus as Dictionary).keys():
			bonus[k] = (old_bonus as Dictionary)[k]
	var spec := ModuleDef.get_module(str(out.get("def_id", "")))
	var boosted_any := false
	for stat_key in bonus.keys():
		if stat_key == "pressure_bonus":
			var pv := int(bonus.get(stat_key, 0))
			if pv > 0:
				bonus[stat_key] = maxi(pv + 1, roundi(float(pv) * 1.40))
				boosted_any = true
		else:
			var fv := float(bonus.get(stat_key, 0.0))
			if absf(fv) > 1e-6:
				bonus[stat_key] = fv * 1.40
				boosted_any = true
	if spec != null:
		if spec.shield_bonus > 0.0:
			bonus["shield_bonus"] = float(bonus.get("shield_bonus", 0.0)) + spec.shield_bonus * 0.40
			boosted_any = true
		if spec.speed_bonus > 0.0:
			bonus["speed_bonus"] = float(bonus.get("speed_bonus", 0.0)) + spec.speed_bonus * 0.40
			boosted_any = true
		if spec.weapon_dmg_bonus > 0.0:
			bonus["weapon_dmg_bonus"] = float(bonus.get("weapon_dmg_bonus", 0.0)) + spec.weapon_dmg_bonus * 0.40
			boosted_any = true
		if spec.charge_bonus > 0.0:
			bonus["charge_bonus"] = float(bonus.get("charge_bonus", 0.0)) + spec.charge_bonus * 0.40
			boosted_any = true
		if spec.aoe_bonus > 0.0:
			bonus["aoe_bonus"] = float(bonus.get("aoe_bonus", 0.0)) + spec.aoe_bonus * 0.40
			boosted_any = true
		if spec.stun_bonus > 0.0:
			bonus["stun_bonus"] = float(bonus.get("stun_bonus", 0.0)) + spec.stun_bonus * 0.40
			boosted_any = true
		if spec.pressure_bonus > 0:
			bonus["pressure_bonus"] = int(bonus.get("pressure_bonus", 0)) + maxi(1, roundi(float(spec.pressure_bonus) * 0.40))
			boosted_any = true
	if not boosted_any:
		bonus["weapon_dmg_bonus"] = float(bonus.get("weapon_dmg_bonus", 0.0)) + 0.40
	out["bonus"] = bonus
	out["rarity"] = "corrupted"
	out["corrupted"] = true
	out["tainted"] = true
	out["corrupted_color"] = "#ff2e88"
	out["identified"] = true
	if not str(out.get("name", "")).begins_with("Corrupted "):
		out["name"] = "Corrupted %s" % str(out.get("name", "Module"))
	var old_desc := str(out.get("affix_desc", ""))
	out["affix_desc"] = ("%s [CORRUPTED +40%%]" % old_desc) if old_desc != "" else "[CORRUPTED +40%]"
	return out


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
	var rarity := forced_rarity if forced_rarity != "" else roll_rarity(rng, min_rarity, salvage_find, tier)
	if rarity == "unique":
		return roll_unique(tier, seed_val, "", true if identified else false)
	if rarity == "set":
		return roll_set_piece(tier, seed_val, "", -1, true if identified else false)
	if rarity == "corrupted":
		var base_c := roll_module(tier, "rare" if tier >= 3 else "magic", true, seed_val, salvage_find)
		return corrupt_item(base_c)

	var def_id: String = BASE_IDS[rng.randi() % BASE_IDS.size()]
	var spec := ModuleDef.get_module(def_id)
	var base_name := spec.name if spec else def_id
	var rolled := _roll_affixes_for_rarity(rng, rarity, base_name, tier, spec.desc if spec else "")
	var qual := roll_base_quality(rng, tier)
	var qual_mult := float(BASE_QUALITY_MULT.get(qual, 1.0))
	var bonus: Dictionary = _scale_bonus(rolled.bonus as Dictionary, qual_mult)
	var nm := str(rolled.name)
	if qual != "standard":
		nm = "%s %s" % [qual.capitalize(), nm]
	var max_socks := 1 if qual == "elite" else 0
	var is_id := identified or rarity == "standard"
	return {
		"def_id": def_id,
		"tier": tier,
		"rarity": rarity,
		"base_quality": qual,
		"identified": is_id,
		"crafted": false,
		"sockets_max": max_socks,
		"sockets": [],
		"name": nm,
		"base_name": base_name,
		"prefix": rolled.prefix,
		"suffix": rolled.suffix,
		"affix_desc": rolled.affix_desc,
		"bonus": bonus,
		"value_qb": int(round(float(rolled.value_qb) * qual_mult)),
		"sell_qb": int(round(float(rolled.sell_qb) * qual_mult)),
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
		var l_str := str(lid)
		var lsp := lemma_spec(l_str)
		if lsp.is_empty():
			lsp = AXIOM_SPECS.get(normalize_axiom(l_str), {}) as Dictionary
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


## Insert a Lemma into an open socket on a crafted/socketed module (bought fixed modules reject socketing).
static func socket_lemma(item: Dictionary, lemma_id: String) -> Dictionary:
	var max_s := int(item.get("sockets_max", 0))
	if max_s <= 0:
		return {"ok": false, "reason": "Bought/fixed module has 0 sockets. Craft at Fabricator for customizable sockets."}
	var socks: Array = item.get("sockets", [])
	if socks.size() >= max_s:
		return {"ok": false, "reason": "All %d sockets already filled." % max_s}
	var spec := lemma_spec(lemma_id)
	if spec.is_empty():
		return {"ok": false, "reason": "Unknown Lemma '%s'." % lemma_id}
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
			var ax := normalize_axiom(lid)
			if AXIOM_SPECS.has(ax):
				out += "[%s]" % ax
			else:
				var lsp := lemma_spec(lid)
				var code := str(lsp.get("code", "+"))
				out += "[%s]" % code
		else:
			out += "[o]"
	return out


# ── Recursion Cube & Recursion Forge (GDD §14.7, §20.4) ──────────────────────

## Transmute 3 Lemmas of the same mineral & grade into 1 Lemma of the next grade.
static func transmute_lemmas(lemmas: Array) -> Dictionary:
	if lemmas.size() != 3:
		return {"ok": false, "reason": "Transmuting Lemmas requires exactly 3 Lemmas."}
	var first := str(lemmas[0])
	if str(lemmas[1]) != first or str(lemmas[2]) != first:
		return {"ok": false, "reason": "All 3 Lemmas must be identical."}
	var spec := lemma_spec(first)
	if spec.is_empty():
		return {"ok": false, "reason": "Unknown Lemma '%s'." % first}
	var mineral := str(spec.get("mineral", "primeite"))
	var grade := str(spec.get("grade", "standard"))
	var g_idx := LEMMA_GRADES.find(grade)
	if g_idx < 0 or g_idx >= LEMMA_GRADES.size() - 1:
		return {"ok": false, "reason": "Perfect Lemmas cannot be transmuted further."}
	var next_grade: String = LEMMA_GRADES[g_idx + 1]
	var next_id := "%s:%s" % [mineral, next_grade]
	return {
		"ok": true,
		"result": next_id,
		"mineral": mineral,
		"grade": next_grade,
		"spec": lemma_spec(next_id),
	}


## Transmute 3 identical Axioms into the next Axiom (at or beyond π requires a Lemma catalyst).
static func transmute_axioms(axioms: Array, catalyst_lemma: String = "") -> Dictionary:
	if axioms.size() != 3:
		return {"ok": false, "reason": "Transmuting Axioms requires exactly 3 Axioms."}
	var a0 := normalize_axiom(str(axioms[0]))
	if normalize_axiom(str(axioms[1])) != a0 or normalize_axiom(str(axioms[2])) != a0:
		return {"ok": false, "reason": "All 3 Axioms must match."}
	var idx := AXIOM_ORDER.find(a0)
	if idx < 0:
		return {"ok": false, "reason": "Unknown Axiom '%s'." % a0}
	if idx >= AXIOM_ORDER.size() - 1:
		return {"ok": false, "reason": "Ω is already the highest Axiom."}
	var pi_idx := AXIOM_ORDER.find("π")
	var needs_cat := idx >= pi_idx
	if needs_cat and catalyst_lemma == "":
		return {"ok": false, "reason": "Transmuting Axioms at or beyond π requires a Lemma catalyst."}
	var next_sym: String = AXIOM_ORDER[idx + 1]
	return {
		"ok": true,
		"result": next_sym,
		"used_catalyst": needs_cat,
		"spec": AXIOM_SPECS.get(next_sym, {}),
	}


## Upgrade base quality Standard -> Tuned (+12%) -> Elite (+25% & +1 socket cap).
static func upgrade_base_quality(item: Dictionary) -> Dictionary:
	var cur := str(item.get("base_quality", "standard"))
	var next_q := ""
	if cur == "standard":
		next_q = "tuned"
	elif cur == "tuned" or cur == "superior":
		next_q = "elite"
	else:
		return {"ok": false, "reason": "Item is already Elite base quality."}
	var out := item.duplicate(true)
	var ratio := float(BASE_QUALITY_MULT[next_q]) / float(BASE_QUALITY_MULT.get(cur, 1.0))
	out["bonus"] = _scale_bonus(out.get("bonus", {}) as Dictionary, ratio)
	out["base_quality"] = next_q
	if next_q == "elite":
		out["sockets_max"] = int(out.get("sockets_max", 0)) + 1
	var base_nm := str(out.get("name", "Module")).replace("Tuned ", "").replace("Elite ", "")
	out["name"] = "%s %s" % [next_q.capitalize(), base_nm]
	out["value_qb"] = int(round(float(out.get("value_qb", 100)) * ratio))
	out["sell_qb"] = int(round(float(out.get("sell_qb", 25)) * ratio))
	return {"ok": true, "item": out, "base_quality": next_q}


static func _max_sockets_cap(item: Dictionary) -> int:
	var base_cap := 3
	var sz := str(item.get("size", "")).to_lower()
	if sz == "heavy":
		base_cap = 6
	elif sz == "medium":
		base_cap = 4
	elif sz == "light":
		base_cap = 3
	else:
		var t := maxi(1, int(item.get("tier", 1)))
		base_cap = 6 if t >= 4 else (4 if t >= 2 else 3)
	if str(item.get("base_quality", "standard")) == "elite":
		base_cap += 1
	return base_cap


## Add sockets to an item via Recursion Cube / Upgrade Bench (respecting Light/Medium/Heavy + Elite cap).
static func add_socket_to_item(item: Dictionary, count: int = 1) -> Dictionary:
	if count <= 0:
		return {"ok": false, "reason": "Socket count must be positive."}
	var cur := int(item.get("sockets_max", 0))
	var cap := _max_sockets_cap(item)
	if cur >= cap:
		return {"ok": false, "reason": "Item already at max socket capacity (%d)." % cap}
	var out := item.duplicate(true)
	var next_max := mini(cap, cur + count)
	out["sockets_max"] = next_max
	out["crafted"] = true
	return {"ok": true, "item": out, "sockets_max": next_max, "added": next_max - cur}


## Insert an Axiom into a Standard/Tuned/Elite socketed base and auto-form Theorems (GDD §14.7).
static func apply_axiom(item: Dictionary, axiom_symbol: String) -> Dictionary:
	var sym := normalize_axiom(axiom_symbol)
	if not AXIOM_SPECS.has(sym):
		return {"ok": false, "reason": "Unknown Axiom '%s'." % axiom_symbol}
	var rarity := str(item.get("rarity", "standard"))
	if rarity != "standard":
		return {"ok": false, "reason": "Axiom Theorems require a Standard/Tuned/Elite base (not %s)." % rarity}
	var max_s := int(item.get("sockets_max", 0))
	var socks: Array = (item.get("sockets", []) as Array).duplicate()
	if max_s <= 0 or socks.size() >= max_s:
		return {"ok": false, "reason": "No open sockets available."}
	socks.append(sym)
	item["sockets"] = socks
	var spec: Dictionary = AXIOM_SPECS[sym]
	var bonus: Dictionary = (item.get("bonus", _empty_bonus()) as Dictionary).duplicate(true)
	var st := str(spec.stat)
	if st == "pressure_bonus":
		bonus[st] = int(bonus.get(st, 0)) + int(spec.val)
	else:
		bonus[st] = float(bonus.get(st, 0.0)) + float(spec.val)
	item["bonus"] = bonus
	var theorem := detect_theorem(item)
	if not theorem.is_empty():
		item["rarity"] = "theorem"
		item["theorem_id"] = str(theorem.id)
		item["theorem_effect"] = str(theorem.effect)
		var t_bonus: Dictionary = theorem.get("bonus", {})
		for tk in t_bonus.keys():
			if tk == "pressure_bonus":
				bonus[tk] = int(bonus.get(tk, 0)) + int(t_bonus[tk])
			else:
				bonus[tk] = float(bonus.get(tk, 0.0)) + float(t_bonus[tk])
		item["bonus"] = bonus
		var tier := maxi(1, int(item.get("tier", 1)))
		item["name"] = str(theorem.name) if tier <= 1 else "[T%d] %s" % [tier, str(theorem.name)]
		item["affix_desc"] = "%s (%s)" % [str(theorem.name), str(theorem.effect)]
		item["value_qb"] = maxi(int(item.get("value_qb", 200)), int(round(1400.0 * pow(1.55, float(tier - 1)))))
		item["sell_qb"] = maxi(50, int(round(float(item["value_qb"]) * 0.25)))
	return {"ok": true, "item": item, "axiom": sym, "theorem": theorem}


## Detect whether a socketed item matches one of the 8 GDD §14.7 Theorems in exact socket order.
static func detect_theorem(item: Dictionary) -> Dictionary:
	var rarity := str(item.get("rarity", "standard"))
	if rarity != "standard" and rarity != "theorem":
		return {}
	var max_s := int(item.get("sockets_max", 0))
	var socks: Array = item.get("sockets", [])
	if max_s <= 0 or socks.size() != max_s:
		return {}
	for tid in THEOREM_IDS:
		var spec: Dictionary = THEOREM_SPECS[tid]
		var req: Array = spec.axioms
		if req.size() != max_s:
			continue
		var matched := true
		for i in req.size():
			if normalize_axiom(str(socks[i])) != normalize_axiom(str(req[i])):
				matched = false
				break
		if matched:
			return spec.duplicate(true)
	return {}


## Recursion Forge (GDD §20.4): re-tier a module to `target_tier`, preserving affixes, sockets & history.
static func re_tier_module(item: Dictionary, target_tier: int) -> Dictionary:
	var out := item.duplicate(true)
	var old_tier := maxi(1, int(out.get("tier", 1)))
	var new_tier := maxi(old_tier, target_tier)
	if new_tier == old_tier:
		return out
	var delta := new_tier - old_tier
	var stat_scale := pow(1.22, float(delta))
	var price_scale := pow(1.55, float(delta))
	out["tier"] = new_tier
	out["re_tiered_from"] = old_tier
	out["bonus"] = _scale_bonus(out.get("bonus", _empty_bonus()) as Dictionary, stat_scale)
	var raw_name := str(out.get("name", out.get("base_name", "Module")))
	var prefix_tag := "[T%d] " % old_tier
	if raw_name.begins_with(prefix_tag):
		raw_name = raw_name.substr(prefix_tag.length())
	out["name"] = "[T%d] %s" % [new_tier, raw_name]
	out["value_qb"] = int(round(float(out.get("value_qb", 150)) * price_scale))
	out["sell_qb"] = maxi(20, int(round(float(out.get("sell_qb", 40)) * price_scale)))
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
