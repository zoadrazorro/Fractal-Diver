extends Control
## Local sonar radar (±450 m around the sub): Primus, known deposits, the
## LAST expedition's route ghost and death markers, this route, the rim and
## the direction of the Eye.

const RADIUS := 110.0
const RANGE_M := 450.0
const FONT_SIZE := 15

var sub: Node2D
var deposits: Node2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func _glyph(font: Font, at: Vector2, ch: String, col: Color, size := FONT_SIZE) -> void:
	var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, at + Vector2(-w * 0.5, size * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _to_map(c: Vector2, world: Vector2) -> Vector2:
	var rel := (world - sub.position) / AbyssField.PX_PER_M / RANGE_M
	return c + rel * RADIUS


func _inside(c: Vector2, p: Vector2) -> bool:
	return p.distance_to(c) <= RADIUS


func _polyline_clipped(c: Vector2, pts: PackedVector2Array, col: Color) -> void:
	var seg := PackedVector2Array()
	for wp in pts:
		var mp := _to_map(c, wp)
		if _inside(c, mp):
			seg.append(mp)
		else:
			if seg.size() >= 2:
				draw_polyline(seg, col, 1.2, true)
			seg = PackedVector2Array()
	if seg.size() >= 2:
		draw_polyline(seg, col, 1.2, true)


func _draw() -> void:
	if not sub:
		return
	var font := Palette.mono_font
	var c := Vector2(get_viewport_rect().size.x - RADIUS - 36.0, RADIUS + 40.0)
	draw_circle(c, RADIUS + 8.0, Color(Palette.NAVY, 0.8))
	draw_arc(c, RADIUS + 8.0, 0.0, TAU, 64, Color(Palette.TEAL, 0.45), 1.2, true)
	draw_arc(c, RADIUS * 0.5, 0.0, TAU, 48, Color(Palette.TEAL, 0.12), 1.0, true)

	# Last expedition ghost (violet) and this route (teal).
	_polyline_clipped(c, Game.last_route, Color(Palette.VIOLET.lightened(0.45), 0.75))
	_polyline_clipped(c, Game.route, Color(Palette.TEAL, 0.35))
	for d in Game.last_deaths:
		var mp := _to_map(c, d)
		if _inside(c, mp):
			_glyph(font, mp, "x", Palette.AMBER, 16)

	# Rim of the Abyss Disc, if within range.
	var rim_pts := PackedVector2Array()
	for i in 180:
		var wp := Vector2.RIGHT.rotated(TAU * i / 180.0) * AbyssField.MAP_RADIUS_PX
		var mp := _to_map(c, wp)
		if _inside(c, mp):
			rim_pts.append(mp)
	for p in rim_pts:
		draw_circle(p, 1.0, Color(Palette.TEAL, 0.6))

	# Station + cargo home-bearing chevron when carrying ore.
	if Game.layout == null or Game.layout.has_station:
		var sp := _to_map(c, Game.station_pos)
		if _inside(c, sp):
			_glyph(font, sp, "P", Palette.AMBER if Game.cargo_ore > 0 else Palette.FOAM, 17)
		else:
			var dir := (Game.station_pos - sub.position).normalized()
			_glyph(font, c + dir * (RADIUS - 6.0), "P", Color(Palette.AMBER if Game.cargo_ore > 0 else Palette.FOAM, 0.85), 13)
		if Game.cargo_ore > 0 and sub.position.distance_to(Game.station_pos) > 1.0:
			var hdir := (Game.station_pos - sub.position).normalized()
			var tip := c + hdir * (RADIUS + 14.0)
			var base := c + hdir * (RADIUS + 5.0)
			var side := hdir.orthogonal() * 4.5
			draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color(Palette.AMBER, 0.9))

	# Deposits: known ones (landmarks show larger diamond + α/β/γ tag) and last-run ghosts.
	for p in Game.last_deposits:
		var mp := _to_map(c, p)
		if _inside(c, mp):
			_glyph(font, mp, "◇", Color(Palette.VIOLET.lightened(0.45), 0.7), 13)
	if deposits:
		for d in deposits.get("deposits"):
			if d.mined or not (d.known or d.reveal > 0.0):
				continue
			var mp := _to_map(c, d.pos)
			if _inside(c, mp):
				var is_lm: bool = d.landmark
				var col := Palette.AMBER if is_lm else Palette.TEAL
				var alpha := 1.0 if d.reveal > 0.0 else (0.75 if is_lm else 0.55)
				_glyph(font, mp, "◆", Color(col, alpha), 18 if is_lm else 13)
				if is_lm:
					var dname: String = d.name
					var tag := dname.substr(dname.length() - 1, 1)
					_glyph(font, mp + Vector2(9.0, -4.0), tag, Color(Palette.AMBER, alpha), 12)

	# Eye direction on the edge.
	if sub.position.length() > 60.0:
		var ed := -sub.position.normalized()
		_glyph(font, c + ed * (RADIUS + 1.0), "+", Color(Palette.AMBER, 0.7), 13)

	# You.
	_glyph(font, c, "@", Palette.FOAM, 17)
	var aim: Vector2 = sub.get("aim_dir")
	_glyph(font, c + aim * 11.0, "·", Palette.AMBER, 12)
	draw_string(font, c + Vector2(-RADIUS, RADIUS + 30), "RADAR ±%d m   ◇ ghost = last run" % int(RANGE_M),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.TEAL, 0.7))
