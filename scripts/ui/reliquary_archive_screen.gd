extends Control
## Metafractal Reliquary, Lore Archive, Bestiary Codex & Singularity / NG+ Terminal
## (GDD §18.2, §19.1–19.5, §21, §23). Toggled by [K] ("codex") or open()/close()/toggle().

signal closed
signal aleph_run_requested
signal singularity_tier_warp_requested(target_tier: int)
signal singularity_artifact_warp_requested(art_idx: int)
signal ng_plus_requested

const LoreReliquaryScript := preload("res://scripts/world/lore_reliquary.gd")
const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")

const TABS := ["RELIQUARY 10x10", "LORE ARCHIVE", "BESTIARY CODEX", "SINGULARITY / NG+"]
const TAB_RELIQUARY := 0
const TAB_LORE := 1
const TAB_BESTIARY := 2
const TAB_SINGULARITY := 3

const COL_CAT_ABYSS := Palette.TEAL
const COL_CAT_ARTIFACT := Color("#ff7e47")   # Coral / Amber
const COL_CAT_BESTIARY := Color("#5dff9e")   # Mint
const COL_CAT_RIDDLE := Color("#ffd23f")     # Gold
const COL_CAT_SEED := Color("#ff2e88")       # Seed / Mindvirus Magenta (#ff2e88)
const COL_MINDVIRUS := Color("#ff2e88")

const LORE_FILTERS: Array[Dictionary] = [
	{"tier": 0, "label": "ALL"},
	{"tier": 1, "label": "T1 Fib"},
	{"tier": 2, "label": "T2 Pi-ku"},
	{"tier": 3, "label": "T3 Golden"},
	{"tier": 4, "label": "T4 Sestina"},
	{"tier": 5, "label": "T5 Mirror"},
	{"tier": 6, "label": "Seed Ouroboros"},
]

const HULL_SKIN_SPECS: Array[Dictionary] = [
	{"id": "default", "label": "DEFAULT", "desc": "Standard Surveyor hull livery."},
	{"id": "explorer", "label": "EXPLORER", "desc": "Requires Explorer rank (Alignment <= -61)."},
	{"id": "outlaw", "label": "OUTLAW", "desc": "Requires Outlaw rank (Alignment >= +61)."},
	{"id": "aleph", "label": "ALEPH", "desc": "Unlocks on ALEPH-NULL clear (all hull glyphs -> ℵ)."},
]

const BESTIARY_SPECS: Array[Dictionary] = [
	{
		"id": "koch_krill", "aliases": [],
		"name": "Koch Krill", "class_label": "Swarm", "tier_label": "Tier I",
		"threat": "LOW (Swarm Nuisance)", "dmg_type": "Kinetic",
		"resists": "None",
		"weaknesses": "Thermal, AoE (Julia Projector, Depth Charges, Resonance cone)",
		"behavior": "Snowflake-outline swarmers called by drilling noise; older krill gain Koch iterations and bite harder.",
		"drops": "Primeite flecks", "is_mindvirus": false,
	},
	{
		"id": "cantor_jelly", "aliases": [],
		"name": "Cantor Jelly", "class_label": "Common", "tier_label": "Tier I",
		"threat": "LOW-MODERATE", "dmg_type": "Ionic",
		"resists": "Kinetic (splits faster)",
		"weaknesses": "Thermal",
		"behavior": "Drifting Cantor-dust bell. Splits into 1/3 and 1/9 pairs on hit; Thermal burns it whole.",
		"drops": "Primeite, Charge Cells", "is_mindvirus": false,
	},
	{
		"id": "logarithmic_nautilus", "aliases": ["nautilus"],
		"name": "Logarithmic Nautilus", "class_label": "Common", "tier_label": "Tier I",
		"threat": "MODERATE", "dmg_type": "Kinetic",
		"resists": "Kinetic (spiral shell)",
		"weaknesses": "Resonance",
		"behavior": "Tightens its logarithmic spiral to telegraph a high-speed ram. Resonance cracks the shell.",
		"drops": "Primeite, Fibonite", "is_mindvirus": false,
	},
	{
		"id": "l_system_siphonophore", "aliases": [],
		"name": "L-System Siphonophore", "class_label": "Common", "tier_label": "Tier II",
		"threat": "MODERATE", "dmg_type": "Ionic",
		"resists": "Thermal",
		"weaknesses": "Kinetic (destroy amber root node)",
		"behavior": "Shooting tendrils buds two faster whips via L-system recursion. Target the root core to collapse the colony.",
		"drops": "Fibonite", "is_mindvirus": false,
	},
	{
		"id": "sierpinski_manta", "aliases": ["sierpinski_ray"],
		"name": "Sierpinski Manta", "class_label": "Common", "tier_label": "Tier II",
		"threat": "MODERATE", "dmg_type": "Kinetic",
		"resists": "Ionic",
		"weaknesses": "Resonance",
		"behavior": "Dashes in straight lines while subdividing its wings into damaging wireframe afterimages.",
		"drops": "Fibonite, Modules", "is_mindvirus": false,
	},
	{
		"id": "hilbert_eel", "aliases": [],
		"name": "Hilbert Eel", "class_label": "Elite-Common", "tier_label": "Tier II",
		"threat": "HIGH (Constrictor)", "dmg_type": "Kinetic (constrict)",
		"resists": "Thermal",
		"weaknesses": "Ionic",
		"behavior": "Traces a space-filling Hilbert coil around the sub before constricting. Break free with Burst Ballast or head hits.",
		"drops": "Fibonite, Eulerium", "is_mindvirus": false,
	},
	{
		"id": "dragon_curve_squid", "aliases": [],
		"name": "Dragon-Curve Squid", "class_label": "Common", "tier_label": "Tier III",
		"threat": "HIGH", "dmg_type": "Thermal (boiling ink)",
		"resists": "Resonance",
		"weaknesses": "Kinetic (flank)",
		"behavior": "Folds tentacles along a dragon curve to shield one flank while spraying sonar-blocking boiling ink.",
		"drops": "Eulerium", "is_mindvirus": false,
	},
	{
		"id": "menger_urchin", "aliases": ["menger_cube"],
		"name": "Menger Urchin", "class_label": "Turret", "tier_label": "Tier III",
		"threat": "HIGH", "dmg_type": "Kinetic",
		"resists": "Kinetic, Thermal",
		"weaknesses": "Resonance",
		"behavior": "Stationary sponge-cube turret guarding deposits; fires spine volleys through rotating Menger holes.",
		"drops": "Eulerium, Geodes", "is_mindvirus": false,
	},
	{
		"id": "julia_anglerfish", "aliases": ["julia_angler"],
		"name": "Julia Anglerfish", "class_label": "Ambusher", "tier_label": "Tier III",
		"threat": "HIGH (Stealth)", "dmg_type": "Thermal",
		"resists": "Ionic",
		"weaknesses": "Kinetic (reveal with Sonar)",
		"behavior": "Cloaked ambusher dangling a hypnotic Julia-set lure that mimics a Data Crystal deposit.",
		"drops": "Eulerium, Data Crystals", "is_mindvirus": false,
	},
	{
		"id": "mindvirus_lamprey", "aliases": [],
		"name": "Mindvirus Lamprey", "class_label": "Hunter", "tier_label": "Tier III",
		"threat": "SEVERE (Hull Infection)", "dmg_type": "Entropic (drain)",
		"resists": "Ionic",
		"weaknesses": "Thermal",
		"behavior": "Born infected. Latches onto your hull to drain Engine Charge and Logic; Mindvirus kills devour fitted hulls.",
		"drops": "Mindvirus Spores", "is_mindvirus": true,
	},
	{
		"id": "lorenz_shoal", "aliases": [],
		"name": "Lorenz Shoal", "class_label": "Swarm", "tier_label": "Tier IV",
		"threat": "HIGH", "dmg_type": "Kinetic",
		"resists": "Chaotic dodge vs single-target",
		"weaknesses": "AoE, Resonance",
		"behavior": "Darts along a butterfly strange attractor, evading single shots while overwhelming shields.",
		"drops": "Mandelbrite", "is_mindvirus": false,
	},
	{
		"id": "penrose_crab", "aliases": [],
		"name": "Penrose Crab", "class_label": "Tank", "tier_label": "Tier IV",
		"threat": "HIGH", "dmg_type": "Kinetic",
		"resists": "Adaptive (+10% per repeated hit type)",
		"weaknesses": "Entropic, Ionic (rotate damage types)",
		"behavior": "Aperiodically tiled shell adapts to repeated damage types. Entropic damage bypasses half its adaptation.",
		"drops": "Mandelbrite, Elite Plating", "is_mindvirus": false,
	},
	{
		"id": "fractal_barracuda", "aliases": [],
		"name": "Fractal Barracuda", "class_label": "Pack Hunter", "tier_label": "Tier IV",
		"threat": "SEVERE", "dmg_type": "Kinetic",
		"resists": "Thermal",
		"weaknesses": "Ionic (Arc Tether), Depth Charges",
		"behavior": "Roams in bands of 5-9. Encircles targets before darting in sequence; Arc Tether chains across the pack.",
		"drops": "Mandelbrite, Modules", "is_mindvirus": false,
	},
	{
		"id": "apollonian_grouper", "aliases": [],
		"name": "Apollonian Grouper", "class_label": "Miniboss", "tier_label": "Tier I-II",
		"threat": "BOSS-CLASS", "dmg_type": "Kinetic",
		"resists": "Kinetic",
		"weaknesses": "Resonance",
		"behavior": "Circle-packed grouper spawning smaller circle-fish from interstitial gaps; clearing spawns shrinks it.",
		"drops": "Shallows Cache / Artifact (I-II)", "is_mindvirus": false,
	},
	{
		"id": "weierstrass_hammerhead", "aliases": [],
		"name": "Weierstrass Hammerhead", "class_label": "Miniboss", "tier_label": "Tier III",
		"threat": "BOSS-CLASS", "dmg_type": "Kinetic",
		"resists": "Thermal",
		"weaknesses": "Kinetic (Anchor Hook pins it)",
		"behavior": "Moves on a nowhere-differentiable twitching path. Pin it with an Anchor Hook to expose the hammer core.",
		"drops": "Artifact (III), Data Crystals", "is_mindvirus": false,
	},
	{
		"id": "peano_hydra", "aliases": [],
		"name": "Peano Hydra", "class_label": "Miniboss", "tier_label": "Tier IV",
		"threat": "BOSS-CLASS", "dmg_type": "Ionic + Thermal",
		"resists": "Ionic",
		"weaknesses": "Thermal on severed stumps",
		"behavior": "Severed heads regrow in pairs unless cauterized with Thermal within 3 s; three sealed stumps expose its core.",
		"drops": "Artifact (IV), Elite Modules", "is_mindvirus": false,
	},
	{
		"id": "collatz_cuttlefish", "aliases": [],
		"name": "Collatz Cuttlefish", "class_label": "Miniboss", "tier_label": "Tier IV",
		"threat": "BOSS-CLASS", "dmg_type": "Alternating",
		"resists": "State-flipped (Odd vs Even)",
		"weaknesses": "Counter-type (strike as n approaches 1)",
		"behavior": "Follows 3n+1: Odd triples size and aggression, Even halves and cloaks. Vulnerable near n = 1.",
		"drops": "Artifact (IV/V), Mandelbrite", "is_mindvirus": false,
	},
	{
		"id": "mandelbrot_leviathan", "aliases": [],
		"name": "Mandelbrot Leviathan", "class_label": "Boss (Roaming)", "tier_label": "Tier III",
		"threat": "EXTREME", "dmg_type": "Kinetic + Resonance",
		"resists": "High All",
		"weaknesses": "Core Strikes, Anchor Hook",
		"behavior": "Hunts across the entire run while warping space. Shed bulbs spawn minions; Anchor Hook stops healing dives.",
		"drops": "Artifact (III/IV), Legendary Crystal", "is_mindvirus": false,
	},
	{
		"id": "voidwhale_matriarch", "aliases": [],
		"name": "Voidwhale Matriarch", "class_label": "Boss", "tier_label": "Tier V",
		"threat": "EXTREME", "dmg_type": "Entropic",
		"resists": "Entropic",
		"weaknesses": "Resonance, Harpoon Tether",
		"behavior": "Pod remains neutral during careful Voidic Gas siphoning. Over-siphoning wakes darkness booms and gravity wells.",
		"drops": "Voidic Gas, Artifact (V), Voidic Blueprints", "is_mindvirus": false,
	},
	{
		"id": "the_diver_below", "aliases": [],
		"name": "The Diver Below", "class_label": "Final Boss", "tier_label": "The Seed (10,000 m)",
		"threat": "APEX", "dmg_type": "Mirrors Player",
		"resists": "Mirrors Player",
		"weaknesses": "Its Pilot (Echo / Mirror / Recursion)",
		"behavior": "2.4x mirrored Diver silhouette anchored at 10,000 m across Echo, Mirror, and Recursion phases.",
		"drops": "Seed Relic, NG+ Recursion", "is_mindvirus": false,
	},
	{
		"id": "aleph_heart", "aliases": [],
		"name": "ALEPH, Metafractal Heart", "class_label": "Secret Boss", "tier_label": "ALEPH-NULL (Stratum 9)",
		"threat": "TRANSCENDENT", "dmg_type": "Multi-Archetype + Entropic",
		"resists": "Adaptive Metafractal",
		"weaknesses": "Phase-matched counters, Thermal / Resonance",
		"behavior": "Built from all 100 Cryptic Figures and innately Mindvirus-infected; cycles Kraken, Leviathan, Voidwhale, and Diver phases every 12 s.",
		"drops": "Singularity Drive, Aleph Skin, Lore #89, Elite Loot", "is_mindvirus": true,
	},
]

