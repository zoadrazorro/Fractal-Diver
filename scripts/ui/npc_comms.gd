extends Control
## Modal ASCII Portrait Comms screen for hailed NPC Divers (Peddler, Contractor,
## Wanderer, and Tier II+ stubs). Pauses simulation while open.

signal closed

const AsciiPortraitScript := preload("res://scripts/ui/ascii_portrait.gd")
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")
const LootGenScript := preload("res://scripts/economy/loot_gen.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

var diver: Dictionary = {}
var sub: Node2D
var grouper_node: Node2D
var trench_markers: Node2D

var active := false
var _open_t := 0.0
var _anim_t := 0.0
var _blink_t := 0.0
var _flash := ""
var _rumor_text := ""
var _font: Font
var _paused_by_me := false
var _scrolls: Dictionary = {}
var _scroll_zones: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Palette.mono_font
	visible = false


func open_for(d: Dictionary) -> void:
	diver = d
	active = true
	visible = true
	_open_t = 0.0
	_flash = ""
	_rumor_text = ""
	_scrolls.clear()
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	if str(d.get("role", "")) == "wanderer":
		_rumor_text = _build_wanderer_rumor(d)
	queue_redraw()


func close() -> void:
	active = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false
	closed.emit()
	queue_redraw()


func _build_wanderer_rumor(d: Dictionary) -> String:
	if not bool(d.get("rumor_given", false)):
		d["rumor_given"] = true
		Game.adjust_standing(4, -5)
	var px := AbyssField.PX_PER_M
	if grouper_node != null and grouper_node.has_method("nearest") and sub != null:
		var g: Dictionary = grouper_node.call("nearest", sub.position, 99999.0)
		if not g.is_empty():
			var dm := int(round(sub.position.distance_to(g.pos as Vector2) / px))
			var dir := _compass((g.pos as Vector2) - sub.position)
			return "Rumor: \"A circle-packed Apollonian Grouper prowls %d m %s — break its little circle-fish to shrink it.\"" % [dm, dir]
	if trench_markers != null and trench_markers.has_method("nearest_any_trench") and sub != null:
		var tr: Dictionary = trench_markers.call("nearest_any_trench", sub.position)
		if not tr.is_empty():
			var dm := int(round(float(tr.get("dist_m", 0.0))))
			var dir := _compass((tr.pos as Vector2) - sub.position)
			return "Rumor: \"Only Dive Trenches take you deeper. Nearest mouth lies %d m %s.\"" % [dm, dir]
	return "Rumor: \"Hold [F] on glowing deposits, keep your Engine Charge guarded, and bank wallet Qbits at Station.\""


func _compass(v: Vector2) -> String:
	var a := fposmod(v.angle() + PI * 0.125, TAU)
	var dirs := ["EAST", "SE", "SOUTH", "SW", "WEST", "NW", "NORTH", "NE"]
	return dirs[int(a / (TAU / 8.0)) % 8]


func _process(delta: float) -> void:
	if not active:
		return
	_open_t += delta
	_anim_t += delta
	_blink_t += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not active:
		return
	if UiText.handle_wheel_zones(event, _scroll_zones, _scrolls):
		queue_redraw()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_pressed() and not event.is_echo():
		var choice := InputSetup.choice_index(event)
		if event.is_action_pressed("menu_back") or event.is_action_pressed("menu_confirm") \
				or (_open_t > 0.25 and event.is_action_pressed("interact")):
			close()
		elif choice >= 0 and choice < 4:
			_do_action(choice + 1)
		get_viewport().set_input_as_handled()


func _do_action(idx: int) -> void:
	var role := str(diver.get("role", "wanderer"))
	match role:
		"peddler":
			_peddler_action(idx)
		"contractor":
			_contractor_action(idx)
		"wanderer":
			if idx == 1:
				_rumor_text = _build_wanderer_rumor(diver)
				_flash = "Scout note logged."
	queue_redraw()


func _peddler_action(idx: int) -> void:
	if idx == 1:
		var sale := Game._compute_cargo_sale() if Game.has_method("_compute_cargo_sale") else {"earned": Game.total_cargo_value(), "units": Game.cargo_ore}
		var earned := int(sale.get("earned", 0))
		if earned <= 0:
			_flash = "Cargo bay empty."
		else:
			Game._clear_cargo()
			Game.add_wallet_qbits(earned)
			Game.cargo_changed.emit(Game.cargo_ore)
			Game.adjust_standing(3, 0)
			_flash = "Sold cargo for +%d ¤ Wallet Qbits (bank at Station!)." % earned
	elif idx == 2:
		if Game.darts >= Game.MAX_DARTS:
			_flash = "Dart magazine already full."
		elif Game.spend_wallet_qbits(40):
			Game.darts = mini(Game.MAX_DARTS, Game.darts + 20)
			_flash = "Loaded +20 kinetic darts (-40 ¤)."
		else:
			_flash = "Need 40 Wallet Qbits (sell ore or collect ¤ drops)."
	elif idx == 3:
		if Game.spend_wallet_qbits(45):
			Game.consumables["charge_cell"] = int(Game.consumables.get("charge_cell", 0)) + 1
			Game.inventory_changed.emit()
			_flash = "Bought 1 Charge Cell (-45 ¤)."
		else:
			_flash = "Need 45 Wallet Qbits."
	elif idx == 4:
		var item: Dictionary = diver.get("stock_item", {})
		if item.is_empty():
			_flash = "Stock sold out for this Tide."
			return
		var price := int(item.get("value_qb", 200))
		if Game.spend_wallet_qbits(price):
			Game.grant_module_item(item)
			diver["stock_item"] = {}
			_flash = "Purchased %s (-%d ¤) into Hangar storage." % [LootGenScript.display_name(item), price]
		else:
			_flash = "Need %d Wallet Qbits." % price


func _contractor_action(idx: int) -> void:
	if idx == 1:
		var c: Dictionary = diver.get("contract", {})
		if c.is_empty():
			_flash = "No open Drifter contract left here."
			return
		var res := AgentSystemScript.accept_contract(c)
		if bool(res.ok):
			diver["contract"] = {}
			_flash = "Accepted contract [%s]. Check HUD tracker." % str(c.title)
		else:
			_flash = str(res.reason)
	elif idx == 2:
		var turned := 0
		var total_qb := 0
		var ids: Array[String] = []
		for ac in Game.active_contracts:
			if str(ac.get("agent_id", "")) == "contractor" and int(ac.get("progress", 0)) >= int(ac.get("target", 1)):
				ids.append(str(ac.id))
		for cid in ids:
			var r := AgentSystemScript.turn_in_contract(cid, true)
			if bool(r.ok):
				turned += 1
				total_qb += int(r.qb)
		if turned > 0:
			_flash = "Turned in %d Drifter contract(s) for +%d ¤ Wallet Qbits!" % [turned, total_qb]
		else:
			_flash = "No completed Drifter contracts ready."


func _draw() -> void:
	if not active:
		return
	_scroll_zones.clear()
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY_DEEP, 0.72), true)

	var w := 680.0
	var h := 360.0   # room for wrapped options plus a two-line flash
	var rect := Rect2((vs.x - w) * 0.5, (vs.y - h) * 0.5, w, h)
	draw_rect(rect, Color(Palette.NAVY, 0.96), true)
	UiText.draw_window_bg(self, rect)
	draw_rect(rect, Palette.TEAL, false, 1.5)

	var role := str(diver.get("role", "peddler"))
	UiText.draw_fit(self, _font, Vector2(rect.position.x + 18.0, rect.position.y + 28.0),
			"DRIFTER HAIL // %s  ·  WALLET %d ¤   STANDING %+d" % [
				role.to_upper(), Game.wallet_qbits, Game.drifter_standing
			], w - 36.0, 15, Palette.AMBER)

	var pbox := Rect2(Vector2(rect.position.x + 18.0, rect.position.y + 44.0), AsciiPortraitScript.FRAME_SIZE)
	AsciiPortraitScript.draw_portrait(self, pbox, role, _anim_t, _blink_t, _open_t < 1.2)

	# Right column: everything wraps to its width (dialogue, options, contract text).
	var tx := pbox.end.x + 20.0
	var max_w := rect.end.x - tx - 18.0
	var y := rect.position.y + 62.0
	match role:
		"peddler":
			y = _say(tx, y, max_w, "\"Got fuel cells and clean alloys — trade in Wallet Qbits at sea.\"") + 8.0
			var sale_val := Game.total_cargo_value()
			y = _option(tx, y, max_w, "[1] Sell all cargo (%d ore -> +%d ¤ wallet)" % [Game.cargo_ore, sale_val], Palette.TEAL)
			y = _option(tx, y, max_w, "[2] Buy +20 Kinetic Darts (-40 ¤)", Palette.FOAM)
			y = _option(tx, y, max_w, "[3] Buy Charge Cell (-45 ¤)", Palette.FOAM)
			var stock: Dictionary = diver.get("stock_item", {})
			var st_txt := "[4] Stock Sold Out" if stock.is_empty() else "[4] Buy %s (-%d ¤)" % [LootGenScript.display_name(stock), int(stock.get("value_qb", 200))]
			y = _option(tx, y, max_w, st_txt, Palette.AMBER if not stock.is_empty() else Color(Palette.FOAM, 0.45))
		"contractor":
			y = _say(tx, y, max_w, "\"Looking for a reliable hull. Contracts slot up to %d active.\"" % Game.MAX_CONTRACTS) + 8.0
			var c: Dictionary = diver.get("contract", {})
			if c.is_empty():
				y = _option(tx, y, max_w, "[1] Contract already accepted.", Color(Palette.FOAM, 0.5))
			else:
				y = _option(tx, y, max_w, "[1] Accept: %s (+%d ¤)" % [str(c.title), int(c.reward_qb)], Palette.AMBER)
				var c_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(tx + 34.0, y - 4.0), str(c.desc),
						max_w - 34.0, 12, Color(Palette.TEAL, 0.9), 16.0, 3, int(_scrolls.get("comms_body", 0)), Palette.TEAL)
				_scrolls["comms_body"] = int(c_res.scroll)
				_scroll_zones.append({"rect": Rect2(tx + 34.0, y - 16.0, max_w - 34.0, 48.0), "key": "comms_body", "total": int(c_res.total_lines), "visible": 3})
				y = float(c_res.bottom_y) + 6.0
			y = _option(tx, y, max_w, "[2] Claim Completed Drifter Contracts (%d/%d active)" % [Game.active_contracts.size(), Game.MAX_CONTRACTS], Palette.FOAM)
		"wanderer":
			y = _say(tx, y, max_w, "\"Quiet currents out here, diver. Listen before you plunge.\"") + 6.0
			var r_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(tx, y), _rumor_text,
					max_w, 13, Palette.TEAL, 18.0, 5, int(_scrolls.get("comms_body", 0)), Palette.TEAL)
			_scrolls["comms_body"] = int(r_res.scroll)
			_scroll_zones.append({"rect": Rect2(tx, y - 14.0, max_w, 90.0), "key": "comms_body", "total": int(r_res.total_lines), "visible": 5})
			y = float(r_res.bottom_y) + 10.0
			y = _option(tx, y, max_w, "[1] Ask for bearing update", Palette.AMBER)
		_:
			y = _say(tx, y, max_w, "\"Nothing to trade at this depth. Fair currents, diver.\"")

	# The flash sits under whichever is lower: the portrait or the options.
	if _flash != "":
		var fy := maxf(pbox.end.y + 22.0, y + 6.0)
		UiText.draw_wrapped(self, _font, Vector2(rect.position.x + 18.0, fy), _flash, w - 36.0, 14, Palette.AMBER, 18.0, 2)
	UiText.draw_fit(self, _font, Vector2(rect.position.x + 18.0, rect.end.y - 18.0),
			"[1-4] Select   [F / ESC / ENTER] Close Comms", w - 36.0, 13, Color(Palette.TEAL, 0.75))


## A line of NPC dialogue, wrapped & scrollable if long. Returns the next baseline.
func _say(x: float, y: float, max_w: float, text: String) -> float:
	var res := UiText.draw_wrapped_scrolled(self, _font, Vector2(x, y), text, max_w, 13, Palette.FOAM, 18.0, 3, int(_scrolls.get("comms_say", 0)), Palette.TEAL)
	_scrolls["comms_say"] = int(res.scroll)
	_scroll_zones.append({"rect": Rect2(x, y - 14.0, max_w, 54.0), "key": "comms_say", "total": int(res.total_lines), "visible": 3})
	return float(res.bottom_y)


## A numbered option, wrapped with a hanging indent. Returns the next baseline.
func _option(x: float, y: float, max_w: float, text: String, col: Color) -> float:
	var lines := UiText.wrap_lines(_font, text, max_w, 14)
	for i in lines.size():
		var lx := x if i == 0 else x + 34.0
		var l := lines[i] if i == 0 else UiText.clip(_font, lines[i], max_w - 34.0, 14)
		draw_string(_font, Vector2(lx, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		y += 19.0
	return y + 5.0
