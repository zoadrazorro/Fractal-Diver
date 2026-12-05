extends Control
## Phase-Lock mining minigame (GDD §9), Primeite / tier-in-cycle 1.
## Hold [F] to raise the drill-phase marker, release to let it sink. Keep it in
## the moving resonance band to fill Yield. Drilling makes NOISE (draws krill).
## Leaving range pauses the lock (Yield drains); too long away = abandoned.

signal lock_started
signal lock_ended(result: String)   # "completed", "timed_out", "abandoned"

const RANGE_PX := 15.0 * AbyssField.PX_PER_M
const BREAK_PX := 24.0 * AbyssField.PX_PER_M
const TIMER_S := 12.0
const BASE_BAND := 0.30
const FILL := 0.13
const DRAIN := 0.07
const AWAY_LIMIT_S := 3.0
const PRIMES := [2, 3, 5, 7, 11]
const BAR_CHARS := 56
const FONT_SIZE := 18

var sub: Node2D
var deposits: Node2D

var active := false
var dep: Dictionary = {}
var yield_v := 0.0
var timer := 0.0
var marker := 0.5
var marker_vel := 0.0
var band_center := 0.5
var band_target := 0.5
var perfect := true
var noise_s := 0.0          # seconds of drilling this lock (krill pressure reads this)
var _step_t := 0.0
var _prime_i := 0
var _away := 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Palette.mono_font


func band_width() -> float:
	return BASE_BAND * (1.35 if Game.upgrade == "drill2" else 1.0)


func fill_rate() -> float:
	return FILL * (1.45 if Game.upgrade == "drill2" else 1.0)


## Prompt shown by the HUD when a deposit is in range and no lock is running.
func prompt() -> String:
	if active or not sub or not deposits:
		return ""
	var d: Dictionary = deposits.call("nearest", sub.position, RANGE_PX)
	return "" if d.is_empty() else "[F] PHASE-LOCK %s" % d.name


func _process(delta: float) -> void:
	if not sub or not deposits or Game.docked:
		return
	if not active:
		if Input.is_action_just_pressed("interact") and Time.get_ticks_msec() - Game.undocked_at_ms > 600:
			var d: Dictionary = deposits.call("nearest", sub.position, RANGE_PX)
			if not d.is_empty():
				_start(d)
		queue_redraw()
		return

	timer -= delta
	var in_range: bool = sub.position.distance_to(dep.pos) <= BREAK_PX
	if in_range:
		_away = 0.0
		noise_s += delta
		# Marker physics: hold to rise, release to sink.
		var hold := Input.is_action_pressed("interact")
		marker_vel += (2.6 if hold else -2.2) * delta
		marker_vel *= exp(-1.5 * delta)
		marker += marker_vel * delta
		if marker <= 0.0 or marker >= 1.0:
			marker = clampf(marker, 0.0, 1.0)
			marker_vel = 0.0
	else:
		_away += delta

	# Primeite pattern: the band steps to a new target at prime-numbered
	# intervals (in quarter seconds), easing between targets.
	_step_t -= delta
	if _step_t <= 0.0:
		_prime_i = (_prime_i + 1) % PRIMES.size()
		_step_t = PRIMES[_prime_i] * 0.25
		var hw := band_width() * 0.5
		band_target = clampf(band_center + randf_range(-0.45, 0.45), hw, 1.0 - hw)
		if in_range:
			var audio := get_node_or_null("/root/Audio")
			if audio:
				audio.call("play_sfx", "lock_tick", 0.04, -5.0)
	band_center = lerpf(band_center, band_target, 1.0 - exp(-3.0 * delta))

	var inside := in_range and absf(marker - band_center) <= band_width() * 0.5
	if inside:
		yield_v += fill_rate() * delta
	else:
		yield_v -= DRAIN * delta
		if in_range:
			perfect = false
	yield_v = clampf(yield_v, 0.0, 1.0)

	if yield_v >= 1.0:
		_finish("completed")
	elif _away >= AWAY_LIMIT_S:
		_finish("abandoned")
	elif timer <= 0.0:
		_finish("timed_out")
	queue_redraw()


func _start(d: Dictionary) -> void:
	active = true
	dep = d
	yield_v = 0.0
	timer = TIMER_S
	marker = 0.5
	marker_vel = 0.0
	band_center = 0.5
	band_target = 0.5
	perfect = true
	noise_s = 0.0
	_away = 0.0
	_step_t = 0.5
	Game.note("locks_attempted")
	lock_started.emit()


