class_name UiText
## Text that stays inside its box. Every screen draws with draw_string, which
## never wraps or clips on its own, so long values (module names, damage logs,
## dialogue) used to run past panel edges. Use these instead of a bare
## draw_string whenever the text isn't a short fixed label:
##   - draw_wrapped: prose and lists that may take several lines.
##   - draw_fit: one line that must stay one line. It shrinks the font down to
##     min_size, then cuts the end with "…".

const ELLIPSIS := "…"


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
