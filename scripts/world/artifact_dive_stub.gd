class_name ArtifactDiveStub
extends RefCounted
## M4 STUB: Artifact Dives, Run Modifiers, Substations, Restore Beacons & Jump Gates
## (GDD §5, §6.2, §7.4).
##
## This file reserves the exact data schemas and extension hooks for Milestone 4
## while keeping Tier I vertical-slice gameplay focused and uncluttered.
## To activate in M4:
##   1. Load ArtifactDef instances from enemy drops / Station Contract Board keys.
##   2. Wire ArtifactDiveController into `main.gd` to swap the disc generator from
##      Abyss DiscLayout to a seeded multi-stratum procedural artifact chamber.
##   3. Instantiate Substation nodes (2-3 services rolled from SUBSTATION_SERVICES)
##      and Jump Gate / Restore Beacon triggers per stratum.

const FRACTAL_FAMILIES := [
	"Koch", "Julia", "Menger", "Sierpinski", "Dragon",
	"Apollonian", "Hilbert", "Lorenz", "Penrose", "Cantor",
]

const FORMATIONS := ["CATACOMB", "GROTTO", "TRENCH", "SHOALS", "HALL", "LABYRINTH"]

## Pool of GDD §6.2 Substation services with relative roll weights.
const SUBSTATION_SERVICES := [
	{"id": "repair_dock", "name": "Repair Dock", "weight": 3, "min_tier": 1},
	{"id": "trading_post", "name": "Trading Post", "weight": 3, "min_tier": 1},
	{"id": "munitions_depot", "name": "Munitions Depot", "weight": 3, "min_tier": 1},
	{"id": "upgrade_bench", "name": "Upgrade Bench", "weight": 2, "min_tier": 1},
	{"id": "charge_well", "name": "Charge Well", "weight": 2, "min_tier": 1},
	{"id": "beacon_shrine", "name": "Beacon Shrine", "weight": 2, "min_tier": 1},
	{"id": "blueprint_archive", "name": "Blueprint Archive", "weight": 1, "min_tier": 1},
	{"id": "black_market", "name": "Black Market", "weight": 1, "min_tier": 3},
	{"id": "refit_cradle", "name": "Refit Cradle", "weight": 1, "min_tier": 1},
]

## GDD §5.5 Run Modifiers applied to Artifact keys.
const RUN_MODIFIERS := {
	"siren_song": {"min_tier": 3, "desc": "Julia Angler lures everywhere, hidden caches x3"},
	"kelp_labyrinth": {"min_tier": 3, "desc": "Reef density +30%, more hidden caches"},
	"mindvirus_bloom": {"min_tier": 3, "desc": "Mindvirus-enchanted enemies x3, crystals x2"},
	"silent_running": {"min_tier": 3, "desc": "Enemy detection scales with sub speed"},
	"temporal_fray": {"min_tier": 4, "desc": "Restore Beacons free, 1-min stratum timer"},
}


class ArtifactDef extends RefCounted:
	var id: String = ""
	var title: String = "MENGER CATACOMB"
	var tier: int = 1
	var fractal_family: String = "Menger"
	var topology: String = "klein_bottle"   # torus | klein_bottle | mobius | sphere
	var strata_count: int = 3
	var modifiers: Array[String] = []
	var seed_val: int = 4099
	var elite: bool = false

	static func stub_for_tier(p_tier: int, p_seed: int) -> ArtifactDef:
		var a := ArtifactDef.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = p_seed ^ (p_tier * 8191)
		a.tier = maxi(1, p_tier)
		a.seed_val = rng.randi()
		a.fractal_family = FRACTAL_FAMILIES[rng.randi() % FRACTAL_FAMILIES.size()]
		var form: String = FORMATIONS[rng.randi() % FORMATIONS.size()]
		a.title = "%s %s" % [a.fractal_family.to_upper(), form]
		a.strata_count = 3 + mini(4, p_tier)
		a.id = "art_t%d_%d" % [a.tier, abs(a.seed_val) % 1000]
		return a


## Roll 2-3 non-duplicate services for an M4 Substation node (GDD §6.2).
static func roll_substation_services(p_tier: int, p_seed: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed ^ 0x51a7b001
	var pool: Array[Dictionary] = []
	for svc: Dictionary in SUBSTATION_SERVICES:
		if int(svc.min_tier) <= p_tier:
			pool.append(svc)
	var out: Array[Dictionary] = []
	var count := 2 + (rng.randi() % 2)
	while out.size() < count and not pool.is_empty():
		var idx := rng.randi() % pool.size()
		out.append(pool[idx])
		pool.remove_at(idx)
	return out


## Create an M4 Restore Beacon snapshot record (GDD §7.4).
static func make_restore_beacon_snapshot(stratum: int, sub_pos: Vector2) -> Dictionary:
	var ml := Engine.get_main_loop()
	var g: Node = (ml as SceneTree).root.get_node_or_null("Game") if ml is SceneTree else null
	return {
		"implemented": false,
		"stratum": stratum,
		"pos_x": sub_pos.x,
		"pos_y": sub_pos.y,
		"wallet_qbits": int(g.get("wallet_qbits")) if g != null else 0,
		"cargo_minerals": (g.get("cargo_minerals") as Dictionary).duplicate(true) if g != null else {},
		"note": "M4 STUB: Restore Beacon restores run progress back to this snapshot.",
	}


## M4 STUB: Preview summary displayed on Station Contract Board while M4 is locked.
static func status_banner() -> String:
	return "[M4 ARTIFACT DIVES: STUBBED] Substations · Run Modifiers · Jump Gates · Restore Beacons"
