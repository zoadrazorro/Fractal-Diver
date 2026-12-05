extends Control
## Benthic Station Tabbed Terminal Hub (GDD §6.1, §8, §14, §21):
##   [1/F1..6 or LEFT/RIGHT or Click] Tabs:
##     0: SUMMARY      (Expedition stats, cargo->Qbits, wallet banked, [1]/[2] Utility, [3] Weapon)
##     1: AGENTS       (4 Specialists + 2 Generalists 5-step chains, Honor Guard, VIP unlock, M4 Artifact stub)
##     2: MARKET       (Ammo, Charge Cells, Analysis Pings, ready modules, Sell/Identify storage)
##     3: BANK         (Teller: move Qbits between the safe Bank and the carried Wallet)
##     4: FABRICATOR   (Bind blueprints with Data Crystals, craft bound modules & Diver Mk II cheaper)
##     5: HANGAR       (Swap owned hulls, Fit/Unfit stored modules with live PG/Logic check)
##     6: VIP HUB      (Unlocked after 6/6 agent chains: better rates + Tier+1 rare stock)
## Always compare against the TAB_* constants, never raw indices.

signal undocked
signal main_menu_requested

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const AsciiPortraitScript := preload("res://scripts/ui/ascii_portrait.gd")
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")
const LootGenScript := preload("res://scripts/economy/loot_gen.gd")
const ArtifactStubScript := preload("res://scripts/world/artifact_dive_stub.gd")
const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")

const FONT_SIZE := 16
const TABS := ["SUMMARY", "AGENTS", "MARKET", "BANK", "FABRICATOR", "HANGAR", "VIP HUB"]
const TAB_SUMMARY := 0
const TAB_AGENTS := 1
const TAB_MARKET := 2
const TAB_BANK := 3
const TAB_FABRICATOR := 4
const TAB_HANGAR := 5
const TAB_VIP := 6
const POD_TABS := ["HANGAR", "POD BAY"]
const POD_TAB_HANGAR := 0
const POD_TAB_BAY := 1

## Bank teller transfer sizes, cycled with up/down; -1 means "everything".
const BANK_STEPS := [10, 50, 100, 500, 1000, -1]
const MINERAL_ORDER := ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]
const MINERAL_FALLBACK := {
	"primeite": {"name": "Primeite", "tier": 1, "price": 4},
	"fibonite": {"name": "Fibonite", "tier": 2, "price": 11},
	"eulerium": {"name": "Eulerium", "tier": 3, "price": 30},
	"mandelbrite": {"name": "Mandelbrite", "tier": 4, "price": 80},
	"zetacite": {"name": "Zetacite", "tier": 5, "price": 210},
}

const BLUEPRINT_CATALOG := [
	{"id": "drill2", "name": "Lattice Drill Mk II", "kind": "module", "tier": 1, "crystals": 1, "craft_qb": 95},
	{"id": "pulse_laser", "name": "Pulse Laser", "kind": "module", "tier": 1, "crystals": 1, "craft_qb": 110},
	{"id": "sonic_emitter", "name": "Sonic Emitter", "kind": "module", "tier": 1, "crystals": 1, "craft_qb": 115},
	{"id": "drone", "name": "Pilotfish Drone", "kind": "module", "tier": 1, "crystals": 1, "craft_qb": 105},
	{"id": "shield_booster", "name": "Cavitation Shield Booster", "kind": "module", "tier": 1, "crystals": 1, "craft_qb": 100},
	{"id": "pressure_bulkhead", "name": "Pressure Bulkhead", "kind": "module", "tier": 1, "crystals": 1, "craft_qb": 90},
	{"id": "overdrive_cap", "name": "Overdrive Capacitor", "kind": "module", "tier": 1, "crystals": 1, "craft_qb": 115},
	{"id": "diver_mk2", "name": "Diver Mk II Hull (Rating 2)", "kind": "hull", "tier": 1, "crystals": 3, "craft_qb": 420},
	{"id": "corvette_mk1", "name": "Corvette Diver Mk I Hull", "kind": "hull", "tier": 2, "crystals": 3, "craft_qb": 980},
	{"id": "frigate_mk1", "name": "Frigate Diver Mk I Hull", "kind": "hull", "tier": 3, "crystals": 4, "craft_qb": 1950},
	{"id": "cruiser_mk1", "name": "Cruiser Diver Mk I Hull", "kind": "hull", "tier": 4, "crystals": 5, "craft_qb": 3800},
	{"id": "plasma_lance", "name": "Plasma Lance", "kind": "module", "tier": 2, "crystals": 1, "craft_qb": 220},
	{"id": "julia_projector", "name": "Julia Projector", "kind": "module", "tier": 2, "crystals": 2, "craft_qb": 260},
	{"id": "railspike_driver", "name": "Railspike Driver", "kind": "module", "tier": 2, "crystals": 1, "craft_qb": 210},
	{"id": "harpoon_gun", "name": "Harpoon Gun", "kind": "module", "tier": 2, "crystals": 1, "craft_qb": 185},
	{"id": "neural_firewall", "name": "Neural Firewall", "kind": "module", "tier": 3, "crystals": 2, "craft_qb": 340},
	{"id": "qad_drive", "name": "Quantum Alcubierre Drive", "kind": "module", "tier": 2, "crystals": 2, "craft_qb": 480},
	{"id": "voidic_reactor", "name": "Voidic Reactor", "kind": "module", "tier": 5, "crystals": 3, "craft_qb": 950},
	{"id": "wormhole_gen", "name": "Wormhole Generator", "kind": "module", "tier": 3, "crystals": 2, "craft_qb": 620},
]

var summary: Dictionary = {}
var sub: Node2D
var active_tab := 0
var _bank_step_idx := 2   # BANK_STEPS index (100 qb)
var selected_agent_idx := 0
var _right_x := 0.0   # right edge of the body, set each _draw; _line wraps to it
var selected_socket_mod := 0
var selected_lemma_idx := 0

var _open_t := 0.0
var _anim_t := 0.0
var _flash := ""
var _pod_mode := false
var _pod_info: Dictionary = {}
var _substation_mode := false
var _substation_data: Dictionary = {}
var _fallback_weapon := "dart"
var _market_stock: Array[Dictionary] = []
var _vip_stock: Array[Dictionary] = []
var _tab_rects: Array[Rect2] = []
var _click_actions: Array[Dictionary] = []
var _scrolls: Dictionary = {}
var _scroll_zones: Array[Dictionary] = []
var _body_bottom := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open(s: Dictionary) -> void:
	summary = s
	_pod_mode = false
	_pod_info = {}
	_substation_mode = false
	_substation_data = {}
	Game.docked = true
	Game.dock_kind = "station"
	Game.docked_pod = {}
	active_tab = 0
	selected_agent_idx = 0
	_open_t = 0.0
	_flash = ""
	_scrolls.clear()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AgentSystemScript.ensure_station_roster(Depth.current_tier)
	_refresh_station_stocks()
	get_tree().paused = true
	queue_redraw()


## Open streamlined Dock Terminal at a mid-traversal Habitation Pod (refit + status only).
func open_pod(pod: Dictionary) -> void:
	summary = {}
	_pod_mode = true
	_pod_info = pod.duplicate(true)
	_substation_mode = false
	_substation_data = {}
	if not Game.docked or Game.dock_kind != "pod":
		Game.dock_pod(pod)
	active_tab = 0
	_open_t = 0.0
	_flash = ""
	_scrolls.clear()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	queue_redraw()


## Open Substation Terminal inside an active Artifact Dive (no Abyss Tide turn).
func open_substation(station_data: Dictionary) -> void:
	summary = {}
	_pod_mode = false
	_pod_info = {}
	_substation_mode = true
	_substation_data = station_data.duplicate(true)
	Game.docked = true
	Game.dock_kind = "substation"
	Game.docked_pod = {}
	active_tab = 0
	_open_t = 0.0
	_flash = ""
	_scrolls.clear()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	queue_redraw()


func _refresh_station_stocks() -> void:
	var t := maxi(1, Depth.current_tier)
	var seed_base := int(Game.disc_seed) + Game.tide * 131
	_market_stock.clear()
	for e in BLUEPRINT_CATALOG:
		if str(e.kind) == "module":
			var it := LootGenScript.market_fixed_module(str(e.id), t)
			it["value_qb"] = int(round(float(e.craft_qb) * 1.85))
			_market_stock.append(it)
	_vip_stock.clear()
	for i in 3:
		var item := LootGenScript.roll_module(t + 1, "magic", true, seed_base + 500 + i * 89)
		item["value_qb"] = int(round(float(item.value_qb) * 0.8))
		_vip_stock.append(item)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if UiText.handle_wheel_zones(event, _scroll_zones, _scrolls):
		queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp := (event as InputEventMouseButton).position
		for i in _tab_rects.size():
			if _tab_rects[i].has_point(mp):
				active_tab = i
				_flash = ""
				queue_redraw()
				accept_event()
				return
		for act in _click_actions:
			var r: Rect2 = act.rect
			if r.has_point(mp):
				var cb: Callable = act.cb
				cb.call()
				queue_redraw()
				accept_event()
				return


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_pressed() and not event.is_echo():
		var k := event
		if _substation_mode:
			if k.is_action_pressed("menu_back"):
				_undock_now()
				get_viewport().set_input_as_handled()
				return
			var sc := InputSetup.choice_index(k)
			if sc >= 0 and sc <= 2:
				_run_substation_service(sc)
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
			return
		var tab_count := POD_TABS.size() if _pod_mode else TABS.size()
		if k.is_action_pressed("menu_right"):
			active_tab = (active_tab + 1) % tab_count
			_flash = ""
		elif k.is_action_pressed("menu_left"):
			active_tab = wrapi(active_tab - 1, 0, tab_count)
			_flash = ""
		elif k.is_action_pressed("dock_main_menu"):
			_go_main_menu()
		elif _pod_mode:
			if active_tab == POD_TAB_HANGAR:
				_handle_hangar_key(k)
			elif active_tab == POD_TAB_BAY and k.is_action_pressed("dock_save"):
				_manual_save()
		else:
			if active_tab == TAB_SUMMARY and (k.is_action_pressed("choice_3") or k.is_action_pressed("toggle_weapon")):
				_toggle_weapon()
			elif active_tab == TAB_SUMMARY and k.is_action_pressed("dock_save"):
				_manual_save()
			elif active_tab == TAB_AGENTS:
				_handle_agents_key(k)
			elif active_tab == TAB_MARKET:
				_handle_market_key(k)
			elif active_tab == TAB_BANK:
				_handle_bank_key(k)
			elif active_tab == TAB_FABRICATOR:
				_handle_fabricator_key(k)
			elif active_tab == TAB_HANGAR:
				_handle_hangar_key(k)
			elif active_tab == TAB_VIP:
				_handle_vip_key(k)
		queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_open_t += delta
	_anim_t += delta
	if not _pod_mode and active_tab == TAB_SUMMARY:
		if Input.is_action_just_pressed("buy_1"):
			_buy("drill2")
		elif Input.is_action_just_pressed("buy_2"):
			_buy("drone")
	if _open_t > 0.4 and (Input.is_action_just_pressed("undock") or Input.is_action_just_pressed("interact")):
		_undock_now()
		return
	queue_redraw()


func _undock_now() -> void:
	var was_pod := _pod_mode
	var was_substation := _substation_mode
	_pod_mode = false
	_pod_info = {}
	_substation_mode = false
	_substation_data = {}
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false
	if was_substation:
		Game.docked = false
		Game.dock_kind = "station"
		Game.docked_pod = {}
		Game.undocked_at_ms = Time.get_ticks_msec()
	elif was_pod:
		Game.undock_pod()
	else:
		Game.undock()
	undocked.emit()


