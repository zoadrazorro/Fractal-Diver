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
var _option_rects: Array[Dictionary] = []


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
	elif str(d.get("role", "")) == "surveyor":
		_rumor_text = _build_surveyor_brief(d, false)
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
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp := (event as InputEventMouseButton).position
		for opt in _option_rects:
			if (opt.rect as Rect2).has_point(mp):
				_do_action(int(opt.idx))
				accept_event()
				return


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_pressed() and not event.is_echo():
		var choice := InputSetup.choice_index(event)
		if event.is_action_pressed("menu_back") or event.is_action_pressed("menu_confirm") \
				or (_open_t > 0.25 and event.is_action_pressed("interact")):
			close()
		elif choice >= 0 and choice < 6:
			_do_action(choice + 1)
		get_viewport().set_input_as_handled()


func _do_action(idx: int) -> void:
	var role := str(diver.get("role", "wanderer"))
	match role:
		"peddler":
			if idx == 5 and _is_outlaw():
				_piracy_demand_toll()
			elif idx == 6 and _is_outlaw():
				_piracy_siphon_cargo()
			else:
				_peddler_action(idx)
		"contractor":
			if idx == 3 and _is_outlaw():
				_piracy_demand_toll()
			elif idx == 4 and _is_outlaw():
				_piracy_siphon_cargo()
			else:
				_contractor_action(idx)
		"wanderer":
			if idx == 1:
				_rumor_text = _build_wanderer_rumor(diver)
				_flash = "Scout note logged."
			elif idx == 2 and _is_outlaw():
				_piracy_demand_toll()
			elif idx == 3 and _is_outlaw():
				_piracy_siphon_cargo()
		"surveyor":
			if idx == 3 and _is_outlaw():
				_piracy_demand_toll()
			elif idx == 4 and _is_outlaw():
				_piracy_siphon_cargo()
			else:
				_surveyor_action(idx)
		"salvager":
			if idx == 4 and _is_outlaw():
				_piracy_demand_toll()
			elif idx == 5 and _is_outlaw():
				_piracy_siphon_cargo()
			else:
				_salvager_action(idx)
		"corsair", "pirate_captain":
			_corsair_action(idx)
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


func _is_outlaw() -> bool:
	return Game.alignment_rank() == "Outlaw"


func _npc_diver_mgr() -> Node:
	if sub != null and is_instance_valid(sub) and sub.get_parent() != null:
		var mgr: Variant = sub.get_parent().get("npc_divers")
		if mgr != null and is_instance_valid(mgr as Object):
			return mgr as Node
	return null


func _deposits_node() -> Node:
	if sub != null and is_instance_valid(sub) and sub.get_parent() != null:
		var dep: Variant = sub.get_parent().get("deposits")
		if dep != null and is_instance_valid(dep as Object):
			return dep as Node
	return null


func _build_surveyor_brief(d: Dictionary, paid_chart: bool) -> String:
	var sd: Dictionary = d.get("survey_data", {}) as Dictionary
	var chunk: Array = sd.get("chunk", [maxi(1, Depth.current_tier), int(Game.current_sublevel)])
	var lore := str(sd.get("lore_hint", "Cryptic signature detected at rim sector."))
	var extra := ""
	if trench_markers != null and trench_markers.has_method("nearest_any_trench") and sub != null:
		var tr: Dictionary = trench_markers.call("nearest_any_trench", sub.position)
		if not tr.is_empty():
			extra = " Nearest Trench: %d m %s." % [int(round(float(tr.get("dist_m", 0.0)))), _compass((tr.pos as Vector2) - sub.position)]
	if paid_chart:
		return "ATLAS CHART [%s-%s] REVEALED: %s%s" % [str(chunk[0]), str(chunk[1]), lore, extra]
	return "Survey Log [%s-%s]: \"%s\"%s" % [str(chunk[0]), str(chunk[1]), lore, extra]