var blocked_nodes: Array[Control] = []
var active_tab := TAB_RELIQUARY
var selected_fig_idx := 0
var lore_tier_filter := 0
var selected_lore_idx := 0
var selected_bestiary_idx := 0
var selected_sing_action_idx := 0

var _paused_by_me := false
var _font: Font
var _flash := ""
var _scrolls: Dictionary = {}
var _scroll_zones: Array[Dictionary] = []
var _click_actions: Array[Dictionary] = []
var _sing_actions: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = _resolve_font()
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _resolve_font() -> Font:
	if _font != null:
		return _font
	var pal := get_node_or_null("/root/Palette")
	if pal != null:
		var f: Variant = pal.get("mono_font")
		if f is Font:
			_font = f as Font
			return _font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"DejaVu Sans Mono", "Liberation Mono", "Noto Sans Mono",
		"Ubuntu Mono", "Consolas", "Courier New", "monospace",
	])
	_font = sf
	return _font


func _game() -> Node:
	var tree := get_tree()
	return tree.root.get_node_or_null("Game") if tree != null else null


func _g_dict(prop: String) -> Dictionary:
	var g := _game()
	if g == null:
		return {}
	var v: Variant = g.get(prop)
	return v as Dictionary if v is Dictionary else {}


func _g_arr(prop: String) -> Array:
	var g := _game()
	if g == null:
		return []
	var v: Variant = g.get(prop)
	return v as Array if v is Array else []


func _g_int(prop: String, fallback: int = 0) -> int:
	var g := _game()
	if g == null:
		return fallback
	var v: Variant = g.get(prop)
	return int(v) if v != null else fallback


func _g_float(prop: String, fallback: float = 0.0) -> float:
	var g := _game()
	if g == null:
		return fallback
	var v: Variant = g.get(prop)
	return float(v) if v != null else fallback


func _g_bool(prop: String, fallback: bool = false) -> bool:
	var g := _game()
	if g == null:
		return fallback
	var v: Variant = g.get(prop)
	return bool(v) if v != null else fallback


func _g_str(prop: String, fallback: String = "") -> String:
	var g := _game()
	if g == null:
		return fallback
	var v: Variant = g.get(prop)
	return str(v) if v != null else fallback


func _is_aleph_unlocked() -> bool:
	var g := _game()
	if g != null and g.has_method("is_aleph_unlocked"):
		return bool(g.call("is_aleph_unlocked"))
	return _g_dict("collected_figures").size() >= 100