func _go_main_menu() -> void:
	_manual_save()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_menu_requested.emit()


func _manual_save() -> void:
	if Game.active_slot < 1:
		Game.active_slot = 1
	if Game.save_slot(Game.active_slot):
		_flash = "Saved expedition to Slot %d." % Game.active_slot
	else:
		_flash = "Save failed."


func _buy(id: String) -> void:
	if Game.upgrade == id:
		_flash = "Already installed."
	elif Game.buy_upgrade(id):
		_flash = "Installed %s." % Game.UPGRADES[id].name
	else:
		_flash = "Not enough Bank Qbits (%d / %d qb)." % [Game.qbits, Game.UPGRADE_COST]


func _current_weapon() -> String:
	var w: Variant = Game.get("equipped_weapon")
	if w != null:
		return String(w)
	return _fallback_weapon


func _is_bow_weapon_id(mod_id: String) -> bool:
	if mod_id in ["pulse_laser", "sonic_emitter"]:
		return true
	var md := ModuleDef.get_module(mod_id)
	if md == null:
		return false
	return md.slot == "high" and md.mod_type != "harvester" and not md.id.begins_with("drill") and (md.dps > 0.0 or md.damage_type != "")


func _available_weapons() -> Array[String]:
	var list: Array[String] = []
	if Game.has_method("available_weapons"):
		for w in Game.available_weapons():
			list.append(String(w))
	else:
		list = ["dart", "pulse_laser"]
	for mid in Game.fitted_modules:
		if not list.has(mid) and _is_bow_weapon_id(mid):
			list.append(mid)
	return list


func _weapon_label(id: String) -> String:
	if id in ["dart", "pulse_laser", "sonic_emitter"] and Game.has_method("weapon_label"):
		return Game.weapon_label(id)
	var md := ModuleDef.get_module(id)
	if md != null:
		return "%s (%s)" % [md.name, md.damage_type.capitalize() if md.damage_type != "" else "Weapon"]
	return id.capitalize()


func _weapon_short_label(id: String) -> String:
	if id in ["dart", "pulse_laser", "sonic_emitter"] and Game.has_method("weapon_short_label"):
		return Game.weapon_short_label(id)
	var md := ModuleDef.get_module(id)
	if md != null:
		return md.name.to_upper()
	return id.to_upper()


func _toggle_weapon() -> void:
	var list := _available_weapons()
	var nxt: String
	if list.size() <= 3 and Game.has_method("toggle_weapon") and list.all(func(x: String) -> bool: return x in ["dart", "pulse_laser", "sonic_emitter"]):
		nxt = String(Game.call("toggle_weapon"))
	else:
		var cur := _current_weapon()
		var idx := list.find(cur)
		nxt = list[(idx + 1) % list.size()] if idx >= 0 else list[0]
		Game.set("equipped_weapon", nxt)
		if Game.has_signal("weapon_toggled"):
			Game.weapon_toggled.emit(nxt)
	_flash = "Primary mount switched -> %s." % _weapon_label(nxt)


# ── Tab Keyboard Handlers ────────────────────────────────────────────────────

func _agent_list(tier: int) -> Array[Dictionary]:
	var roster := AgentSystemScript.ensure_station_roster(tier)
	var list: Array[Dictionary] = []
	for ag in roster.get("specialists", []):
		if ag is Dictionary:
			list.append(ag as Dictionary)
	for ag in roster.get("generalists", []):
		if ag is Dictionary:
			list.append(ag as Dictionary)
	var hg: Variant = roster.get("honor_guard", {})
	if hg is Dictionary:
		list.append(hg as Dictionary)
	return list


func _get_scroll(key: String, total: int, visible_rows: int) -> int:
	var s := UiText.clamp_scroll(int(_scrolls.get(key, 0)), total, visible_rows)
	_scrolls[key] = s
	return s


func _register_scroll(key: String, rect: Rect2, total: int, visible_rows: int, bar_col: Color = Palette.TEAL) -> int:
	var s := _get_scroll(key, total, visible_rows)
	_scroll_zones.append({"rect": rect, "key": key, "total": total, "visible": visible_rows})
	if total > visible_rows:
		UiText.draw_scrollbar(self, rect, s, total, visible_rows, bar_col)
	return s


func _ensure_visible(key: String, idx: int, total: int, visible_rows: int) -> void:
	var vis := maxi(1, visible_rows)
	var s := _get_scroll(key, total, vis)
	if idx < s:
		s = idx
	elif idx >= s + vis:
		s = idx - vis + 1
	_scrolls[key] = UiText.clamp_scroll(s, total, vis)


func _range_tag(start_idx: int, visible_rows: int, total: int) -> String:
	if total <= visible_rows or visible_rows <= 0:
		return ""
	return " [%d-%d/%d · Wheel]" % [start_idx + 1, mini(total, start_idx + visible_rows), total]


func _handle_agents_key(k: InputEvent) -> void:
	var list := _agent_list(Depth.current_tier)
	if list.is_empty():
		return
	if k.is_action_pressed("menu_down"):
		selected_agent_idx = (selected_agent_idx + 1) % list.size()
		_ensure_visible("agents_list", selected_agent_idx, list.size(), 7)
	elif k.is_action_pressed("menu_up"):
		selected_agent_idx = wrapi(selected_agent_idx - 1, 0, list.size())
		_ensure_visible("agents_list", selected_agent_idx, list.size(), 7)
	elif k.is_action_pressed("dock_accept"):
		_accept_selected_agent()
	elif k.is_action_pressed("dock_turn_in"):
		_turn_in_selected_agent()


func _accept_selected_agent() -> void:
	var list := _agent_list(Depth.current_tier)
	if selected_agent_idx >= list.size():
		return
	var ag := list[selected_agent_idx]
	var res := AgentSystemScript.accept_agent_next(Depth.current_tier, str(ag.id))
	_flash = "Accepted mission from %s." % str(ag.name) if bool(res.ok) else str(res.reason)


func _turn_in_selected_agent() -> void:
	var list := _agent_list(Depth.current_tier)
	if selected_agent_idx >= list.size():
		return
	var ag := list[selected_agent_idx]
	var step := int(ag.get("step", 0))
	var missions: Array = ag.get("missions", [])
	if step >= missions.size():
		_flash = "Chain already completed."
		return
	var cid := str((missions[step] as Dictionary).get("id", ""))
	var res := AgentSystemScript.turn_in_contract(cid, false)
	if bool(res.ok):
		var extra := " [VIP HUB UNLOCKED!]" if bool(res.get("vip_now", false)) else ""
		_flash = "Claimed +%d qb (+%d crystals).%s" % [int(res.qb), int(res.crystals), extra]
	else:
		_flash = str(res.reason)


func _handle_market_key(k: InputEvent) -> void:
	var c := InputSetup.choice_index(k)
	if c == 0:
		_market_buy_darts()
	elif c == 1:
		_market_buy_consumable("charge_cell", 40, "Charge Cell")
	elif c == 2:
		_market_buy_consumable("analysis_ping", 30, "Analysis Ping")
	elif c >= 3 and c <= 5 and _market_stock.size() > c - 3:
		_market_buy_module(c - 3, false)
	elif k.is_action_pressed("identify"):
		_identify_all_stored()


func _market_price(base_cost: int) -> int:
	return maxi(1, roundi(float(base_cost) * Game.price_multiplier()))


func _clear_wanted_bounty() -> void:
	var res := Game.pay_bounty(false)
	if bool(res.get("ok", false)):
		_flash = "Wanted Bounty cleared (-%d qb)." % int(res.get("paid", 0))
	else:
		_flash = str(res.get("reason", "Unable to clear bounty."))


func _market_buy_darts() -> void:
	var cost := _market_price(30)
	if Game.darts >= Game.MAX_DARTS:
		_flash = "Dart magazine already full."
	elif Game.qbits < cost:
		_flash = "Need %d Bank Qbits." % cost
	else:
		Game.qbits -= cost
		Game.darts = mini(Game.MAX_DARTS, Game.darts + 20)
		Game.qbits_changed.emit(Game.qbits)
		_flash = "Loaded +20 Kinetic Darts (-%d qb)." % cost


func _market_buy_consumable(cid: String, base_cost: int, label: String) -> void:
	var cost := _market_price(base_cost)
	if Game.qbits < cost:
		_flash = "Need %d Bank Qbits." % cost
	else:
		Game.qbits -= cost
		Game.consumables[cid] = int(Game.consumables.get(cid, 0)) + 1
		Game.qbits_changed.emit(Game.qbits)
		Game.inventory_changed.emit()
		_flash = "Purchased %s (-%d qb)." % [label, cost]


func _market_buy_artifact_key() -> void:
	var cost := _market_price(260)
	if Game.qbits < cost:
		_flash = "Need %d Bank Qbits." % cost
		return
	Game.qbits -= cost
	var art := ArtifactSystemScript.roll_artifact(maxi(1, Depth.current_tier), false, int(Time.get_ticks_usec()) ^ int(Game.tide * 997), "common")
	Game.grant_artifact(art)
	Game.qbits_changed.emit(Game.qbits)
	_flash = "Purchased %s (-%d qb) -> Inventory [A]." % [str(art.get("title", "Common Artifact Key")), cost]


func _run_substation_service(idx: int) -> void:
	var svcs: Array = _substation_data.get("services", [])
	if idx < 0 or idx >= svcs.size():
		return
	var svc := svcs[idx] as Dictionary
	var svc_id := str(svc.get("id", ""))
	var art_tier := maxi(1, int(Game.active_artifact.get("tier", Depth.current_tier)))
	var free_flag := bool(svc.get("free", false))
	var res := ArtifactSystemScript.execute_substation_service(svc_id, Game, sub, art_tier, free_flag)
	_flash = str(res.get("message", "Service complete." if bool(res.get("ok", false)) else "Service unavailable."))


func _market_buy_module(idx: int, is_vip: bool) -> void:
	var pool := _vip_stock if is_vip else _market_stock
	if idx < 0 or idx >= pool.size():
		return
	var item := pool[idx]
	if item.is_empty():
		_flash = "Sold out."
		return
	var base_cost := int(item.get("value_qb", 180))
	var cost := base_cost if is_vip else _market_price(base_cost)
	if Game.qbits < cost:
		_flash = "Need %d Bank Qbits." % cost
		return
	Game.qbits -= cost
	Game.grant_module_item(item)
	if is_vip:
		pool[idx] = {}
	Game.qbits_changed.emit(Game.qbits)
	_flash = "Bought fixed module %s (-%d qb) -> Hangar." % [LootGenScript.display_name(item), cost]


func _market_buy_hull(hull_id_buy: String, base_cost: int) -> void:
	var cost := _market_price(base_cost)
	if hull_id_buy in Game.owned_hulls:
		_flash = "%s already owned in Hangar." % hull_id_buy.to_upper()
		return
	if Game.qbits < cost:
		_flash = "Need %d Bank Qbits." % cost
		return
	Game.qbits -= cost
	Game.owned_hulls.append(hull_id_buy)
	Game.qbits_changed.emit(Game.qbits)
	Game.inventory_changed.emit()
	_flash = "Purchased %s hull (-%d qb) -> Hangar." % [hull_id_buy.to_upper(), cost]


