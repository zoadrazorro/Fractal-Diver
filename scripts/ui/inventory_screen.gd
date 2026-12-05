extends Control
## Player Inventory Terminal Overlay toggled by [I] (GDD §21.1):
## Shows Cargo Minerals, Data Crystals, Bank/Wallet Qbits, Consumables,
## Bound Blueprints, Socket Lemmas, Fitted Modules, and Stored Modules,
## plus mid-run Analysis Ping identification and Charge Cell use.

signal closed
signal dive_artifact_requested(idx: int)

const LootGenScript := preload("res://scripts/economy/loot_gen.gd")
const MineralDBScript := preload("res://scripts/economy/mineral_db.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")

const MINERALS := ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]
const MAX_ROWS := 8

var sub: Node2D
var blocked_nodes: Array[Control] = []
var show_artifacts := false
var selected_art_idx := 0

var _paused_by_me := false
var _scroll := 0
var _scrolls: Dictionary = {}
var _scroll_zones: Array[Dictionary] = []
var _flash := ""
var _col_split := 0.0   # x where the right column starts (set each _draw)
var _right_x := 0.0     # right edge of the content
var _font: Font
var _click_actions: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Palette.mono_font
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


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
	_scrolls.clear()
	show_artifacts = false
	selected_art_idx = 0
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


func _dive_selected_artifact() -> void:
	if Game.stored_artifacts.is_empty():
		_flash = "No Artifact Keys in inventory."
		return
	if Game.in_artifact():
		_flash = "Already inside an active Artifact Dive."
		return
	selected_art_idx = clampi(selected_art_idx, 0, Game.stored_artifacts.size() - 1)
	var idx := selected_art_idx
	close()
	dive_artifact_requested.emit(idx)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if UiText.handle_wheel_zones(event, _scroll_zones, _scrolls):
		_scroll = int(_scrolls.get("inv_stored", _scroll))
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
		if event is InputEventKey and ((event as InputEventKey).physical_keycode == KEY_A or (event as InputEventKey).keycode == KEY_A):
			show_artifacts = not show_artifacts
			_flash = ""
		elif event.is_action_pressed("menu_back"):
			close()
		elif event.is_action_pressed("menu_up"):
			if show_artifacts:
				if not Game.stored_artifacts.is_empty():
					selected_art_idx = wrapi(selected_art_idx - 1, 0, Game.stored_artifacts.size())
			else:
				_scroll = maxi(0, _scroll - 1)
				_scrolls["inv_stored"] = _scroll
		elif event.is_action_pressed("menu_down"):
			if show_artifacts:
				if not Game.stored_artifacts.is_empty():
					selected_art_idx = (selected_art_idx + 1) % Game.stored_artifacts.size()
			else:
				_scroll = mini(maxi(0, Game.stored_modules.size() - MAX_ROWS), _scroll + 1)
				_scrolls["inv_stored"] = _scroll
		elif show_artifacts and (event.is_action_pressed("menu_confirm") or event.is_action_pressed("undock")):
			_dive_selected_artifact()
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
	UiText.draw_fit(self, _font, Vector2(r.position.x + 10.0, r.position.y + r.size.y * 0.68),
			label, r.size.x - 20.0, 13, col, 10)
	_click_actions.append({"rect": r, "cb": cb})