func _aleph_title() -> String:
	var g := _game()
	if g != null and g.has_method("aleph_title"):
		return str(g.call("aleph_title"))
	var c := maxi(0, _g_int("ng_cycle", 0))
	var names := ["NULL", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN"]
	return "ALEPH-%s" % (names[c] if c < names.size() else str(c))


func _has_singularity_drive() -> bool:
	var g := _game()
	if g != null and g.has_method("has_singularity_drive"):
		return bool(g.call("has_singularity_drive"))
	return _g_int("singularity_drive_mk", 0) >= 1


func _can_singularity_warp() -> Dictionary:
	var g := _game()
	if g != null and g.has_method("can_singularity_warp"):
		var r: Variant = g.call("can_singularity_warp")
		if r is Dictionary:
			return r as Dictionary
	return {"ok": false, "reason": "Singularity Drive is not unlocked or fitted."}


func _recursion_bonus() -> float:
	var g := _game()
	if g != null and g.has_method("recursion_bonus"):
		return float(g.call("recursion_bonus"))
	return pow(1.07, float(maxi(0, _g_int("ng_cycle", 0))))


func _mineral_order() -> int:
	var g := _game()
	if g != null and g.has_method("mineral_order"):
		return int(g.call("mineral_order"))
	return maxi(0, _g_int("ng_cycle", 0)) + 1


func _is_blocked() -> bool:
	if _g_bool("docked", false):
		return true
	for n in blocked_nodes:
		if n != null and is_instance_valid(n) and n.visible:
			return true
	return false


func toggle() -> void:
	if visible:
		close()
	elif not _is_blocked():
		open()


func open(initial_tab: int = -1) -> void:
	if visible or _is_blocked():
		return
	if initial_tab >= 0 and initial_tab < TABS.size():
		active_tab = initial_tab
	_flash = ""
	_scrolls.clear()
	selected_fig_idx = clampi(selected_fig_idx, 0, maxi(0, LoreReliquaryScript.CRYPTIC_FIGURES.size() - 1))
	selected_bestiary_idx = clampi(selected_bestiary_idx, 0, BESTIARY_SPECS.size() - 1)
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var tree := get_tree()
	if tree != null and not tree.paused:
		tree.paused = true
		_paused_by_me = true
	else:
		_paused_by_me = false
	queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var tree := get_tree()
	if _paused_by_me and tree != null:
		tree.paused = false
		_paused_by_me = false
	closed.emit()
	queue_redraw()


func _is_key(event: InputEvent, code: Key) -> bool:
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	return k.physical_keycode == code or k.keycode == code


func _action_or_key(event: InputEvent, action: StringName, fallback_key: Key) -> bool:
	if InputMap.has_action(action):
		return event.is_action_pressed(action)
	return _is_key(event, fallback_key)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if UiText.handle_wheel_zones(event, _scroll_zones, _scrolls):
		queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			for act in _click_actions:
				var r: Rect2 = act.rect
				if r.has_point(mb.position):
					(act.cb as Callable).call()
					queue_redraw()
					accept_event()
					return


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if _action_or_key(event, &"codex", KEY_K):
		if visible or not _is_blocked():
			toggle()
			var vp := get_viewport()
			if vp != null:
				vp.set_input_as_handled()
		return
	if not visible:
		return

	var handled := true
	if _action_or_key(event, &"menu_back", KEY_ESCAPE):
		close()
	elif _handle_tab_shortcut(event):
		_flash = ""
	elif _action_or_key(event, &"menu_left", KEY_LEFT):
		active_tab = wrapi(active_tab - 1, 0, TABS.size())
		_flash = ""
	elif _action_or_key(event, &"menu_right", KEY_RIGHT):
		active_tab = (active_tab + 1) % TABS.size()
		_flash = ""
	elif _action_or_key(event, &"menu_up", KEY_UP):
		_navigate_list(-1)
	elif _action_or_key(event, &"menu_down", KEY_DOWN):
		_navigate_list(1)
	elif _action_or_key(event, &"menu_confirm", KEY_ENTER) or _is_key(event, KEY_KP_ENTER):
		_trigger_primary_action()
	else:
		handled = false

	if handled:
		queue_redraw()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _handle_tab_shortcut(event: InputEvent) -> bool:
	for i in TABS.size():
		var act := StringName("choice_%d" % (i + 1))
		var key_code := (KEY_1 + i) as Key
		if _action_or_key(event, act, key_code):
			active_tab = i
			return true
	return false


func _navigate_list(step: int) -> void:
	match active_tab:
		TAB_RELIQUARY:
			var total := LoreReliquaryScript.CRYPTIC_FIGURES.size()
			if total > 0:
				selected_fig_idx = wrapi(selected_fig_idx + step, 0, total)
				_scrolls["rel_hint"] = 0
		TAB_LORE:
			var chips := _filtered_lore_chips()
			if not chips.is_empty():
				selected_lore_idx = clampi(selected_lore_idx + step, 0, chips.size() - 1)
				_scrolls["lore_poem"] = 0
				_ensure_list_scroll_visible("lore_list", selected_lore_idx, chips.size())
		TAB_BESTIARY:
			if not BESTIARY_SPECS.is_empty():
				selected_bestiary_idx = clampi(selected_bestiary_idx + step, 0, BESTIARY_SPECS.size() - 1)
				_scrolls["bestiary_detail"] = 0
				_ensure_list_scroll_visible("bestiary_list", selected_bestiary_idx, BESTIARY_SPECS.size())
		TAB_SINGULARITY:
			if not _sing_actions.is_empty():
				selected_sing_action_idx = clampi(selected_sing_action_idx + step, 0, _sing_actions.size() - 1)


func _ensure_list_scroll_visible(zone_key: String, idx: int, total: int) -> void:
	var vis := 10
	for z in _scroll_zones:
		if str(z.get("key", "")) == zone_key:
			vis = maxi(1, int(z.get("visible", 10)))
			break
	var cur := int(_scrolls.get(zone_key, 0))
	if idx < cur:
		cur = idx
	elif idx >= cur + vis:
		cur = idx - vis + 1
	_scrolls[zone_key] = UiText.clamp_scroll(cur, total, vis)


func _trigger_primary_action() -> void:
	match active_tab:
		TAB_RELIQUARY:
			_request_aleph_run()
		TAB_LORE:
			var chips := _filtered_lore_chips()
			if not chips.is_empty():
				var chip := chips[clampi(selected_lore_idx, 0, chips.size() - 1)]
				var unlocked := _g_dict("unlocked_lore").has(str(chip.get("id", "")))
				if not unlocked:
					var t := int(chip.get("tier", 1))
					_flash = "Explore %s to recover this Lore Archive chip." % ("The Seed (10,000 m)" if t >= 6 else "Tier %d" % t)
		TAB_BESTIARY:
			var spec := BESTIARY_SPECS[clampi(selected_bestiary_idx, 0, BESTIARY_SPECS.size() - 1)]
			var stats := _bestiary_entry(spec)
			if not bool(stats.unlocked):
				_flash = "Scan %d/3 or defeat %d/5 %s to unlock weaknesses." % [
					mini(3, int(stats.scans)), mini(5, int(stats.kills)), str(spec.name)
				]
		TAB_SINGULARITY:
			if not _sing_actions.is_empty():
				var idx := clampi(selected_sing_action_idx, 0, _sing_actions.size() - 1)
				(_sing_actions[idx].cb as Callable).call()


func _request_aleph_run() -> void:
	if not _is_aleph_unlocked():
		var cnt := _g_dict("collected_figures").size()
		_flash = "Metafractal incomplete (%d / 100 figures). Collect all 100 to open %s." % [cnt, _aleph_title()]
		return
	close()
	aleph_run_requested.emit()


func _request_tier_warp(target_tier: int) -> void:
	var chk := _can_singularity_warp()
	if not bool(chk.get("ok", false)):
		_flash = str(chk.get("reason", "Singularity Drive is not ready."))
		return
	var disc := _sorted_discovered_tiers()
	if not (target_tier in disc):
		_flash = "Tier %d is not discovered in the current cycle." % target_tier
		return
	close()
	singularity_tier_warp_requested.emit(target_tier)


func _request_artifact_warp(art_idx: int) -> void:
	var mk := _g_int("singularity_drive_mk", 0)
	if not _has_singularity_drive() or mk < 2:
		_flash = "Artifact-to-Artifact warping requires Singularity Drive Mk II+."
		return
	var cd := _g_float("singularity_cd_remaining_s", 0.0)
	if cd > 0.0:
		_flash = "Singularity Drive cooling down (%.1f s)." % cd
		return
	var chk := _can_singularity_warp()
	if not bool(chk.get("ok", false)):
		_flash = str(chk.get("reason", "Singularity Drive cannot warp right now."))
		return
	var arts := _g_arr("stored_artifacts")
	if art_idx < 0 or art_idx >= arts.size():
		_flash = "Artifact slot #%d is unavailable." % art_idx
		return
	close()
	singularity_artifact_warp_requested.emit(art_idx)


func _request_ng_plus() -> void:
	if not _g_bool("seed_defeated", false):
		_flash = "Defeat The Diver Below (10,000 m) to unlock NG+ Recursion."
		return
	close()
	ng_plus_requested.emit()


func _select_hull_skin(skin_id: String) -> void:
	if not _is_hull_skin_unlocked(skin_id):
		match skin_id:
			"explorer":
				_flash = "Explorer skin locked: requires Explorer rank (Alignment <= -61)."
			"outlaw":
				_flash = "Outlaw skin locked: requires Outlaw rank (Alignment >= +61)."
			"aleph":
				_flash = "Aleph skin locked: clear ALEPH-NULL to ignite."
			_:
				_flash = "Hull skin '%s' is locked." % skin_id
		return
	var g := _game()
	if g != null:
		g.set("hull_skin", skin_id)
		if g.has_signal("pilot_changed"):
			g.emit_signal("pilot_changed")
	_flash = "Active hull skin set to %s." % skin_id.to_upper()


func _is_hull_skin_unlocked(skin_id: String) -> bool:
	var cur := _g_str("hull_skin", "default")
	if cur == skin_id:
		return true
	match skin_id:
		"default":
			return true
		"explorer":
			return _g_int("alignment", 0) <= -61
		"outlaw":
			return _g_int("alignment", 0) >= 61
		"aleph":
			return _g_bool("has_aleph_skin", false) or _g_int("aleph_clears", 0) > 0
		_:
			return false


func _category_color(cat: String) -> Color:
	match cat:
		"abyss":
			return COL_CAT_ABYSS
		"artifact":
			return COL_CAT_ARTIFACT
		"bestiary":
			return COL_CAT_BESTIARY
		"riddle":
			return COL_CAT_RIDDLE
		"seed":
			return COL_CAT_SEED
		_:
			return Palette.FOAM


func _roman(n: int) -> String:
	if n <= 0:
		return "0"
	var vals := [100, 90, 50, 40, 10, 9, 5, 4, 1]
	var syms := ["C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
	var rem := n
	var out := ""
	for i in vals.size():
		while rem >= vals[i]:
			out += syms[i]
			rem -= vals[i]
	return out


func _sorted_discovered_tiers() -> Array[int]:
	var raw := _g_arr("discovered_tiers")
	var out: Array[int] = []
	for v in raw:
		var ti := int(v)
		if ti >= 1 and not (ti in out):
			out.append(ti)
	if out.is_empty():
		out.append(1)
	out.sort()
	return out


func _filtered_lore_chips() -> Array[Dictionary]:
	var all_chips: Array[Dictionary] = LoreReliquaryScript.LORE_CHIPS
	if lore_tier_filter <= 0:
		return all_chips
	var out: Array[Dictionary] = []
	for c in all_chips:
		if int(c.get("tier", 0)) == lore_tier_filter:
			out.append(c)
	return out


func _bestiary_entry(spec: Dictionary) -> Dictionary:
	var log_d := _g_dict("bestiary_log")
	var scans := 0
	var kills := 0
	var flag_unlocked := false
	var keys: Array[String] = [str(spec.get("id", ""))]
	for a in (spec.get("aliases", []) as Array):
		keys.append(str(a))
	for k in keys:
		if k == "" or not log_d.has(k):
			continue
		var raw: Variant = log_d[k]
		if raw is Dictionary:
			var d := raw as Dictionary
			scans += int(d.get("scans", 0))
			kills += int(d.get("kills", 0))
			if bool(d.get("weakness_unlocked", false)):
				flag_unlocked = true
	var unlocked := flag_unlocked or scans >= 3 or kills >= 5
	return {"scans": scans, "kills": kills, "unlocked": unlocked}


func _add_button(r: Rect2, label: String, col: Color, cb: Callable, fill: Color = Color(Palette.NAVY_DEEP, 0.9), border_w: float = 1.2) -> void:
	draw_rect(r, fill, true)
	draw_rect(r, col, false, border_w)
	UiText.draw_fit(self, _font, Vector2(r.position.x + 8.0, r.position.y + r.size.y * 0.67),
			label, r.size.x - 16.0, 13, col, 9)
	_click_actions.append({"rect": r, "cb": cb})


func _draw() -> void:
	if not visible:
		return
	_resolve_font()
	_click_actions.clear()
	_scroll_zones.clear()
	_sing_actions.clear()

	var vs := get_viewport_rect().size
	if vs.x < 320.0 or vs.y < 240.0:
		vs = Vector2(1280.0, 720.0)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY_DEEP, 0.88), true)

	var w := minf(1320.0, vs.x - 64.0)
	var h := minf(800.0, vs.y - 68.0)
	var ox := (vs.x - w) * 0.5
	var oy := (vs.y - h) * 0.5
	var frame := Rect2(ox, oy, w, h)
	draw_rect(frame, Color(Palette.NAVY, 0.96), true)
	UiText.draw_window_bg(self, frame)
	draw_rect(frame, Palette.TEAL, false, 1.5)

	var left_x := ox + 22.0
	var right_x := frame.end.x - 22.0
	var fig_cnt := _g_dict("collected_figures").size()
	var lore_cnt := _g_dict("unlocked_lore").size()
	var cyc := _g_int("ng_cycle", 0)
	UiText.draw_fit(self, _font, Vector2(left_x, oy + 32.0),
			"RELIQUARY & ARCHIVE CODEX  ·  FIGURES %d/100  ·  LORE %d/89  ·  CYCLE %d" % [fig_cnt, lore_cnt, cyc],
			right_x - 128.0 - left_x, 16, Palette.TEAL, 11)
	_add_button(Rect2(right_x - 114.0, oy + 12.0, 114.0, 26.0), "[K] CLOSE", Palette.AMBER, close)

	# 4-Tab Bar.
	var tab_y := oy + 46.0
	var tab_gap := 8.0
	var tab_w := (right_x - left_x - tab_gap * float(TABS.size() - 1)) / float(TABS.size())
	for i in TABS.size():
		var tr := Rect2(left_x + float(i) * (tab_w + tab_gap), tab_y, tab_w, 28.0)
		var is_act := (i == active_tab)
		var t_col := Palette.AMBER if is_act else Color(Palette.TEAL, 0.72)
		var t_fill := Color(Palette.VIOLET_DEEP, 0.92) if is_act else Color(Palette.NAVY_DEEP, 0.85)
		var t_idx := i
		var cb := func() -> void:
			active_tab = t_idx
			_flash = ""
		_add_button(tr, "[%d] %s" % [i + 1, TABS[i]], t_col, cb, t_fill, 1.8 if is_act else 1.0)

	var body := Rect2(left_x, tab_y + 38.0, right_x - left_x, frame.end.y - 62.0 - (tab_y + 38.0))
	match active_tab:
		TAB_RELIQUARY:
			_draw_reliquary_tab(body)
		TAB_LORE:
			_draw_lore_tab(body)
		TAB_BESTIARY:
			_draw_bestiary_tab(body)
		TAB_SINGULARITY:
			_draw_singularity_tab(body)

	if _flash != "":
		UiText.draw_fit(self, _font, Vector2(left_x, frame.end.y - 40.0), _flash, right_x - left_x, 13, Palette.AMBER, 10)
	UiText.draw_fit(self, _font, Vector2(left_x, frame.end.y - 16.0),
			"[1-4 / LEFT-RIGHT] Tabs   [UP-DOWN] Navigate   [Wheel] Scroll   [ENTER] Action   [K / ESC] Close",
			right_x - left_x, 12, Color(Palette.TEAL, 0.82), 9)


