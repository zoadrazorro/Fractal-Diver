extends Control
## Dock screen: expedition summary, multi-mineral sale breakdown, Data Crystals,
## weapon toggle ([3] Dart Tube / Pulse Laser), utility bay ([1]/[2]), and undock.
## Pauses the world while open.

signal undocked

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const FONT_SIZE := 18
const MINERAL_ORDER := ["primeite", "fibonite", "eulerium", "mandelbrite", "zetacite"]
const MINERAL_FALLBACK := {
	"primeite": {"name": "Primeite", "tier": 1, "price": 4},
	"fibonite": {"name": "Fibonite", "tier": 2, "price": 11},
	"eulerium": {"name": "Eulerium", "tier": 3, "price": 30},
	"mandelbrite": {"name": "Mandelbrite", "tier": 4, "price": 80},
	"zetacite": {"name": "Zetacite", "tier": 5, "price": 210},
}

var summary: Dictionary = {}
var _open_t := 0.0
var _flash := ""
var _fallback_weapon := "dart"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func open(s: Dictionary) -> void:
	summary = s
	_open_t = 0.0
	_flash = ""
	visible = true
	get_tree().paused = true


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_3:
			_toggle_weapon()


func _process(delta: float) -> void:
	if not visible:
		return
	_open_t += delta
	if Input.is_action_just_pressed("buy_1"):
		_buy("drill2")
	elif Input.is_action_just_pressed("buy_2"):
		_buy("drone")
	elif _open_t > 0.4 and (Input.is_action_just_pressed("undock") or Input.is_action_just_pressed("interact")):
		visible = false
		get_tree().paused = false
		Game.undock()
		undocked.emit()
	queue_redraw()


func _buy(id: String) -> void:
	if Game.upgrade == id:
		_flash = "Already installed."
	elif Game.buy_upgrade(id):
		_flash = "Installed %s." % Game.UPGRADES[id].name
	else:
		_flash = "Not enough Qbits (%d / %d qb)." % [Game.qbits, Game.UPGRADE_COST]


func _current_weapon() -> String:
	var w: Variant = Game.get("equipped_weapon")
	if w != null:
		return String(w)
	return _fallback_weapon


func _toggle_weapon() -> void:
	var nxt: String
	if Game.has_method("toggle_weapon"):
		nxt = String(Game.call("toggle_weapon"))
	else:
		var cur := _current_weapon()
		nxt = "pulse_laser" if cur == "dart" else "dart"
		if Game.get("equipped_weapon") != null:
			Game.set("equipped_weapon", nxt)
		else:
			_fallback_weapon = nxt
	var label := "Pulse Laser (Energy · Desperation Curve)" if nxt == "pulse_laser" else "Dart Tube (Kinetic Ammo)"
	_flash = "Primary mount switched -> %s." % label


