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

	check("clamp_scroll bounds", UiText.clamp_scroll(-3, 10, 4) == 0 and UiText.clamp_scroll(99, 10, 4) == 6)
	var ev_dn := InputEventMouseButton.new()
	ev_dn.button_index = MOUSE_BUTTON_WHEEL_DOWN
	ev_dn.pressed = true
	ev_dn.position = Vector2(20, 20)
	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = MOUSE_BUTTON_WHEEL_UP
	ev_up.pressed = true
	ev_up.position = Vector2(20, 20)
	check("wheel_step detects down/up", UiText.wheel_step(ev_dn) == 1 and UiText.wheel_step(ev_up) == -1)
	var zones: Array[Dictionary] = [
		{"rect": Rect2(0, 0, 100, 100), "key": "a", "total": 10, "visible": 4},
		{"rect": Rect2(200, 0, 100, 100), "key": "b", "total": 8, "visible": 3},
	]
	var scrolls := {}
	check("handle_wheel_zones scrolls hovered zone a", UiText.handle_wheel_zones(ev_dn, zones, scrolls) and int(scrolls.get("a", 0)) == 1 and int(scrolls.get("b", 0)) == 0)
	ev_dn.position = Vector2(220, 20)
	check("handle_wheel_zones scrolls hovered zone b", UiText.handle_wheel_zones(ev_dn, zones, scrolls) and int(scrolls.get("b", 0)) == 1)

	var bg_tex := UiText.window_bg_texture()
	check("window_bg_texture builds 732x496", bg_tex != null and bg_tex.get_width() == 732 and bg_tex.get_height() == 496)
	var bg_col := UiText.window_bg_color()
	check("window_bg_color is dark teal at 30% alpha", is_equal_approx(bg_col.a, 0.30) and bg_col.g > bg_col.r and bg_col.b > bg_col.r and bg_col.g < 0.6)

	var streams := UiText.window_matrix_streams()
	check("window_matrix_streams populated", streams.size() >= 20)
	var slow_and_wavy := true
	for st in streams:
		if float(st.get("speed", 99.0)) > 25.0 or float(st.get("wave_amp", 0.0)) < 5.0:
			slow_and_wavy = false
			break
	check("window matrix streams are slow and wavy", slow_and_wavy)
	check("matrix max opacity is 20%", is_equal_approx(UiText.MATRIX_MAX_OPACITY, 0.20))
	check("matrix blue palette is deep blue", UiText.MATRIX_BLUE.b > UiText.MATRIX_BLUE.g and UiText.MATRIX_BLUE.b > UiText.MATRIX_BLUE.r)
	check("world MatrixStream script removed", not FileAccess.file_exists("res://scripts/world/matrix_stream.gd"))

	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
	return true