func _draw_reliquary_tab(body: Rect2) -> void:
	var figures: Array[Dictionary] = LoreReliquaryScript.CRYPTIC_FIGURES
	var collected := _g_dict("collected_figures")
	if figures.is_empty():
		return
	selected_fig_idx = clampi(selected_fig_idx, 0, figures.size() - 1)

	var cat_counts := {"abyss": 0, "artifact": 0, "bestiary": 0, "riddle": 0, "seed": 0}
	var cat_totals := {"abyss": 0, "artifact": 0, "bestiary": 0, "riddle": 0, "seed": 0}
	for f in figures:
		var cat := str(f.get("category", "abyss"))
		cat_totals[cat] = int(cat_totals.get(cat, 0)) + 1
		var fid := str(f.get("id", ""))
		if collected.has(fid) and bool(collected[fid]):
			cat_counts[cat] = int(cat_counts.get(cat, 0)) + 1
	var total_col := collected.size()

	# Left pane: 10x10 grid.
	var gap := 3.0
	var cell := clampf(floorf((body.size.y - 54.0 - gap * 9.0) / 10.0), 28.0, 48.0)
	var grid_w := cell * 10.0 + gap * 9.0
	var grid_x := body.position.x
	var grid_y := body.position.y + 24.0
	UiText.draw_fit(self, _font, Vector2(grid_x, body.position.y + 14.0),
			"METAFRACTAL 10x10 RELIQUARY  ·  %d / 100 COLLECTED" % total_col,
			grid_w, 14, Palette.AMBER if total_col >= 100 else Palette.TEAL, 10)

	# Draw connecting lines between adjacent collected cells (GDD §19.3).
	for idx in mini(100, figures.size()):
		var fid := str(figures[idx].get("id", ""))
		if not (collected.has(fid) and bool(collected[fid])):
			continue
		var r := idx / 10
		var c := idx % 10
		var p0 := Vector2(grid_x + float(c) * (cell + gap) + cell * 0.5, grid_y + float(r) * (cell + gap) + cell * 0.5)
		var line_col := Color(_category_color(str(figures[idx].get("category", "abyss"))), 0.45)
		if c + 1 < 10 and idx + 1 < figures.size():
			var fid_r := str(figures[idx + 1].get("id", ""))
			if collected.has(fid_r) and bool(collected[fid_r]):
				draw_line(p0, p0 + Vector2(cell + gap, 0.0), line_col, 1.5)
		if r + 1 < 10 and idx + 10 < figures.size():
			var fid_d := str(figures[idx + 10].get("id", ""))
			if collected.has(fid_d) and bool(collected[fid_d]):
				draw_line(p0, p0 + Vector2(0.0, cell + gap), line_col, 1.5)

	for idx in mini(100, figures.size()):
		var fig := figures[idx]
		var r := idx / 10
		var c := idx % 10
		var cr := Rect2(grid_x + float(c) * (cell + gap), grid_y + float(r) * (cell + gap), cell, cell)
		var fid := str(fig.get("id", ""))
		var cat := str(fig.get("category", "abyss"))
		var ccol := _category_color(cat)
		var is_col := collected.has(fid) and bool(collected[fid])
		var is_sel := (idx == selected_fig_idx)
		var bg := Color(Palette.VIOLET_DEEP, 0.92) if is_sel else (Color(ccol, 0.18) if is_col else Color(Palette.NAVY_DEEP, 0.82))
		var bdr := Palette.AMBER if is_sel else (ccol if is_col else Color(ccol, 0.30))
		draw_rect(cr, bg, true)
		draw_rect(cr, bdr, false, 2.0 if is_sel else (1.2 if is_col else 1.0))
		var glyph := str(fig.get("glyph", "◈")) if is_col else "·"
		var gcol := ccol if is_col else Color(ccol, 0.38)
		UiText.draw_fit(self, _font, Vector2(cr.position.x + 2.0, cr.position.y + cell * 0.66),
				glyph, cell - 4.0, clampi(int(cell * 0.48), 11, 20), gcol, 9, HORIZONTAL_ALIGNMENT_CENTER)
		var idx_ref := idx
		_click_actions.append({"rect": cr, "cb": func() -> void:
			selected_fig_idx = idx_ref
			_scrolls["rel_hint"] = 0
		})

	var leg_y := grid_y + grid_w + 18.0
	var leg_items := [
		["Abyss", COL_CAT_ABYSS], ["Artifact", COL_CAT_ARTIFACT],
		["Bestiary", COL_CAT_BESTIARY], ["Riddle", COL_CAT_RIDDLE], ["Seed", COL_CAT_SEED],
	]
	var lx := grid_x
	var lw_step := grid_w / float(leg_items.size())
	for li in leg_items.size():
		var item: Array = leg_items[li]
		UiText.draw_fit(self, _font, Vector2(lx, leg_y), "■ " + str(item[0]), lw_step - 4.0, 11, item[1] as Color, 9)
		lx += lw_step

	# Right pane: Breakdown, Selected Figure Inspector, ALEPH-NULL Gate.
	var rx := grid_x + grid_w + 26.0
	var rw := body.end.x - rx
	var ry := body.position.y + 14.0

	var bd_box := Rect2(rx, body.position.y, rw, 64.0)
	draw_rect(bd_box, Color(Palette.NAVY_DEEP, 0.78), true)
	draw_rect(bd_box, Color(Palette.TEAL, 0.45), false, 1.0)
	UiText.draw_fit(self, _font, Vector2(rx + 12.0, ry + 6.0),
			"DISTRIBUTION: %d / 100  (55 Abyss / 21 Artifact / 13 Bestiary / 8 Riddle / 3 Seed)" % total_col,
			rw - 24.0, 13, Palette.FOAM, 10)
	var live_bd := "Abyss %d/%d  ·  Artifact %d/%d  ·  Bestiary %d/%d  ·  Riddle %d/%d  ·  Seed %d/%d" % [
		int(cat_counts.abyss), int(cat_totals.abyss),
		int(cat_counts.artifact), int(cat_totals.artifact),
		int(cat_counts.bestiary), int(cat_totals.bestiary),
		int(cat_counts.riddle), int(cat_totals.riddle),
		int(cat_counts.seed), int(cat_totals.seed),
	]
	UiText.draw_fit(self, _font, Vector2(rx + 12.0, ry + 32.0), live_bd, rw - 24.0, 12, Palette.TEAL, 9)

	# Selected figure detail card.
	var sel := figures[selected_fig_idx]
	var sel_id := str(sel.get("id", ""))
	var sel_cat := str(sel.get("category", "abyss"))
	var sel_col := _category_color(sel_cat)
	var sel_collected := collected.has(sel_id) and bool(collected[sel_id])
	var sel_tier := int(sel.get("tier", 1))
	var tier_str := "THE SEED" if sel_cat == "seed" or sel_tier >= 6 else ("TIER " + _roman(sel_tier))

	var aleph_box_h := 96.0
	var det_top := bd_box.end.y + 14.0
	var det_h := body.end.y - aleph_box_h - 14.0 - det_top
	var det_box := Rect2(rx, det_top, rw, det_h)
	draw_rect(det_box, Color(Palette.NAVY_DEEP, 0.82), true)
	draw_rect(det_box, sel_col, false, 1.4)

	var dy := det_top + 26.0
	UiText.draw_fit(self, _font, Vector2(rx + 14.0, dy),
			"FIGURE #%03d  ·  %s  ·  %s" % [int(sel.get("number", selected_fig_idx + 1)), str(sel.get("glyph", "◈")), str(sel.get("name", "Unknown"))],
			rw - 28.0, 17, sel_col if sel_collected else Palette.FOAM, 11)
	dy += 24.0
	UiText.draw_fit(self, _font, Vector2(rx + 14.0, dy),
			"CATEGORY: [%s]   ·   %s   ·   CELL (%d, %d)" % [sel_cat.to_upper(), tier_str, int(sel.get("row", 0)) + 1, int(sel.get("col", 0)) + 1],
			rw - 28.0, 13, sel_col, 10)
	dy += 22.0
	UiText.draw_fit(self, _font, Vector2(rx + 14.0, dy),
			"STATUS: COLLECTED ✓" if sel_collected else "STATUS: MISSING — UNDISCOVERED",
			rw - 28.0, 13, Palette.TEAL if sel_collected else Color(Palette.FOAM, 0.55), 10)
	dy += 26.0

	var hint_text := "CLUE / PROVENANCE:\n" + str(sel.get("hint", "Explore the Abyss."))
	if sel_cat == "abyss":
		hint_text += "\nLandmark Affinity: " + str(sel.get("landmark", "")).replace("_", " ").capitalize()
	elif sel_cat == "artifact":
		hint_text += "\nStratum %d · Modifier: %s" % [int(sel.get("stratum_affinity", 1)), str(sel.get("modifier_affinity", "")).replace("_", " ")]
	elif sel_cat == "bestiary":
		hint_text += "\nTarget Species: " + str(sel.get("enemy_id", "")).replace("_", " ").capitalize()
	elif sel_cat == "riddle":
		hint_text += "\nRiddle ID: " + str(sel.get("riddle_id", ""))
	elif sel_cat == "seed":
		hint_text += "\nEncounter Stage: " + str(sel.get("stage", "")).replace("_", " ").capitalize()

	var hint_vis := maxi(2, floori((det_box.end.y - dy - 10.0) / 20.0))
	var hint_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(rx + 14.0, dy), hint_text,
			rw - 28.0, 13, Palette.FOAM, 20.0, hint_vis, int(_scrolls.get("rel_hint", 0)), sel_col)
	_scrolls["rel_hint"] = int(hint_res.scroll)
	_scroll_zones.append({
		"rect": Rect2(rx + 10.0, dy - 14.0, rw - 20.0, float(hint_vis) * 20.0),
		"key": "rel_hint", "total": int(hint_res.total_lines), "visible": hint_vis,
	})

	# ALEPH-NULL Gate Panel.
	var aleph_box := Rect2(rx, body.end.y - aleph_box_h, rw, aleph_box_h)
	var aleph_open := _is_aleph_unlocked()
	var aleph_name := _aleph_title()
	draw_rect(aleph_box, Color(Palette.VIOLET_DEEP if aleph_open else Palette.NAVY_DEEP, 0.90), true)
	draw_rect(aleph_box, Palette.AMBER if aleph_open else Color(Palette.FOAM, 0.30), false, 1.6 if aleph_open else 1.0)
	UiText.draw_fit(self, _font, Vector2(rx + 14.0, aleph_box.position.y + 24.0),
			"METAFRACTAL GATE: %s  (10-Stratum Endgame Run)" % aleph_name,
			rw - 28.0, 15, Palette.AMBER if aleph_open else Color(Palette.FOAM, 0.72), 11)
	UiText.draw_fit(self, _font, Vector2(rx + 14.0, aleph_box.position.y + 46.0),
			"All 100 Cryptic Figures locked. The Metafractal gate stands open." if aleph_open else "Assemble 100/100 Cryptic Figures to unlock %s (%d remaining)." % [aleph_name, maxi(0, 100 - total_col)],
			rw - 28.0, 12, Palette.TEAL if aleph_open else Color(Palette.FOAM, 0.55), 9)
	_add_button(
		Rect2(rx + 14.0, aleph_box.end.y - 38.0, minf(280.0, rw - 28.0), 28.0),
		"[ENTER] ENTER " + aleph_name,
		Palette.AMBER if aleph_open else Color(Palette.FOAM, 0.35),
		_request_aleph_run,
		Color(Palette.NAVY, 0.92),
		1.5 if aleph_open else 1.0
	)