func _finish(result: String) -> void:
	active = false
	match result:
		"completed":
			var ore: int = dep.amount
			if perfect:
				ore = int(ceil(ore * 1.5))
				Game.note("perfect_locks")
			Game.note("locks_completed")
			deposits.call("mine", dep, ore)
		"timed_out":
			var ore: int = int(floor(dep.amount * yield_v))
			Game.note("locks_timed_out")
			if ore > 0:
				deposits.call("mine", dep, ore)
		"abandoned":
			Game.note("locks_abandoned")
	lock_ended.emit(result)
	_last_result = result
	_last_result_t = 2.5


var _last_result := ""
var _last_result_t := 0.0


func _draw() -> void:
	var vs := get_viewport_rect().size
	var cw := _font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var width := (BAR_CHARS + 2) * cw
	var x0 := (vs.x - width) * 0.5
	var y0 := vs.y - 170.0
	if not active:
		_last_result_t -= get_process_delta_time()
		if _last_result_t > 0.0:
			var msg: String = {"completed": "LOCK COMPLETE", "timed_out": "LOCK TIMED OUT (partial yield)",
					"abandoned": "LOCK ABANDONED"}.get(_last_result, "")
			var col := Palette.TEAL if _last_result == "completed" else Palette.AMBER
			draw_string(_font, Vector2(x0, y0 + 40), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE + 2, col)
		return
	var panel := Rect2(x0 - 16, y0 - 34, width + 32, 132)
	var noise_k := clampf((noise_s - 0.8) / 5.5, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(Depth.time * (5.0 + noise_k * 7.0))
	draw_rect(panel, Color(Palette.NAVY, 0.82))
	if noise_k > 0.01:
		draw_rect(panel, Color(Palette.AMBER, 0.05 * noise_k * pulse))
		var wave := fmod(Depth.time * (0.85 + noise_k * 1.15), 1.0)
		draw_rect(panel.grow(wave * 8.0), Color(Palette.AMBER, 0.28 * noise_k * (1.0 - wave)), false, 1.0)
	var border_col := Palette.TEAL.lerp(Palette.AMBER, noise_k * (0.35 + 0.45 * pulse))
	draw_rect(panel, Color(border_col, 0.4 + 0.35 * noise_k * pulse), false, 1.0 + 0.8 * noise_k)
	var yb := "▓".repeat(int(yield_v * 12)) + "░".repeat(12 - int(yield_v * 12))
	draw_string(_font, Vector2(x0, y0 - 10), "%s  ·  PRIMEITE  ·  TIER I" % dep.name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.TEAL)
	draw_string(_font, Vector2(x0 + width - 20 * cw, y0 - 10), "YIELD %s %3d%%" % [yb, int(yield_v * 100)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.FOAM)
	# The bar.
	var hw := band_width() * 0.5
	var bar := ""
	var mk := clampi(int(marker * (BAR_CHARS - 1)), 0, BAR_CHARS - 1)
	for i in BAR_CHARS:
		var u := (i + 0.5) / BAR_CHARS
		if i == mk:
			bar += "╪"
		elif absf(u - band_center) <= hw:
			bar += "═"
		else:
			bar += "·"
	var away := sub.position.distance_to(dep.pos) > BREAK_PX
	var bar_col := Palette.AMBER if away else Palette.TEAL
	draw_string(_font, Vector2(x0, y0 + 22), "│" + bar + "│", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, bar_col)
	draw_string(_font, Vector2(x0 + (mk + 1) * cw, y0 + 46), "^", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.AMBER)
	var lock := "PERFECT ●" if perfect else "PERFECT ○"
	var noise_lvl := clampi(int(round(noise_k * 3.0)), 0, 3)
	var noise_bar := "▓".repeat(noise_lvl) + "░".repeat(3 - noise_lvl)
	var line := "%s  hold [F] to rise  NOISE %s  TIMER %04.1f s" % [lock, noise_bar, maxf(timer, 0.0)]
	if away:
		line = "!! OUT OF RANGE: RETURN TO THE DEPOSIT  (%.1f s)" % (AWAY_LIMIT_S - _away)
	var line_col := Palette.AMBER if away else Palette.FOAM.lerp(Palette.AMBER, noise_k * 0.45 * pulse)
	draw_string(_font, Vector2(x0, y0 + 76), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, line_col)
