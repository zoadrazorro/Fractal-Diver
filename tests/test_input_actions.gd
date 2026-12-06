extends SceneTree
## Feeds real key / joypad events through Input.parse_input_event and checks
## that the screens react through InputSetup actions.

var main: Node
var frame := 0
var fails := 0
var step := 0


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)


func _pad(b: JoyButton) -> void:
	for pressed in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = pressed
		Input.parse_input_event(e)


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails += 1


func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		return false
	if frame < 20:
		return false
	var game := root.get_node("Game")
	var w0 := str(game.equipped_weapon)
	match step:
		0:
			for a in ["toggle_weapon", "fitting", "inventory", "use_charge_cell", "warp_home", "skip_tutorial",
					"identify", "menu_up", "menu_down", "menu_left", "menu_right", "menu_confirm", "menu_back",
					"menu_new", "menu_delete", "choice_1", "choice_9", "dock_accept", "dock_turn_in", "dock_save",
					"dock_cycle_hull", "dock_main_menu"]:
				check("action exists: " + a, InputMap.has_action(a))
			set_meta("w", w0)
			_key(KEY_V)
		1:
			check("V toggles weapon in flight", str(game.equipped_weapon) != str(get_meta("w")))
			set_meta("w", w0)
			_pad(JOY_BUTTON_Y)
		2:
			check("pad Y toggles weapon in flight", str(game.equipped_weapon) != str(get_meta("w")))
			_pad(JOY_BUTTON_START)
		3:
			check("pad Start opens inventory", main.inventory_screen.visible)
			_pad(JOY_BUTTON_B)
		4:
			check("pad B closes inventory", not main.inventory_screen.visible)
			_key(KEY_TAB)
		5:
			check("Tab opens fitting", main.fitting_screen.visible)
			_key(KEY_ESCAPE)
		6:
			check("Esc closes fitting", not main.fitting_screen.visible)
			_pad(JOY_BUTTON_BACK)
		7:
			check("pad Back opens fitting", main.fitting_screen.visible)
			_pad(JOY_BUTTON_BACK)
		8:
			check("pad Back closes fitting", not main.fitting_screen.visible)
			main.dock_screen.open({})
			set_meta("tab", int(main.dock_screen.active_tab))
		9:
			check("dock opened", main.dock_screen.visible and game.docked)
			_pad(JOY_BUTTON_DPAD_RIGHT)
		10:
			check("pad d-pad right switches dock tab", int(main.dock_screen.active_tab) == int(get_meta("tab")) + 1)
			_key(KEY_LEFT)
		11:
			check("Left arrow switches dock tab back", int(main.dock_screen.active_tab) == int(get_meta("tab")))
			set_meta("w", w0)
			_key(KEY_3)
		12:
			check("3 on SUMMARY toggles weapon while docked", str(game.equipped_weapon) != str(get_meta("w")))
			main.dock_screen.active_tab = 2   # MARKET
			game.qbits = 10000
			_key(KEY_1)
		13:
			check("1 on MARKET hits the dart row", "Dart" in str(main.dock_screen._flash))
			set_meta("cells", int(game.consumables.get("charge_cell", 0)))
			_key(KEY_2)
		14:
			check("2 on MARKET buys a Charge Cell", int(game.consumables.get("charge_cell", 0)) == int(get_meta("cells")) + 1)
			main.dock_screen.active_tab = 1   # AGENTS
			set_meta("ag", int(main.dock_screen.selected_agent_idx))
			_pad(JOY_BUTTON_DPAD_DOWN)
		15:
			check("pad d-pad down moves agent cursor", int(main.dock_screen.selected_agent_idx) != int(get_meta("ag")))
			main.dock_screen.active_tab = main.dock_screen.TAB_BANK
			main.dock_screen._bank_step_idx = 2   # 100 qb
			game.qbits = 1000
			game.wallet_qbits = 0
			_pad(JOY_BUTTON_RIGHT_SHOULDER)
		16:
			check("bank: RB withdraws 100", game.qbits == 900 and game.wallet_qbits == 100)
			_key(KEY_1)
		17:
			check("bank: 1 deposits 100", game.qbits == 1000 and game.wallet_qbits == 0)
			_pad(JOY_BUTTON_DPAD_UP)
		18:
			check("bank: d-pad up raises step to 500", main.dock_screen._bank_step() == 500)
			_key(KEY_4)
		19:
			check("bank: 4 withdraws all", game.qbits == 0 and game.wallet_qbits == 1000)
			_key(KEY_2)
		20:
			check("bank: withdraw from empty bank moves nothing", game.qbits == 0 and game.wallet_qbits == 1000)
			_key(KEY_3)
		21:
			check("bank: 3 deposits all", game.qbits == 1000 and game.wallet_qbits == 0)
			game.dock_kind = "pod"
			check("bank: no teller at a pod", game.withdraw_qbits(100) == 0 and game.qbits == 1000)
			game.dock_kind = "station"
			main.dock_screen._undock_now()
		22:
			check("undocked for the overlay checks", not game.docked and not main.dock_screen.visible)
			for a in ["overdrive_modifier", "fitting_view_fitting", "fitting_view_pilot", "fitting_view_skills",
					"pilot_respec", "inventory_artifacts", "atlas", "atlas_zoom_cycle", "atlas_zoom_in",
					"atlas_zoom_out", "atlas_reset_view", "codex"]:
				check("action exists: " + a, InputMap.has_action(a))
			_key(KEY_TAB)
		23:
			check("Tab opens fitting again", main.fitting_screen.visible)
			_key(KEY_P)
		24:
			check("fitting: P shows the pilot sheet", str(main.fitting_screen._view_mode) == "pilot")
			_key(KEY_S)
		25:
			check("fitting: S shows the skill trees", str(main.fitting_screen._view_mode) == "skills")
			_key(KEY_C)
		26:
			check("fitting: C returns to the fitting view", str(main.fitting_screen._view_mode) == "fitting")
			_key(KEY_ESCAPE)
		27:
			check("Esc closes fitting", not main.fitting_screen.visible)
			_key(KEY_I)
		28:
			check("I opens inventory", main.inventory_screen.visible)
			set_meta("arts", bool(main.inventory_screen.show_artifacts))
			_key(KEY_A)
		29:
			check("inventory: A toggles the artifact list", bool(main.inventory_screen.show_artifacts) != bool(get_meta("arts")))
			_key(KEY_ESCAPE)
		30:
			check("Esc closes inventory", not main.inventory_screen.visible)
			_key(KEY_M)
		31:
			check("M opens the Abyss Atlas", main.atlas_screen.visible)
			main.atlas_screen.zoom_idx = 0
			_pad(JOY_BUTTON_RIGHT_SHOULDER)
		32:
			check("atlas: pad RB zooms in", int(main.atlas_screen.zoom_idx) == 1)
			_pad(JOY_BUTTON_LEFT_SHOULDER)
		33:
			check("atlas: pad LB zooms out", int(main.atlas_screen.zoom_idx) == 0)
			_key(KEY_EQUAL)
		34:
			check("atlas: = zooms in", int(main.atlas_screen.zoom_idx) == 1)
			_pad(JOY_BUTTON_Y)
		35:
			check("atlas: pad Y resets the view", int(main.atlas_screen.zoom_idx) == 0)
			_key(KEY_Z)
		36:
			check("atlas: Z cycles zoom", int(main.atlas_screen.zoom_idx) == 1)
			_key(KEY_R)
		37:
			check("atlas: R resets the view", int(main.atlas_screen.zoom_idx) == 0)
			_pad(JOY_BUTTON_B)
		38:
			check("atlas: pad B closes", not main.atlas_screen.visible)
			_key(KEY_K)
		39:
			check("K opens the Reliquary / Codex", main.reliquary_screen.visible)
			_key(KEY_2)
		40:
			check("reliquary: 2 jumps to the second tab", int(main.reliquary_screen.active_tab) == 1)
			_pad(JOY_BUTTON_DPAD_RIGHT)
		41:
			check("reliquary: d-pad right moves to the next tab", int(main.reliquary_screen.active_tab) == 2)
			_key(KEY_ESCAPE)
		42:
			check("reliquary: Esc closes", not main.reliquary_screen.visible)
			var ctrl := InputEventKey.new()
			ctrl.physical_keycode = KEY_CTRL
			ctrl.keycode = KEY_CTRL
			ctrl.pressed = true
			Input.parse_input_event(ctrl)
			Input.flush_buffered_events()
			check("Ctrl holds overdrive_modifier", Input.is_action_pressed("overdrive_modifier"))
			ctrl.pressed = false
			Input.parse_input_event(ctrl)
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	step += 1
	return false