func _draw_lore_tab(body: Rect2) -> void:
	var unlocked := _g_dict("unlocked_lore")
	var total_unlocked := unlocked.size()

	# Tier filter pills + total counter.
	var pill_x := body.position.x
	var pill_y := body.position.y
	var counter_w := 170.0
	var pills_area_w := body.size.x - counter_w - 10.0
	var pill_gap := 6.0
	var pill_w := (pills_area_w - pill_gap * float(LORE_FILTERS.size() - 1)) / float(LORE_FILTERS.size())
	for fspec in LORE_FILTERS:
		var tval := int(fspec.tier)
		var is_act := (lore_tier_filter == tval)
		var pr := Rect2(pill_x, pill_y, pill_w, 26.0)
		var t_ref := tval
		var cb := func() -> void:
			lore_tier_filter = t_ref
			selected_lore_idx = 0
			_scrolls["lore_list"] = 0
			_scrolls["lore_poem"] = 0
			_flash = ""
		_add_button(pr, str(fspec.label),
				Palette.AMBER if is_act else Color(Palette.TEAL, 0.78),
				cb,
				Color(Palette.VIOLET_DEEP, 0.9) if is_act else Color(Palette.NAVY_DEEP, 0.85),
				1.6 if is_act else 1.0)
		pill_x += pill_w + pill_gap

	UiText.draw_fit(self, _font, Vector2(body.end.x - counter_w, pill_y + 18.0),
			"%d / 89 UNLOCKED" % total_unlocked, counter_w, 14,
			Palette.AMBER if total_unlocked >= 89 else Palette.TEAL, 10, HORIZONTAL_ALIGNMENT_RIGHT)

	var chips := _filtered_lore_chips()
	if chips.is_empty():
		return
	selected_lore_idx = clampi(selected_lore_idx, 0, chips.size() - 1)

	# Left pane: scrollable chip list.
	var list_w := minf(420.0, body.size.x * 0.38)
	var list_top := pill_y + 38.0
	var row_h := 30.0
	var vis := clampi(floori((body.end.y - list_top) / row_h), 4, 24)
	var s0 := UiText.clamp_scroll(int(_scrolls.get("lore_list", 0)), chips.size(), vis)
	_scrolls["lore_list"] = s0
	var list_rect := Rect2(body.position.x, list_top, list_w, float(mini(vis, chips.size())) * row_h)
	_scroll_zones.append({"rect": list_rect, "key": "lore_list", "total": chips.size(), "visible": vis})

	var end_i := mini(chips.size(), s0 + vis)
	var item_w := list_w - 10.0
	for i in range(s0, end_i):
		var c := chips[i]
		var cid := str(c.get("id", ""))
		var is_unl := unlocked.has(cid) and bool(unlocked[cid])
		var is_sel := (i == selected_lore_idx)
		var r := Rect2(body.position.x, list_top + float(i - s0) * row_h, item_w, row_h - 3.0)
		draw_rect(r, Color(Palette.VIOLET_DEEP if is_sel else Palette.NAVY_DEEP, 0.88 if is_sel else 0.72), true)
		var bcol := Palette.AMBER if is_sel else (Color(Palette.TEAL, 0.48) if is_unl else Color(Palette.FOAM, 0.22))
		draw_rect(r, bcol, false, 1.6 if is_sel else 1.0)
		var tier_tag := "SEED" if int(c.get("tier", 1)) >= 6 else ("T%d" % int(c.get("tier", 1)))
		var title_txt := str(c.get("title", "Unknown")) if is_unl else "[LOCKED]"
		var row_col := Palette.FOAM if is_unl else Color(Palette.FOAM, 0.42)
		if is_sel and is_unl:
			row_col = Palette.AMBER
		UiText.draw_fit(self, _font, Vector2(r.position.x + 8.0, r.position.y + 18.0),
				"#%02d [%s] %s" % [int(c.get("index", i + 1)), tier_tag, title_txt],
				item_w - 16.0, 12, row_col, 9)
		var idx_ref := i
		_click_actions.append({"rect": r, "cb": func() -> void:
			selected_lore_idx = idx_ref
			_scrolls["lore_poem"] = 0
		})
	UiText.draw_scrollbar(self, list_rect, s0, chips.size(), vis, Palette.TEAL)

	# Right pane: poem reader.
	var rx := body.position.x + list_w + 20.0
	var rw := body.end.x - rx
	var reader_box := Rect2(rx, list_top, rw, body.end.y - list_top)
	draw_rect(reader_box, Color(Palette.NAVY_DEEP, 0.82), true)
	draw_rect(reader_box, Color(Palette.TEAL, 0.55), false, 1.2)

	var sel := chips[selected_lore_idx]
	var sel_id := str(sel.get("id", ""))
	var sel_tier := int(sel.get("tier", 1))
	var sel_unl := unlocked.has(sel_id) and bool(unlocked[sel_id])
	var form_name := str(sel.get("form", "fib")).replace("_", "-").to_upper()
	var part_name := str(sel.get("part", ""))

	var ry := list_top + 26.0
	UiText.draw_fit(self, _font, Vector2(rx + 16.0, ry),
			"%s  ·  FORM: %s" % [sel_id.to_upper(), form_name],
			rw - 32.0, 13, Palette.TEAL, 10)
	ry += 22.0
	UiText.draw_fit(self, _font, Vector2(rx + 16.0, ry),
			part_name, rw - 32.0, 12, Color(Palette.FOAM, 0.72), 9)
	ry += 28.0
	UiText.draw_fit(self, _font, Vector2(rx + 16.0, ry),
			str(sel.get("title", "Untitled")) if sel_unl else "ENCRYPTED DATA CHIP",
			rw - 32.0, 18, Palette.AMBER if sel_unl else Color(Palette.FOAM, 0.55), 12)
	ry += 28.0

	var body_txt := str(sel.get("poem", "")) if sel_unl else (
		"[LOCKED — Explore %s to recover this Lore Archive chip.]" % ("The Seed (10,000 m)" if sel_tier >= 6 else "Tier %d" % sel_tier)
	)
	var line_h := 24.0
	var p_vis := maxi(3, floori((reader_box.end.y - ry - 12.0) / line_h))
	var p_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(rx + 16.0, ry), body_txt,
			rw - 32.0, 15, Palette.FOAM if sel_unl else Color(Palette.FOAM, 0.55),
			line_h, p_vis, int(_scrolls.get("lore_poem", 0)), Palette.AMBER)
	_scrolls["lore_poem"] = int(p_res.scroll)
	_scroll_zones.append({
		"rect": Rect2(rx + 10.0, ry - 14.0, rw - 20.0, float(p_vis) * line_h),
		"key": "lore_poem", "total": int(p_res.total_lines), "visible": p_vis,
	})


