class_name UiText
## Text that stays inside its box. Every screen draws with draw_string, which
## never wraps or clips on its own, so long values (module names, damage logs,
## dialogue) used to run past panel edges. Use these instead of a bare
## draw_string whenever the text isn't a short fixed label:
##   - draw_wrapped: prose and lists that may take several lines.
##   - draw_fit: one line that must stay one line. It shrinks the font down to
##     min_size, then cuts the end with "…".

const ELLIPSIS := "…"
const WINDOW_BG_PATH := "res://data/ui/window_bg_art.gd"
const WINDOW_BG_OPACITY := 0.30
const WINDOW_BG_TEAL := Color("#2de2c4")
const MATRIX_MAX_OPACITY := 0.20
const MATRIX_BLUE := Color(0.42, 0.72, 1.0)
const MATRIX_INDIGO := Color(0.24, 0.54, 1.0)
const MATRIX_GLYPHS: PackedStringArray = [
	"0", "1", "8", "Σ", "Ω", "Φ", "Ψ", "Δ", "§", "#", "%", "@", "▒", "▓",
]

static var _bg_tex: ImageTexture = null
static var _win_streams: Array[Dictionary] = []
static var _matrix_font: Font = null


static func width(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Word-wraps `text` to `max_w`. Spacing inside a line is kept exactly (screens
## align columns with runs of spaces); spaces at a break are dropped. A single
## word wider than the box is cut to fit.
static func wrap_lines(font: Font, text: String, max_w: float, size: int) -> PackedStringArray:
	var out := PackedStringArray()
	for para in text.split("\n"):
		if width(font, para, size) <= max_w:
			out.append(para)
			continue
		var line := ""
		for tok in para.split(" "):   # empty tokens are the extra spaces of a run
			if line == "":
				line = tok
			elif tok != "" and width(font, line + " " + tok, size) > max_w:
				out.append(clip(font, line.strip_edges(false, true), max_w, size))
				line = tok
			else:
				line += " " + tok
		out.append(clip(font, line.strip_edges(false, true), max_w, size))
	return out


## Draws `text` wrapped to `max_w`, first baseline at `pos`. Returns the
## baseline below the last line, so callers can keep stacking.
static func draw_wrapped(ci: CanvasItem, font: Font, pos: Vector2, text: String,
		max_w: float, size: int, col: Color, line_h: float = 0.0, max_lines: int = 0) -> float:
	var lh := line_h if line_h > 0.0 else float(size) + 5.0
	var lines := wrap_lines(font, text, max_w, size)
	if max_lines > 0 and lines.size() > max_lines:
		lines.resize(max_lines)
		lines[max_lines - 1] = clip(font, lines[max_lines - 1] + " " + ELLIPSIS, max_w, size)
	var y := pos.y
	for l in lines:
		ci.draw_string(font, Vector2(pos.x, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		y += lh
	return y


## Cuts `text` with an ellipsis so it is at most `max_w` wide.
static func clip(font: Font, text: String, max_w: float, size: int) -> String:
	if width(font, text, size) <= max_w:
		return text
	var lo := 0
	var hi := text.length()
	while lo < hi:   # longest prefix that fits with the ellipsis
		var mid := (lo + hi + 1) / 2
		if width(font, text.substr(0, mid).strip_edges(false, true) + ELLIPSIS, size) <= max_w:
			lo = mid
		else:
			hi = mid - 1
	return text.substr(0, lo).strip_edges(false, true) + ELLIPSIS


## Largest font size from `size` down to `min_size` at which `text` fits.
static func fit_size(font: Font, text: String, max_w: float, size: int, min_size: int = 10) -> int:
	var s := size
	while s > min_size and width(font, text, s) > max_w:
		s -= 1
	return s


## One line kept inside `max_w`: shrinks, then ellipsizes. `align` positions it
## within [pos.x, pos.x + max_w]. Returns the font size used.
static func draw_fit(ci: CanvasItem, font: Font, pos: Vector2, text: String, max_w: float,
		size: int, col: Color, min_size: int = 10,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> int:
	var s := fit_size(font, text, max_w, size, min_size)
	var t := clip(font, text, max_w, s)
	ci.draw_string(font, pos, t, align, max_w, s, col)
	return s


## Clamps a list/text scroll offset to [0, max(0, total - visible)].
static func clamp_scroll(scroll: int, total: int, visible: int) -> int:
	return clampi(scroll, 0, maxi(0, total - maxi(1, visible)))


## Returns -1 for wheel up, +1 for wheel down, or 0 for other events.
static func wheel_step(event: InputEvent) -> int:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			return -1
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return 1
	return 0


## Draws a slim terminal scrollbar inside `track` when `total > visible`.
static func draw_scrollbar(ci: CanvasItem, track: Rect2, scroll: int, total: int,
		visible: int, col: Color = Palette.TEAL) -> void:
	if total <= visible or visible <= 0 or track.size.y < 8.0:
		return
	var s := clamp_scroll(scroll, total, visible)
	var bar_w := minf(5.0, track.size.x)
	var bar_x := track.end.x - bar_w
	var bg := Rect2(bar_x, track.position.y, bar_w, track.size.y)
	ci.draw_rect(bg, Color(Palette.NAVY_DEEP, 0.85), true)
	ci.draw_rect(bg, Color(col, 0.30), false, 1.0)
	var frac_h := clampf(float(visible) / float(total), 0.12, 1.0)
	var thumb_h := maxf(12.0, track.size.y * frac_h)
	var max_scroll := maxi(1, total - visible)
	var frac_y := float(s) / float(max_scroll)
	var thumb_y := track.position.y + (track.size.y - thumb_h) * frac_y
	ci.draw_rect(Rect2(bar_x, thumb_y, bar_w, thumb_h), Color(col, 0.85), true)


## Draws a scrollable window of wrapped lines and an optional scrollbar.
## Returns {"bottom_y": float, "total_lines": int, "scroll": int}.
static func draw_wrapped_scrolled(ci: CanvasItem, font: Font, pos: Vector2, text: String,
		max_w: float, size: int, col: Color, line_h: float, visible_lines: int,
		scroll_line: int, bar_col: Color = Palette.TEAL) -> Dictionary:
	var lh := line_h if line_h > 0.0 else float(size) + 5.0
	var vis := maxi(1, visible_lines)
	var lines := wrap_lines(font, text, max_w - 10.0, size)
	var total := lines.size()
	var s := clamp_scroll(scroll_line, total, vis)
	var end_i := mini(total, s + vis)
	var y := pos.y
	for i in range(s, end_i):
		ci.draw_string(font, Vector2(pos.x, y), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		y += lh
	if total > vis:
		var track := Rect2(pos.x + max_w - 6.0, pos.y - float(size) * 0.8, 6.0, lh * float(vis))
		draw_scrollbar(ci, track, s, total, vis, bar_col)
	return {"bottom_y": y, "total_lines": total, "scroll": s}


## Handles mouse wheel scrolling against registered zones: {"rect", "key", "total", "visible"}.
## Prefers the zone containing the cursor; falls back to the first scrollable zone if outside.
static func handle_wheel_zones(event: InputEvent, zones: Array[Dictionary], scrolls: Dictionary) -> bool:
	var step := wheel_step(event)
	if step == 0 or zones.is_empty():
		return false
	var pos := (event as InputEventMouseButton).position
	var chosen := {}
	for z in zones:
		var r: Rect2 = z.get("rect", Rect2())
		if int(z.get("total", 0)) > int(z.get("visible", 1)) and r.has_point(pos):
			chosen = z
			break
	if chosen.is_empty():
		for z in zones:
			if int(z.get("total", 0)) > int(z.get("visible", 1)):
				chosen = z
				break
	if chosen.is_empty():
		return false
	var key := str(chosen.get("key", ""))
	var cur := int(scrolls.get(key, 0))
	var nxt := clamp_scroll(cur + step, int(chosen.get("total", 0)), int(chosen.get("visible", 1)))
	if nxt == cur:
		return true   # still consume wheel inside scrollable panel so it doesn't leak
	scrolls[key] = nxt
	return true


## Returns the dark-teal window backdrop color at the requested opacity.
static func window_bg_color(opacity: float = WINDOW_BG_OPACITY) -> Color:
	return Color(WINDOW_BG_TEAL.darkened(0.48), opacity)


## Builds and caches the crisp 4x8 dithered glyph-cell texture for window_bg_art.
static func window_bg_texture() -> ImageTexture:
	if _bg_tex != null:
		return _bg_tex
	var art_script: Variant = load(WINDOW_BG_PATH)
	if art_script == null:
		return null
	var rows: Array = art_script.ROWS
	if rows.is_empty():
		return null
	var cols := str(rows[0]).length()
	var cw := 4
	var ch := 8
	var img := Image.create(cols * cw, rows.size() * ch, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var stamps := {}
	for glyph in ["░", "▒", "▓", "█"]:
		var st := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
		for py in ch:
			for px in cw:
				var lit := false
				match glyph:
					"░":
						lit = (px % 2 == 0 and py % 2 == 0)
					"▒":
						lit = ((px + py) % 2 == 0)
					"▓":
						lit = not (px % 2 == 1 and py % 2 == 1)
					"█":
						lit = true
				st.set_pixel(px, py, Color.WHITE if lit else Color(0.0, 0.0, 0.0, 0.0))
		stamps[glyph] = st

	var src_r := Rect2i(0, 0, cw, ch)
	for r in rows.size():
		var line := str(rows[r])
		for c in mini(cols, line.length()):
			var g := line[c]
			if stamps.has(g):
				img.blit_rect(stamps[g] as Image, src_r, Vector2i(c * cw, r * ch))

	_bg_tex = ImageTexture.create_from_image(img)
	return _bg_tex


## Draws the shade-block ASCII background inside `rect`, aspect-preserved (cover crop),
## tinted dark teal at 30% opacity by default.
static func draw_window_bg(ci: CanvasItem, rect: Rect2, opacity: float = WINDOW_BG_OPACITY) -> void:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var tex := window_bg_texture()
	if tex == null:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var target_aspect := rect.size.x / rect.size.y
	var tex_aspect := tw / th
	var src_w := tw
	var src_h := th
	if target_aspect > tex_aspect:
		src_h = tw / target_aspect
	else:
		src_w = th * target_aspect
	var src := Rect2((tw - src_w) * 0.5, (th - src_h) * 0.5, src_w, src_h)
	ci.draw_texture_rect_region(tex, rect, src, window_bg_color(opacity))
	var mat_op := minf(MATRIX_MAX_OPACITY, opacity * (MATRIX_MAX_OPACITY / WINDOW_BG_OPACITY))
	draw_window_matrix(ci, rect, mat_op)


## Builds and caches deterministic deep-blue wavy matrix stream definitions for UI windows.
static func window_matrix_streams() -> Array[Dictionary]:
	if not _win_streams.is_empty():
		return _win_streams
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x4D415452
	for i in 36:
		_win_streams.append({
			"jitter": rng.randf_range(-0.28, 0.28),
			"speed": rng.randf_range(12.0, 22.0),
			"phase_y": rng.randf(),
			"length": rng.randi_range(8, 13),
			"wave_amp": rng.randf_range(8.0, 16.0),
			"wave_freq": rng.randf_range(0.024, 0.046),
			"sway_speed": rng.randf_range(0.45, 0.90),
			"wave_phase": rng.randf_range(0.0, TAU),
			"glyph_seed": rng.randi_range(0, 999),
			"glyph_rate": rng.randf_range(0.8, 2.0),
		})
	return _win_streams


## Returns the monospace font used by matrix window streams without compile-time autoload coupling.
static func _get_matrix_font() -> Font:
	if _matrix_font != null:
		return _matrix_font
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var pal := (loop as SceneTree).root.get_node_or_null("Palette")
		if pal != null:
			var f: Variant = pal.get("mono_font")
			if f is Font:
				_matrix_font = f as Font
				return _matrix_font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"DejaVu Sans Mono", "Liberation Mono", "Noto Sans Mono",
		"Ubuntu Mono", "Consolas", "Courier New", "monospace",
	])
	_matrix_font = sf
	return _matrix_font


## Draws slow, wavy, deep-blue 20%-max-opacity matrix ASCII streams clipped inside `rect`.
static func draw_window_matrix(
	ci: CanvasItem,
	rect: Rect2,
	opacity: float = MATRIX_MAX_OPACITY,
	t_sec: float = -1.0
) -> void:
	if opacity <= 0.005 or rect.size.x < 48.0 or rect.size.y < 36.0:
		return
	var font := _get_matrix_font()
	if font == null:
		return
	var streams := window_matrix_streams()
	var t := float(Time.get_ticks_msec()) * 0.001 if t_sec < 0.0 else t_sec
	var font_size := 13 if rect.size.y < 140.0 else 18
	var cell_h := float(font_size) + 3.0
	var count := clampi(int(rect.size.x / 28.0), 4, streams.size())
	var col_w := (rect.size.x - 20.0) / float(count)
	var glyph_count := MATRIX_GLYPHS.size()
	var op_scale := clampf(opacity / MATRIX_MAX_OPACITY, 0.0, 1.0)
	for i in count:
		var s: Dictionary = streams[i]
		var trail_len: int = s["length"]
		var base_x := rect.position.x + 12.0 + (float(i) + 0.5 + float(s["jitter"])) * col_w
		var span := maxf(120.0, rect.size.y + float(trail_len) * cell_h * 1.8)
		var head_y := rect.position.y - cell_h + fposmod(t * float(s["speed"]) + float(s["phase_y"]) * span, span)
		var wave_amp := minf(float(s["wave_amp"]), rect.size.x * 0.06)
		var wave_freq: float = s["wave_freq"]
		var sway_speed: float = s["sway_speed"]
		var wave_phase: float = s["wave_phase"]
		var tick := int(t * float(s["glyph_rate"]))
		var gseed: int = s["glyph_seed"]
		for j in trail_len:
			var gy := head_y - float(j) * cell_h
			if gy < rect.position.y + float(font_size) + 4.0 or gy > rect.end.y - 6.0:
				continue
			var gx := base_x + sin(gy * wave_freq + t * sway_speed + wave_phase) * wave_amp
			if gx < rect.position.x + 6.0 or gx > rect.end.x - 16.0:
				continue
			var frac := 1.0 - float(j) / float(trail_len)
			var alpha := lerpf(0.12, MATRIX_MAX_OPACITY, frac * frac) * op_scale
			var base_col := MATRIX_BLUE if j == 0 else MATRIX_INDIGO
			var col := Color(base_col.r, base_col.g, base_col.b, alpha)
			var gi := absi(gseed + j * 13 + tick + (0 if j == 0 else j * 3)) % glyph_count
			ci.draw_string(font, Vector2(gx, gy), MATRIX_GLYPHS[gi], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