func _buy_or_craft_lemma(lemma_id: String, base_cost: int, is_craft: bool) -> void:
	var cost := base_cost if is_craft else _market_price(base_cost)
	if Game.qbits < cost:
		_flash = "Need %d Bank Qbits." % cost
		return
	Game.qbits -= cost
	Game.stored_lemmas.append(lemma_id)
	Game.qbits_changed.emit(Game.qbits)
	Game.inventory_changed.emit()
	var lname := str(LootGenScript.lemma_spec(lemma_id).get("name", lemma_id))
	_flash = "%s %s (-%d qb) -> Socket Workbench." % ["Crafted" if is_craft else "Bought", lname, cost]


func _craft_consumable(kind: String, cost: int, label: String) -> void:
	if Game.qbits < cost:
		_flash = "Need %d Bank Qbits." % cost
		return
	if kind == "darts":
		if Game.darts >= Game.MAX_DARTS:
			_flash = "Dart magazine already full."
			return
		Game.qbits -= cost
		Game.darts = mini(Game.MAX_DARTS, Game.darts + 20)
	else:
		Game.qbits -= cost
		Game.consumables[kind] = int(Game.consumables.get(kind, 0)) + 1
	Game.qbits_changed.emit(Game.qbits)
	Game.inventory_changed.emit()
	_flash = "Crafted %s (-%d qb)." % [label, cost]


func _socket_selected_lemma() -> void:
	if not Game.docked or not visible:
		_flash = "Cannot customize sockets mid-traversal. Dock first."
		return
	if selected_socket_mod < 0 or selected_socket_mod >= Game.stored_modules.size():
		_flash = "Select a stored module in the Workbench first."
		return
	if selected_lemma_idx < 0 or selected_lemma_idx >= Game.stored_lemmas.size():
		_flash = "No Lemma selected/owned. Craft or buy one first."
		return
	var item := Game.stored_modules[selected_socket_mod]
	var lid := Game.stored_lemmas[selected_lemma_idx]
	var res := LootGenScript.socket_lemma(item, lid)
	if bool(res.ok):
		Game.stored_lemmas.remove_at(selected_lemma_idx)
		selected_lemma_idx = clampi(selected_lemma_idx, 0, maxi(0, Game.stored_lemmas.size() - 1))
		Game.inventory_changed.emit()
		_flash = "Customized %s!" % LootGenScript.display_name(item)
	else:
		_flash = str(res.reason)


## Upgrade Bench (GDD §6.2): spend 120 qb + 1 Data Crystal to upgrade rarity & reroll affixes.
func _reroll_selected_module() -> void:
	if not Game.docked or not visible:
		_flash = "Upgrade Bench requires docking at a Benthic Station."
		return
	if selected_socket_mod < 0 or selected_socket_mod >= Game.stored_modules.size():
		_flash = "Select a stored module in the Workbench first."
		return
	var item := Game.stored_modules[selected_socket_mod]
	var crys_t := clampi(int(item.get("tier", 1)), 1, 5)
	var cost_qb := 120 * crys_t
	var avail_c := int(Game.data_crystals.get(crys_t, 0))
	if avail_c < 1:
		_flash = "Need 1 T%d Data Crystal to recalibrate affixes." % crys_t
		return
	if Game.qbits < cost_qb:
		_flash = "Need %d Bank Qbits to recalibrate affixes." % cost_qb
		return
	Game.qbits -= cost_qb
	Game.data_crystals[crys_t] = avail_c - 1
	var upgraded := LootGenScript.reroll_module(item, true)
	Game.stored_modules[selected_socket_mod] = upgraded
	Game.qbits_changed.emit(Game.qbits)
	Game.crystals_changed.emit(Game.data_crystals)
	Game.inventory_changed.emit()
	_flash = "Recalibrated -> %s [%s]!" % [LootGenScript.display_name(upgraded), str(upgraded.get("rarity", "standard")).to_upper()]


## Recursion Forge (GDD §20.4): re-tier a stored module by +5 tiers keeping affixes & sockets.
func _forge_re_tier_selected() -> void:
	if not Game.docked or not visible:
		_flash = "Recursion Forge requires docking at a Benthic Station."
		return
	if selected_socket_mod < 0 or selected_socket_mod >= Game.stored_modules.size():
		_flash = "Select a stored module in the Workbench first."
		return
	var item := Game.stored_modules[selected_socket_mod]
	var old_tier := maxi(1, int(item.get("tier", 1)))
	var crys_t := clampi(old_tier, 1, 5)
	var cost_qb := 250 * old_tier
	var avail_c := int(Game.data_crystals.get(crys_t, 0))
	if avail_c < 1:
		_flash = "Need 1 T%d Data Crystal for Recursion Forge T+5." % crys_t
		return
	if Game.qbits < cost_qb:
		_flash = "Need %d Bank Qbits for Recursion Forge T+5." % cost_qb
		return
	var target_tier := old_tier + 5
	var forged := LootGenScript.re_tier_module(item, target_tier)
	Game.qbits -= cost_qb
	Game.data_crystals[crys_t] = avail_c - 1
	Game.stored_modules[selected_socket_mod] = forged
	Game.qbits_changed.emit(Game.qbits)
	Game.crystals_changed.emit(Game.data_crystals)
	Game.inventory_changed.emit()
	_flash = "Recursion Forge: %s -> T%d (-%d qb, -1 T%d♦)." % [LootGenScript.display_name(forged), int(forged.get("tier", target_tier)), cost_qb, crys_t]


## Recursion Cube (GDD §14.7): transmute 3 identical Lemmas into 1 next-grade Lemma.
func _transmute_selected_lemmas() -> void:
	if not Game.docked or not visible:
		_flash = "Recursion Cube requires docking at a Benthic Station."
		return
	if selected_lemma_idx < 0 or selected_lemma_idx >= Game.stored_lemmas.size():
		_flash = "Select an owned Lemma first."
		return
	var lid := Game.stored_lemmas[selected_lemma_idx]
	var idxs: Array[int] = []
	for i in Game.stored_lemmas.size():
		if Game.stored_lemmas[i] == lid:
			idxs.append(i)
			if idxs.size() == 3:
				break
	if idxs.size() < 3:
		var lname := str(LootGenScript.lemma_spec(lid).get("name", lid))
		_flash = "Need 3 identical %s to transmute (have %d)." % [lname, idxs.size()]
		return
	var res := LootGenScript.transmute_lemmas([lid, lid, lid])
	if not bool(res.get("ok", false)):
		_flash = str(res.get("reason", "Cannot transmute Lemma."))
		return
	for k in range(idxs.size() - 1, -1, -1):
		Game.stored_lemmas.remove_at(idxs[k])
	var nxt_id := str(res.get("result", ""))
	Game.stored_lemmas.append(nxt_id)
	selected_lemma_idx = clampi(Game.stored_lemmas.size() - 1, 0, maxi(0, Game.stored_lemmas.size() - 1))
	Game.inventory_changed.emit()
	var nxt_name := str((res.get("spec", {}) as Dictionary).get("name", nxt_id))
	_flash = "Recursion Cube: 3x %s -> %s!" % [lid, nxt_name]


## Recursion Cube (GDD §14.7): add 1 socket slot to the selected stored module.
func _add_socket_selected() -> void:
	if not Game.docked or not visible:
		_flash = "Recursion Cube requires docking at a Benthic Station."
		return
	if selected_socket_mod < 0 or selected_socket_mod >= Game.stored_modules.size():
		_flash = "Select a stored module in the Workbench first."
		return
	const COST_QB := 150
	if Game.qbits < COST_QB:
		_flash = "Need %d Bank Qbits to add a socket." % COST_QB
		return
	var item := Game.stored_modules[selected_socket_mod]
	var res := LootGenScript.add_socket_to_item(item, 1)
	if not bool(res.get("ok", false)):
		_flash = str(res.get("reason", "Cannot add socket."))
		return
	Game.qbits -= COST_QB
	Game.stored_modules[selected_socket_mod] = res.item
	Game.qbits_changed.emit(Game.qbits)
	Game.inventory_changed.emit()
	_flash = "Recursion Cube: +1 socket on %s (%d max, -%d qb)." % [LootGenScript.display_name(res.item), int(res.sockets_max), COST_QB]


func _identify_all_stored() -> void:
	var count := 0
	for it in Game.stored_modules:
		if not bool(it.get("identified", true)):
			if int(Game.consumables.get("analysis_ping", 0)) > 0:
				Game.consumables["analysis_ping"] = int(Game.consumables.get("analysis_ping", 0)) - 1
				LootGenScript.identify_item(it)
				count += 1
			elif Game.qbits >= 25:
				Game.qbits -= 25
				LootGenScript.identify_item(it)
				count += 1
	Game.qbits_changed.emit(Game.qbits)
	Game.inventory_changed.emit()
	_flash = "Identified %d module(s)." % count if count > 0 else "Nothing unidentified (or need Analysis Ping / 25 qb)."


## Bank teller keys: up/down pick the transfer size, [1]/LB deposit it,
## [2]/RB withdraw it, [3] deposit everything, [4] withdraw everything.
func _handle_bank_key(k: InputEvent) -> void:
	if k.is_action_pressed("menu_up"):
		_bank_step_idx = wrapi(_bank_step_idx + 1, 0, BANK_STEPS.size())
		_flash = ""
	elif k.is_action_pressed("menu_down"):
		_bank_step_idx = wrapi(_bank_step_idx - 1, 0, BANK_STEPS.size())
		_flash = ""
	elif k.is_action_pressed("buy_1"):
		_bank_deposit(_bank_step())
	elif k.is_action_pressed("buy_2"):
		_bank_withdraw(_bank_step())
	elif k.is_action_pressed("choice_3"):
		_bank_deposit(-1)
	elif k.is_action_pressed("choice_4"):
		_bank_withdraw(-1)


func _bank_step() -> int:
	return int(BANK_STEPS[_bank_step_idx])


## Deposit `amount` wallet Qbits (-1 = all) into the Station bank.
func _bank_deposit(amount: int) -> void:
	if Game.wallet_qbits <= 0:
		_flash = "Wallet is empty: nothing to deposit."
		return
	var moved := Game.deposit_qbits(Game.wallet_qbits if amount < 0 else amount)
	_flash = "Deposited %d qb into the Bank (safe on death)." % moved


## Withdraw `amount` banked Qbits (-1 = all) into the carried wallet.
func _bank_withdraw(amount: int) -> void:
	if Game.qbits <= 0:
		_flash = "Bank is empty: nothing to withdraw."
		return
	var moved := Game.withdraw_qbits(Game.qbits if amount < 0 else amount)
	_flash = "Withdrew %d qb to your Wallet. It is lost if you die at sea." % moved


func _handle_fabricator_key(k: InputEvent) -> void:
	var idx := InputSetup.choice_index(k)
	if idx >= 0:
		var s0 := int(_scrolls.get("fab_blueprints", 0))
		var target := s0 + idx
		if target >= 0 and target < BLUEPRINT_CATALOG.size():
			_fabricate_or_bind(target)


func _fabricate_or_bind(idx: int) -> void:
	var entry: Dictionary = BLUEPRINT_CATALOG[idx]
	var id := str(entry.id)
	var t := int(entry.tier)
	if not (id in Game.bound_blueprints):
		var cost_c := int(entry.crystals)
		if Game.bind_blueprint(id, t, cost_c):
			_flash = "Bound blueprint: %s (-%d T%d crystal)." % [str(entry.name), cost_c, t]
		else:
			_flash = "Need %d T%d Data Crystal(s) to bind %s." % [cost_c, t, str(entry.name)]
		return
	var qb_cost := int(entry.craft_qb)
	if Game.qbits < qb_cost:
		_flash = "Need %d qb to fabricate %s." % [qb_cost, str(entry.name)]
		return
	if str(entry.kind) == "hull":
		if id in Game.owned_hulls:
			_flash = "Hull %s already owned in Hangar." % str(entry.name)
			return
		Game.qbits -= qb_cost
		Game.owned_hulls.append(id)
		Game.qbits_changed.emit(Game.qbits)
		Game.inventory_changed.emit()
		_flash = "Fabricated hull %s -> Hangar." % str(entry.name)
	else:
		Game.qbits -= qb_cost
		var crafted := LootGenScript.craft_module(id, t, str(entry.name), qb_cost)
		Game.grant_module_item(crafted)
		Game.qbits_changed.emit(Game.qbits)
		_flash = "Crafted %s (2 sockets! -%d qb) -> Hangar / Workbench." % [str(entry.name), qb_cost]