func _surveyor_action(idx: int) -> void:
	var tier := maxi(1, Depth.current_tier)
	var chart_cost := 55 * tier
	if idx == 1:
		if bool(diver.get("survey_bought", false)):
			_flash = "Atlas chart already logged for this sector."
			return
		if not Game.spend_wallet_qbits(chart_cost):
			_flash = "Need %d Wallet Qbits for Atlas Survey Chart." % chart_cost
			return
		diver["survey_bought"] = true
		var revealed := 0
		var dep_node := _deposits_node()
		if dep_node != null and dep_node.has_method("reveal"):
			var deps: Variant = dep_node.get("deposits")
			if deps is Array:
				for dep in deps:
					if dep is Dictionary and not bool((dep as Dictionary).get("mined", false)) and not bool((dep as Dictionary).get("known", false)):
						dep_node.call("reveal", dep)
						revealed += 1
						if revealed >= 3:
							break
		Game.adjust_standing(2, -3)
		_rumor_text = _build_surveyor_brief(diver, true)
		var sd: Dictionary = diver.get("survey_data", {}) as Dictionary
		var chunk: Array = sd.get("chunk", [tier, int(Game.current_sublevel)])
		_flash = "Atlas chunk [%s-%s] revealed (%d vein(s) marked, -%d ¤)." % [str(chunk[0]), str(chunk[1]), revealed, chart_cost]
	elif idx == 2:
		if not bool(diver.get("rumor_given", false)):
			diver["rumor_given"] = true
			Game.adjust_standing(2, -2)
		_rumor_text = _build_surveyor_brief(diver, false)
		_flash = "Survey lore hint logged."


func _salvager_unidentified_count() -> int:
	var n := 0
	for it in Game.stored_modules:
		if not bool(it.get("identified", true)):
			n += 1
	return n


func _salvager_bulk_sell_preview() -> Dictionary:
	var count := 0
	var total := 0
	for it in Game.stored_modules:
		if bool(it.get("identified", true)) and str(it.get("rarity", "standard")) in ["standard", "uncommon"]:
			count += 1
			total += maxi(15, roundi(float(it.get("value_qb", 100)) * 0.35))
	return {"count": count, "total": total}


func _salvager_action(idx: int) -> void:
	var fee := int(diver.get("identify_fee", 25 * maxi(1, Depth.current_tier)))
	if idx == 1:
		var unid := _salvager_unidentified_count()
		if unid <= 0:
			_flash = "No unidentified ??? modules in storage."
			return
		var done := 0
		for it in Game.stored_modules:
			if not bool(it.get("identified", true)):
				if not Game.spend_wallet_qbits(fee):
					break
				LootGenScript.identify_item(it)
				done += 1
		if done > 0:
			Game.inventory_changed.emit()
			_flash = "Identified %d module(s) for -%d ¤ Wallet Qbits." % [done, done * fee]
		else:
			_flash = "Need %d Wallet Qbits per unidentified item." % fee
	elif idx == 2:
		var count := 0
		var earned := 0
		for i in range(Game.stored_modules.size() - 1, -1, -1):
			var it := Game.stored_modules[i]
			if bool(it.get("identified", true)) and str(it.get("rarity", "standard")) in ["standard", "uncommon"]:
				earned += maxi(15, roundi(float(it.get("value_qb", 100)) * 0.35))
				Game.stored_modules.remove_at(i)
				count += 1
		if count > 0:
			Game.add_wallet_qbits(earned)
			Game.inventory_changed.emit()
			_flash = "Bulk sold %d salvage module(s) for +%d ¤ Wallet Qbits." % [count, earned]
		else:
			_flash = "No identified Standard/Uncommon salvage modules to bulk sell."
	elif idx == 3:
		var sale := Game._compute_cargo_sale() if Game.has_method("_compute_cargo_sale") else {"earned": Game.total_cargo_value(), "units": Game.cargo_ore}
		var earned := int(sale.get("earned", 0))
		if earned <= 0:
			_flash = "Cargo bay empty."
		else:
			Game._clear_cargo()
			Game.add_wallet_qbits(earned)
			Game.cargo_changed.emit(Game.cargo_ore)
			_flash = "Sold cargo ore for +%d ¤ Wallet Qbits." % earned


