class_name AsciiPortrait
extends RefCounted
## Parametric ASCII portrait generator & renderer for Station Agents, Honor Guard,
## and NPC Divers (GDD §2, §17.1, §21.3). All variants stay within Palette.

## Full ASCII-art images that replace the parametric figure for a role
## (data/portraits/<role>_art.gd, made by tools/portraits/import_portrait.py).
## A large image is far under a pixel per character in the frame, so it is drawn
## as what the font looks like scaled down that far: one texel per character,
## shaded by that glyph's ink coverage. The art is dark ink on a light ground,
## so it shows as navy ink on a lit teal screen.
const ART := {
	"vesper": preload("res://data/portraits/vesper_art.gd"),
	"spec_combat": preload("res://data/portraits/spec_combat_art.gd"),
	"spec_mining": preload("res://data/portraits/spec_mining_art.gd"),
	"spec_survey": preload("res://data/portraits/spec_survey_art.gd"),
	"spec_salvage": preload("res://data/portraits/spec_salvage_art.gd"),
	"gen_quartermaster": preload("res://data/portraits/gen_quartermaster_art.gd"),
	"gen_archivist": preload("res://data/portraits/gen_archivist_art.gd"),
	"honor_guard": preload("res://data/portraits/honor_guard_art.gd"),
	"peddler": preload("res://data/portraits/peddler_art.gd"),
	"contractor": preload("res://data/portraits/contractor_art.gd"),
	"wanderer": preload("res://data/portraits/wanderer_art.gd"),
	"surveyor": preload("res://data/portraits/surveyor_art.gd"),
	"salvager": preload("res://data/portraits/salvager_art.gd"),
	"corsair": preload("res://data/portraits/corsair_art.gd"),
	"warlord_dominion": preload("res://data/portraits/warlord_dominion_art.gd"),
	"warlord_covenant": preload("res://data/portraits/warlord_covenant_art.gd"),
	"warlord_clans": preload("res://data/portraits/warlord_clans_art.gd"),
}
## Standard portrait frame, used by every screen that shows a portrait. Art
## portraits (about 200 columns) are fitted to it at the scale set by Vesper's.
const FRAME_SIZE := Vector2(178.0, 178.0)
const ART_CELL_ASPECT := 0.6   # monospace advance / line height

static var _art_tex := {}   # "role|trim" -> ImageTexture

const StationAgentsScript := preload("res://data/station_agents.gd")


## Glyph-face config for a role: ROLE_CONFIG, then the deeper-station agents in
## data/station_agents.gd, then Vesper.
static func role_config(role_id: String) -> Dictionary:
	if ROLE_CONFIG.has(role_id):
		return ROLE_CONFIG[role_id]
	var station_cfg := StationAgentsScript.portrait_config(role_id)
	return station_cfg if not station_cfg.is_empty() else ROLE_CONFIG["vesper"]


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
		"tag": "TACTICAL ORLOVA",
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
	# Radiant Warlords: one portrait per warband faction (GDD §17.4). Use
	# warlord_role(faction) rather than these ids directly.
	"warlord_dominion": {
		"tag": "DOMINION WARLORD",
		"badge": "[W]",
		"visor": "[@]=[@]",
		"crest": "/\\===@@@===/\\",
		"accent": "amber",
		"trim": "amber",
		"crest_char": "@",
	},
	"warlord_covenant": {
		"tag": "NULL WARLORD",
		"badge": "[N]",
		"visor": "(0)=(0)",
		"crest": "/\\===000===/\\",
		"accent": "amber",
		"trim": "violet",
		"crest_char": "0",
	},
	"warlord_clans": {
		"tag": "VOIDBOUND WARLORD",
		"badge": "[V]",
		"visor": "[>]=[<]",
		"crest": "/\\===>>>===/\\",
		"accent": "amber",
		"trim": "teal",
		"crest_char": ">",
	},
}

## Warband factions (GDD §17.4) -> their Warlord portrait role.
const WARLORD_ROLES := {
	"dominion": "warlord_dominion",   # The Recursive Dominion
	"covenant": "warlord_covenant",   # The Null Covenant
	"clans": "warlord_clans",         # The Voidbound Clans
}


## Portrait role for a warband faction's Warlord. Unknown factions get the
## Dominion's, never the ROLE_CONFIG fallback (which is Vesper).
static func warlord_role(faction: String) -> String:
	return str(WARLORD_ROLES.get(faction, "warlord_dominion"))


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
	var cfg := role_config(role_id)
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
	var cfg := role_config(role_id)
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

	if ART.has(role_id):
		var art_box := Rect2(box.position + Vector2(4.0, 4.0), box.size - Vector2(8.0, 30.0))
		_draw_art(canvas, art_box, role_id, trim, is_talking and int(anim_t * 10.0) % 2 == 0)
		_draw_footer(canvas, box, cfg, role_id, anim_t, trim, accent)
		return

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

	_draw_footer(canvas, box, cfg, role_id, anim_t, trim, accent)


## The role's art as an ink-shaded texture, one texel per character (cached).
static func _art_texture(role_id: String, trim: Color) -> ImageTexture:
	var key := "%s|%s" % [role_id, trim.to_html()]
	if _art_tex.has(key):
		return _art_tex[key]
	var art = ART[role_id]
	var rows: Array = art.ROWS
	var ink: Dictionary = art.INK
	var w := str(rows[0]).length()
	var img := Image.create(w, rows.size(), false, Image.FORMAT_RGBA8)
	var screen := trim.lerp(Palette.FOAM, 0.35)
	for y in rows.size():
		var row: String = rows[y]
		for x in w:
			var k := float(ink.get(row[x], 0.0))
			img.set_pixel(x, y, screen.lerp(Palette.NAVY_DEEP, k))
	var tex := ImageTexture.create_from_image(img)
	_art_tex[key] = tex
	return tex


## Draw an ART image fitted (aspect kept) and centred in `box`.
static func _draw_art(canvas: CanvasItem, box: Rect2, role_id: String, trim: Color, talk_flash: bool) -> void:
	var tex := _art_texture(role_id, trim)
	var full := Vector2(float(tex.get_width()) * ART_CELL_ASPECT, float(tex.get_height()))
	var sc := minf(box.size.x / full.x, box.size.y / full.y)
	var size := full * sc
	var rect := Rect2(box.position + (box.size - size) * 0.5, size)
	var tint := Color.WHITE.lerp(Palette.AMBER, 0.12) if talk_flash else Color.WHITE
	canvas.draw_texture_rect(tex, rect, false, tint)


static func _draw_footer(canvas: CanvasItem, box: Rect2, cfg: Dictionary, role_id: String,
		anim_t: float, trim: Color, accent: Color) -> void:
	var font := Palette.mono_font
	var meter_idx := int(anim_t * 6.0) % 4
	var meter_frames := [".oO*", "oO*.", "O*.o", "*.oO"]
	var bars: String = meter_frames[meter_idx]
	canvas.draw_line(
		Vector2(box.position.x, box.end.y - 20.0),
		Vector2(box.end.x, box.end.y - 20.0),
		Color(trim, 0.35), 1.0
	)
	var tag: String = str(cfg.get("tag", role_id.to_upper()))
	UiText.draw_fit(canvas, font, Vector2(box.position.x + 8.0, box.end.y - 6.0),
			"TX %s %s" % [bars, tag], box.size.x - 16.0, 11, accent, 8)