func _handle_hangar_key(k: InputEvent) -> void:
	if k.is_action_pressed("dock_cycle_hull"):
		_cycle_hull()
	elif k.is_action_pressed("toggle_weapon"):
		_toggle_weapon()
	var idx := InputSetup.choice_index(k)
	if idx >= 0:
		var s0 := int(_scrolls.get("hangar_stored", 0))
		var target := s0 + idx
		if target >= 0 and target < Game.stored_modules.size():
			_fit_stored_index(target)


func _cycle_hull() -> void:
	if not Game.docked or not visible:
		_flash = "Cannot swap hulls mid-traversal. Dock at Station or Habitation Pod."
		return
	if Game.owned_hulls.size() <= 1:
		_flash = "Only Diver Mk I in Hangar. Fabricate Diver Mk II first."
		return
	var cur_i := Game.owned_hulls.find(Game.hull_id)
	var nxt: String = Game.owned_hulls[(cur_i + 1) % Game.owned_hulls.size()]
	Game.hull_id = nxt
	if sub and sub.has_method("refresh_fitting"):
		sub.call("refresh_fitting")
	_flash = "Active hull switched to %s." % nxt.to_upper()


func _mastery_levels() -> Dictionary:
	var out: Dictionary = {}
	var raw: Variant = Game.get("module_mastery")
	if raw is Dictionary:
		for k in (raw as Dictionary):
			var v: Variant = (raw as Dictionary)[k]
			out[k] = int((v as Dictionary).get("level", 0)) if v is Dictionary else int(v)
	return out


func _fit_stored_index(idx: int) -> void:
	if not Game.docked or not visible:
		_flash = "Cannot modify fitting mid-traversal. Dock at Station or Habitation Pod."
		return
	if idx < 0 or idx >= Game.stored_modules.size():
		return
	var item := Game.stored_modules[idx]
	if not bool(item.get("identified", true)):
		_flash = "Identify item on Market tab before fitting."
		return
	var def_id := str(item.get("def_id", ""))
	if def_id == "":
		return
	if Game.fitted_modules.has(def_id):
		_flash = "Cannot fit: %s already fitted (unfit first to replace)." % str(item.get("base_name", def_id))
		return

	var hull_def := HullDef.get_hull(Game.hull_id)
	var max_total := hull_def.high_slots + hull_def.mid_slots + hull_def.low_slots + hull_def.core_slots + hull_def.graft_slots
	if Game.fitted_modules.size() >= max_total:
		_flash = "Cannot fit: All %d hull slots occupied." % max_total
		return

	var test_items: Array = []
	var fitted_it: Variant = Game.get("fitted_items")
	if fitted_it is Array and (fitted_it as Array).size() == Game.fitted_modules.size():
		test_items = (fitted_it as Array).duplicate()
	else:
		for fm in Game.fitted_modules:
			test_items.append({"def_id": fm})
	test_items.append(item)
	var fit_cls: Variant = load("res://scripts/fitting/fitting.gd")
	var fit: Variant = fit_cls.call("from_items", Game.hull_id, test_items, Game.pilot_attrs, Game.skill_ranks, _mastery_levels(), Game.ng_cycle)
	if fit != null and not bool(fit.get("valid")):
		var raw_errs: Variant = fit.get("errors")
		var err_msg := "Over slot or budget limit"
		if raw_errs is Array and not (raw_errs as Array).is_empty():
			err_msg = str((raw_errs as Array)[0])
		_flash = "Cannot fit: %s" % err_msg
		return
	Game.fitted_modules.append(def_id)
	Game.fitted_items.append(item.duplicate(true))
	if _is_bow_weapon_id(def_id):
		Game.equipped_weapon = def_id
		if Game.has_signal("weapon_toggled"):
			Game.weapon_toggled.emit(def_id)
	Game.stored_modules.remove_at(idx)
	Game.inventory_changed.emit()
	if sub and sub.has_method("refresh_fitting"):
		sub.call("refresh_fitting")
	_flash = "Fitted %s onto %s." % [LootGenScript.display_name(item), Game.hull_id.to_upper()]


func _unfit_index(idx: int) -> void:
	if not Game.docked or not visible:
		_flash = "Cannot unfit modules mid-traversal. Dock at Station or Habitation Pod."
		return
	if idx < 0 or idx >= Game.fitted_modules.size():
		return
	var def_id := Game.fitted_modules[idx]
	Game.fitted_modules.remove_at(idx)
	var item: Dictionary
	if idx < Game.fitted_items.size():
		item = Game.fitted_items[idx]
		Game.fitted_items.remove_at(idx)
	else:
		item = LootGenScript.market_fixed_module(def_id, Depth.current_tier)
	Game.grant_module_item(item)
	if not (Game.equipped_weapon in _available_weapons()):
		Game.equipped_weapon = "dart"
		if Game.has_signal("weapon_toggled"):
			Game.weapon_toggled.emit("dart")
	if sub and sub.has_method("refresh_fitting"):
		sub.call("refresh_fitting")
	_flash = "Unfitted %s -> Hangar storage." % LootGenScript.display_name(item)


func _sell_stored_index(idx: int, rate: float) -> void:
	if idx < 0 or idx >= Game.stored_modules.size():
		return
	var item := Game.stored_modules[idx]
	var price := maxi(15, int(round(float(item.get("value_qb", 140)) * rate)))
	Game.qbits += price
	Game.stored_modules.remove_at(idx)
	Game.qbits_changed.emit(Game.qbits)
	Game.inventory_changed.emit()
	_flash = "Sold %s for +%d qb." % [LootGenScript.display_name(item), price]


func _handle_vip_key(k: InputEvent) -> void:
	if not AgentSystemScript.is_vip_unlocked(Depth.current_tier):
		return
	var c := InputSetup.choice_index(k)
	if c >= 0 and c <= 2 and _vip_stock.size() > c:
		_market_buy_module(c, true)


# ── Rendering Helpers ────────────────────────────────────────────────────────

func _mineral_meta(id: String) -> Dictionary:
	if ResourceLoader.exists("res://scripts/economy/mineral_db.gd"):
		var mdb: Variant = load("res://scripts/economy/mineral_db.gd")
		if mdb != null:
			return {
				"name": String(mdb.call("name_for", id)),
				"tier": int(mdb.call("tier_for", id)),
				"price": int(mdb.call("value_for", id, Depth.current_tier)),
			}
	return MINERAL_FALLBACK[id]


func _mineral_breakdown_lines(died: bool) -> Array[Dictionary]:
	var sold_map: Variant = summary.get("minerals_sold")
	if sold_map == null or not (sold_map is Dictionary):
		var ore_sold := int(summary.get("ore_sold", 0))
		sold_map = {"primeite": ore_sold} if ore_sold > 0 else {}
	var lines: Array[Dictionary] = []
	var parts: Array[String] = []
	var any := false
	for id in MINERAL_ORDER:
		var qty := int((sold_map as Dictionary).get(id, 0))
		var meta := _mineral_meta(id)
		if qty > 0:
			any = true
			parts.append("%s x%d (%d qb)" % [meta.name, qty, qty * int(meta.price)])
		else:
			parts.append("%s x0" % meta.name)
	if died:
		lines.append({"text": "CARGO + WALLET QBITS LOST IN ABYSS  (Hull & Fitted Modules Retained)", "color": Palette.AMBER})
	elif not any:
		lines.append({"text": "MINERALS SOLD  none", "color": Color(Palette.FOAM, 0.65)})
	else:
		lines.append({"text": "MINERALS  " + "  ·  ".join(parts.slice(0, 3)), "color": Palette.FOAM})
		lines.append({"text": "          " + "  ·  ".join(parts.slice(3, 5)), "color": Palette.FOAM})
	return lines


func _crystals_line() -> Dictionary:
	var dc: Variant = Game.get("data_crystals")
	var parts: Array[String] = []
	var total := 0
	for t in range(1, 6):
		var n := 0
		if dc is Dictionary:
			n = int((dc as Dictionary).get(t, (dc as Dictionary).get(str(t), 0)))
		total += n
		parts.append("T%d:%d" % [t, n])
	var col := Palette.AMBER if total > 0 else Color(Palette.TEAL, 0.8)
	return {"text": "DATA CRYSTALS  %s   (total %d)" % ["  ".join(parts), total], "color": col}


## One body line at baseline `y`, wrapped at the panel's right edge (never past
## it). Returns the next baseline.
func _line(font: Font, y: float, x: float, text: String, col: Color, size := FONT_SIZE) -> float:
	return UiText.draw_wrapped(self, font, Vector2(x, y), text, _right_x - x, size, col, size * 1.48)


func _add_button(r: Rect2, label: String, col: Color, cb: Callable) -> void:
	draw_rect(r, Color(Palette.NAVY_DEEP, 0.9), true)
	draw_rect(r, col, false, 1.2)
	UiText.draw_fit(self, Palette.mono_font, Vector2(r.position.x + 10.0, r.position.y + r.size.y * 0.65),
			label, r.size.x - 20.0, 13, col, 10)
	_click_actions.append({"rect": r, "cb": cb})