func _draw_bestiary_tab(body: Rect2) -> void:
	selected_bestiary_idx = clampi(selected_bestiary_idx, 0, BESTIARY_SPECS.size() - 1)
	var cataloged := 0
	var decoded := 0
	for sp in BESTIARY_SPECS:
		var st := _bestiary_entry(sp)
		if int(st.scans) > 0 or int(st.kills) > 0:
			cataloged += 1
		if bool(st.unlocked):
			decoded += 1

	UiText.draw_fit(self, _font, Vector2(body.position.x, body.position.y + 14.0),
			"BESTIARY CODEX (%d ENTRIES)  ·  CATALOGED %d / %d  ·  WEAKNESSES DECODED %d / %d  (Unlock: 3 Scans or 5 Kills)" % [
				BESTIARY_SPECS.size(), cataloged, BESTIARY_SPECS.size(), decoded, BESTIARY_SPECS.size()
			],
			body.size.x, 14, Palette.TEAL, 10)

	var list_top := body.position.y + 28.0
	var list_w := minf(440.0, body.size.x * 0.40)
	var row_h := 34.0
	var vis := clampi(floori((body.end.y - list_top) / row_h), 4, 21)
	var s0 := UiText.clamp_scroll(int(_scrolls.get("bestiary_list", 0)), BESTIARY_SPECS.size(), vis)
	_scrolls["bestiary_list"] = s0
	var list_rect := Rect2(body.position.x, list_top, list_w, float(mini(vis, BESTIARY_SPECS.size())) * row_h)
	_scroll_zones.append({"rect": list_rect, "key": "bestiary_list", "total": BESTIARY_SPECS.size(), "visible": vis})

	var end_i := mini(BESTIARY_SPECS.size(), s0 + vis)
	var item_w := list_w - 10.0
	for i in range(s0, end_i):
		var sp := BESTIARY_SPECS[i]
		var st := _bestiary_entry(sp)
		var scans := int(st.scans)
		var kills := int(st.kills)
		var unl := bool(st.unlocked)
		var is_mv := bool(sp.get("is_mindvirus", false))
		var is_sel := (i == selected_bestiary_idx)
		var r := Rect2(body.position.x, list_top + float(i - s0) * row_h, item_w, row_h - 4.0)
		draw_rect(r, Color(Palette.VIOLET_DEEP if is_sel else Palette.NAVY_DEEP, 0.88 if is_sel else 0.74), true)
		var bcol := Palette.AMBER if is_sel else (COL_MINDVIRUS if is_mv else (Palette.TEAL if unl else Color(Palette.FOAM, 0.25)))
		draw_rect(r, bcol, false, 1.6 if is_sel else 1.0)
		var tag := "DECODED" if unl else ("SEEN" if (scans > 0 or kills > 0) else "UNSEEN")
		var row_col := COL_MINDVIRUS if is_mv else (Palette.AMBER if is_sel else (Palette.FOAM if (scans > 0 or kills > 0) else Color(Palette.FOAM, 0.45)))
		UiText.draw_fit(self, _font, Vector2(r.position.x + 8.0, r.position.y + 20.0),
				"%2d. %-22s  S:%d K:%d [%s]" % [i + 1, str(sp.name), scans, kills, tag],
				item_w - 16.0, 12, row_col, 9)
		var idx_ref := i
		_click_actions.append({"rect": r, "cb": func() -> void:
			selected_bestiary_idx = idx_ref
			_scrolls["bestiary_detail"] = 0
		})
	UiText.draw_scrollbar(self, list_rect, s0, BESTIARY_SPECS.size(), vis, Palette.TEAL)

	# Right pane: species details.
	var rx := body.position.x + list_w + 20.0
	var rw := body.end.x - rx
	var det_box := Rect2(rx, list_top, rw, body.end.y - list_top)
	var sel := BESTIARY_SPECS[selected_bestiary_idx]
	var st := _bestiary_entry(sel)
	var scans := int(st.scans)
	var kills := int(st.kills)
	var unl := bool(st.unlocked)
	var is_mv := bool(sel.get("is_mindvirus", false))
	var accent := COL_MINDVIRUS if is_mv else Palette.TEAL

	draw_rect(det_box, Color(Palette.NAVY_DEEP, 0.84), true)
	draw_rect(det_box, accent, false, 1.3)

	var dy := list_top + 28.0
	UiText.draw_fit(self, _font, Vector2(rx + 16.0, dy),
			"%s  (%s · %s)" % [str(sel.name).to_upper(), str(sel.class_label), str(sel.tier_label)],
			rw - 32.0, 17, accent, 11)
	dy += 24.0
	UiText.draw_fit(self, _font, Vector2(rx + 16.0, dy),
			"FIELD TELEMETRY:  Scans %d/3   ·   Kills %d/5   ·   %s" % [
				scans, kills, "WEAKNESS DATA UNLOCKED ✓" if unl else "DATA LOCKED (3 Scans or 5 Kills)"
			],
			rw - 32.0, 13, Palette.AMBER if unl else Color(Palette.FOAM, 0.65), 10)
	dy += 28.0

	var detail_text := ""
	if unl:
		detail_text = "THREAT LEVEL: %s\nDAMAGE TYPE: %s\nRESISTANCES: %s\nWEAKNESSES: %s\n\nBEHAVIOR & COUNTER-TACTICS:\n%s\n\nNOTABLE DROPS:\n%s" % [
			str(sel.threat), str(sel.dmg_type), str(sel.resists), str(sel.weaknesses),
			str(sel.behavior), str(sel.drops),
		]
	else:
		detail_text = "CLASSIFICATION: %s (%s)\nSTATUS: Telemetry insufficient for tactical dossier.\n\nREQUIREMENT (GDD §19.1):\n• Sonar Scan 3 times (%d / 3), OR\n• Defeat 5 specimens (%d / 5).\n\nHint: Ping targets with [SPACE] Sonar to accelerate Bestiary decoding." % [
			str(sel.class_label), str(sel.tier_label), mini(3, scans), mini(5, kills),
		]
	var line_h := 22.0
	var d_vis := maxi(3, floori((det_box.end.y - dy - 12.0) / line_h))
	var d_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(rx + 16.0, dy), detail_text,
			rw - 32.0, 14, Palette.FOAM if unl else Color(Palette.FOAM, 0.68),
			line_h, d_vis, int(_scrolls.get("bestiary_detail", 0)), accent)
	_scrolls["bestiary_detail"] = int(d_res.scroll)
	_scroll_zones.append({
		"rect": Rect2(rx + 10.0, dy - 14.0, rw - 20.0, float(d_vis) * line_h),
		"key": "bestiary_detail", "total": int(d_res.total_lines), "visible": d_vis,
	})


