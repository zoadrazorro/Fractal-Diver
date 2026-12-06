extends RefCounted
## Contract Board rosters for the deeper Benthic Stations (GDD §6.1): Fibonacci (II),
## Euler (III), Mandel (IV) and Riemann (V). Station Primus (Tier I) keeps its original
## agents in `scripts/quests/contract_db.gd`.
##
## Every station has 4 Specialists (fixed names; their 5-mission chains are rolled per
## seed by ContractDB from the station's PROFILE) and 2 Generalists (hand-written chains).
## NG+ tiers reuse the station of their cycle tier: Tier VII gets Fibonacci's roster.
##
## Agent ids double as portrait role ids. `portrait` feeds AsciiPortrait's glyph face
## (badge 3 chars, visor 7, crest 13); import ASCII art for an id with
## tools/portraits/import_portrait.py to replace it.
##
## Mission row fields: type, target, subject (optional match key), title, desc,
## qb (base Qbits before tier scaling), cr (Data Crystals), rar (loot rarity or "").
## Objective types (see AgentSystem.record_event):
##   mine_ore, mine_mineral{subject=mineral id}, locks, perfect_locks, sonar,
##   explore_dist (metres from the station), pick_drop, descent,
##   kill_hostile, kill_enemy{subject=enemy id}, kill_miniboss{subject="" = any},
##   kill_mindvirus.

## What each cycle tier's discs actually offer. Every listed creature spawns ambiently on
## that tier (min_tier <= k, and nothing despawns deeper), so every chain is completable.
const PROFILES := {
	2: {
		"mineral": "fibonite",
		"fauna": ["sierpinski_ray", "hilbert_eel", "cantor_jelly"],
		"miniboss": "apollonian_grouper",
		"mindvirus": false,
	},
	3: {
		"mineral": "eulerium",
		"fauna": ["dragon_curve_squid", "julia_anglerfish", "menger_urchin"],
		"miniboss": "weierstrass_hammerhead",
		"mindvirus": true,
	},
	4: {
		"mineral": "mandelbrite",
		"fauna": ["fractal_barracuda", "penrose_crab", "lorenz_shoal"],
		"miniboss": "",
		"mindvirus": true,
	},
	5: {
		"mineral": "zetacite",
		"fauna": ["fractal_barracuda", "mindvirus_lamprey", "penrose_crab"],
		"miniboss": "",
		"mindvirus": true,
	},
}

## Plural display names for mission text.
const FAUNA_NAMES := {
	"cantor_jelly": "Cantor Jellies",
	"sierpinski_ray": "Sierpiński Mantas",
	"hilbert_eel": "Hilbert Eels",
	"apollonian_grouper": "Apollonian Grouper",
	"dragon_curve_squid": "Dragon-Curve Squid",
	"menger_urchin": "Menger Urchins",
	"julia_anglerfish": "Julia Anglerfish",
	"mindvirus_lamprey": "Mindvirus Lampreys",
	"lorenz_shoal": "Lorenz Shoal fish",
	"penrose_crab": "Penrose Crabs",
	"fractal_barracuda": "Fractal Barracuda",
	"weierstrass_hammerhead": "Weierstrass Hammerhead",
}

## Older managers that spawn the same creature under a different id. Kills are reported
## under the canonical id so either one counts.
const ENEMY_ALIASES := {
	"menger_cube": "menger_urchin",
	"julia_angler": "julia_anglerfish",
}

