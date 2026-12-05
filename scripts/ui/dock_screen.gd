extends Control
## Dock screen: expedition summary, sell + repair + restock, the single upgrade
## choice, and undock (the Tide turns). Pauses the world while open.

signal undocked

const FONT_SIZE := 18

var summary: Dictionary = {}
var _open_t := 0.0
var _flash := ""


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


func _line(font: Font, y: float, x: float, text: String, col: Color, size := FONT_SIZE) -> float:
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return y + size * 1.55


func _draw() -> void:
	if not visible:
		return
	var vs := get_viewport_rect().size
	var font := Palette.mono_font
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY, 0.9))
	var w := 1100.0
	var x := (vs.x - w) * 0.5
	var y := 150.0
	draw_rect(Rect2(x - 30, y - 60, w + 60, 760), Color(Palette.TEAL, 0.5), false, 1.5)
	var died: bool = summary.get("outcome", "") == "died"
	y = _line(font, y, x, "BENTHIC STATION PRIMUS  ·  TIDE %02d" % Game.tide, Palette.TEAL, 26)
	y += 10
	var head := "EXPEDITION %02d  ·  %s" % [summary.get("expedition", 0),
			"HULL LOST — CARGO GONE, SALVAGED BACK TO PRIMUS" if died else "DOCKED"]
	y = _line(font, y, x, head, Palette.AMBER if died else Palette.FOAM, 20)
	var dur: float = summary.get("duration_s", 0.0)
	var by: Dictionary = summary.get("damage_by_source", {})
	var dmg_parts := []
	for k in by:
		dmg_parts.append("%s %d" % [k, int(by[k])])
	y = _line(font, y, x, "time %02d:%02d   ore %d → %d qb   furthest %d m from Primus" % [
			int(dur) / 60, int(dur) % 60, summary.get("ore_mined", 0), summary.get("qbits_earned", 0),
			int(summary.get("max_dist_m", 0.0))], Palette.FOAM)
	y = _line(font, y, x, "locks %d attempted · %d complete (%d perfect) · %d timed out · %d abandoned" % [
			summary.get("locks_attempted", 0), summary.get("locks_completed", 0), summary.get("perfect_locks", 0),
			summary.get("locks_timed_out", 0), summary.get("locks_abandoned", 0)], Palette.FOAM)
	y = _line(font, y, x, "damage %d (%s)   krill killed %d   darts fired %d   sonar pings %d" % [
			int(summary.get("damage_taken", 0.0)), ", ".join(dmg_parts) if dmg_parts.size() > 0 else "none",
			summary.get("krill_killed", 0), summary.get("darts_fired", 0), summary.get("sonar_pings", 0)], Palette.FOAM)
	y += 18
	y = _line(font, y, x, "QBITS %d qb      DARTS %d/%d      HULL REPAIRED" % [Game.qbits, Game.darts, Game.MAX_DARTS],
			Palette.TEAL, 20)
	y += 18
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
	if _flash != "":
		y = _line(font, y + 4, x, _flash, Palette.AMBER)
	y += 24
	_line(font, y, x, "[ENTER] / [F]  UNDOCK — the Tide will turn (reef detail, veins and krill re-roll)",
			Palette.TEAL)
	_line(font, y + 34, x, "Log saved: user://expeditions/exp_%03d.json" % summary.get("expedition", 0),
			Color(Palette.TEAL, 0.5), 14)