func _corsair_toll() -> int:
	var tier := maxi(1, Depth.current_tier)
	return maxi(40, roundi(float(Game.total_cargo_value()) * 0.20) + 40 * tier)


func _corsair_action(idx: int) -> void:
	var mgr := _npc_diver_mgr()
	var tier := maxi(1, Depth.current_tier)
	if idx == 1:
		var res: Dictionary
		if mgr != null and mgr.has_method("resolve_parley"):
			res = mgr.call("resolve_parley", diver, "pay_toll")
		else:
			var toll := _corsair_toll()
			if not Game.spend_wallet_qbits(toll):
				res = {"ok": false, "reason": "Need %d Wallet Qbits for Corsair toll." % toll}
			else:
				diver["hostile"] = false
				diver["parley_paid"] = true
				diver["siphoning"] = false
				Game.adjust_faction_standing("corsairs", 5)
				res = {"ok": true, "message": "Paid Corsair toll (-%d qb). Safe passage granted." % toll}
		_flash = str(res.get("message", res.get("reason", "Parley resolved.")))
	elif idx == 2:
		if mgr != null and mgr.has_method("resolve_parley"):
			var res: Dictionary = mgr.call("resolve_parley", diver, "refuse")
			_flash = str(res.get("message", "Refused toll! Corsairs opening fire."))
		else:
			diver["hostile"] = true
			_flash = "Refused toll! Corsairs opening fire."
		close()
	elif idx == 3:
		var stock: Dictionary = diver.get("stock_item", {}) as Dictionary
		if not stock.is_empty():
			var res: Dictionary
			if mgr != null and mgr.has_method("resolve_parley"):
				res = mgr.call("resolve_parley", diver, "buy_stolen")
			else:
				var price := int(stock.get("value_qb", 180))
				if not Game.spend_wallet_qbits(price):
					res = {"ok": false, "reason": "Need %d Wallet Qbits." % price}
				else:
					Game.grant_module_item(stock)
					diver["stock_item"] = {}
					Game.adjust_alignment(4)
					Game.adjust_faction_standing("corsairs", 6)
					res = {"ok": true, "message": "Bought stolen %s." % LootGenScript.display_name(stock)}
			_flash = str(res.get("message", res.get("reason", "")))
		elif Game.wanted_bounty > 0:
			var bres := Game.pay_bounty(true)
			_flash = "Pirate fence cleared Wanted Bounty (-%d ¤)." % int(bres.get("paid", 0)) if bool(bres.get("ok", false)) else str(bres.get("reason", ""))
		else:
			_piracy_siphon_cargo()
	elif idx == 4:
		if bool(diver.get("recruited", false)):
			_flash = "Corsair is already flying as your wingman."
			return
		if not _is_outlaw():
			_flash = "Requires Outlaw Alignment Rank (+61 or higher) to recruit Corsair wingman."
			return
		var free_rep := int(Game.faction_standing.get("corsairs", 0)) >= 20
		var recruit_cost := 0 if free_rep else 120 * tier
		if recruit_cost > 0 and not Game.spend_wallet_qbits(recruit_cost):
			_flash = "Need %d Wallet Qbits to hire Corsair wingman." % recruit_cost
			return
		diver["recruited"] = true
		diver["wingman"] = true
		diver["hostile"] = false
		diver["parley_paid"] = true
		diver["siphoning"] = false
		diver["display_name"] = "[WINGMAN] %s" % str(diver.get("display_name", "Corsair"))
		Game.adjust_faction_standing("corsairs", 8)
		_flash = "Recruited Corsair wingman%s!" % (" (Corsair Pact)" if free_rep else " (-%d ¤)" % recruit_cost)