func _mineral_meta(id: String) -> Dictionary:
	if ResourceLoader.exists("res://scripts/economy/mineral_db.gd"):
		var mdb: Variant = load("res://scripts/economy/mineral_db.gd")
		if mdb != null:
			var t := int(mdb.call("tier_for", id))
			return {
				"name": String(mdb.call("name_for", id)),
				"tier": t,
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
			parts.append("%s ×%d (%d qb)" % [meta.name, qty, qty * int(meta.price)])
		else:
			parts.append("%s ×0" % meta.name)
	if died:
		lines.append({"text": "CARGO LOST IN ABYSS  (0 qb recovered)", "color": Palette.AMBER})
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


func _line(font: Font, y: float, x: float, text: String, col: Color, size := FONT_SIZE) -> float:
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return y + size * 1.52


func _draw() -> void:
	if not visible:
		return
	var vs := get_viewport_rect().size
	var font := Palette.mono_font
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY, 0.9))
	var w := minf(1140.0, vs.x - 100.0)
	var x := (vs.x - w) * 0.5
	var y := 118.0
	draw_rect(Rect2(x - 30, y - 54, w + 60, 820), Color(Palette.TEAL, 0.5), false, 1.5)
	var died: bool = summary.get("outcome", "") == "died"
	var station_title := WorldLawsScript.station_name(Depth.current_tier)
	y = _line(font, y, x, "BENTHIC STATION %s  ·  TIER %s  ·  TIDE %02d" % [
		station_title, WorldLawsScript.roman(Depth.current_tier), Game.tide], Palette.TEAL, 25)
	y += 8
	var head := "EXPEDITION %02d  ·  %s" % [summary.get("expedition", 0),
			"HULL LOST — CARGO GONE, SALVAGED BACK TO %s" % station_title if died else "DOCKED"]
	y = _line(font, y, x, head, Palette.AMBER if died else Palette.FOAM, 20)
	var dur: float = summary.get("duration_s", 0.0)
	var by: Dictionary = summary.get("damage_by_source", {})
	var dmg_parts := []
	for k in by:
		dmg_parts.append("%s %d" % [k, int(by[k])])
	y = _line(font, y, x, "time %02d:%02d   ore %d -> %d qb   furthest %d m from station" % [
			int(dur) / 60, int(dur) % 60, summary.get("ore_mined", 0), summary.get("qbits_earned", 0),
			int(summary.get("max_dist_m", 0.0))], Palette.FOAM)
	for ml in _mineral_breakdown_lines(died):
		y = _line(font, y, x, ml.text, ml.color, 16)
	y = _line(font, y, x, "locks %d attempted · %d complete (%d perfect) · %d timed out · %d abandoned" % [
			summary.get("locks_attempted", 0), summary.get("locks_completed", 0), summary.get("perfect_locks", 0),
			summary.get("locks_timed_out", 0), summary.get("locks_abandoned", 0)], Palette.FOAM)
	y = _line(font, y, x, "damage %d (%s)   krill killed %d   darts fired %d   sonar pings %d" % [
			int(summary.get("damage_taken", 0.0)), ", ".join(dmg_parts) if dmg_parts.size() > 0 else "none",
			summary.get("krill_killed", 0), summary.get("darts_fired", 0), summary.get("sonar_pings", 0)], Palette.FOAM)
	y += 14
	y = _line(font, y, x, "QBITS %d qb      DARTS %d/%d      HULL REPAIRED" % [Game.qbits, Game.darts, Game.MAX_DARTS],
			Palette.TEAL, 20)
	var cl := _crystals_line()
	y = _line(font, y, x, cl.text, cl.color, 17)
	y += 14
	y = _line(font, y, x, "UTILITY BAY  ·  %d qb  ·  one module at a time" % Game.UPGRADE_COST, Palette.TEAL, 20)
	var specs := {
		"drill2": "+35% band, +45% lock speed (shorter exposure — unguarded vs krill)",
		"drone": "auto-intercepts krill while you mine (holds perimeter — base drill speed)",
	}
	var keys := ["drill2", "drone"]
	for i in keys.size():
		var id: String = keys[i]
		var u: Dictionary = Game.UPGRADES[id]
		var tag := "  (INSTALLED)" if Game.upgrade == id else ""
		var col := Palette.AMBER if Game.upgrade == id else (Palette.FOAM if Game.can_afford_upgrade() else Color(Palette.FOAM, 0.45))
		y = _line(font, y, x, "[%d] %-22s %s%s" % [i + 1, u.name, specs[id], tag], col)
	y += 10
	var cur_w := _current_weapon()
	var w_name := "Pulse Laser (Energy · Desperation Curve)" if cur_w == "pulse_laser" else "Dart Tube (Kinetic Ammo)"
	y = _line(font, y, x, "[3] BOW WEAPON MOUNT     %s" % w_name, Palette.AMBER if cur_w == "pulse_laser" else Palette.FOAM)
	if _flash != "":
		y = _line(font, y + 4, x, _flash, Palette.AMBER)
	y += 20
	_line(font, y, x, "[ENTER] / [F]  UNDOCK — the Tide will turn (reef detail, veins and krill re-roll)",
			Palette.TEAL)
	_line(font, y + 32, x, "Log saved: user://expeditions/exp_%03d.json" % summary.get("expedition", 0),
			Color(Palette.TEAL, 0.5), 14)