func _draw() -> void:
	if not visible:
		return
	var vs := get_viewport_rect().size
	var font := Palette.mono_font
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY_DEEP, 0.92), true)

	var w := minf(1160.0, vs.x - 80.0)
	var x := (vs.x - w) * 0.5
	_right_x = x + w
	var top_y := 52.0
	var frame := Rect2(x - 24.0, top_y, w + 48.0, minf(760.0, vs.y - 96.0))
	draw_rect(frame, Color(Palette.NAVY, 0.95), true)
	UiText.draw_window_bg(self, frame)
	draw_rect(frame, Color(Palette.TEAL, 0.65), false, 1.5)

	var station_title := WorldLawsScript.station_name(Depth.current_tier)
	var vip_open := AgentSystemScript.is_vip_unlocked(Depth.current_tier)
	if _substation_mode:
		var sub_name := str(_substation_data.get("name", "OUTPOST"))
		var art_stratum := maxi(1, int(Game.active_artifact.get("current_stratum", 1)))
		UiText.draw_fit(self, font, Vector2(x, top_y + 32.0),
				"ARTIFACT SUBSTATION · %s · STRATUM %d" % [sub_name, art_stratum],
				w, 20, Palette.AMBER, 13)
	elif _pod_mode:
		var pod_name := str(_pod_info.get("name", "HABITATION POD"))
		UiText.draw_fit(self, font, Vector2(x, top_y + 32.0),
				"HABITATION %s  ·  TIER %s %s  ·  FIELD REFIT BAY (NO CARGO SALE)" % [
					pod_name, WorldLawsScript.roman(Depth.current_tier),
					WorldLawsScript.sublevel_name(Depth.current_tier, Depth.current_sublevel).to_upper()
				], w, 19, Palette.TEAL, 13)
	else:
		UiText.draw_fit(self, font, Vector2(x, top_y + 32.0),
				"BENTHIC STATION %s  ·  TIER %s  ·  TIDE %02d  ·  BANK %d qb" % [
					station_title, WorldLawsScript.roman(Depth.current_tier), Game.tide, Game.qbits
				], w, 20, Palette.TEAL, 13)

	# Tab strip.
	_tab_rects.clear()
	_click_actions.clear()
	_scroll_zones.clear()
	_body_bottom = frame.end.y - 84.0
	var tx := x
	var ty := top_y + 48.0
	if _substation_mode:
		_draw_substation_body(font, x, ty + 18.0, w)
	else:
		var active_tabs: Array = POD_TABS if _pod_mode else TABS
		for i in active_tabs.size():
			var tab_name: String = str(active_tabs[i])
			if not _pod_mode and i == TAB_VIP and not vip_open:
				tab_name = "VIP [LOCKED]"
			var tw := minf(168.0, (w - 10.0 * float(active_tabs.size() - 1)) / float(active_tabs.size()))
			var tr := Rect2(tx, ty, tw, 30.0)
			_tab_rects.append(tr)
			var sel := (i == active_tab)
			draw_rect(tr, Color(Palette.VIOLET_DEEP if sel else Palette.NAVY_DEEP, 0.85), true)
			draw_rect(tr, Palette.AMBER if sel else Color(Palette.TEAL, 0.45), false, 1.5 if sel else 1.0)
			UiText.draw_fit(self, font, Vector2(tx + 12.0, ty + 20.0), tab_name, tw - 20.0,
					13, Palette.AMBER if sel else Palette.FOAM, 10)
			tx += tw + 10.0

		var body_y := ty + 54.0
		if _pod_mode:
			match active_tab:
				POD_TAB_HANGAR:
					_draw_hangar_tab(font, x, body_y, w)
				_:
					_draw_pod_bay_tab(font, x, body_y, w, station_title)
		else:
			match active_tab:
				TAB_SUMMARY:
					_draw_summary_tab(font, x, body_y, w, station_title)
				TAB_AGENTS:
					_draw_agents_tab(font, frame, x, body_y, w)
				TAB_MARKET:
					_draw_market_tab(font, x, body_y, w)
				TAB_BANK:
					_draw_bank_tab(font, x, body_y, w)
				TAB_FABRICATOR:
					_draw_fabricator_tab(font, x, body_y, w)
				TAB_HANGAR:
					_draw_hangar_tab(font, x, body_y, w)
				TAB_VIP:
					_draw_vip_tab(font, x, body_y, w)

	if _flash != "":
		UiText.draw_wrapped(self, font, Vector2(x, frame.end.y - 72.0), _flash, w, 15, Palette.AMBER, 20.0, 2)

	var foot_hint := "[1..3] Use Substation Service   [ENTER / F / ESC] Undock Substation" if _substation_mode else (
		"[LEFT/RIGHT or Click Tab] Switch Section   [ENTER / F] Undock Pod (Resume Traversal)   [M] Save & Main Menu" if _pod_mode else
		"[LEFT/RIGHT or Click Tab] Switch Section   [ENTER / F] Undock (Tide turns)   [M] Save & Main Menu"
	)
	UiText.draw_fit(self, font, Vector2(x, frame.end.y - 24.0), foot_hint, w, 13, Palette.TEAL)


func _draw_substation_body(font: Font, x: float, y: float, w: float) -> void:
	var art_title := str(Game.active_artifact.get("title", "ACTIVE ARTIFACT"))
	var art_tier := maxi(1, int(Game.active_artifact.get("tier", Depth.current_tier)))
	y = _line(font, y, x, "SECTOR: %s (Tier %s)   ·   WALLET %d ¤   ·   BANK %d qb" % [
		art_title, WorldLawsScript.roman(art_tier), Game.wallet_qbits, Game.qbits
	], Palette.TEAL, 16)
	y = _line(font, y + 2.0, x, "CARGO %d ore (est. %d qb)   ·   DARTS %d/%d   CELLS %d   PINGS %d   ANCHORS %d" % [
		Game.cargo_ore, Game.total_cargo_value(), Game.darts, Game.MAX_DARTS,
		int(Game.consumables.get("charge_cell", 0)),
		int(Game.consumables.get("analysis_ping", 0)),
		int(Game.consumables.get("temporal_anchor", 0)),
	], Palette.FOAM, 14)

	var cm_parts: Array[String] = []
	for mid in MINERAL_ORDER:
		var qty := int(Game.cargo_minerals.get(mid, 0))
		if qty > 0:
			cm_parts.append("%s x%d" % [_mineral_meta(mid).name, qty])
	if not cm_parts.is_empty():
		y = _line(font, y + 2.0, x, "CARGO MANIFEST: " + "  ·  ".join(cm_parts), Color(Palette.FOAM, 0.8), 13)

	var beacon_txt := "RESTORE BEACON: ARMED (STRATUM %d)" % int(Game.restore_beacon.get("stratum", 1)) if not Game.restore_beacon.is_empty() else "RESTORE BEACON: NOT SET"
	y = _line(font, y + 2.0, x, beacon_txt, Palette.AMBER if not Game.restore_beacon.is_empty() else Color(Palette.TEAL, 0.75), 13)
	y += 14.0

	y = _line(font, y, x, "AVAILABLE SUBSTATION SERVICES (Click or press [1..3]):", Palette.AMBER, 15)
	y += 6.0
	var svcs: Array = _substation_data.get("services", [])
	if svcs.is_empty():
		y = _line(font, y, x, "No active services rolled on this Substation.", Color(Palette.FOAM, 0.6), 14)
	else:
		var max_svcs := mini(3, svcs.size())
		for i in max_svcs:
			var svc := svcs[i] as Dictionary
			var s_name := str(svc.get("name", str(svc.get("id", "Service"))))
			var s_desc := str(svc.get("desc", ""))
			var free_tag := " [FREE]" if bool(svc.get("free", false)) else ""
			var idx_ref := i
			var btn_lbl := "[%d] %s%s — %s" % [i + 1, s_name, free_tag, s_desc]
			_add_button(Rect2(x, y, minf(820.0, w), 36.0), btn_lbl, Palette.TEAL, func() -> void: _run_substation_service(idx_ref))
			y += 46.0

	y += 12.0
	_add_button(Rect2(x, y, 280.0, 32.0), "[ENTER / F / ESC] UNDOCK SUBSTATION", Palette.AMBER, _undock_now)


func _draw_summary_tab(font: Font, x: float, y: float, w: float, station_title: String) -> void:
	var died: bool = summary.get("outcome", "") == "died"
	var head := "EXPEDITION %02d  ·  %s" % [summary.get("expedition", 0),
			"HULL RECOVERED AT %s" % station_title if died else "DOCKED CLEANLY"]
	y = _line(font, y, x, head, Palette.AMBER if died else Palette.FOAM, 19)
	var dur: float = summary.get("duration_s", 0.0)
	var by: Dictionary = summary.get("damage_by_source", {})
	var dmg_parts := []
	for k in by:
		dmg_parts.append("%s %d" % [k, int(by[k])])
	y = _line(font, y, x, "time %02d:%02d   ore sold -> %d qb   wallet banked -> %d qb   furthest %d m" % [
			int(dur) / 60, int(dur) % 60, summary.get("qbits_earned", 0),
			summary.get("wallet_banked", 0), int(summary.get("max_dist_m", 0.0))], Palette.FOAM)
	for ml in _mineral_breakdown_lines(died):
		y = _line(font, y, x, ml.text, ml.color, 15)
	y = _line(font, y, x, "locks %d/%d (%d perfect) · kills %d · darts %d · sonar %d · dmg %d" % [
			summary.get("locks_completed", 0), summary.get("locks_attempted", 0), summary.get("perfect_locks", 0),
			summary.get("krill_killed", 0), summary.get("darts_fired", 0), summary.get("sonar_pings", 0),
			int(summary.get("damage_taken", 0.0))], Palette.FOAM, 15)
	if dmg_parts.size() > 0:
		var dmg_res := UiText.draw_wrapped_scrolled(self, font, Vector2(x, y),
				"damage by source: " + ", ".join(dmg_parts), w, 13, Color(Palette.FOAM, 0.7),
				17.0, 2, int(_scrolls.get("summary_dmg", 0)), Palette.TEAL)
		_scrolls["summary_dmg"] = int(dmg_res.scroll)
		_scroll_zones.append({
			"rect": Rect2(x, y - 13.0, w, 36.0),
			"key": "summary_dmg",
			"total": int(dmg_res.total_lines),
			"visible": 2,
		})
		y = float(dmg_res.bottom_y) + 4.0
	y += 8.0
	y = _line(font, y, x, "BANKED %d qb   DARTS %d/%d   HULL %s   RANK %s (%+d)%s" % [
			Game.qbits, Game.darts, Game.MAX_DARTS, Game.hull_id.to_upper(),
			Game.alignment_rank().to_upper(), Game.alignment,
			"   WANTED %d qb" % Game.wanted_bounty if Game.wanted_bounty > 0 else ""], Palette.TEAL, 16)
	var cl := _crystals_line()
	y = _line(font, y, x, cl.text, cl.color, 15)
	y += 10.0
	var up_hdr := "QUICK UTILITY BAY  ·  %d qb" % Game.UPGRADE_COST
	if Game.upgrade == "" and Game.can_afford_upgrade():
		up_hdr += "   ▲ UPGRADE AFFORDABLE — PRESS [1] OR [2] TO INSTALL ▲"
	y = _line(font, y, x, up_hdr, Palette.AMBER if (Game.upgrade == "" and Game.can_afford_upgrade()) else Palette.TEAL, 17)
	var specs := {
		"drill2": "+35% band width, +45% lock speed",
		"drone": "orbits sub and escorts haul home (faster fire under cargo)",
	}
	var keys := ["drill2", "drone"]
	for i in keys.size():
		var id: String = keys[i]
		var u: Dictionary = Game.UPGRADES[id]
		var tag := " (INSTALLED)" if Game.upgrade == id else ""
		var col := Palette.AMBER if Game.upgrade == id else (Palette.FOAM if Game.can_afford_upgrade() else Color(Palette.FOAM, 0.45))
		y = _line(font, y, x, "[%d] %-22s %s%s" % [i + 1, u.name, specs[id], tag], col)
	var cur_w := _current_weapon()
	var w_name := _weapon_label(cur_w)
	y = _line(font, y + 6.0, x, "[3] BOW WEAPON MOUNT     %s" % w_name, Palette.FOAM if cur_w == "dart" else Palette.AMBER)

	_add_button(Rect2(x, y + 18.0, 170.0, 32.0), "[S] SAVE SLOT", Palette.TEAL, _manual_save)
	_add_button(Rect2(x + 190.0, y + 18.0, 190.0, 32.0), "[M] MAIN MENU", Palette.FOAM, _go_main_menu)
	if Game.wanted_bounty > 0:
		_add_button(Rect2(x + 396.0, y + 18.0, 290.0, 32.0), "[CLEAR WANTED BOUNTY (%d qb)]" % Game.wanted_bounty, Palette.AMBER, _clear_wanted_bounty)
	_add_button(Rect2(x + w - 180.0, y + 18.0, 180.0, 32.0), "[ENTER] UNDOCK", Palette.AMBER, _undock_now)


