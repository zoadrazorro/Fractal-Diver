extends Label
## Terminal-style HUD readout: depth, band, pressure, hull, tier.

var sub: Node


func _ready() -> void:
	add_theme_font_override("font", Palette.mono_font)
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_color", Palette.TEAL)
	position = Vector2(20, 16)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(Palette.NAVY, 0.78)
	panel.border_color = Color(Palette.TEAL, 0.35)
	panel.set_border_width_all(1)
	panel.set_content_margin_all(10)
	add_theme_stylebox_override("normal", panel)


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
	var ar := 0.0
	if sub:
		sh = float(sub.get("shield")) / float(sub.get("MAX_SHIELD"))
		ar = float(sub.get("armor")) / float(sub.get("MAX_ARMOR"))
	var dist := 0.0
	if sub:
		dist = (sub as Node2D).position.distance_to(Game.STATION_POS) / AbyssField.PX_PER_M
	var up: String = Game.UPGRADES[Game.upgrade].name if Game.upgrade != "" else "none"
	text = "EXPEDITION %02d   TIDE %02d   PRIMUS %4.0f m\nPOS %+06.0f %+06.0f m   R %04.0f/%04.0f   CHIRALITY %s\nSHIELD %s  ARMOR %s  HULL %s\nCARGO %3d ore   QBITS %4d   DARTS %02d   UTILITY %s\n%s" % [
		Game.expedition_index, Game.tide, dist,
		pos.x, -pos.y, pos.length(), AbyssField.MAP_RADIUS_M, chir,
		_bar(sh, 8, "≈", "·"), _bar(ar, 8, "#", "·"), _bar(hull, 8, "=", "-"),
		Game.cargo_ore, Game.qbits, Game.darts, up,
		"WASD move · MOUSE aim · LMB fire · SPACE sonar · F lock/dock · SHIFT boost",
	]
	add_theme_color_override("font_color", Palette.TEAL if hull > 0.35 else Palette.AMBER)
