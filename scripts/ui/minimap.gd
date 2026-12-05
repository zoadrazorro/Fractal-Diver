extends Control
## Local sonar radar (±450 m around the sub): Primus, fixed Game.layout
## landmarks (Dive Trenches, Great Trench, Up-currents, Landing Basins),
## known deposits, the LAST expedition's route ghost and death markers,
## this route, the rim and the direction of the Eye.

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


func _polyline_clipped(c: Vector2, pts: PackedVector2Array, col: Color, width := 1.2) -> void:
	var seg := PackedVector2Array()
	for wp in pts:
		var mp := _to_map(c, wp)
		if _inside(c, mp):
			seg.append(mp)
		else:
			if seg.size() >= 2:
				draw_polyline(seg, col, width, true)
			seg = PackedVector2Array()
	if seg.size() >= 2:
		draw_polyline(seg, col, width, true)


func _next_rim_color() -> Color:
	if Depth.has_method("next_biome"):
		var nb: Variant = Depth.call("next_biome")
		if nb != null and nb.get("rim") != null:
			return nb.get("rim") as Color
	return Palette.AMBER


func _draw_layout_landmarks(font: Font, c: Vector2) -> void:
	if Game.layout == null:
		return
	var px := AbyssField.PX_PER_M
	var next_rim := _next_rim_color()

	# Landing Basins (○) on arrival shelves.
	for lb in Game.layout.landing_basins:
		var wp: Vector2 = (lb.pos as Vector2) * px
		var mp := _to_map(c, wp)
		if _inside(c, mp):
			_glyph(font, mp, "○", Color(Palette.TEAL, 0.7), 13)

	# Up-currents (△ in FOAM) near the rim.
	for up in Game.layout.up_currents:
		var wp: Vector2 = (up.pos as Vector2) * px
		var mp := _to_map(c, wp)
		if _inside(c, mp):
			_glyph(font, mp, "△", Palette.FOAM, 15)
		else:
			var dir := (wp - sub.position).normalized()
			_glyph(font, c + dir * (RADIUS - 6.0), "△", Color(Palette.FOAM, 0.55), 11)

	# Dive Trenches: channel axis in next biome rim + mouth marker ▽ in AMBER.
	for tr in Game.layout.dive_trenches:
		var m_wp: Vector2 = (tr.mouth as Vector2) * px
		var mid_wp: Vector2 = (tr.mid as Vector2) * px
		var t_wp: Vector2 = (tr.tail as Vector2) * px
		_polyline_clipped(c, PackedVector2Array([m_wp, mid_wp, t_wp]), Color(next_rim, 0.6), 2.0)
		var mp := _to_map(c, m_wp)
		if _inside(c, mp):
			_glyph(font, mp, "▽", Palette.AMBER, 16)
		else:
			var dir := (m_wp - sub.position).normalized()
			_glyph(font, c + dir * (RADIUS - 6.0), "▽", Color(Palette.AMBER, 0.78), 12)

	# Great Trench (◎ at Eye) on each tier's deepest sublevel.
	if Game.layout.has_great_trench:
		var gp_wp: Vector2 = Game.layout.great_trench_pos_m * px
		var gp := _to_map(c, gp_wp)
		if _inside(c, gp):
			_glyph(font, gp, "◎", Palette.AMBER, 18)
		else:
			var dir := (gp_wp - sub.position).normalized()
			_glyph(font, c + dir * (RADIUS - 6.0), "◎", Color(Palette.AMBER, 0.85), 13)

	# Habitation Pods (H in TEAL): all inside radar + nearest off-radar pod on rim.
	if Game.layout.get("habitation_pods") != null:
		var nearest_off_wp := Vector2.ZERO
		var nearest_off_d := INF
		for hp in Game.layout.habitation_pods:
			var hp_wp: Vector2 = (hp.pos as Vector2) * px
			var hmp := _to_map(c, hp_wp)
			if _inside(c, hmp):
				draw_rect(Rect2(hmp - Vector2(6.5, 6.5), Vector2(13.0, 13.0)), Color(Palette.TEAL, 0.4), false, 1.0)
				_glyph(font, hmp, "H", Palette.TEAL, 13)
			else:
				var hd := sub.position.distance_to(hp_wp)
				if hd < nearest_off_d:
					nearest_off_d = hd
					nearest_off_wp = hp_wp
		if nearest_off_d < INF:
			var hdir := (nearest_off_wp - sub.position).normalized()
			_glyph(font, c + hdir * (RADIUS - 6.0), "H", Color(Palette.TEAL, 0.72), 11)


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

	# Fixed DiscLayout landmarks (basins, up-currents, dive trenches, great trench).
	_draw_layout_landmarks(font, c)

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
	# Legend centred under the dish, never wider than the dish or past the screen edge.
	var lw := minf(RADIUS * 2.0 + 24.0, (get_viewport_rect().size.x - 8.0 - c.x) * 2.0)
	UiText.draw_fit(self, font, c + Vector2(-lw * 0.5, RADIUS + 30), "RADAR ±%d m  ▽dive △up ○basin ◇ghost" % int(RANGE_M),
			lw, 12, Color(Palette.TEAL, 0.7), 9, HORIZONTAL_ALIGNMENT_CENTER)
