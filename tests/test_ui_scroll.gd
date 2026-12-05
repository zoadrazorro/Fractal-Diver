extends SceneTree
## Verifies mouse-wheel scrolling across DockScreen, InventoryScreen, FittingScreen, and NpcComms.

var _main: Node2D
var _frame := 0
var _step := 0
var _fails := 0


func _check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		_fails += 1


func _wheel(btn: MouseButton, pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = btn
	e.pressed = true
	e.position = pos
	return e


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		return false
	if _frame < 5:
		return false

	var game := root.get_node("Game")
	var dock := _main.get("dock_screen") as Control
	var inv := _main.get("inventory_screen") as Control
	var fit := _main.get("fitting_screen") as Control
	var comms := _main.get("npc_comms") as Control

	match _step:
		0:
			# Populate enough stored modules, lemmas, blueprints, and contracts to exceed 1 page.
			game.stored_modules.clear()
			for i in 20:
				game.grant_module_item(LootGen.roll_module(1, "magic", true, 100 + i))
			game.stored_lemmas.clear()
			for i in 9:
				game.stored_lemmas.append("primeite_edge" if i % 2 == 0 else "sonic_coil")
			game.bound_blueprints.clear()
			for bid in ["drill2", "pulse_laser", "sonic_emitter", "drone", "shield_booster", "pressure_bulkhead", "overdrive_cap", "diver_mk2"]:
				game.bound_blueprints.append(bid)
			game.active_contracts.clear()
			for i in 18:
				game.active_contracts.append({"id": "c_%d" % i, "title": "Contract %d" % i, "progress": 0, "target": 3})

			dock.call("open", {})
			dock.set("active_tab", dock.get("TAB_FABRICATOR"))
		1:
			# Scroll Owned Lemmas & Socket Workbench in Fabricator.
			var zones: Array = dock.get("_scroll_zones")
			var lm_zone := {}
			var wb_zone := {}
			for z in zones:
				if str(z.get("key", "")) == "fab_lemmas":
					lm_zone = z
				elif str(z.get("key", "")) == "fab_workbench":
					wb_zone = z
			_check(not lm_zone.is_empty() and int(lm_zone.total) == 9, "Fabricator exposes all 9 Lemmas to scroll")
			_check(not wb_zone.is_empty() and int(wb_zone.total) == 20, "Fabricator exposes all 20 Workbench modules")
			dock.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, (lm_zone.rect as Rect2).get_center()))
			dock.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, (wb_zone.rect as Rect2).get_center()))
			var scrolls: Dictionary = dock.get("_scrolls")
			_check(int(scrolls.get("fab_lemmas", 0)) == 1, "wheel down scrolls Fabricator Lemmas")
			_check(int(scrolls.get("fab_workbench", 0)) == 1, "wheel down scrolls Fabricator Workbench")
			dock.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_UP, (lm_zone.rect as Rect2).get_center()))
			_check(int(scrolls.get("fab_lemmas", 0)) == 0, "wheel up scrolls Fabricator Lemmas back")

			dock.set("active_tab", dock.get("TAB_MARKET"))
		2:
			var zones: Array = dock.get("_scroll_zones")
			var st_zone := {}
			for z in zones:
				if str(z.get("key", "")) == "market_storage":
					st_zone = z
			_check(not st_zone.is_empty() and int(st_zone.total) == 20, "Market Storage exposes all 20 modules")
			dock.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, (st_zone.rect as Rect2).get_center()))
			_check(int((dock.get("_scrolls") as Dictionary).get("market_storage", 0)) == 1, "wheel down scrolls Market Storage")

			dock.set("active_tab", dock.get("TAB_HANGAR"))
		3:
			var zones: Array = dock.get("_scroll_zones")
			var hs_zone := {}
			for z in zones:
				if str(z.get("key", "")) == "hangar_stored":
					hs_zone = z
			_check(not hs_zone.is_empty() and int(hs_zone.total) == 20, "Hangar Stored exposes all 20 modules")
			dock.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, (hs_zone.rect as Rect2).get_center()))
			_check(int((dock.get("_scrolls") as Dictionary).get("hangar_stored", 0)) == 1, "wheel down scrolls Hangar Stored")

			dock.set("active_tab", dock.get("TAB_AGENTS"))
		4:
			var zones: Array = dock.get("_scroll_zones")
			var ac_zone := {}
			for z in zones:
				if str(z.get("key", "")) == "agents_contracts":
					ac_zone = z
			_check(not ac_zone.is_empty() and int(ac_zone.total) == 18, "Agents tab exposes all 18 contracts")
			dock.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, (ac_zone.rect as Rect2).get_center()))
			_check(int((dock.get("_scrolls") as Dictionary).get("agents_contracts", 0)) == 1, "wheel down scrolls Tracked Contracts")

			dock.call("_undock_now")
			inv.call("open")
		5:
			var zones: Array = inv.get("_scroll_zones")
			var st_zone := {}
			var bp_zone := {}
			for z in zones:
				if str(z.get("key", "")) == "inv_stored":
					st_zone = z
				elif str(z.get("key", "")) == "inv_blueprints":
					bp_zone = z
			_check(not st_zone.is_empty() and int(st_zone.total) == 20, "Inventory exposes all 20 stored modules")
			inv.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, (st_zone.rect as Rect2).get_center()))
			_check(int(inv.get("_scroll")) == 1, "wheel down scrolls Inventory stored modules")
			if not bp_zone.is_empty() and int(bp_zone.total) > int(bp_zone.visible):
				inv.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, (bp_zone.rect as Rect2).get_center()))
				_check(int((inv.get("_scrolls") as Dictionary).get("inv_blueprints", 0)) == 1, "wheel down scrolls Inventory bound blueprints")
			inv.call("close")
			fit.call("open")
		6:
			var sel0 := int(fit.get("_selected_idx"))
			fit.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, Vector2(300, 300)))
			_check(int(fit.get("_selected_idx")) == sel0 + 1, "wheel down advances Fitting slot selection")
			fit.call("close")
			comms.call("open_for", {"role": "wanderer"})
			comms.set("_rumor_text", "Line 1 of rumor.\nLine 2 of rumor.\nLine 3 of rumor.\nLine 4 of rumor.\nLine 5 of rumor.\nLine 6 of rumor.\nLine 7 of rumor.\nLine 8 of rumor.")
		7:
			var zones: Array = comms.get("_scroll_zones")
			var body_zone := {}
			for z in zones:
				if str(z.get("key", "")) == "comms_body":
					body_zone = z
			_check(not body_zone.is_empty() and int(body_zone.total) > int(body_zone.visible), "NpcComms long rumor registers scroll zone")
			comms.call("_gui_input", _wheel(MOUSE_BUTTON_WHEEL_DOWN, (body_zone.rect as Rect2).get_center()))
			_check(int((comms.get("_scrolls") as Dictionary).get("comms_body", 0)) == 1, "wheel down scrolls NpcComms rumor text")
			comms.call("close")
			print("DONE fails=%d" % _fails)
			quit(1 if _fails > 0 else 0)
			return true

	_step += 1
	return false
