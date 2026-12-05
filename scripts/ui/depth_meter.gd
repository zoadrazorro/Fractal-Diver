extends Label
## Terminal-style HUD readout: depth, band, pressure, hull, tier, cargo tension.

const CARGO_RISK_THRESHOLD := 25

var sub: Node
var _panel: StyleBoxFlat
var _alert: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font", Palette.mono_font)
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_color", Palette.TEAL)
	position = Vector2(20, 16)
	_panel = StyleBoxFlat.new()
	_panel.bg_color = Color(Palette.NAVY, 0.78)
	_panel.border_color = Color(Palette.TEAL, 0.35)
	_panel.set_border_width_all(1)
	_panel.set_content_margin_all(10)
	add_theme_stylebox_override("normal", _panel)

	_alert = Label.new()
	_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert.add_theme_font_override("font", Palette.mono_font)
	_alert.add_theme_font_size_override("font_size", 15)
	_alert.add_theme_color_override("font_color", Palette.AMBER)
	var ap := StyleBoxFlat.new()
	ap.bg_color = Color(Palette.NAVY, 0.86)
	ap.border_color = Color(Palette.AMBER, 0.7)
	ap.set_border_width_all(1)
	ap.set_content_margin_all(6)
	_alert.add_theme_stylebox_override("normal", ap)
	_alert.visible = false
	add_child(_alert)


func _bar(v: float, n: int, on := "#", off := ".") -> String:
	var k := clampi(int(round(v * n)), 0, n)
	return "[" + on.repeat(k) + off.repeat(n - k) + "]"


func _process(_delta: float) -> void:
	var hull := 1.0
	if sub:
		hull = float(sub.get("hull_integrity"))
	var pos := Vector2.ZERO
	var chir := "L"
	if sub:
		pos = (sub as Node2D).position / AbyssField.PX_PER_M
		chir = "L" if float(sub.get("chirality")) > 0.0 else "R (mirrored)"
	var sh := 0.0
	var sh_raw := 1.0
	var ar := 0.0
	if sub:
		sh_raw = float(sub.get("shield"))
		sh = sh_raw / float(sub.get("MAX_SHIELD"))
		ar = float(sub.get("armor")) / float(sub.get("MAX_ARMOR"))
	var dist := 0.0
	if sub:
		dist = (sub as Node2D).position.distance_to(Game.station_pos) / AbyssField.PX_PER_M
	var up: String = Game.UPGRADES[Game.upgrade].name if Game.upgrade != "" else "none"
	var shield_exposed := sub != null and sh_raw <= 0.0
	var sh_str := "[EXPOSED!]" if shield_exposed else _bar(sh, 8, "≈", "·")
	text = "EXPEDITION %02d   TIDE %02d   PRIMUS %4.0f m\nPOS %+06.0f %+06.0f m   R %04.0f/%04.0f   CHIRALITY %s\nSHIELD %s  ARMOR %s  HULL %s\nCARGO %3d ore   QBITS %4d   DARTS %02d   UTILITY %s\n%s" % [
		Game.expedition_index, Game.tide, dist,
		pos.x, -pos.y, pos.length(), AbyssField.MAP_RADIUS_M, chir,
		sh_str, _bar(ar, 8, "#", "·"), _bar(hull, 8, "=", "-"),
		Game.cargo_ore, Game.qbits, Game.darts, up,
		"WASD move · MOUSE aim · LMB fire · SPACE sonar · F lock/dock · SHIFT boost",
	]
	var danger := hull <= 0.35 or shield_exposed
	add_theme_color_override("font_color", Palette.AMBER if danger else Palette.TEAL)
	if _panel:
		_panel.border_color = Color(Palette.AMBER, 0.75) if (danger or Game.cargo_ore >= CARGO_RISK_THRESHOLD) else Color(Palette.TEAL, 0.35)

	if _alert:
		var alerts := PackedStringArray()
		if shield_exposed:
			alerts.append("! ARMOR EXPOSED")
		if Game.cargo_ore >= CARGO_RISK_THRESHOLD:
			alerts.append("CARGO %d ore — RETURN TO PRIMUS (%d m)" % [Game.cargo_ore, int(round(dist))])
		if alerts.is_empty():
			_alert.visible = false
		else:
			_alert.text = "   ·   ".join(alerts)
			_alert.position = Vector2(0.0, size.y + 6.0)
			_alert.visible = true