func _draw_agents_tab(font: Font, frame: Rect2, x: float, y: float, w: float) -> void:
	var tier := Depth.current_tier
	var list := _agent_list(tier)
	var done_cnt := AgentSystemScript.completed_chains_count(tier)
	UiText.draw_fit(self, font, Vector2(x, y),
			"CONTRACT BOARD  ·  ACTIVE %d/%d   CHAINS %d/6 (VIP 6/6)   HONOR GUARD %s   ALIGN %s (%+d)" % [
				Game.active_contracts.size(), Game.MAX_CONTRACTS, done_cnt,
				"OPEN" if AgentSystemScript.is_honor_guard_unlocked(tier) else "LOCKED (%d/3)" % done_cnt,
				Game.alignment_rank().to_upper(), Game.alignment
			], w, 14, Palette.TEAL)

	var row_y := y + 24.0
	var left_w := 390.0
	var vis_ag := maxi(3, floori((_body_bottom - row_y) / 52.0))
	var ag_rect := Rect2(x, row_y, left_w + 10.0, float(vis_ag) * 52.0)
	var ag_s0 := _register_scroll("agents_list", ag_rect, list.size(), vis_ag, Palette.TEAL)
	var ag_end := mini(list.size(), ag_s0 + vis_ag)
	for i in range(ag_s0, ag_end):
		var ag := list[i]
		var ag_id := str(ag.id)
		var is_hg := ag_id == "honor_guard"
		var unlocked := (not is_hg) or AgentSystemScript.is_honor_guard_unlocked(tier)
		var sel := (i == selected_agent_idx)
		var r := Rect2(x, row_y, left_w, 46.0)
		draw_rect(r, Color(Palette.VIOLET_DEEP if sel else Palette.NAVY_DEEP, 0.72), true)
		draw_rect(r, Palette.AMBER if sel else Color(Palette.TEAL, 0.35), false, 1.5 if sel else 1.0)
		var idx_ref := i
		_click_actions.append({"rect": r, "cb": func() -> void: selected_agent_idx = idx_ref})

		var step := int(ag.get("step", 0))
		var total_m := (ag.get("missions", []) as Array).size()
		var kind_tag := "HONOR" if is_hg else ("SPEC" if str(ag.get("kind", "")) == "specialist" else "GEN")
		var status_s := "COMPLETE" if bool(ag.get("completed", false)) else ("LOCKED" if not unlocked else "%d/%d" % [step, total_m])
		var col := Palette.AMBER if bool(ag.get("completed", false)) else (Color(Palette.FOAM, 0.45) if not unlocked else Palette.FOAM)
		UiText.draw_fit(self, font, Vector2(r.position.x + 10.0, r.position.y + 20.0),
				"[%s] %s" % [kind_tag, str(ag.name)], left_w - 20.0, 14, col)
		UiText.draw_fit(self, font, Vector2(r.position.x + 10.0, r.position.y + 38.0),
				"%s  ·  %s" % [str(ag.get("title", "")), status_s], left_w - 20.0, 12, Palette.TEAL)
		row_y += 52.0

	# Selected Agent detail panel with ASCII portrait.
	var dx := x + left_w + 26.0
	var dy := y + 24.0
	var detail_w := x + w - dx
	if selected_agent_idx < list.size():
		var ag := list[selected_agent_idx]
		var ag_id := str(ag.id)
		var pbox := Rect2(Vector2(dx, dy), AsciiPortraitScript.FRAME_SIZE)
		AsciiPortraitScript.draw_portrait(self, pbox, ag_id, _anim_t, _anim_t, false)
		var tx := pbox.end.x + 18.0
		var tw := x + w - tx
		UiText.draw_fit(self, font, Vector2(tx, dy + 22.0), str(ag.name).to_upper(), tw, 18, Palette.FOAM)
		UiText.draw_fit(self, font, Vector2(tx, dy + 44.0), str(ag.get("title", "")), tw, 13, Palette.TEAL)

		var step := int(ag.get("step", 0))
		var missions: Array = ag.get("missions", [])
		if bool(ag.get("completed", false)) or step >= missions.size():
			UiText.draw_wrapped(self, font, Vector2(tx, dy + 84.0), "All contracts completed for this agent.", tw, 14, Palette.AMBER)
		elif ag_id == "honor_guard" and not AgentSystemScript.is_honor_guard_unlocked(tier):
			var ly := UiText.draw_wrapped(self, font, Vector2(tx, dy + 84.0), "Complete 3 Agent chains to unlock Honor Guard.", tw, 14, Palette.AMBER, 20.0, 2)
			UiText.draw_wrapped(self, font, Vector2(tx, ly + 4.0), "Initiating enforces Faction Lockout (no piracy).", tw, 12, Color(Palette.FOAM, 0.7), 17.0, 2)
		else:
			var m: Dictionary = missions[step]
			# Title, description and reward stack; the button sits at a fixed row below.
			var my := UiText.draw_wrapped(self, font, Vector2(tx, dy + 72.0), str(m.title), tw, 15, Palette.AMBER, 19.0, 1)
			my = UiText.draw_wrapped(self, font, Vector2(tx, my + 2.0), str(m.desc), tw, 12, Palette.FOAM, 16.0, 2)
			my = UiText.draw_wrapped(self, font, Vector2(tx, my + 4.0),
					"REWARD: +%d qb  +%d Crystal(s)%s" % [
						int(m.reward_qb), int(m.reward_crystals),
						" + %s module" % str(m.reward_loot_rarity).to_upper() if str(m.reward_loot_rarity) != "" else ""
					], tw, 13, Palette.TEAL, 17.0, 1)
			if ag_id == "honor_guard":
				UiText.draw_fit(self, font, Vector2(tx, my + 2.0),
						"FACTION ENFORCEMENT: Accepting locks out Pirate/Outlaw path.", tw, 12, Palette.AMBER)

			var cid := str(m.id)
			if AgentSystemScript.is_contract_active(cid):
				_add_button(Rect2(tx, dy + 164.0, 220.0, 34.0), "[T] TURN IN IF READY", Palette.AMBER, _turn_in_selected_agent)
			else:
				_add_button(Rect2(tx, dy + 164.0, 220.0, 34.0), "[SPACE] ACCEPT MISSION", Palette.TEAL, _accept_selected_agent)

	# Active contracts summary + M4 Artifact stub note.
	var cy := dy + 248.0
	var vis_c := maxi(3, floori((frame.end.y - 114.0 - cy) / 18.0))
	var ac_rect := Rect2(dx, cy - 12.0, detail_w, float(vis_c) * 18.0 + 4.0)
	var ac_s0 := _register_scroll("agents_contracts", ac_rect, Game.active_contracts.size(), vis_c, Palette.TEAL)
	UiText.draw_fit(self, font, Vector2(dx, dy + 226.0),
			"TRACKED CONTRACTS (%d/%d)%s — Dropped on Tier change:" % [
				Game.active_contracts.size(), Game.MAX_CONTRACTS,
				_range_tag(ac_s0, vis_c, Game.active_contracts.size())
			], detail_w, 13, Palette.TEAL)
	for ci in range(ac_s0, mini(Game.active_contracts.size(), ac_s0 + vis_c)):
		var ac := Game.active_contracts[ci]
		var prog := int(ac.get("progress", 0))
		var tgt := int(ac.get("target", 1))
		UiText.draw_fit(self, font, Vector2(dx, cy), "• %s [%d/%d]" % [str(ac.title), prog, tgt],
				detail_w - 10.0, 12, Palette.AMBER if prog >= tgt else Palette.FOAM)
		cy += 18.0
	UiText.draw_fit(self, font, Vector2(dx, frame.end.y - 104.0), ArtifactStubScript.status_banner(),
			detail_w, 12, Color(Palette.VIOLET.lightened(0.45), 0.9))


func _draw_market_tab(font: Font, x: float, y: float, w: float) -> void:
	var p_mult := Game.price_multiplier()
	y = _line(font, y, x, "STATION MARKET  ·  BANK %d qb   ALIGN %s (x%.2f)   PINGS %d   CELLS %d   ANCHORS %d   KEYS %d" % [
		Game.qbits, Game.alignment_rank().to_upper(), p_mult,
		int(Game.consumables.get("analysis_ping", 0)), int(Game.consumables.get("charge_cell", 0)),
		int(Game.consumables.get("temporal_anchor", 0)), Game.stored_artifacts.size()
	], Palette.TEAL, 14)
	y += 6.0
	var p_darts := _market_price(30)
	var p_cell := _market_price(40)
	var p_ping := _market_price(30)
	var p_mk2 := _market_price(720)
	var p_anch := _market_price(45)
	var p_key := _market_price(260)
	var p_lemma := _market_price(45)
	_add_button(Rect2(x, y, 220.0, 28.0), "[1] Buy +20 Darts (%d qb)" % p_darts, Palette.FOAM, _market_buy_darts)
	_add_button(Rect2(x + 232.0, y, 220.0, 28.0), "[2] Charge Cell (%d qb)" % p_cell, Palette.FOAM, func() -> void: _market_buy_consumable("charge_cell", 40, "Charge Cell"))
	_add_button(Rect2(x + 464.0, y, 220.0, 28.0), "[3] Analysis Ping (%d qb)" % p_ping, Palette.FOAM, func() -> void: _market_buy_consumable("analysis_ping", 30, "Analysis Ping"))
	_add_button(Rect2(x + 696.0, y, 280.0, 28.0), "Buy Diver Mk II Hull (%d qb)" % p_mk2 if not ("diver_mk2" in Game.owned_hulls) else "Diver Mk II Hull [OWNED]",
			Palette.AMBER if not ("diver_mk2" in Game.owned_hulls) else Color(Palette.FOAM, 0.45), func() -> void: _market_buy_hull("diver_mk2", 720))
	y += 34.0
	_add_button(Rect2(x, y, 290.0, 28.0), "Buy Temporal Anchor (%d qb)" % p_anch, Palette.TEAL, func() -> void: _market_buy_consumable("temporal_anchor", 45, "Temporal Anchor"))
	_add_button(Rect2(x + 302.0, y, 320.0, 28.0), "Buy Common Artifact Key (%d qb)" % p_key, Palette.AMBER, _market_buy_artifact_key)
	if Game.wanted_bounty > 0:
		_add_button(Rect2(x + 634.0, y, 342.0, 28.0), "[CLEAR WANTED BOUNTY (%d qb)]" % Game.wanted_bounty, Palette.AMBER, _clear_wanted_bounty)
	y += 28.0 + 22.0   # button height, then the next header's baseline
	y = _line(font, y, x, "READY-MADE MODULES [FIXED · 0 SOCKETS] & LEMMAS:", Palette.TEAL, 14)
	var max_top_rows := maxi(4, floori((_body_bottom - y - 140.0) / 30.0))
	var vis_m := mini(_market_stock.size(), max_top_rows)
	var m_rect := Rect2(x, y, 512.0, float(vis_m) * 30.0)
	var m_s0 := _register_scroll("market_stock", m_rect, _market_stock.size(), vis_m, Palette.FOAM)
	var left_y := y
	for i in range(m_s0, mini(_market_stock.size(), m_s0 + vis_m)):
		var it := _market_stock[i]
		var idx_ref := i
		_add_button(Rect2(x, left_y, 500.0, 26.0), "%s  (%d qb)" % [LootGenScript.display_name(it), _market_price(int(it.value_qb))],
				Palette.FOAM, func() -> void: _market_buy_module(idx_ref, false))
		left_y += 30.0
	# Right column: buy Lemmas directly (more expensive than crafting them).
	var rx := x + 530.0
	var ry := y
	var lemma_keys := LootGenScript.LEMMA_SPECS.keys()
	var vis_l := mini(lemma_keys.size(), max_top_rows)
	var l_rect := Rect2(rx, y, x + w - rx, float(vis_l) * 30.0)
	var l_s0 := _register_scroll("market_lemmas", l_rect, lemma_keys.size(), vis_l, Palette.TEAL)
	for li in range(l_s0, mini(lemma_keys.size(), l_s0 + vis_l)):
		var lid: Variant = lemma_keys[li]
		var sp: Dictionary = LootGenScript.LEMMA_SPECS[lid]
		var l_ref := str(lid)
		_add_button(Rect2(rx, ry, x + w - rx - 10.0, 26.0), "Buy Lemma [%s]: %s (%s) · %d qb" % [str(sp.code), str(sp.name), str(sp.desc), p_lemma],
				Palette.TEAL, func() -> void: _buy_or_craft_lemma(l_ref, 45, false))
		ry += 30.0
	y = maxf(left_y, ry) + 18.0
	_add_button(Rect2(x + w - 260.0, y - 18.0, 260.0, 26.0), "[U] IDENTIFY ??? ITEMS", Palette.AMBER, _identify_all_stored)
	var stor_header_y := y
	y += 14.0 * 1.48 + 6.0
	var vis_st := maxi(2, floori((_body_bottom - y) / 28.0))
	var st_rect := Rect2(x, y, 652.0, float(vis_st) * 28.0)
	var st_s0 := _register_scroll("market_storage", st_rect, Game.stored_modules.size(), vis_st, Palette.AMBER)
	_line(font, stor_header_y, x, "STORAGE (%d modules)%s — Click to Sell (25%%) or [U] Identify:" % [
		Game.stored_modules.size(), _range_tag(st_s0, vis_st, Game.stored_modules.size())
	], Palette.TEAL, 14)
	for i in range(st_s0, mini(Game.stored_modules.size(), st_s0 + vis_st)):
		var sm := Game.stored_modules[i]
		var idx_ref := i
		var sell_qb := maxi(15, int(round(float(sm.get("value_qb", 140)) * 0.25)))
		_add_button(Rect2(x, y, 640.0, 24.0), "Sell: %s -> +%d qb" % [LootGenScript.display_name(sm), sell_qb],
				LootGenScript.rarity_color(str(sm.get("rarity", "standard"))), func() -> void: _sell_stored_index(idx_ref, 0.25))
		y += 28.0