func _piracy_demand_toll() -> void:
	var mgr := _npc_diver_mgr()
	var res: Dictionary
	if mgr != null and mgr.has_method("player_demand_toll"):
		res = mgr.call("player_demand_toll", diver)
	else:
		var tier := maxi(1, Depth.current_tier)
		var qb := maxi(25, int(diver.get("wallet_qb", 40)))
		diver["wallet_qb"] = 0
		diver["hostile"] = true
		Game.add_wallet_qbits(qb)
		Game.adjust_faction_standing("drifters", -12)
		var rank := Game.adjust_alignment(10)
		var bounty := Game.add_wanted_bounty(int(round(120.0 * WorldLawsScript.price_mult(tier))))
		res = {"ok": true, "toll_taken": qb, "alignment_rank": rank, "wanted_bounty": bounty}
	if bool(res.get("ok", false)):
		_flash = "Demanded Outlaw toll: +%d ¤ Wallet! (Rank %s · Bounty %d qb)" % [
			int(res.get("toll_taken", 0)), str(res.get("alignment_rank", "Outlaw")), int(res.get("wanted_bounty", Game.wanted_bounty))
		]
	else:
		_flash = str(res.get("reason", "Unable to demand toll."))


func _piracy_siphon_cargo() -> void:
	var mgr := _npc_diver_mgr()
	var res: Dictionary
	if mgr != null and mgr.has_method("player_siphon_cargo"):
		res = mgr.call("player_siphon_cargo", diver, 1.0)
	else:
		var tier := maxi(1, Depth.current_tier)
		var avail := int(diver.get("cargo_ore", 0))
		var taken := mini(avail, maxi(1, roundi(float(avail) * 0.05))) if avail > 0 else 0
		if taken > 0:
			diver["cargo_ore"] = avail - taken
			Game.add_ore(taken)
		var qb_taken := mini(int(diver.get("wallet_qb", 0)), maxi(5, roundi(float(diver.get("wallet_qb", 0)) * 0.05)))
		if qb_taken > 0:
			diver["wallet_qb"] = int(diver.get("wallet_qb", 0)) - qb_taken
			Game.add_wallet_qbits(qb_taken)
		diver["hostile"] = true
		Game.adjust_faction_standing("drifters", -15)
		var rank := Game.adjust_alignment(12)
		var bounty := Game.add_wanted_bounty(int(round(180.0 * WorldLawsScript.price_mult(tier))))
		res = {"ok": true, "ore_siphoned": taken, "qbits_siphoned": qb_taken, "alignment_rank": rank, "wanted_bounty": bounty}
	if bool(res.get("ok", false)):
		_flash = "Siphoned %d ore & +%d ¤! (Rank %s · Bounty %d qb)" % [
			int(res.get("ore_siphoned", 0)), int(res.get("qbits_siphoned", 0)),
			str(res.get("alignment_rank", "Outlaw")), int(res.get("wanted_bounty", Game.wanted_bounty))
		]
	else:
		_flash = str(res.get("reason", "Unable to siphon cargo."))