const ROSTERS := {
	2: {
		"station": "FIBONACCI",
		"specialists": [
			{"id": "fib_mining", "name": "Foreman Ilse", "title": "Extraction Specialist", "kind": "mining",
				"portrait": {"badge": "[M]", "visor": "(@)-(@)", "crest": " .==(1123)==.", "accent": "amber", "trim": "foam", "crest_char": "@"}},
			{"id": "fib_combat", "name": "Tactical Brann", "title": "Suppressive Specialist", "kind": "combat",
				"portrait": {"badge": "[X]", "visor": ">=@=@=<", "crest": " ./~=====~\\. ", "accent": "amber", "trim": "teal", "crest_char": "/"}},
			{"id": "fib_survey", "name": "Surveyor Pell", "title": "Telemetry Specialist", "kind": "survey",
				"portrait": {"badge": "[S]", "visor": "(o)~(o)", "crest": " .-@-=*=-@-. ", "accent": "foam", "trim": "teal", "crest_char": "@"}},
			{"id": "fib_salvage", "name": "Salvager Yusa", "title": "Logistics Specialist", "kind": "salvage",
				"portrait": {"badge": "[+]", "visor": "[@]:[@]", "crest": " .__=@=@=__. ", "accent": "amber", "trim": "violet", "crest_char": "_"}},
		],
		"generalists": [
			{"id": "fib_harbor", "name": "Harbormaster Vance", "title": "Spiral Harbormaster",
				"portrait": {"badge": "[H]", "visor": "[o]=[o]", "crest": " .-=@===@=-. ", "accent": "foam", "trim": "amber", "crest_char": "="},
				"missions": [
					{"type": "mine_mineral", "subject": "fibonite", "target": 8, "title": "Harbor: Golden Ballast 1/5",
						"desc": "Mine 8 Fibonite so the docking spiral's ballast rings stay in ratio.", "qb": 140, "cr": 0, "rar": ""},
					{"type": "kill_enemy", "subject": "sierpinski_ray", "target": 3, "title": "Harbor: Manta Lanes 2/5",
						"desc": "Drive off 3 Sierpiński Mantas dashing through the approach spiral.", "qb": 190, "cr": 0, "rar": ""},
					{"type": "explore_dist", "target": 750, "title": "Harbor: Outer Whorl 3/5",
						"desc": "Ride the gyre 750 m out from Fibonacci and mark the outer whorl.", "qb": 240, "cr": 0, "rar": "uncommon"},
					{"type": "kill_enemy", "subject": "hilbert_eel", "target": 2, "title": "Harbor: Coil Breakers 4/5",
						"desc": "Kill 2 Hilbert Eels coiling across the inbound channels.", "qb": 310, "cr": 1, "rar": ""},
					{"type": "kill_miniboss", "subject": "apollonian_grouper", "target": 1, "title": "Harbor Finale: The Packed Circle 5/5",
						"desc": "Slay the Apollonian Grouper that has claimed the spiral's eye.", "qb": 520, "cr": 1, "rar": "magic"},
				]},
			{"id": "fib_curator", "name": "Curator Aurelia", "title": "Golden Ratio Curator",
				"portrait": {"badge": "[G]", "visor": "(o) (o)", "crest": " .-~1.618~-. ", "accent": "teal", "trim": "violet", "crest_char": "~"},
				"missions": [
					{"type": "sonar", "target": 5, "title": "Curator: Phyllotaxis 1/5",
						"desc": "Ping sonar 5 times to sample the reef's seed-head spirals.", "qb": 120, "cr": 0, "rar": ""},
					{"type": "locks", "target": 3, "title": "Curator: Harmonic Seams 2/5",
						"desc": "Complete 3 Phase-Locks; each resonance confirms a ratio.", "qb": 180, "cr": 0, "rar": ""},
					{"type": "perfect_locks", "target": 1, "title": "Curator: The Golden Cut 3/5",
						"desc": "Land 1 perfect Phase-Lock: the golden cut, nothing wasted.", "qb": 240, "cr": 0, "rar": "uncommon"},
					{"type": "descent", "target": 1, "title": "Curator: Deeper Terms 4/5",
						"desc": "Dive a Trench and finish the Descent to read the sequence further down.", "qb": 320, "cr": 1, "rar": ""},
					{"type": "mine_mineral", "subject": "fibonite", "target": 24, "title": "Curator Finale: The Next Term 5/5",
						"desc": "Deliver 24 Fibonite to finish the station's living ratio sculpture.", "qb": 540, "cr": 2, "rar": "magic"},
				]},
		],
	},
	3: {
		"station": "EULER",
		"specialists": [
			{"id": "eul_mining", "name": "Foreman Dace", "title": "Extraction Specialist", "kind": "mining",
				"portrait": {"badge": "[M]", "visor": "(e)-(e)", "crest": " .==[2.718]=.", "accent": "amber", "trim": "foam", "crest_char": "#"}},
			{"id": "eul_combat", "name": "Tactical Imre", "title": "Suppressive Specialist", "kind": "combat",
				"portrait": {"badge": "[X]", "visor": "<=>X<=>", "crest": " ./-=<*>=-\\. ", "accent": "amber", "trim": "teal", "crest_char": "/"}},
			{"id": "eul_survey", "name": "Surveyor Quill", "title": "Telemetry Specialist", "kind": "survey",
				"portrait": {"badge": "[S]", "visor": "(+)-(+)", "crest": "|.-o-o-o-o-.|", "accent": "foam", "trim": "teal", "crest_char": "|"}},
			{"id": "eul_salvage", "name": "Salvager Moth", "title": "Logistics Specialist", "kind": "salvage",
				"portrait": {"badge": "[+]", "visor": "[x]:[x]", "crest": " .__=V=V=__. ", "accent": "amber", "trim": "violet", "crest_char": "_"}},
		],
		"generalists": [
			{"id": "eul_quarantine", "name": "Officer Arkwright", "title": "Quarantine Officer",
				"portrait": {"badge": "[Q]", "visor": "[+]-[+]", "crest": " .-=[ + ]=-. ", "accent": "foam", "trim": "teal", "crest_char": "+"},
				"missions": [
					{"type": "sonar", "target": 4, "title": "Quarantine: Clean Echoes 1/5",
						"desc": "Ping sonar 4 times to scan the gardens for infected signatures.", "qb": 140, "cr": 0, "rar": ""},
					{"type": "kill_enemy", "subject": "julia_anglerfish", "target": 2, "title": "Quarantine: False Lights 2/5",
						"desc": "Kill 2 Julia Anglerfish luring divers off the lit channels.", "qb": 200, "cr": 0, "rar": ""},
					{"type": "kill_mindvirus", "target": 2, "title": "Quarantine: Containment 3/5",
						"desc": "Destroy 2 Mindvirus-infected creatures before their spores spread.", "qb": 260, "cr": 0, "rar": "uncommon"},
					{"type": "kill_enemy", "subject": "mindvirus_lamprey", "target": 2, "title": "Quarantine: Lamprey Purge 4/5",
						"desc": "Purge 2 Mindvirus Lampreys draining divers' hulls in the dark.", "qb": 330, "cr": 1, "rar": ""},
					{"type": "kill_miniboss", "subject": "weierstrass_hammerhead", "target": 1, "title": "Quarantine Finale: Patient Zero 5/5",
						"desc": "Bring down the Weierstrass Hammerhead carrying the bloom's source strain.", "qb": 560, "cr": 2, "rar": "magic"},
				]},
			{"id": "eul_cartographer", "name": "Cartographer Vell", "title": "Graph Cartographer",
				"portrait": {"badge": "[G]", "visor": "(o)-(o)", "crest": " o--o--o--o  ", "accent": "teal", "trim": "violet", "crest_char": "o"},
				"missions": [
					{"type": "explore_dist", "target": 700, "title": "Cartographer: First Vertex 1/5",
						"desc": "Reach 700 m from Euler and fix the first vertex of the garden graph.", "qb": 130, "cr": 0, "rar": ""},
					{"type": "locks", "target": 3, "title": "Cartographer: Edge Weights 2/5",
						"desc": "Complete 3 Phase-Locks to weigh the seams between vertices.", "qb": 190, "cr": 0, "rar": ""},
					{"type": "kill_enemy", "subject": "menger_urchin", "target": 2, "title": "Cartographer: Blocked Bridges 3/5",
						"desc": "Clear 2 Menger Urchins squatting on the garden's bridges.", "qb": 250, "cr": 0, "rar": "uncommon"},
					{"type": "descent", "target": 1, "title": "Cartographer: Seven Bridges 4/5",
						"desc": "Dive a Trench and finish the Descent: no path crosses every bridge once.", "qb": 330, "cr": 1, "rar": ""},
					{"type": "mine_mineral", "subject": "eulerium", "target": 24, "title": "Cartographer Finale: The Identity 5/5",
						"desc": "Deliver 24 Eulerium to close the station's identity lattice.", "qb": 560, "cr": 2, "rar": "magic"},
				]},
		],
	},
	4: {
		"station": "MANDEL",
		"specialists": [
			{"id": "man_mining", "name": "Foreman Greta", "title": "Extraction Specialist", "kind": "mining",
				"portrait": {"badge": "[M]", "visor": "(%)-(%)", "crest": " .==[z2+c]==.", "accent": "amber", "trim": "foam", "crest_char": "%"}},
			{"id": "man_combat", "name": "Tactical Vasko", "title": "Suppressive Specialist", "kind": "combat",
				"portrait": {"badge": "[X]", "visor": "<<=X=>>", "crest": " ./=>>|<<=\\. ", "accent": "amber", "trim": "teal", "crest_char": "/"}},
			{"id": "man_survey", "name": "Surveyor Lumen", "title": "Telemetry Specialist", "kind": "survey",
				"portrait": {"badge": "[S]", "visor": "(#)-(#)", "crest": "|.-[#][#]-.| ", "accent": "foam", "trim": "teal", "crest_char": "#"}},
			{"id": "man_salvage", "name": "Salvager Corwin", "title": "Logistics Specialist", "kind": "salvage",
				"portrait": {"badge": "[+]", "visor": "[#]:[#]", "crest": " .__=[#]=__. ", "accent": "amber", "trim": "violet", "crest_char": "_"}},
		],
		"generalists": [
			{"id": "man_overseer", "name": "Overseer Brenner", "title": "Recursion Overseer",
				"portrait": {"badge": "[R]", "visor": "[O]=[O]", "crest": " .-=(o(O)o)=.", "accent": "foam", "trim": "amber", "crest_char": "="},
				"missions": [
					{"type": "mine_mineral", "subject": "mandelbrite", "target": 8, "title": "Overseer: Bulb Samples 1/5",
						"desc": "Mine 8 Mandelbrite so the halls' recursion furnaces can iterate.", "qb": 150, "cr": 0, "rar": ""},
					{"type": "kill_enemy", "subject": "fractal_barracuda", "target": 4, "title": "Overseer: Band Breaker 2/5",
						"desc": "Break a Barracuda band: kill 4 Fractal Barracuda before they encircle you.", "qb": 210, "cr": 0, "rar": ""},
					{"type": "kill_enemy", "subject": "penrose_crab", "target": 2, "title": "Overseer: Aperiodic Shells 3/5",
						"desc": "Crack 2 Penrose Crabs. Switch damage types: they adapt to the one you use.", "qb": 280, "cr": 0, "rar": "uncommon"},
					{"type": "kill_mindvirus", "target": 3, "title": "Overseer: Sterile Halls 4/5",
						"desc": "Destroy 3 Mindvirus-infected creatures nesting in the furnace halls.", "qb": 350, "cr": 1, "rar": ""},
					{"type": "kill_miniboss", "target": 1, "title": "Overseer Finale: Iteration Limit 5/5",
						"desc": "Kill a Peano Hydra, Collatz Cuttlefish or Weierstrass Hammerhead stalking the halls.", "qb": 600, "cr": 2, "rar": "rare"},
				]},
			{"id": "man_archivist", "name": "Archivist Noor", "title": "Hall Archivist",
				"portrait": {"badge": "[A]", "visor": "(O)=(O)", "crest": " .-[]=[]=[]. ", "accent": "teal", "trim": "violet", "crest_char": "]"},
				"missions": [
					{"type": "sonar", "target": 6, "title": "Archivist: Echo Chambers 1/5",
						"desc": "Ping sonar 6 times to map the hollow rooms of the Menger halls.", "qb": 140, "cr": 0, "rar": ""},
					{"type": "kill_enemy", "subject": "lorenz_shoal", "target": 4, "title": "Archivist: Strange Attractor 2/5",
						"desc": "Thin out 4 Lorenz Shoal fish; area weapons cut through their butterfly paths.", "qb": 200, "cr": 0, "rar": ""},
					{"type": "explore_dist", "target": 900, "title": "Archivist: Far Gallery 3/5",
						"desc": "Reach the far gallery, 900 m out from Mandel, and log its geometry.", "qb": 270, "cr": 0, "rar": "uncommon"},
					{"type": "perfect_locks", "target": 2, "title": "Archivist: Self-Similar Cuts 4/5",
						"desc": "Land 2 perfect Phase-Locks; the archive only accepts flawless samples.", "qb": 350, "cr": 1, "rar": ""},
					{"type": "mine_mineral", "subject": "mandelbrite", "target": 30, "title": "Archivist Finale: The Set Boundary 5/5",
						"desc": "Deliver 30 Mandelbrite to trace the boundary of the set in the archive vault.", "qb": 600, "cr": 2, "rar": "rare"},
				]},
		],
	},
	5: {
		"station": "RIEMANN",
		"specialists": [
			{"id": "rie_mining", "name": "Foreman Odile", "title": "Extraction Specialist", "kind": "mining",
				"portrait": {"badge": "[M]", "visor": "(z)-(z)", "crest": " .==[Z(s)]==.", "accent": "amber", "trim": "foam", "crest_char": "#"}},
			{"id": "rie_combat", "name": "Tactical Rhys", "title": "Suppressive Specialist", "kind": "combat",
				"portrait": {"badge": "[X]", "visor": "<-=X=->", "crest": " ./--=!=--\\. ", "accent": "amber", "trim": "teal", "crest_char": "/"}},
			{"id": "rie_survey", "name": "Surveyor Calla", "title": "Telemetry Specialist", "kind": "survey",
				"portrait": {"badge": "[S]", "visor": "(.)-(.)", "crest": "|.-- 1/2 --.|", "accent": "foam", "trim": "teal", "crest_char": "|"}},
			{"id": "rie_salvage", "name": "Salvager Brisk", "title": "Logistics Specialist", "kind": "salvage",
				"portrait": {"badge": "[+]", "visor": "[.]:[.]", "crest": " .__=...=__. ", "accent": "amber", "trim": "violet", "crest_char": "_"}},
		],
		"generalists": [
			{"id": "rie_warden", "name": "Void Warden Marr", "title": "Hadal Void Warden",
				"portrait": {"badge": "[W]", "visor": "[#]-[#]", "crest": " /\\=======/\\ ", "accent": "foam", "trim": "amber", "crest_char": "="},
				"missions": [
					{"type": "kill_hostile", "target": 10, "title": "Warden: Hadal Picket 1/5",
						"desc": "Kill 10 hostiles probing the station's outer picket line.", "qb": 150, "cr": 0, "rar": ""},
					{"type": "kill_enemy", "subject": "mindvirus_lamprey", "target": 3, "title": "Warden: Leech Line 2/5",
						"desc": "Burn off 3 Mindvirus Lampreys before they latch onto the station's hull.", "qb": 220, "cr": 0, "rar": ""},
					{"type": "kill_mindvirus", "target": 4, "title": "Warden: Bloom Front 3/5",
						"desc": "Destroy 4 Mindvirus-infected creatures riding the bloom front.", "qb": 290, "cr": 0, "rar": "uncommon"},
					{"type": "kill_enemy", "subject": "fractal_barracuda", "target": 5, "title": "Warden: Band of the Void 4/5",
						"desc": "Rout a void-hardened band: kill 5 Fractal Barracuda.", "qb": 370, "cr": 1, "rar": ""},
					{"type": "kill_miniboss", "target": 1, "title": "Warden Finale: Nontrivial Zero 5/5",
						"desc": "Kill the hadal miniboss hunting the void: a Hydra, Cuttlefish or Hammerhead.", "qb": 640, "cr": 2, "rar": "rare"},
				]},
			{"id": "rie_oracle", "name": "Oracle Teodor", "title": "Zeta Oracle",
				"portrait": {"badge": "[Z]", "visor": "(z) (z)", "crest": " .-~1/2+it~-.", "accent": "teal", "trim": "violet", "crest_char": "~"},
				"missions": [
					{"type": "sonar", "target": 8, "title": "Oracle: Listening to the Void 1/5",
						"desc": "Ping sonar 8 times and let the void answer.", "qb": 140, "cr": 0, "rar": ""},
					{"type": "mine_mineral", "subject": "zetacite", "target": 10, "title": "Oracle: The Critical Strip 2/5",
						"desc": "Mine 10 Zetacite; each shard rings at a zero of the function.", "qb": 220, "cr": 0, "rar": ""},
					{"type": "explore_dist", "target": 1000, "title": "Oracle: The Line at One Half 3/5",
						"desc": "Fly 1,000 m out from Riemann and walk the critical line.", "qb": 290, "cr": 0, "rar": "uncommon"},
					{"type": "descent", "target": 1, "title": "Oracle: Below the Strip 4/5",
						"desc": "Dive a Trench and finish the Descent into the hadal dark.", "qb": 370, "cr": 1, "rar": ""},
					{"type": "mine_mineral", "subject": "zetacite", "target": 30, "title": "Oracle Finale: Every Zero on the Line 5/5",
						"desc": "Deliver 30 Zetacite so the Oracle can prove the last zero lies on the line.", "qb": 660, "cr": 3, "rar": "rare"},
				]},
		],
	},
}


## The roster for a cycle tier (2..5), or {} for Tier I (Primus uses ContractDB's own defs).
static func roster_for(cycle_tier: int) -> Dictionary:
	return ROSTERS.get(cycle_tier, {})


## Glyph-portrait config for a deeper-station agent id, or {} if the id isn't one.
static func portrait_config(agent_id: String) -> Dictionary:
	for k in ROSTERS:
		var r: Dictionary = ROSTERS[k]
		for group in ["specialists", "generalists"]:
			for ag in r[group]:
				if str(ag.id) == agent_id:
					var cfg: Dictionary = (ag.portrait as Dictionary).duplicate()
					cfg["tag"] = str(ag.name).to_upper()
					return cfg
	return {}


static func fauna_name(enemy_id: String) -> String:
	return str(FAUNA_NAMES.get(enemy_id, enemy_id.capitalize()))


static func canonical_enemy(enemy_id: String) -> String:
	return str(ENEMY_ALIASES.get(enemy_id, enemy_id))