func _draw_singularity_tab(body: Rect2) -> void:
	var gap := 20.0
	var left_w := (body.size.x - gap) * 0.54
	var right_x := body.position.x + left_w + gap
	var right_w := body.end.x - right_x

	# Left pane: Singularity Drive status, Discovered Tier Warps, Stored Artifact Warps.
	var drive_box := Rect2(body.position.x, body.position.y, left_w, body.size.y)
	draw_rect(drive_box, Color(Palette.NAVY_DEEP, 0.82), true)
	draw_rect(drive_box, Palette.TEAL, false, 1.3)

	var lx := body.position.x + 14.0
	var lw := left_w - 28.0
	var ly := body.position.y + 26.0
	var has_drive := _has_singularity_drive()
	var mk := _g_int("singularity_drive_mk", 0)
	var cd := _g_float("singularity_cd_remaining_s", 0.0)
	var warp_chk := _can_singularity_warp()
	var warp_ok := bool(warp_chk.get("ok", false))

	var mk_label := ("Mk %s" % _roman(maxi(1, mk))) if has_drive else "NOT INSTALLED (Clear ALEPH-NULL)"
	UiText.draw_fit(self, _font, Vector2(lx, ly),
			"SINGULARITY DRIVE  ·  %s" % mk_label, lw, 15,
			Palette.AMBER if has_drive else Color(Palette.FOAM, 0.6), 11)
	ly += 22.0
	var status_txt := "WARP READY (0 fuel · 5 s spool · 60 s cd)" if warp_ok else str(warp_chk.get("reason", "Locked"))
	if has_drive and cd > 0.0:
		status_txt = "COOLDOWN REMAINING: %.1f s" % cd
	UiText.draw_fit(self, _font, Vector2(lx, ly), status_txt, lw, 12,
			Palette.TEAL if warp_ok else Palette.AMBER, 10)
	ly += 28.0

	# Discovered Tiers list.
	var disc := _sorted_discovered_tiers()
	UiText.draw_fit(self, _font, Vector2(lx, ly),
			"DISCOVERED TIERS (%d) — Click or [ENTER] to Warp:" % disc.size(),
			lw, 13, Palette.TEAL, 10)
	ly += 16.0
	var tier_row_h := 28.0
	var tier_vis := clampi(mini(disc.size(), 5), 1, 5)
	var t_s0 := UiText.clamp_scroll(int(_scrolls.get("sing_tiers", 0)), disc.size(), tier_vis)
	_scrolls["sing_tiers"] = t_s0
	var tier_rect := Rect2(lx, ly, lw, float(tier_vis) * tier_row_h)
	_scroll_zones.append({"rect": tier_rect, "key": "sing_tiers", "total": disc.size(), "visible": tier_vis})

	var cur_tier := _g_int("current_tier", 1)
	var t_end := mini(disc.size(), t_s0 + tier_vis)
	for ti in range(t_s0, t_end):
		var t_val := disc[ti]
		var act_idx := _sing_actions.size()
		var is_sel := (act_idx == selected_sing_action_idx)
		var r := Rect2(lx, ly + float(ti - t_s0) * tier_row_h, lw - 10.0, tier_row_h - 4.0)
		var t_ref := t_val
		var cb := func() -> void:
			selected_sing_action_idx = act_idx
			_request_tier_warp(t_ref)
		_sing_actions.append({"cb": cb})
		var tag := " (CURRENT)" if t_val == cur_tier else ""
		var col := Palette.AMBER if is_sel else (Palette.TEAL if warp_ok else Color(Palette.FOAM, 0.45))
		_add_button(r, "WARP TO TIER %s (T%d)%s" % [_roman(t_val), t_val, tag], col, cb,
				Color(Palette.VIOLET_DEEP, 0.85) if is_sel else Color(Palette.NAVY, 0.85), 1.5 if is_sel else 1.0)
	UiText.draw_scrollbar(self, tier_rect, t_s0, disc.size(), tier_vis, Palette.TEAL)
	ly += float(tier_vis) * tier_row_h + 18.0

	# Stored Artifacts list (Mk II+ warp).
	var arts := _g_arr("stored_artifacts")
	var mk2_ready := has_drive and mk >= 2
	UiText.draw_fit(self, _font, Vector2(lx, ly),
			"ARTIFACT-TO-ARTIFACT WARP (%d held) — %s:" % [arts.size(), "Mk II+ ACTIVE" if mk2_ready else "Requires Mk II+"],
			lw, 13, Palette.AMBER if mk2_ready else Color(Palette.FOAM, 0.6), 10)
	ly += 16.0

	if not mk2_ready:
		UiText.draw_wrapped(self, _font, Vector2(lx, ly + 12.0),
				"Clear ALEPH-NULL again to upgrade the Singularity Drive to Mk II+ and unlock direct Artifact-to-Artifact warping.",
				lw, 12, Color(Palette.FOAM, 0.58), 18.0, 3)
	elif arts.is_empty():
		UiText.draw_fit(self, _font, Vector2(lx, ly + 14.0),
				"No Artifact Keys in hold.", lw, 12, Color(Palette.FOAM, 0.55), 10)
	else:
		var art_row_h := 32.0
		var art_vis := clampi(floori((drive_box.end.y - ly - 10.0) / art_row_h), 2, 8)
		var a_s0 := UiText.clamp_scroll(int(_scrolls.get("sing_arts", 0)), arts.size(), art_vis)
		_scrolls["sing_arts"] = a_s0
		var art_rect := Rect2(lx, ly, lw, float(mini(art_vis, arts.size())) * art_row_h)
		_scroll_zones.append({"rect": art_rect, "key": "sing_arts", "total": arts.size(), "visible": art_vis})
		var a_end := mini(arts.size(), a_s0 + art_vis)
		for ai in range(a_s0, a_end):
			var art_v: Variant = arts[ai]
			var art: Dictionary = art_v as Dictionary if art_v is Dictionary else {}
			var rarity := str(art.get("rarity", "common"))
			var rcol := ArtifactSystemScript.rarity_color(rarity)
			var act_idx := _sing_actions.size()
			var is_sel := (act_idx == selected_sing_action_idx)
			var r := Rect2(lx, ly + float(ai - a_s0) * art_row_h, lw - 10.0, art_row_h - 4.0)
			var ai_ref := ai
			var cb := func() -> void:
				selected_sing_action_idx = act_idx
				_request_artifact_warp(ai_ref)
			_sing_actions.append({"cb": cb})
			var label := "WARP -> [T%d %s] %s" % [int(art.get("tier", 1)), rarity.to_upper(), str(art.get("title", "Artifact"))]
			_add_button(r, label, Palette.AMBER if is_sel else rcol, cb,
					Color(Palette.VIOLET_DEEP, 0.85) if is_sel else Color(Palette.NAVY, 0.85), 1.5 if is_sel else 1.0)
		UiText.draw_scrollbar(self, art_rect, a_s0, arts.size(), art_vis, Palette.AMBER)

	# Right pane top: Hull Skin Selector + Display/Accessibility strip.
	var skin_h := 160.0
	var skin_box := Rect2(right_x, body.position.y, right_w, skin_h)
	draw_rect(skin_box, Color(Palette.NAVY_DEEP, 0.82), true)
	draw_rect(skin_box, Palette.TEAL, false, 1.3)
	var rx := right_x + 14.0
	var rw := right_w - 28.0
	var cur_skin := _g_str("hull_skin", "default")
	UiText.draw_fit(self, _font, Vector2(rx, skin_box.position.y + 22.0),
			"HULL LIVERY / SKIN SELECTOR  ·  ACTIVE: %s" % cur_skin.to_upper(),
			rw, 14, Palette.TEAL, 11)

	var btn_gap := 8.0
	var btn_w := (rw - btn_gap) * 0.5
	var btn_h := 28.0
	for si in HULL_SKIN_SPECS.size():
		var sp := HULL_SKIN_SPECS[si]
		var sid := str(sp.id)
		var unl := _is_hull_skin_unlocked(sid)
		var is_cur := (cur_skin == sid)
		var col_i := si % 2
		var row_i := si / 2
		var br := Rect2(rx + float(col_i) * (btn_w + btn_gap), skin_box.position.y + 34.0 + float(row_i) * (btn_h + 6.0), btn_w, btn_h)
		var lbl := "%s%s" % [str(sp.label), " [ACTIVE]" if is_cur else ("" if unl else " [LOCKED]")]
		var bcol := Palette.AMBER if is_cur else (Palette.TEAL if unl else Color(Palette.FOAM, 0.35))
		var sid_ref := sid
		var skin_cb := func() -> void: _select_hull_skin(sid_ref)
		_add_button(br, lbl, bcol, skin_cb,
				Color(Palette.VIOLET_DEEP, 0.88) if is_cur else Color(Palette.NAVY, 0.85), 1.6 if is_cur else 1.0)

	var cur_desc := ""
	for sp in HULL_SKIN_SPECS:
		if str(sp.id) == cur_skin:
			cur_desc = str(sp.desc)
			break
	UiText.draw_wrapped(self, _font, Vector2(rx, skin_box.position.y + 112.0),
			cur_desc, rw, 11, Color(Palette.FOAM, 0.78), 15.0, 2)

	# Display & Accessibility Strip (M7).
	var acc_top := skin_box.end.y + 10.0
	var acc_box := Rect2(right_x, acc_top, right_w, 58.0)
	draw_rect(acc_box, Color(Palette.NAVY_DEEP, 0.82), true)
	draw_rect(acc_box, Color(Palette.TEAL, 0.7), false, 1.1)
	UiText.draw_fit(self, _font, Vector2(rx, acc_top + 17.0),
			"DISPLAY & ACCESSIBILITY SETTINGS", rw, 12, Palette.TEAL, 10)
	var crt_on := _g_bool("crt_enabled", true)
	var shake_on := _g_bool("screen_shake_enabled", true)
	var hc_on := _g_bool("high_contrast_hud", false)
	var g_node := _game()
	var crt_int := float(g_node.get("crt_intensity")) if g_node != null and g_node.get("crt_intensity") != null else 1.0
	var acc_w := (rw - 18.0) / 4.0
	_add_button(Rect2(rx, acc_top + 24.0, acc_w, 26.0), "CRT: %s" % ("ON" if crt_on else "OFF"),
			Palette.TEAL if crt_on else Palette.AMBER, func() -> void:
				var gn := _game()
				if gn != null and gn.has_method("set_accessibility"):
					gn.call("set_accessibility", "crt_enabled", not _g_bool("crt_enabled", true))
					_flash = "CRT Post-Pass: %s" % ("ON" if _g_bool("crt_enabled", true) else "OFF")
	)
	_add_button(Rect2(rx + (acc_w + 6.0), acc_top + 24.0, acc_w, 26.0), "CRT %d%%" % roundi(crt_int * 100.0),
			Palette.FOAM, func() -> void:
				var gn := _game()
				if gn != null and gn.has_method("set_accessibility"):
					var cur_i := float(gn.get("crt_intensity")) if gn.get("crt_intensity") != null else 1.0
					var nxt_i := 0.5 if cur_i > 0.75 else (0.0 if cur_i > 0.2 else 1.0)
					gn.call("set_accessibility", "crt_intensity", nxt_i)
					_flash = "CRT Intensity: %d%%" % roundi(nxt_i * 100.0)
	)
	_add_button(Rect2(rx + (acc_w + 6.0) * 2.0, acc_top + 24.0, acc_w, 26.0), "SHAKE: %s" % ("ON" if shake_on else "OFF"),
			Palette.TEAL if shake_on else Palette.AMBER, func() -> void:
				var gn := _game()
				if gn != null and gn.has_method("set_accessibility"):
					gn.call("set_accessibility", "screen_shake_enabled", not _g_bool("screen_shake_enabled", true))
					_flash = "Screen Shake: %s" % ("ON" if _g_bool("screen_shake_enabled", true) else "OFF")
	)
	_add_button(Rect2(rx + (acc_w + 6.0) * 3.0, acc_top + 24.0, acc_w, 26.0), "HI-CON: %s" % ("ON" if hc_on else "OFF"),
			Palette.AMBER if hc_on else Palette.FOAM, func() -> void:
				var gn := _game()
				if gn != null and gn.has_method("set_accessibility"):
					gn.call("set_accessibility", "high_contrast_hud", not _g_bool("high_contrast_hud", false))
					_flash = "High Contrast HUD: %s" % ("ON" if _g_bool("high_contrast_hud", false) else "OFF")
	)

	# Right pane bottom: Cycle / NG+ Recursion Panel.
	var ng_top := acc_box.end.y + 10.0
	var ng_box := Rect2(right_x, ng_top, right_w, body.end.y - ng_top)
	var seed_done := _g_bool("seed_defeated", false)
	draw_rect(ng_box, Color(Palette.VIOLET_DEEP if seed_done else Palette.NAVY_DEEP, 0.86), true)
	draw_rect(ng_box, Palette.AMBER if seed_done else Color(Palette.TEAL, 0.55), false, 1.5 if seed_done else 1.2)

	var cyc := _g_int("ng_cycle", 0)
	var rec_bonus := _recursion_bonus()
	var m_ord := _mineral_order()
	var ny := ng_top + 26.0
	UiText.draw_fit(self, _font, Vector2(rx, ny), "CYCLE / NG+ RECURSION (GDD §18.2)", rw, 15, Palette.AMBER, 11)
	ny += 26.0
	UiText.draw_fit(self, _font, Vector2(rx, ny),
			"NG+ Cycle: %d   ·   Scaling: 1.07^%d = x%.2f (+%.0f%%)" % [cyc, cyc, rec_bonus, (rec_bonus - 1.0) * 100.0],
			rw, 13, Palette.FOAM, 10)
	ny += 22.0
	UiText.draw_fit(self, _font, Vector2(rx, ny),
			"Mineral Order %d   ·   Next Tiers: %s-%s" % [m_ord, _roman(cyc * 5 + 6), _roman(cyc * 5 + 10)],
			rw, 13, Palette.TEAL, 10)
	ny += 22.0
	UiText.draw_fit(self, _font, Vector2(rx, ny),
			"The Seed (10,000 m): %s" % ("DEFEATED ✓" if seed_done else "ACTIVE — Defeat The Diver Below"),
			rw, 13, Palette.TEAL if seed_done else Color(Palette.FOAM, 0.65), 10)
	ny += 24.0
	UiText.draw_wrapped(self, _font, Vector2(rx, ny),
			"Keeps hulls, modules, blueprints, skills, mastery, Qbits, Cryptic Figures, Lore chips & Singularity Drive. Discovered tiers reset for the new seed.",
			rw, 12, Color(Palette.FOAM, 0.72), 16.0, 3)

	var ng_act_idx := _sing_actions.size()
	var ng_sel := (ng_act_idx == selected_sing_action_idx)
	_sing_actions.append({"cb": _request_ng_plus})
	var ng_btn_lbl := "[ENTER] BEGIN RECURSION (NG+)" if seed_done else "BEGIN RECURSION (NG+) [DEFEAT THE SEED]"
	var ng_cb := func() -> void:
		selected_sing_action_idx = ng_act_idx
		_request_ng_plus()
	_add_button(
		Rect2(rx, ng_box.end.y - 42.0, rw, 30.0),
		ng_btn_lbl,
		Palette.AMBER if seed_done else Color(Palette.FOAM, 0.38),
		ng_cb,
		Color(Palette.VIOLET_DEEP if ng_sel else Palette.NAVY, 0.92),
		1.8 if (seed_done or ng_sel) else 1.0
	)
	selected_sing_action_idx = clampi(selected_sing_action_idx, 0, maxi(0, _sing_actions.size() - 1))