func _draw() -> void:
	if not active:
		return
	_scroll_zones.clear()
	_option_rects.clear()
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY_DEEP, 0.72), true)

	var w := 720.0
	var h := 410.0   # room for wrapped options, Outlaw piracy rows, and two-line flash
	var rect := Rect2((vs.x - w) * 0.5, (vs.y - h) * 0.5, w, h)
	draw_rect(rect, Color(Palette.NAVY, 0.96), true)
	UiText.draw_window_bg(self, rect)
	draw_rect(rect, Palette.TEAL, false, 1.5)

	var role := str(diver.get("role", "peddler"))
	var disp_role := str(diver.get("display_name", role.to_upper()))
	UiText.draw_fit(self, _font, Vector2(rect.position.x + 18.0, rect.position.y + 28.0),
			"COMMS // %s  ·  WALLET %d ¤   RANK %s (%+d)" % [
				disp_role.to_upper(), Game.wallet_qbits, Game.alignment_rank().to_upper(), Game.alignment
			], w - 36.0, 15, Palette.AMBER)

	var pbox := Rect2(Vector2(rect.position.x + 18.0, rect.position.y + 44.0), AsciiPortraitScript.FRAME_SIZE)
	var portrait_role := "corsair" if role == "pirate_captain" else role
	AsciiPortraitScript.draw_portrait(self, pbox, portrait_role, _anim_t, _blink_t, _open_t < 1.2)

	# Right column: everything wraps to its width (dialogue, options, contract text).
	var tx := pbox.end.x + 20.0
	var max_w := rect.end.x - tx - 18.0
	var y := rect.position.y + 62.0
	var outlaw := _is_outlaw()
	match role:
		"peddler":
			y = _say(tx, y, max_w, "\"Got fuel cells and clean alloys — trade in Wallet Qbits at sea.\"") + 8.0
			var sale_val := Game.total_cargo_value()
			y = _option(tx, y, max_w, "[1] Sell all cargo (%d ore -> +%d ¤ wallet)" % [Game.cargo_ore, sale_val], Palette.TEAL, 1)
			y = _option(tx, y, max_w, "[2] Buy +20 Kinetic Darts (-40 ¤)", Palette.FOAM, 2)
			y = _option(tx, y, max_w, "[3] Buy Charge Cell (-45 ¤)", Palette.FOAM, 3)
			var stock: Dictionary = diver.get("stock_item", {})
			var st_txt := "[4] Stock Sold Out" if stock.is_empty() else "[4] Buy %s (-%d ¤)" % [LootGenScript.display_name(stock), int(stock.get("value_qb", 200))]
			y = _option(tx, y, max_w, st_txt, Palette.AMBER if not stock.is_empty() else Color(Palette.FOAM, 0.45), 4)
			if outlaw:
				y = _option(tx, y, max_w, "[5] [OUTLAW] Demand Toll (Seize Wallet)", Palette.AMBER, 5)
				y = _option(tx, y, max_w, "[6] [OUTLAW] Siphon Cargo (5%/s)", Palette.AMBER, 6)
		"contractor":
			y = _say(tx, y, max_w, "\"Looking for a reliable hull. Contracts slot up to %d active.\"" % Game.MAX_CONTRACTS) + 8.0
			var c: Dictionary = diver.get("contract", {})
			if c.is_empty():
				y = _option(tx, y, max_w, "[1] Contract already accepted.", Color(Palette.FOAM, 0.5), 1)
			else:
				y = _option(tx, y, max_w, "[1] Accept: %s (+%d ¤)" % [str(c.title), int(c.reward_qb)], Palette.AMBER, 1)
				var c_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(tx + 34.0, y - 4.0), str(c.desc),
						max_w - 34.0, 12, Color(Palette.TEAL, 0.9), 16.0, 3, int(_scrolls.get("comms_body", 0)), Palette.TEAL)
				_scrolls["comms_body"] = int(c_res.scroll)
				_scroll_zones.append({"rect": Rect2(tx + 34.0, y - 16.0, max_w - 34.0, 48.0), "key": "comms_body", "total": int(c_res.total_lines), "visible": 3})
				y = float(c_res.bottom_y) + 6.0
			y = _option(tx, y, max_w, "[2] Claim Completed Drifter Contracts (%d/%d active)" % [Game.active_contracts.size(), Game.MAX_CONTRACTS], Palette.FOAM, 2)
			if outlaw:
				y = _option(tx, y, max_w, "[3] [OUTLAW] Demand Toll (Seize Wallet)", Palette.AMBER, 3)
				y = _option(tx, y, max_w, "[4] [OUTLAW] Siphon Cargo (5%/s)", Palette.AMBER, 4)
		"wanderer":
			y = _say(tx, y, max_w, "\"Quiet currents out here, diver. Listen before you plunge.\"") + 6.0
			var r_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(tx, y), _rumor_text,
					max_w, 13, Palette.TEAL, 18.0, 5, int(_scrolls.get("comms_body", 0)), Palette.TEAL)
			_scrolls["comms_body"] = int(r_res.scroll)
			_scroll_zones.append({"rect": Rect2(tx, y - 14.0, max_w, 90.0), "key": "comms_body", "total": int(r_res.total_lines), "visible": 5})
			y = float(r_res.bottom_y) + 10.0
			y = _option(tx, y, max_w, "[1] Ask for bearing update", Palette.AMBER, 1)
			if outlaw:
				y = _option(tx, y, max_w, "[2] [OUTLAW] Demand Toll (Seize Wallet)", Palette.AMBER, 2)
				y = _option(tx, y, max_w, "[3] [OUTLAW] Siphon Cargo (5%/s)", Palette.AMBER, 3)
		"surveyor":
			y = _say(tx, y, max_w, "\"Charting rim strata and deep anomalies. Fresh Atlas telemetry for sale.\"") + 6.0
			var s_res := UiText.draw_wrapped_scrolled(self, _font, Vector2(tx, y), _rumor_text,
					max_w, 12, Palette.TEAL, 17.0, 4, int(_scrolls.get("comms_body", 0)), Palette.TEAL)
			_scrolls["comms_body"] = int(s_res.scroll)
			_scroll_zones.append({"rect": Rect2(tx, y - 14.0, max_w, 68.0), "key": "comms_body", "total": int(s_res.total_lines), "visible": 4})
			y = float(s_res.bottom_y) + 8.0
			var chart_cost := 55 * maxi(1, Depth.current_tier)
			var bought := bool(diver.get("survey_bought", false))
			y = _option(tx, y, max_w, "[1] Atlas Chart Already Logged" if bought else "[1] Buy Atlas Survey & Reveal Veins (-%d ¤)" % chart_cost,
					Color(Palette.FOAM, 0.45) if bought else Palette.AMBER, 1)
			y = _option(tx, y, max_w, "[2] Request Lore & Trench Hint (Free)", Palette.FOAM, 2)
			if outlaw:
				y = _option(tx, y, max_w, "[3] [OUTLAW] Demand Toll (Seize Wallet)", Palette.AMBER, 3)
				y = _option(tx, y, max_w, "[4] [OUTLAW] Siphon Cargo (5%/s)", Palette.AMBER, 4)
		"salvager":
			y = _say(tx, y, max_w, "\"I decode ??? salvage in the field and buy bulk scrap at 35% value.\"") + 8.0
			var fee := int(diver.get("identify_fee", 25 * maxi(1, Depth.current_tier)))
			var unid := _salvager_unidentified_count()
			var bulk := _salvager_bulk_sell_preview()
			y = _option(tx, y, max_w, "[1] Bulk Identify ??? Modules (%d items · %d ¤/ea)" % [unid, fee], Palette.AMBER if unid > 0 else Color(Palette.FOAM, 0.5), 1)
			y = _option(tx, y, max_w, "[2] Bulk Sell Std/Unc Salvage (%d items -> +%d ¤)" % [int(bulk.count), int(bulk.total)], Palette.TEAL if int(bulk.count) > 0 else Color(Palette.FOAM, 0.5), 2)
			y = _option(tx, y, max_w, "[3] Sell Raw Cargo Ore (%d ore -> +%d ¤)" % [Game.cargo_ore, Game.total_cargo_value()], Palette.FOAM, 3)
			if outlaw:
				y = _option(tx, y, max_w, "[4] [OUTLAW] Demand Toll (Seize Wallet)", Palette.AMBER, 4)
				y = _option(tx, y, max_w, "[5] [OUTLAW] Siphon Cargo (5%/s)", Palette.AMBER, 5)
		"corsair", "pirate_captain":
			var c_line := "\"Stand and deliver, diver — or talk business with the Brine Corsairs.\""
			if bool(diver.get("recruited", false)):
				c_line = "\"Engines hot and guns aligned, Boss. Ready on your wing.\""
			y = _say(tx, y, max_w, c_line) + 8.0
			var toll := _corsair_toll()
			y = _option(tx, y, max_w, "[1] Pay Toll (-%d ¤ Wallet -> Safe Passage)" % toll, Palette.FOAM, 1)
			y = _option(tx, y, max_w, "[2] Refuse & Fight", Palette.AMBER, 2)
			var c_stock: Dictionary = diver.get("stock_item", {}) as Dictionary
			var opt3 := "[3] Siphon Corsair Cargo (Outlaw)"
			if not c_stock.is_empty():
				opt3 = "[3] Black Market Trade: %s (-%d ¤)" % [LootGenScript.display_name(c_stock), int(c_stock.get("value_qb", 180))]
			elif Game.wanted_bounty > 0:
				opt3 = "[3] Pirate Fence: Clear Bounty (-%d ¤)" % Game.wanted_bounty
			y = _option(tx, y, max_w, opt3, Palette.TEAL, 3)
			var tier := maxi(1, Depth.current_tier)
			var free_rep := int(Game.faction_standing.get("corsairs", 0)) >= 20
			var opt4 := "[4] Wingman Active" if bool(diver.get("recruited", false)) else (
				"[4] Recruit Wingman (%s)" % ("Free · Pact" if free_rep else "-%d ¤" % (120 * tier)) if outlaw else "[4] Recruit Wingman [Requires Outlaw Rank]"
			)
			y = _option(tx, y, max_w, opt4, Palette.AMBER if (outlaw and not bool(diver.get("recruited", false))) else Color(Palette.FOAM, 0.45), 4)
		_:
			y = _say(tx, y, max_w, "\"Nothing to trade at this depth. Fair currents, diver.\"")

	# The flash sits under whichever is lower: the portrait or the options.
	if _flash != "":
		var fy := maxf(pbox.end.y + 22.0, y + 6.0)
		UiText.draw_wrapped(self, _font, Vector2(rect.position.x + 18.0, fy), _flash, w - 36.0, 14, Palette.AMBER, 18.0, 2)
	UiText.draw_fit(self, _font, Vector2(rect.position.x + 18.0, rect.end.y - 18.0),
			"[1-6 / Click] Select   [F / ESC / ENTER] Close Comms", w - 36.0, 13, Color(Palette.TEAL, 0.75))


