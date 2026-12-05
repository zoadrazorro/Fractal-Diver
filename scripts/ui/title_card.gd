extends Control
## Types out a zone's ASCII-art banner column by column, holds, then fades.

signal finished

const FONT_SIZE := 15
const COLS_PER_SEC := 95.0
const HOLD := 2.6
const FADE := 1.2
const GLITCH := "#%@&$?░▒"

var _rows := PackedStringArray()
var _subtitle := ""
var _t := -1.0
var _cols := 0
var _font: Font
var _cell := Vector2(9, 16)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Palette.mono_font


func show_zone(zone_id: String) -> void:
	var info := ZoneTitles.get_title(zone_id)
	_rows = AsciiFont.render(info.title)
	_subtitle = info.subtitle
	_cols = _rows[0].length()
	var sz := _font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	_cell = Vector2(sz.x, FONT_SIZE * 1.0)
	_t = 0.0
	modulate.a = 1.0


## Drop the card immediately (e.g. a dock screen is opening and pauses the tree,
## which would otherwise freeze the card on top of it).
func dismiss() -> void:
	if _t < 0.0:
		return
	_t = -1.0
	modulate.a = 1.0
	queue_redraw()
	finished.emit()


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	var type_time := _cols / COLS_PER_SEC
	if _t > type_time + HOLD:
		modulate.a = 1.0 - clampf((_t - type_time - HOLD) / FADE, 0.0, 1.0)
		if modulate.a <= 0.0:
			_t = -1.0
			finished.emit()
	queue_redraw()


func _draw() -> void:
	if _t < 0.0:
		return
	var reveal := int(_t * COLS_PER_SEC)
	var total := Vector2(_cols * _cell.x, _rows.size() * _cell.y)
	var vs := get_viewport_rect().size
	var origin := (vs - total) * 0.5 - Vector2(0, vs.y * 0.12)
	for r in _rows.size():
		var row: String = _rows[r]
		var shown := row.substr(0, mini(reveal, row.length()))
		var base := origin + Vector2(0, (r + 1) * _cell.y)
		# Drop shadow in bruised violet.
		draw_string(_font, base + Vector2(4, 4), shown.replace("█", "▓"),
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.VIOLET.lightened(0.15))
		draw_string(_font, base, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.TEAL)
		# Glitching write-head.
		if reveal < row.length():
			for g in 3:
				var col_i := reveal + g
				if col_i < row.length() and row[col_i] != " ":
					draw_string(_font, base + Vector2(col_i * _cell.x, 0),
							GLITCH[randi() % GLITCH.length()], HORIZONTAL_ALIGNMENT_LEFT, -1,
							FONT_SIZE, Palette.FOAM)
	if reveal >= _cols and _subtitle != "":
		var n := mini(_subtitle.length(), int((_t - _cols / COLS_PER_SEC) * 40.0))
		var sub := _subtitle.substr(0, n)
		var sw := _font.get_string_size(_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(_font, Vector2((vs.x - sw) * 0.5, origin.y + total.y + 46), sub,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.AMBER)
