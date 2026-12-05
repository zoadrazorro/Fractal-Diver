extends SceneTree
## UiText keeps text inside its box (wrap, shrink, ellipsis) without losing the
## runs of spaces screens use to align columns.
##   $GODOT --headless --path . -s tests/test_ui_text.gd   -> "DONE fails=0"

var fails := 0
var frame := 0


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails += 1


func _process(_d: float) -> bool:
	frame += 1
	if frame < 2:
		return false   # autoloads (Palette's font) are ready after the first frame
	var font: Font = root.get_node("Palette").get("mono_font")
	var W := 300.0
	var long := "Turned in 3 Drifter contract(s) for +1234 Wallet Qbits! A long confirmation that must wrap inside the window."
	var lines := UiText.wrap_lines(font, long, W, 14)
	var widest := 0.0
	for l in lines:
		widest = maxf(widest, UiText.width(font, l, 14))
	check("long text wraps to several lines (%d)" % lines.size(), lines.size() >= 3)
	check("every wrapped line fits (%.0f <= %.0f px)" % [widest, W], widest <= W)
	check("wrapping keeps every word", " ".join(lines).split(" ", false).size() == long.split(" ", false).size())

	var aligned := "time 00:40   ore sold -> 0 qb   furthest 857 m"
	check("a line that fits keeps its spacing", UiText.wrap_lines(font, aligned, 2000.0, 14)[0] == aligned)
	var cols := "[1] %-22s %s" % ["Lattice Drill Mk II", "+35% band width, +45% lock speed, and a long tail of words"]
	var wrapped := UiText.wrap_lines(font, cols, 420.0, 14)
	check("a wrapped line keeps runs of spaces", wrapped[0].contains("Mk II    +35%"))

	var huge := "Supercalifragilisticexpialidocious_module_identifier_without_spaces"
	var cut := UiText.clip(font, huge, 120.0, 14)
	check("clip ellipsizes: '%s'" % cut, cut.ends_with(UiText.ELLIPSIS) and UiText.width(font, cut, 14) <= 120.0)
	check("clip leaves fitting text alone", UiText.clip(font, "SHORT", 120.0, 14) == "SHORT")
	var s := UiText.fit_size(font, "BENTHIC STATION PRIMUS  ·  TIER I", 220.0, 20, 10)
	check("fit_size shrinks to fit (%d)" % s, s < 20 and UiText.width(font, "BENTHIC STATION PRIMUS  ·  TIER I", s) <= 220.0)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
	return true