func _draw() -> void:
	if not visible:
		return
	_click_actions.clear()
	_scroll_zones.clear()
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY_DEEP, 0.88), true)

	var w := minf(1120.0, vs.x - 80.0)
	var h := minf(720.0, vs.y - 90.0)
	var ox := (vs.x - w) * 0.5
	var oy := (vs.y - h) * 0.5
	var frame := Rect2(ox, oy, w, h)
	draw_rect(frame, Color(Palette.NAVY, 0.95), true)
	UiText.draw_window_bg(self, frame)
	draw_rect(frame, Palette.TEAL, false, 1.5)

	var x := ox + 24.0
	var y := oy + 34.0
	var align_str := "PIRATE LOCKED (HONOR GUARD)" if Game.faction_pirate_locked else ("ALIGN %+d" % Game.alignment)
	UiText.draw_fit(self, _font, Vector2(x, y),
			"PILOT INVENTORY  ·  HULL %s  ·  BANK %d qb  ·  WALLET %d ¤  ·  STANDING %+d (%s)" % [
				Game.hull_id.to_upper(), Game.qbits, Game.wallet_qbits, Game.drifter_standing, align_str
			], frame.end.x - 142.0 - x, 17, Palette.TEAL, 12)
	_add_button(Rect2(frame.end.x - 130.0, oy + 14.0, 108.0, 26.0), "[I] CLOSE", Palette.AMBER, close)

	# Left column: Cargo, Crystals, Consumables, Lemmas, Blueprints.
	y += 28.0
	var left_w := 430.0
	var ly := y
	_col_split = x + left_w + 26.0
	_right_x = frame.end.x - 24.0
	_txt(Vector2(x, ly), "CARGO HOLD (%d ore · est. %d qb at market):" % [Game.cargo_ore, Game.total_cargo_value()], 14, Palette.AMBER)
	ly += 20.0
	for mid in MINERALS:
		var qty := int(Game.cargo_minerals.get(mid, 0))
		var mname := MineralDBScript.name_for(mid)
		var val := MineralDBScript.value_for(mid, Depth.current_tier)
		_txt(Vector2(x + 8.0, ly), "%-12s x%-3d  (%d qb/u)" % [mname, qty, val],
				13, Palette.FOAM if qty > 0 else Color(Palette.FOAM, 0.45))
		ly += 18.0

	ly += 10.0
	var dc_parts := PackedStringArray()
	for t in range(1, 6):
		dc_parts.append("T%d:%d" % [t, int(Game.data_crystals.get(t, 0))])
	_txt(Vector2(x, ly), "DATA CRYSTALS:  " + "  ".join(dc_parts), 14, Palette.FOAM)
	ly += 26.0

	var cells := int(Game.consumables.get("charge_cell", 0))
	var pings := int(Game.consumables.get("analysis_ping", 0))
	var anchors := int(Game.consumables.get("temporal_anchor", 0))
	_txt(Vector2(x, ly), "CONSUMABLES & ORDNANCE:", 14, Palette.TEAL)
	ly += 20.0
	_txt(Vector2(x + 8.0, ly), "Kinetic Darts: %d / %d" % [Game.darts, Game.MAX_DARTS], 13, Palette.FOAM)
	ly += 20.0
	_txt(Vector2(x + 8.0, ly), "Charge Cells: %d   Analysis Pings: %d   Temporal Anchors: %d" % [cells, pings, anchors], 13, Palette.FOAM)
	ly += 14.0
	_add_button(Rect2(x, ly, 195.0, 26.0), "[C] USE CHARGE CELL", Palette.TEAL if cells > 0 else Color(Palette.FOAM, 0.4), _use_charge_cell)
	_add_button(Rect2(x + 208.0, ly, 210.0, 26.0), "[U] IDENTIFY ??? ITEM", Palette.AMBER if pings > 0 else Color(Palette.FOAM, 0.4), _identify_first_unidentified)
	ly += 26.0 + 24.0   # button height, then the next header's baseline

	# Owned Lemmas breakdown.
	var lemma_hdr_y := ly
	ly += 18.0
	if Game.stored_lemmas.is_empty():
		_txt(Vector2(x, lemma_hdr_y), "SOCKET LEMMAS (%d):" % Game.stored_lemmas.size(), 14, Palette.TEAL)
		_txt(Vector2(x + 8.0, ly), "None — buy on Market or craft in Fabricator.", 12, Color(Palette.FOAM, 0.5))
		ly += 18.0
	else:
		var counts := {}
		for lid in Game.stored_lemmas:
			counts[lid] = int(counts.get(lid, 0)) + 1
		var lemma_keys := counts.keys()
		var vis_l := 5
		var ls0 := UiText.clamp_scroll(int(_scrolls.get("inv_lemmas", 0)), lemma_keys.size(), vis_l)
		_scrolls["inv_lemmas"] = ls0
		var l_rect := Rect2(x, ly - 12.0, left_w, float(mini(vis_l, lemma_keys.size())) * 17.0 + 4.0)
		_scroll_zones.append({"rect": l_rect, "key": "inv_lemmas", "total": lemma_keys.size(), "visible": vis_l})
		var l_tag := " [%d-%d/%d]" % [ls0 + 1, mini(lemma_keys.size(), ls0 + vis_l), lemma_keys.size()] if lemma_keys.size() > vis_l else ""
		_txt(Vector2(x, lemma_hdr_y), "SOCKET LEMMAS (%d)%s:" % [Game.stored_lemmas.size(), l_tag], 14, Palette.TEAL)
		for li in range(ls0, mini(lemma_keys.size(), ls0 + vis_l)):
			var lid: Variant = lemma_keys[li]
			var sp: Dictionary = LootGenScript.LEMMA_SPECS.get(lid, {})
			_txt(Vector2(x + 8.0, ly), "[%s] %s x%d (%s)" % [str(sp.get("code", "+")), str(sp.get("name", lid)), int(counts[lid]), str(sp.get("desc", ""))],
					12, Palette.AMBER)
			ly += 17.0
		UiText.draw_scrollbar(self, l_rect, ls0, lemma_keys.size(), vis_l, Palette.TEAL)

	ly += 10.0
	var bp_str := ", ".join(Game.bound_blueprints) if not Game.bound_blueprints.is_empty() else "none yet"
	var bp_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(x, ly), "BOUND BLUEPRINTS: " + bp_str,
			_col_split - 18.0 - x, 12, Color(Palette.TEAL, 0.85), 16.0, 3, int(_scrolls.get("inv_blueprints", 0)), Palette.TEAL)
	_scrolls["inv_blueprints"] = int(bp_res.scroll)
	_scroll_zones.append({
		"rect": Rect2(x, ly - 12.0, _col_split - 18.0 - x, 48.0),
		"key": "inv_blueprints", "total": int(bp_res.total_lines), "visible": 3,
	})
	ly = float(bp_res.bottom_y) + 2.0
	_txt(Vector2(x, ly), "OWNED HULLS: " + ", ".join(Game.owned_hulls), 12, Color(Palette.FOAM, 0.8))

	# Right column: Fitted Modules + Stored Module Vault.
	var rx := x + left_w + 26.0
	var rw := frame.end.x - rx - 24.0
	var ry := y
	var fit_hdr_y := ry
	ry += 20.0
	if Game.fitted_modules.is_empty():
		_txt(Vector2(rx, fit_hdr_y), "CURRENTLY FITTED (%d) — Safe on normal Abyss death:" % Game.fitted_modules.size(), 14, Palette.TEAL)
		_txt(Vector2(rx + 8.0, ry), "No extra modules fitted (manage at Station Hangar).", 12, Color(Palette.FOAM, 0.5))
		ry += 20.0
	else:
		var vis_f := 5
		var fs0 := UiText.clamp_scroll(int(_scrolls.get("inv_fitted", 0)), Game.fitted_modules.size(), vis_f)
		_scrolls["inv_fitted"] = fs0
		var f_rect := Rect2(rx, ry - 13.0, rw, float(mini(vis_f, Game.fitted_modules.size())) * 19.0 + 4.0)
		_scroll_zones.append({"rect": f_rect, "key": "inv_fitted", "total": Game.fitted_modules.size(), "visible": vis_f})
		var f_tag := " [%d-%d/%d · Wheel]" % [fs0 + 1, mini(Game.fitted_modules.size(), fs0 + vis_f), Game.fitted_modules.size()] if Game.fitted_modules.size() > vis_f else ""
		_txt(Vector2(rx, fit_hdr_y), "CURRENTLY FITTED (%d)%s — Safe on normal Abyss death:" % [Game.fitted_modules.size(), f_tag], 14, Palette.TEAL)
		for i in range(fs0, mini(Game.fitted_modules.size(), fs0 + vis_f)):
			var label := Game.fitted_modules[i]
			var col := Palette.FOAM
			if i < Game.fitted_items.size():
				var fi := Game.fitted_items[i]
				label = "%s — %s" % [LootGenScript.display_name(fi), str(fi.get("affix_desc", ""))]
				col = LootGenScript.rarity_color(str(fi.get("rarity", "standard")))
			_txt(Vector2(rx + 8.0, ry), "• " + label, 13, col)
			ry += 19.0
		UiText.draw_scrollbar(self, f_rect, fs0, Game.fitted_modules.size(), vis_f, Palette.TEAL)

	ry += 14.0
	var tog_w := minf(220.0, (rw - 12.0) * 0.48)
	_add_button(Rect2(rx, ry - 12.0, tog_w, 24.0), "VAULT (%d)" % Game.stored_modules.size(),
			Palette.AMBER if not show_artifacts else Color(Palette.FOAM, 0.55), func() -> void: show_artifacts = false)
	_add_button(Rect2(rx + tog_w + 10.0, ry - 12.0, minf(260.0, rw - tog_w - 10.0), 24.0), "[A] ARTIFACT KEYS (%d)" % Game.stored_artifacts.size(),
			Palette.AMBER if show_artifacts else Color(Palette.FOAM, 0.55), func() -> void: show_artifacts = true)
	ry += 26.0

	if show_artifacts:
		var art_hdr_y := ry
		ry += 22.0
		if Game.stored_artifacts.is_empty():
			_txt(Vector2(rx, art_hdr_y), "ARTIFACT KEYS (0) — [A] Back to Module Vault:", 14, Palette.AMBER)
			_txt(Vector2(rx + 8.0, ry), "No Artifact Keys — defeat Abyss bosses or buy at Station Market.", 13, Color(Palette.FOAM, 0.55))
		else:
			selected_art_idx = clampi(selected_art_idx, 0, Game.stored_artifacts.size() - 1)
			var list_bottom := frame.end.y - 116.0
			var vis_a := clampi(floori((list_bottom - ry) / 58.0), 2, 6)
			var a_s0 := UiText.clamp_scroll(int(_scrolls.get("inv_artifacts", 0)), Game.stored_artifacts.size(), vis_a)
			if selected_art_idx < a_s0:
				a_s0 = selected_art_idx
			elif selected_art_idx >= a_s0 + vis_a:
				a_s0 = selected_art_idx - vis_a + 1
			a_s0 = UiText.clamp_scroll(a_s0, Game.stored_artifacts.size(), vis_a)
			_scrolls["inv_artifacts"] = a_s0
			var a_rect := Rect2(rx, ry - 14.0, rw, float(mini(vis_a, Game.stored_artifacts.size())) * 58.0)
			_scroll_zones.append({"rect": a_rect, "key": "inv_artifacts", "total": Game.stored_artifacts.size(), "visible": vis_a})
			var a_tag := " [%d-%d/%d]" % [a_s0 + 1, mini(Game.stored_artifacts.size(), a_s0 + vis_a), Game.stored_artifacts.size()] if Game.stored_artifacts.size() > vis_a else ""
			_txt(Vector2(rx, art_hdr_y), "ARTIFACT KEYS (%d)%s  [UP/DOWN/Click to select]:" % [Game.stored_artifacts.size(), a_tag], 14, Palette.AMBER)
			var end_a := mini(Game.stored_artifacts.size(), a_s0 + vis_a)
			var item_w := rw - 10.0
			for idx in range(a_s0, end_a):
				var art := Game.stored_artifacts[idx]
				var rarity := str(art.get("rarity", "common"))
				var rcol := ArtifactSystemScript.rarity_color(rarity)
				var is_sel := (idx == selected_art_idx)
				var box := Rect2(rx, ry - 14.0, item_w, 52.0)
				draw_rect(box, Color(Palette.VIOLET_DEEP if is_sel else Palette.NAVY_DEEP, 0.85 if is_sel else 0.72), true)
				draw_rect(box, Palette.AMBER if is_sel else Color(rcol, 0.5), false, 1.8 if is_sel else 1.0)
				var elite_tag := " · RE-DIVEABLE" if bool(art.get("elite", false)) else ""
				var title_line := "[T%d %s%s] %s" % [int(art.get("tier", 1)), rarity.to_upper(), elite_tag, str(art.get("title", "UNKNOWN ARTIFACT"))]
				_txt(Vector2(rx + 8.0, ry + 1.0), title_line, 13, rcol)
				var topo := str(art.get("topology", "sphere")).replace("_", " ").to_upper()
				_txt(Vector2(rx + 8.0, ry + 16.0), "Topology: %s · %d strata · %dm" % [topo, int(art.get("strata_count", 4)), int(art.get("run_depth_m", 1000))], 11, Palette.FOAM)
				var mods_txt := ArtifactSystemScript.sonar_modifier_summary(art.get("modifiers", []))
				_txt(Vector2(rx + 8.0, ry + 31.0), "Mods: " + mods_txt, 11, Color(Palette.TEAL, 0.88))
				var idx_ref := idx
				_click_actions.append({"rect": box, "cb": func() -> void: selected_art_idx = idx_ref})
				ry += 58.0
			UiText.draw_scrollbar(self, a_rect, a_s0, Game.stored_artifacts.size(), vis_a, Palette.AMBER)
			_add_button(Rect2(rx, ry + 2.0, minf(280.0, rw), 28.0), "[ENTER] DIVE ARTIFACT", Palette.AMBER, _dive_selected_artifact)
	else:
		var sto_hdr_y := ry
		ry += 22.0
		if Game.stored_modules.is_empty():
			_txt(Vector2(rx, sto_hdr_y), "MODULE STORAGE VAULT (%d)  [UP/DOWN or Wheel to scroll]:" % Game.stored_modules.size(), 14, Palette.AMBER)
			_txt(Vector2(rx + 8.0, ry), "Vault empty — collect drops or buy/craft at Station.", 13, Color(Palette.FOAM, 0.55))
		else:
			var vis_st := clampi(floori((frame.end.y - 76.0 - ry) / 44.0), 3, MAX_ROWS)
			_scroll = UiText.clamp_scroll(_scroll, Game.stored_modules.size(), vis_st)
			_scrolls["inv_stored"] = _scroll
			var st_rect := Rect2(rx, ry - 14.0, rw, float(mini(vis_st, Game.stored_modules.size())) * 44.0)
			_scroll_zones.append({"rect": st_rect, "key": "inv_stored", "total": Game.stored_modules.size(), "visible": vis_st})
			var st_tag := " [%d-%d/%d]" % [_scroll + 1, mini(Game.stored_modules.size(), _scroll + vis_st), Game.stored_modules.size()] if Game.stored_modules.size() > vis_st else ""
			_txt(Vector2(rx, sto_hdr_y), "MODULE STORAGE VAULT (%d)%s  [UP/DOWN or Wheel]:" % [Game.stored_modules.size(), st_tag], 14, Palette.AMBER)
			var end_i := mini(Game.stored_modules.size(), _scroll + vis_st)
			var item_w := rw - 10.0
			for idx in range(_scroll, end_i):
				var sm := Game.stored_modules[idx]
				var is_id := bool(sm.get("identified", true))
				var rcol := LootGenScript.rarity_color(str(sm.get("rarity", "standard")))
				var box := Rect2(rx, ry - 14.0, item_w - (110.0 if not is_id else 0.0), 38.0)
				draw_rect(box, Color(Palette.NAVY_DEEP, 0.72), true)
				draw_rect(box, Color(rcol, 0.45), false, 1.0)
				_txt(Vector2(rx + 8.0, ry + 2.0), LootGenScript.display_name(sm), 13, rcol)
				var desc := str(sm.get("affix_desc", "")) if is_id else "Unidentified — use Analysis Ping [U] or identify at Station"
				_txt(Vector2(rx + 8.0, ry + 18.0), desc, 11, Color(Palette.FOAM, 0.75))
				if not is_id:
					var idx_ref := idx
					_add_button(Rect2(box.end.x + 8.0, box.position.y + 4.0, 100.0, 28.0), "[IDENTIFY]", Palette.AMBER, func() -> void: _identify_item_at(idx_ref))
				ry += 44.0
			UiText.draw_scrollbar(self, st_rect, _scroll, Game.stored_modules.size(), vis_st, Palette.AMBER)

	if _flash != "":
		UiText.draw_wrapped(self, _font, Vector2(x, frame.end.y - 62.0), _flash, _right_x - x, 14, Palette.AMBER, 18.0, 2)
	UiText.draw_fit(self, _font, Vector2(x, frame.end.y - 20.0),
			"[I / ESC] Close   [TAB] Fitting   [A] Vault/Artifacts   [U] Identify ???   [C] Charge Cell   Refit at Station/Pod [F]",
			_right_x - x, 12, Color(Palette.TEAL, 0.8))


## A single line clipped to whichever column `pos` is in.
func _txt(pos: Vector2, text: String, size: int, col: Color) -> void:
	var edge := _col_split - 18.0 if pos.x < _col_split else _right_x
	UiText.draw_fit(self, _font, pos, text, edge - pos.x, size, col, maxi(10, size - 2))
