class_name AsciiPortrait
extends RefCounted
## Parametric ASCII portrait generator & renderer for Station Agents, Honor Guard,
## and NPC Divers (GDD §2, §17.1, §21.3). All variants stay within Palette.

const ROLE_CONFIG := {
	"vesper": {
		"tag": "VESPER",
		"badge": "[V]",
		"visor": "[o]-[o]",
		"crest": " .---===---. ",
		"accent": "amber",
		"trim": "teal",
		"crest_char": "=",
	},
	"spec_mining": {
		"tag": "FOREMAN KESTREL",
		"badge": "[M]",
		"visor": "(#)-(#)",
		"crest": " .==[::: ]==.",
		"accent": "amber",
		"trim": "foam",
		"crest_char": "#",
	},
	"spec_combat": {
		"tag": "TACTICAL ORLOV",
		"badge": "[X]",
		"visor": "<==X==>",
		"crest": " ./--===--\\. ",
		"accent": "amber",
		"trim": "teal",
		"crest_char": "/",
	},
	"spec_survey": {
		"tag": "SURVEYOR NORI",
		"badge": "[S]",
		"visor": "(*)-(*)",
		"crest": "|.---===---.|",
		"accent": "foam",
		"trim": "teal",
		"crest_char": "|",
	},
	"spec_salvage": {
		"tag": "SALVAGER ROOK",
		"badge": "[+]",
		"visor": "[+]:[+]",
		"crest": " .__=====__. ",
		"accent": "amber",
		"trim": "violet",
		"crest_char": "_",
	},
	"gen_quartermaster": {
		"tag": "QM CORIN",
		"badge": "[Q]",
		"visor": "[o] [o]",
		"crest": " .---===---. ",
		"accent": "foam",
		"trim": "amber",
		"crest_char": "=",
	},
	"gen_archivist": {
		"tag": "ARCHIVIST MAREN",
		"badge": "[A]",
		"visor": "(O) (O)",
		"crest": " .-~=====~-. ",
		"accent": "teal",
		"trim": "violet",
		"crest_char": "~",
	},
	"honor_guard": {
		"tag": "VANGUARD KAEL",
		"badge": "[*]",
		"visor": "<*>=<*>",
		"crest": " /\\==***==/\\ ",
		"accent": "amber",
		"trim": "foam",
		"crest_char": "*",
	},
	"peddler": {
		"tag": "DRIFTER PEDDLER",
		"badge": "[$]",
		"visor": "[o].[o]",
		"crest": " .--..=..--. ",
		"accent": "foam",
		"trim": "teal",
		"crest_char": ".",
	},
	"contractor": {
		"tag": "CONTRACTOR",
		"badge": "[C]",
		"visor": "[o]-[o]",
		"crest": "|.---===---. ",
		"accent": "amber",
		"trim": "foam",
		"crest_char": "|",
	},
	"wanderer": {
		"tag": "WANDERER",
		"badge": "[~]",
		"visor": " ·   · ",
		"crest": " ..--~~~--.. ",
		"accent": "violet",
		"trim": "foam",
		"crest_char": "~",
	},
	# ── Tier II–V Role Stubs (M4–M5) ─────────────────────────────────────────
	"surveyor": {
		"tag": "DRIFTER SURVEY",
		"badge": "[S]",
		"visor": "(o)=(o)",
		"crest": "|.---===---.|",
		"accent": "foam",
		"trim": "teal",
		"crest_char": "|",
	},
	"salvager": {
		"tag": "DRIFTER SALVAGE",
		"badge": "[%]",
		"visor": "[%]:[%]",
		"crest": " .__=====__. ",
		"accent": "amber",
		"trim": "teal",
		"crest_char": "=",
	},
	"corsair": {
		"tag": "BRINE CORSAIR",
		"badge": "[x]",
		"visor": ">x< >x<",
		"crest": " /--x===x--\\ ",
		"accent": "amber",
		"trim": "violet",
		"crest_char": "x",
	},
	"warlord": {
		"tag": "RADIANT WARLORD",
		"badge": "[W]",
		"visor": "[@]=[@]",
		"crest": "/\\===@@@===/\\",
		"accent": "amber",
		"trim": "foam",
		"crest_char": "@",
	},
}


static func _color_for(key: String) -> Color:
	match key:
		"amber":
			return Palette.AMBER
		"foam":
			return Palette.FOAM
		"violet":
			return Palette.VIOLET.lightened(0.32)
		_:
			return Palette.TEAL


