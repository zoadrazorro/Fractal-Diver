extends Control
## Player Inventory Terminal Overlay toggled by [I] (GDD §21.1):
## Shows Cargo Minerals, Data Crystals, Bank/Wallet Qbits, Consumables,
## Bound Blueprints, Socket Lemmas, Fitted Modules, and Stored Modules,
## plus mid-run Analysis Ping identification and Charge Cell use.

signal closed

const LootGenScript := preload("res://scripts/economy/loot_gen.gd")
const MineralDBScript := preload("res://scripts/economy/mineral_db.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const MINERALS := ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]
const MAX_ROWS := 8

var sub: Node2D
var blocked_nodes: Array[Control] = []

var _paused_by_me := false
var _scroll := 0
var _flash := ""
var _font: Font
var _click_actions: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Palette.mono_font
	visible = false


func _is_blocked() -> bool:
	if Game.docked:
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


func open() -> void:
	if visible or _is_blocked():
		return
	_flash = ""
	_scroll = 0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not get_tree().paused:
		get_tree().paused = true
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
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false
	closed.emit()
	queue_redraw()


func _use_charge_cell() -> void:
	if sub == null:
		return
	var cells := int(Game.consumables.get("charge_cell", 0))
	if cells <= 0:
		_flash = "No Charge Cells in inventory."
		return
	var cur_c := float(sub.get("charge"))
	var max_c := float(sub.get("max_charge"))
	if cur_c >= max_c - 1.0:
		_flash = "Engine Charge already full."
		return
	Game.consumables["charge_cell"] = cells - 1
	sub.set("charge", max_c)
	Game.inventory_changed.emit()
	_flash = "Consumed 1 Charge Cell -> Engine Charge restored to 100%."


func _identify_item_at(idx: int) -> void:
	if idx < 0 or idx >= Game.stored_modules.size():
		return
	var item := Game.stored_modules[idx]
	if bool(item.get("identified", true)):
		_flash = "Already identified."
		return
	var pings := int(Game.consumables.get("analysis_ping", 0))
	if pings <= 0:
		_flash = "Need an Analysis Ping (buy/craft at Station or Peddler)."
		return
	Game.consumables["analysis_ping"] = pings - 1
	LootGenScript.identify_item(item)
	Game.inventory_changed.emit()
	_flash = "Identified: %s (%s)." % [LootGenScript.display_name(item), str(item.get("affix_desc", ""))]


func _identify_first_unidentified() -> void:
	for i in Game.stored_modules.size():
		if not bool(Game.stored_modules[i].get("identified", true)):
			_identify_item_at(i)
			return
	_flash = "No unidentified (???) modules in storage."


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll = maxi(0, _scroll - 1)
			queue_redraw()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll = mini(maxi(0, Game.stored_modules.size() - MAX_ROWS), _scroll + 1)
			queue_redraw()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			for act in _click_actions:
				var r: Rect2 = act.rect
				if r.has_point(mb.position):
					(act.cb as Callable).call()
					queue_redraw()
					accept_event()
					return


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		if event.is_action_pressed("inventory"):
			if visible or not _is_blocked():
				toggle()
				get_viewport().set_input_as_handled()
			return
		if not visible:
			return
		if event.is_action_pressed("fitting"):
			close()
			return
		if event.is_action_pressed("menu_back"):
			close()
		elif event.is_action_pressed("menu_up"):
			_scroll = maxi(0, _scroll - 1)
		elif event.is_action_pressed("menu_down"):
			_scroll = mini(maxi(0, Game.stored_modules.size() - MAX_ROWS), _scroll + 1)
		elif event.is_action_pressed("identify"):
			_identify_first_unidentified()
		elif event.is_action_pressed("use_charge_cell"):
			_use_charge_cell()
		else:
			return   # leave unrelated events (mouse motion, sticks) to the rest of the tree
		queue_redraw()
		get_viewport().set_input_as_handled()


func _add_button(r: Rect2, label: String, col: Color, cb: Callable) -> void:
	draw_rect(r, Color(Palette.NAVY_DEEP, 0.9), true)
	draw_rect(r, col, false, 1.2)
	draw_string(_font, Vector2(r.position.x + 10.0, r.position.y + r.size.y * 0.68),
			label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	_click_actions.append({"rect": r, "cb": cb})


func _draw() -> void:
	if not visible:
		return
	_click_actions.clear()
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY_DEEP, 0.88), true)

	var w := minf(1120.0, vs.x - 80.0)
	var h := minf(720.0, vs.y - 90.0)
	var ox := (vs.x - w) * 0.5
	var oy := (vs.y - h) * 0.5
	var frame := Rect2(ox, oy, w, h)
	draw_rect(frame, Color(Palette.NAVY, 0.95), true)
	draw_rect(frame, Palette.TEAL, false, 1.5)

	var x := ox + 24.0
	var y := oy + 34.0
	var align_str := "PIRATE LOCKED (HONOR GUARD)" if Game.faction_pirate_locked else ("ALIGN %+d" % Game.alignment)
	draw_string(_font, Vector2(x, y),
			"PILOT INVENTORY  ·  HULL %s  ·  BANK %d qb  ·  WALLET %d ¤  ·  STANDING %+d (%s)" % [
				Game.hull_id.to_upper(), Game.qbits, Game.wallet_qbits, Game.drifter_standing, align_str
			], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.TEAL)
	_add_button(Rect2(frame.end.x - 130.0, oy + 14.0, 108.0, 26.0), "[I] CLOSE", Palette.AMBER, close)

	# Left column: Cargo, Crystals, Consumables, Lemmas, Blueprints.
	y += 28.0
	var left_w := 430.0
	var ly := y
	draw_string(_font, Vector2(x, ly), "CARGO HOLD (%d ore · est. %d qb at market):" % [Game.cargo_ore, Game.total_cargo_value()], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AMBER)
	ly += 20.0
	for mid in MINERALS:
		var qty := int(Game.cargo_minerals.get(mid, 0))
		var mname := MineralDBScript.name_for(mid)
		var val := MineralDBScript.value_for(mid, Depth.current_tier)
		draw_string(_font, Vector2(x + 8.0, ly), "%-12s x%-3d  (%d qb/u)" % [mname, qty, val],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.FOAM if qty > 0 else Color(Palette.FOAM, 0.45))
		ly += 18.0

	ly += 10.0
	var dc_parts := PackedStringArray()
	for t in range(1, 6):
		dc_parts.append("T%d:%d" % [t, int(Game.data_crystals.get(t, 0))])
	draw_string(_font, Vector2(x, ly), "DATA CRYSTALS:  " + "  ".join(dc_parts), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.FOAM)
	ly += 26.0

	var cells := int(Game.consumables.get("charge_cell", 0))
	var pings := int(Game.consumables.get("analysis_ping", 0))
	draw_string(_font, Vector2(x, ly), "CONSUMABLES & ORDNANCE:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEAL)
	ly += 20.0
	draw_string(_font, Vector2(x + 8.0, ly), "Kinetic Darts: %d / %d" % [Game.darts, Game.MAX_DARTS], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.FOAM)
	ly += 20.0
	draw_string(_font, Vector2(x + 8.0, ly), "Charge Cells: %d   Analysis Pings: %d" % [cells, pings], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.FOAM)
	ly += 14.0
	_add_button(Rect2(x, ly, 195.0, 26.0), "[C] USE CHARGE CELL", Palette.TEAL if cells > 0 else Color(Palette.FOAM, 0.4), _use_charge_cell)
	_add_button(Rect2(x + 208.0, ly, 210.0, 26.0), "[U] IDENTIFY ??? ITEM", Palette.AMBER if pings > 0 else Color(Palette.FOAM, 0.4), _identify_first_unidentified)
	ly += 38.0

	# Owned Lemmas breakdown.
	draw_string(_font, Vector2(x, ly), "SOCKET LEMMAS (%d):" % Game.stored_lemmas.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEAL)
	ly += 18.0
	if Game.stored_lemmas.is_empty():
		draw_string(_font, Vector2(x + 8.0, ly), "None — buy on Market or craft in Fabricator.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.FOAM, 0.5))
		ly += 18.0
	else:
		var counts := {}
		for lid in Game.stored_lemmas:
			counts[lid] = int(counts.get(lid, 0)) + 1
		for lid in counts:
			var sp: Dictionary = LootGenScript.LEMMA_SPECS.get(lid, {})
			draw_string(_font, Vector2(x + 8.0, ly), "[%s] %s x%d (%s)" % [str(sp.get("code", "+")), str(sp.get("name", lid)), int(counts[lid]), str(sp.get("desc", ""))],
					HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.AMBER)
			ly += 17.0

	ly += 10.0
	var bp_str := ", ".join(Game.bound_blueprints) if not Game.bound_blueprints.is_empty() else "none yet"
	draw_string(_font, Vector2(x, ly), "BOUND BLUEPRINTS: " + bp_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.TEAL, 0.85))
	ly += 18.0
	draw_string(_font, Vector2(x, ly), "OWNED HULLS: " + ", ".join(Game.owned_hulls), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.FOAM, 0.8))

	# Right column: Fitted Modules + Stored Module Vault.
	var rx := x + left_w + 26.0
	var rw := frame.end.x - rx - 24.0
	var ry := y
	draw_string(_font, Vector2(rx, ry), "CURRENTLY FITTED (%d) — Safe on normal Abyss death:" % Game.fitted_modules.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEAL)
	ry += 20.0
	if Game.fitted_modules.is_empty():
		draw_string(_font, Vector2(rx + 8.0, ry), "No extra modules fitted (manage at Station Hangar).", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.FOAM, 0.5))
		ry += 20.0
	else:
		for i in Game.fitted_modules.size():
			var label := Game.fitted_modules[i]
			var col := Palette.FOAM
			if i < Game.fitted_items.size():
				var fi := Game.fitted_items[i]
				label = "%s — %s" % [LootGenScript.display_name(fi), str(fi.get("affix_desc", ""))]
				col = LootGenScript.rarity_color(str(fi.get("rarity", "standard")))
			draw_string(_font, Vector2(rx + 8.0, ry), "• " + label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
			ry += 19.0

	ry += 14.0
	draw_string(_font, Vector2(rx, ry), "MODULE STORAGE VAULT (%d)  [UP/DOWN or Wheel to scroll]:" % Game.stored_modules.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AMBER)
	ry += 22.0
	if Game.stored_modules.is_empty():
		draw_string(_font, Vector2(rx + 8.0, ry), "Vault empty — collect drops or buy/craft at Station.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Palette.FOAM, 0.55))
	else:
		var end_i := mini(Game.stored_modules.size(), _scroll + MAX_ROWS)
		for idx in range(_scroll, end_i):
			var sm := Game.stored_modules[idx]
			var is_id := bool(sm.get("identified", true))
			var rcol := LootGenScript.rarity_color(str(sm.get("rarity", "standard")))
			var box := Rect2(rx, ry - 14.0, rw - (110.0 if not is_id else 0.0), 38.0)
			draw_rect(box, Color(Palette.NAVY_DEEP, 0.72), true)
			draw_rect(box, Color(rcol, 0.45), false, 1.0)
			draw_string(_font, Vector2(rx + 8.0, ry + 2.0), LootGenScript.display_name(sm), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, rcol)
			var desc := str(sm.get("affix_desc", "")) if is_id else "Unidentified — use Analysis Ping [U] or identify at Station"
			draw_string(_font, Vector2(rx + 8.0, ry + 18.0), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Palette.FOAM, 0.75))
			if not is_id:
				var idx_ref := idx
				_add_button(Rect2(box.end.x + 8.0, box.position.y + 4.0, 100.0, 28.0), "[IDENTIFY]", Palette.AMBER, func() -> void: _identify_item_at(idx_ref))
			ry += 44.0

	if _flash != "":
		draw_string(_font, Vector2(x, frame.end.y - 44.0), _flash, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AMBER)
	draw_string(_font, Vector2(x, frame.end.y - 20.0),
			"[I / ESC] Close Inventory   [TAB] Fitting View   [U] Identify ???   [C] Charge Cell   Refit at Station or Hab Pod [F]",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.TEAL, 0.8))