func _draw_fabricator_tab(font: Font, x: float, y: float, _w: float) -> void:
	var cl := _crystals_line()
	y = _line(font, y, x, "NEURAL FABRICATOR & SOCKET WORKBENCH  ·  %s  ·  BANK %d qb  ·  (Crafted modules have 2 SOCKETS)" % [cl.text, Game.qbits], cl.color, 14)
	y += 4.0
	# Top quick-craft row for consumables & Lemmas (always craftable without blueprint).
	_add_button(Rect2(x, y, 200.0, 26.0), "Craft +20 Darts (18 qb)", Palette.TEAL, func() -> void: _craft_consumable("darts", 18, "+20 Kinetic Darts"))
	_add_button(Rect2(x + 210.0, y, 200.0, 26.0), "Craft Charge Cell (25 qb)", Palette.TEAL, func() -> void: _craft_consumable("charge_cell", 25, "Charge Cell"))
	_add_button(Rect2(x + 420.0, y, 210.0, 26.0), "Craft Analysis Ping (18 qb)", Palette.TEAL, func() -> void: _craft_consumable("analysis_ping", 18, "Analysis Ping"))
	_add_button(Rect2(x + 640.0, y, 310.0, 26.0), "Craft Random Lemma (25 qb)", Palette.AMBER, func() -> void:
		var ks := LootGenScript.LEMMA_SPECS.keys()
		_buy_or_craft_lemma(str(ks[randi() % ks.size()]), 25, true)
	)
	y += 26.0 + 22.0   # button height, then the column headers' baseline

	var left_y := y
	var bp_list_y := left_y + 18.0
	var vis_bp := maxi(4, floori((_body_bottom - bp_list_y) / 32.0))
	var bp_rect := Rect2(x, bp_list_y, 512.0, float(mini(BLUEPRINT_CATALOG.size(), vis_bp)) * 32.0)
	var bp_s0 := _register_scroll("fab_blueprints", bp_rect, BLUEPRINT_CATALOG.size(), vis_bp, Palette.TEAL)
	draw_string(font, Vector2(x, left_y), "BLUEPRINTS -> CRAFT (2 SOCKETS)%s:" % _range_tag(bp_s0, vis_bp, BLUEPRINT_CATALOG.size()),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.TEAL)
	left_y = bp_list_y
	for i in range(bp_s0, mini(BLUEPRINT_CATALOG.size(), bp_s0 + vis_bp)):
		var e: Dictionary = BLUEPRINT_CATALOG[i]
		var bound := str(e.id) in Game.bound_blueprints
		var sock_lbl := "" if str(e.kind) == "hull" else " [2 SOCKETS]"
		var row_num := i - bp_s0 + 1
		var num_tag := "[%d] " % row_num if row_num <= 9 else "    "
		var txt := "%s%-24s %s" % [
			num_tag, str(e.name),
			("CRAFT%s (%d qb)" % [sock_lbl, int(e.craft_qb)]) if bound else "BIND (%d T%d crystal)" % [int(e.crystals), int(e.tier)]
		]
		var idx_ref := i
		_add_button(Rect2(x, left_y, 500.0, 28.0), txt, Palette.AMBER if bound else Palette.FOAM, func() -> void: _fabricate_or_bind(idx_ref))
		left_y += 32.0

	# Right column: Socket Workbench (customize crafted modules with Lemmas!).
	var rx := x + 525.0
	var ry := y
	var wb_hdr_y := ry
	ry += 18.0
	var vis_wb := 4
	if Game.stored_modules.is_empty():
		UiText.draw_fit(self, font, Vector2(rx, wb_hdr_y), "SOCKET WORKBENCH (Crafted modules only):", _right_x - rx, 13, Palette.AMBER)
		UiText.draw_fit(self, font, Vector2(rx, ry + 14.0), "No stored modules. Craft one or retrieve from Hangar.", _right_x - rx, 12, Color(Palette.FOAM, 0.55))
		ry += 32.0
	else:
		selected_socket_mod = clampi(selected_socket_mod, 0, Game.stored_modules.size() - 1)
		var wb_rows := mini(vis_wb, Game.stored_modules.size())
		var wb_rect := Rect2(rx, ry, 492.0, float(wb_rows) * 27.0)
		var wb_s0 := _register_scroll("fab_workbench", wb_rect, Game.stored_modules.size(), vis_wb, Palette.AMBER)
		UiText.draw_fit(self, font, Vector2(rx, wb_hdr_y),
				"SOCKET WORKBENCH (Crafted only)%s:" % _range_tag(wb_s0, vis_wb, Game.stored_modules.size()),
				_right_x - rx, 13, Palette.AMBER)
		for i in range(wb_s0, mini(Game.stored_modules.size(), wb_s0 + vis_wb)):
			var sm := Game.stored_modules[i]
			var sel := (i == selected_socket_mod)
			var idx_ref := i
			_add_button(Rect2(rx, ry, 480.0, 24.0), "%s%s" % ["> " if sel else "  ", LootGenScript.display_name(sm)],
					Palette.AMBER if sel else LootGenScript.rarity_color(str(sm.get("rarity", "standard"))),
					func() -> void: selected_socket_mod = idx_ref)
			ry += 27.0

	ry += 14.0
	var lm_hdr_y := ry
	ry += 16.0
	var vis_lm := maxi(2, floori((_body_bottom - 94.0 - ry) / 27.0))
	if Game.stored_lemmas.is_empty():
		UiText.draw_fit(self, font, Vector2(rx, lm_hdr_y), "OWNED LEMMAS (%d):" % Game.stored_lemmas.size(), _right_x - rx, 13, Palette.TEAL)
		UiText.draw_fit(self, font, Vector2(rx, ry + 12.0), "None owned (Craft for 25 qb above or buy on Market).", _right_x - rx, 12, Color(Palette.FOAM, 0.55))
		ry += 26.0
	else:
		selected_lemma_idx = clampi(selected_lemma_idx, 0, Game.stored_lemmas.size() - 1)
		var lm_rows := mini(vis_lm, Game.stored_lemmas.size())
		var lm_rect := Rect2(rx, ry, 492.0, float(lm_rows) * 27.0)
		var lm_s0 := _register_scroll("fab_lemmas", lm_rect, Game.stored_lemmas.size(), vis_lm, Palette.TEAL)
		UiText.draw_fit(self, font, Vector2(rx, lm_hdr_y),
				"OWNED LEMMAS (%d)%s:" % [Game.stored_lemmas.size(), _range_tag(lm_s0, vis_lm, Game.stored_lemmas.size())],
				_right_x - rx, 13, Palette.TEAL)
		for j in range(lm_s0, mini(Game.stored_lemmas.size(), lm_s0 + vis_lm)):
			var lid := Game.stored_lemmas[j]
			var sp: Dictionary = LootGenScript.lemma_spec(lid)
			var sel_l := (j == selected_lemma_idx)
			var j_ref := j
			_add_button(Rect2(rx, ry, 480.0, 24.0), "%s[%s] %s (%s)" % ["> " if sel_l else "  ", str(sp.get("code", "+")), str(sp.get("name", lid)), str(sp.get("desc", ""))],
					Palette.AMBER if sel_l else Palette.FOAM, func() -> void: selected_lemma_idx = j_ref)
			ry += 27.0

	_add_button(Rect2(rx, ry + 6.0, 240.0, 28.0), "INSERT SELECTED LEMMA", Palette.AMBER, _socket_selected_lemma)
	_add_button(Rect2(rx + 250.0, ry + 6.0, 240.0, 28.0), "UPGRADE/REROLL (120qb+1♦)", Palette.TEAL, _reroll_selected_module)
	_add_button(Rect2(rx, ry + 40.0, 175.0, 28.0), "[RE-TIER T+5]", Palette.AMBER, _forge_re_tier_selected)
	_add_button(Rect2(rx + 183.0, ry + 40.0, 200.0, 28.0), "[TRANSMUTE 3 LEMMAS]", Palette.TEAL, _transmute_selected_lemmas)
	_add_button(Rect2(rx + 391.0, ry + 40.0, 165.0, 28.0), "[ADD SOCKET]", Palette.FOAM, _add_socket_selected)
	var cube_lbl := "RECURSION CUBE & FORGE  ·  AXIOM THEOREMS: √2= · φ1φ · ∫∂"
	UiText.draw_fit(self, font, Vector2(rx, ry + 84.0), cube_lbl, _right_x - rx, 11, Color(Palette.VIOLET.lightened(0.45), 0.9))