## Build 11x19 fixed-width ASCII portrait rows for `role_id`.
static func portrait_rows(role_id: String) -> Array:
	var cfg: Dictionary = ROLE_CONFIG.get(role_id, ROLE_CONFIG["vesper"])
	var crest: String = str(cfg.get("crest", " .---===---. "))
	if crest.length() < 13:
		crest = crest.rpad(13, " ")
	elif crest.length() > 13:
		crest = crest.substr(0, 13)
	var visor: String = str(cfg.get("visor", "[o]-[o]"))
	if visor.length() < 7:
		visor = visor.rpad(7, " ")
	elif visor.length() > 7:
		visor = visor.substr(0, 7)
	var badge: String = str(cfg.get("badge", "[V]"))
	if badge.length() < 3:
		badge = badge.rpad(3, " ")
	elif badge.length() > 3:
		badge = badge.substr(0, 3)

	return [
		"   %s   " % crest,
		"  .' .=======. '.  ",
		" /  / .-. .-. \\  \\ ",
		"|  | |%s| |  |" % visor,
		"|  | |   ^   | |  |",
		" \\  \\ ' [=] ' /  / ",
		"  '._'==:::=='_.'  ",
		" __||_ |===| _||__ ",
		"/ #   \\|:::|/   # \\",
		"|%s   \\:::/   ~~~|" % badge,
		"|______/___\\______|",
	]


## Draw the full portrait monitor frame + CRT scanline + blinking ASCII figure.
static func draw_portrait(
		canvas: CanvasItem, box: Rect2, role_id: String,
		anim_t: float, blink_t: float, is_talking: bool = false
) -> void:
	var font := Palette.mono_font
	var cfg: Dictionary = ROLE_CONFIG.get(role_id, ROLE_CONFIG["vesper"])
	var accent := _color_for(str(cfg.get("accent", "amber")))
	var trim := _color_for(str(cfg.get("trim", "teal")))
	var rows := portrait_rows(role_id)

	canvas.draw_rect(box, Color(Palette.NAVY_DEEP, 0.96), true)
	canvas.draw_rect(box, Color(trim, 0.62), false, 1.0)

	var scan_y := box.position.y + fmod(anim_t * 28.0, maxf(16.0, box.size.y - 24.0))
	canvas.draw_line(
		Vector2(box.position.x + 2.0, scan_y),
		Vector2(box.end.x - 2.0, scan_y),
		Color(trim, 0.14), 2.0
	)

	var char_size := font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	var cw := char_size.x
	var lh := 12.4
	var ox := box.position.x + maxf(6.0, (box.size.x - float(str(rows[0]).length()) * cw) * 0.5)
	var oy := box.position.y + 15.0

	var talking_frame := is_talking and int(anim_t * 10.0) % 2 == 0
	var is_blinking := fmod(blink_t, 4.2) > 4.02

	for r in rows.size():
		var row: String = rows[r]
		for c in row.length():
			var ch := row[c]
			if ch == " ":
				continue
			var col := trim
			if r == 3 and (ch == "o" or ch == "*" or ch == "O" or ch == "#"):
				ch = "-" if is_blinking else ch
				col = accent
			elif r == 5 and ch == "=" and talking_frame:
				ch = ":"
				col = Palette.FOAM
			elif r <= 1:
				col = Palette.FOAM if (ch == "=" or ch == "*") else Color(trim, 0.85)
			elif r == 4 and ch == "^":
				col = accent
			elif r == 9 and c >= 1 and c <= 3:
				col = accent
			elif ch == "#" or ch == ":" or ch == "~":
				col = Palette.VIOLET.lightened(0.32)
			elif ch == "|" or ch == "/" or ch == "\\" or ch == "_":
				col = trim.lerp(Palette.FOAM, 0.25)
			canvas.draw_string(font, Vector2(ox + float(c) * cw, oy + float(r) * lh),
					ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)

	var meter_idx := int(anim_t * 6.0) % 4
	var meter_frames := [".oO*", "oO*.", "O*.o", "*.oO"]
	var bars: String = meter_frames[meter_idx]
	canvas.draw_line(
		Vector2(box.position.x, box.end.y - 20.0),
		Vector2(box.end.x, box.end.y - 20.0),
		Color(trim, 0.35), 1.0
	)
	var tag: String = str(cfg.get("tag", role_id.to_upper()))
	if tag.length() > 11:
		tag = tag.substr(0, 11)
	canvas.draw_string(font, Vector2(box.position.x + 8.0, box.end.y - 6.0),
			"TX %s %s" % [bars, tag],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, accent)