## A line of NPC dialogue, wrapped & scrollable if long. Returns the next baseline.
func _say(x: float, y: float, max_w: float, text: String) -> float:
	var res := UiText.draw_wrapped_scrolled(self, _font, Vector2(x, y), text, max_w, 13, Palette.FOAM, 18.0, 3, int(_scrolls.get("comms_say", 0)), Palette.TEAL)
	_scrolls["comms_say"] = int(res.scroll)
	_scroll_zones.append({"rect": Rect2(x, y - 14.0, max_w, 54.0), "key": "comms_say", "total": int(res.total_lines), "visible": 3})
	return float(res.bottom_y)


## A numbered option, wrapped with a hanging indent & registered for mouse clicks. Returns the next baseline.
func _option(x: float, y: float, max_w: float, text: String, col: Color, idx: int = 0) -> float:
	var start_y := y - 14.0
	var lines := UiText.wrap_lines(_font, text, max_w, 14)
	for i in lines.size():
		var lx := x if i == 0 else x + 34.0
		var l := lines[i] if i == 0 else UiText.clip(_font, lines[i], max_w - 34.0, 14)
		draw_string(_font, Vector2(lx, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		y += 19.0
	if idx > 0:
		_option_rects.append({"rect": Rect2(x, start_y, max_w, maxf(20.0, y - start_y)), "idx": idx})
	return y + 5.0