func _draw_hangar_tab(font: Font, x: float, y: float, _w: float) -> void:
	var fit_cls: Variant = load("res://scripts/fitting/fitting.gd")
	var cur_items: Array = Array(Game.fitted_items) if Game.fitted_items.size() == Game.fitted_modules.size() else Array(Game.fitted_modules)
	var cur_fit: Variant = fit_cls.call("from_items", Game.hull_id, cur_items, Game.pilot_attrs, Game.skill_ranks, _mastery_levels(), Game.ng_cycle)
	var hd := HullDef.get_hull(Game.hull_id)
	var bx := _right_x - 450.0   # the two buttons share the header row
	UiText.draw_fit(self, font, Vector2(x, y), "HANGAR & LOADOUT  ·  HULL: %s  ·  OWNED: %s" % [
		Game.hull_id.to_upper(), ", ".join(Game.owned_hulls)
	], bx - x - 16.0, 16, Palette.FOAM, 11)
	y += 16.0 * 1.48
	_add_button(Rect2(bx, y - 28.0, 220.0, 28.0), "[H] CYCLE HULL", Palette.TEAL, _cycle_hull)
	var cur_w := _current_weapon()
	var w_tag := _weapon_short_label(cur_w)
	_add_button(Rect2(bx + 230.0, y - 28.0, 220.0, 28.0), "[V] WPN: %s" % w_tag, Palette.AMBER, _toggle_weapon)
	y = _line(font, y, x, "SLOTS H:%d/%d  M:%d/%d  L:%d/%d  C:%d/%d  G:%d/%d   ·   PG %.0f/%.0f MW   ·   LU %.0f/%.0f" % [
		int(cur_fit.get("high_used")), hd.high_slots,
		int(cur_fit.get("mid_used")), hd.mid_slots,
		int(cur_fit.get("low_used")), hd.low_slots,
		int(cur_fit.get("core_used")), hd.core_slots,
		int(cur_fit.get("graft_used")), hd.graft_slots,
		float(cur_fit.get("pg_used")), hd.pg,
		float(cur_fit.get("logic_used")), hd.logic,
	], Palette.TEAL, 14)
	y += 8.0

	var list_limit := _body_bottom - (44.0 if _pod_mode else 0.0)
	var left_y := y
	var fit_list_y := left_y + 20.0
	var vis_fit := maxi(4, floori((list_limit - fit_list_y) / 32.0))
	var fit_rect := Rect2(x, fit_list_y, 472.0, float(mini(Game.fitted_modules.size(), vis_fit)) * 32.0)
	var fit_s0 := _register_scroll("hangar_fitted", fit_rect, Game.fitted_modules.size(), vis_fit, Palette.AMBER)
	draw_string(font, Vector2(x, left_y), "FITTED MODULES (%d)%s — Click to Unfit:" % [
		Game.fitted_modules.size(), _range_tag(fit_s0, vis_fit, Game.fitted_modules.size())
	], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEAL)
	left_y = fit_list_y
	for i in range(fit_s0, mini(Game.fitted_modules.size(), fit_s0 + vis_fit)):
		var mid := Game.fitted_modules[i]
		var label := mid
		if i < Game.fitted_items.size():
			label = LootGenScript.display_name(Game.fitted_items[i])
		var idx_ref := i
		_add_button(Rect2(x, left_y, 460.0, 28.0), "Unfit: %s" % label, Palette.AMBER, func() -> void: _unfit_index(idx_ref))
		left_y += 32.0

	var rx := x + 490.0
	var ry := y
	var sto_list_y := ry + 20.0
	var vis_sto := maxi(4, floori((list_limit - sto_list_y) / 32.0))
	var sto_rect := Rect2(rx, sto_list_y, _right_x - rx, float(mini(Game.stored_modules.size(), vis_sto)) * 32.0)
	var sto_s0 := _register_scroll("hangar_stored", sto_rect, Game.stored_modules.size(), vis_sto, Palette.TEAL)
	UiText.draw_fit(self, font, Vector2(rx, ry), "STORED MODULES (%d)%s — [1-9 or Click] to Fit (1 per kind):" % [
		Game.stored_modules.size(), _range_tag(sto_s0, vis_sto, Game.stored_modules.size())
	], _right_x - rx, 14, Palette.TEAL)
	ry = sto_list_y
	for i in range(sto_s0, mini(Game.stored_modules.size(), sto_s0 + vis_sto)):
		var sm := Game.stored_modules[i]
		var def_id := str(sm.get("def_id", ""))
		var dup := Game.fitted_modules.has(def_id)
		var tag := " [ALREADY FITTED]" if dup else ""
		var idx_ref := i
		var col := Color(Palette.FOAM, 0.45) if dup else LootGenScript.rarity_color(str(sm.get("rarity", "standard")))
		var row_num := i - sto_s0 + 1
		var key_tag := "[%d] " % row_num if row_num <= 9 else "    "
		_add_button(Rect2(rx, ry, _right_x - rx - 12.0, 28.0), "%sFit: %s%s" % [key_tag, LootGenScript.display_name(sm), tag],
				col, func() -> void: _fit_stored_index(idx_ref))
		ry += 32.0
	if _pod_mode:
		_add_button(Rect2(x, _body_bottom - 34.0, 220.0, 32.0), "[ENTER] UNDOCK POD", Palette.AMBER, _undock_now)


func _draw_pod_bay_tab(font: Font, x: float, y: float, w: float, station_title: String) -> void:
	var pod_name := str(_pod_info.get("name", "HABITATION POD"))
	var pos_m: Vector2 = _pod_info.get("pos", Vector2.ZERO) as Vector2
	y = _line(font, y, x, "%s  ·  MOORING AT (%+.0f, %+.0f) m" % [pod_name, pos_m.x, -pos_m.y], Palette.FOAM, 18)
	y = _line(font, y + 4.0, x, "Field refit mooring: safe harbor for swapping hulls & fitted modules without resetting the Tide.", Palette.TEAL, 14)
	y += 10.0
	var hull_pct := int(round(float(sub.get("hull_integrity")) * 100.0)) if sub else 100
	var sh := int(float(sub.get("shield"))) if sub else 150
	var ar := int(float(sub.get("armor"))) if sub else 200
	y = _line(font, y, x, "SUB TELEMETRY   HULL %d%%   SHIELD %d   ARMOR %d   DARTS %d/%d" % [
		hull_pct, sh, ar, Game.darts, Game.MAX_DARTS
	], Palette.FOAM, 15)
	y = _line(font, y, x, "UNBANKED HAUL   CARGO %d ore (est. %d qb)   WALLET %d ¤   BANK %d qb" % [
		Game.cargo_ore, Game.total_cargo_value(), Game.wallet_qbits, Game.qbits
	], Palette.AMBER, 15)
	y += 10.0
	y = _line(font, y, x, "Cargo sales, Wallet banking, Hull repairs, Agents, Market & Fabricator require docking at %s." % station_title,
			Color(Palette.TEAL, 0.8), 14)
	_add_button(Rect2(x, y + 24.0, 170.0, 32.0), "[S] SAVE SLOT", Palette.TEAL, _manual_save)
	_add_button(Rect2(x + 190.0, y + 24.0, 190.0, 32.0), "[M] MAIN MENU", Palette.FOAM, _go_main_menu)
	_add_button(Rect2(x + w - 200.0, y + 24.0, 200.0, 32.0), "[ENTER] UNDOCK POD", Palette.AMBER, _undock_now)


func _draw_bank_tab(font: Font, x: float, y: float, w: float) -> void:
	y = _line(font, y, x, "STATION BANK TELLER  ·  %s" % WorldLawsScript.station_name(Depth.current_tier), Palette.TEAL, 18)
	y += 6.0
	y = _line(font, y, x, "BANK    %8d qb    safe: kept on death, spent at Station services" % Game.qbits, Palette.FOAM, 17)
	y = _line(font, y, x, "WALLET  %8d qb    carried: pays Peddlers & tolls at sea, LOST on death" % Game.wallet_qbits, Palette.AMBER, 17)
	y += 6.0
	y = _line(font, y, x, "Docking here banks your whole wallet automatically. Withdraw only what you mean to carry.",
			Color(Palette.TEAL, 0.8), 14)
	y += 12.0

	var step := _bank_step()
	var step_label := "ALL" if step < 0 else "%d qb" % step
	y = _line(font, y, x, "TRANSFER SIZE  [UP/DOWN]", Palette.TEAL, 15)
	var bx := x
	for i in BANK_STEPS.size():
		var v := int(BANK_STEPS[i])
		var lbl := "ALL" if v < 0 else str(v)
		var sel := i == _bank_step_idx
		var idx_ref := i
		_add_button(Rect2(bx, y - 6.0, 88.0, 30.0), lbl, Palette.AMBER if sel else Color(Palette.FOAM, 0.6),
				func() -> void: _bank_step_idx = idx_ref)
		bx += 98.0
	y += 44.0

	var dep_amt := Game.wallet_qbits if step < 0 else mini(step, Game.wallet_qbits)
	var wd_amt := Game.qbits if step < 0 else mini(step, Game.qbits)
	var half := (w - 20.0) * 0.5
	_add_button(Rect2(x, y, half, 34.0), "[1 / LB] DEPOSIT %s  ->  Bank (+%d)" % [step_label, dep_amt],
			Palette.TEAL if dep_amt > 0 else Color(Palette.FOAM, 0.35), func() -> void: _bank_deposit(step))
	_add_button(Rect2(x + half + 20.0, y, half, 34.0), "[2 / RB] WITHDRAW %s  ->  Wallet (+%d)" % [step_label, wd_amt],
			Palette.AMBER if wd_amt > 0 else Color(Palette.FOAM, 0.35), func() -> void: _bank_withdraw(step))
	y += 44.0
	_add_button(Rect2(x, y, half, 30.0), "[3] DEPOSIT ALL (%d)" % Game.wallet_qbits,
			Palette.TEAL if Game.wallet_qbits > 0 else Color(Palette.FOAM, 0.35), func() -> void: _bank_deposit(-1))
	_add_button(Rect2(x + half + 20.0, y, half, 30.0), "[4] WITHDRAW ALL (%d)" % Game.qbits,
			Palette.AMBER if Game.qbits > 0 else Color(Palette.FOAM, 0.35), func() -> void: _bank_withdraw(-1))


func _draw_vip_tab(font: Font, x: float, y: float, _w: float) -> void:
	var t := Depth.current_tier
	if not AgentSystemScript.is_vip_unlocked(t):
		y = _line(font, y, x, "VIP TRADING HUB — ACCESS DENIED", Palette.AMBER, 20)
		_line(font, y + 8.0, x, "Complete all 6 Agent 5-mission quest chains at this Station (%d/6 completed)." % AgentSystemScript.completed_chains_count(t), Palette.FOAM, 15)
		return
	y = _line(font, y, x, "VIP TRADING HUB [UNLOCKED]  ·  TIER %s STOCK (-20%% BUY / 50%% SELL)" % WorldLawsScript.roman(t + 1), Palette.AMBER, 17)
	y += 10.0
	for i in _vip_stock.size():
		var it := _vip_stock[i]
		var label := "[%d] Sold Out" % (i + 1) if it.is_empty() else "[%d] %s (%d qb)" % [i + 1, LootGenScript.display_name(it), int(it.value_qb)]
		var idx_ref := i
		_add_button(Rect2(x, y, 640.0, 32.0), label, LootGenScript.rarity_color(str(it.get("rarity", "magic"))) if not it.is_empty() else Color(Palette.FOAM, 0.4), func() -> void: _market_buy_module(idx_ref, true))
		y += 38.0
	y += 10.0
	var vip_hdr_y := y
	y += 14.0 * 1.48
	var vis_vip := maxi(3, floori((_body_bottom - y) / 32.0))
	var vip_rect := Rect2(x, y, 652.0, float(mini(Game.stored_modules.size(), vis_vip)) * 32.0)
	var vip_s0 := _register_scroll("vip_storage", vip_rect, Game.stored_modules.size(), vis_vip, Palette.AMBER)
	_line(font, vip_hdr_y, x, "VIP SALVAGE BUYBACK (50%% value)%s:" % _range_tag(vip_s0, vis_vip, Game.stored_modules.size()), Palette.TEAL, 14)
	for i in range(vip_s0, mini(Game.stored_modules.size(), vip_s0 + vis_vip)):
		var sm := Game.stored_modules[i]
		var idx_ref := i
		var sell_qb := maxi(25, int(round(float(sm.get("value_qb", 140)) * 0.50)))
		_add_button(Rect2(x, y, 640.0, 28.0), "VIP Sell: %s -> +%d qb" % [LootGenScript.display_name(sm), sell_qb],
				Palette.AMBER, func() -> void: _sell_stored_index(idx_ref, 0.50))
		y += 32.0
