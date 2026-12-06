extends Control
## Phase-Lock mining minigame (GDD §8.1 & §9), supporting all 5 mineral patterns:
##   primeite, fibonite, eulerium, mandelbrite, zetacite.
## Hold [F] to raise the drill-phase marker, release to let it sink. Keep it in
## the moving resonance band to fill Yield. Drilling makes NOISE (draws enemies).
## Leaving range pauses the lock (Yield drains); too long away = abandoned.

signal lock_started
signal lock_ended(result: String)   # "completed", "timed_out", "abandoned"

const RANGE_PX := 15.0 * AbyssField.PX_PER_M
const BREAK_PX := 24.0 * AbyssField.PX_PER_M
const TIMER_BY_CYCLE := [12.0, 11.0, 10.0, 9.0, 8.0]
const BAND_BY_CYCLE := [0.30, 0.25, 0.21, 0.18, 0.15]
const SPEED_BY_CYCLE := [1.0, 1.2, 1.4, 1.6, 1.8]
const FILL := 0.145
const DRAIN := 0.055
const AWAY_LIMIT_S := 3.0
const PRIMES := [2, 3, 5, 7, 11]
const PHI := 1.6180339887
const ZETA_NODES := [0.18, 0.36, 0.50, 0.68, 0.84]
const BAR_CHARS := 56
const FONT_SIZE := 18
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")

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
var noise_s := 0.0          # seconds of drilling this lock (enemy noise pressure reads this)
var _step_t := 0.0
var _prime_i := 0
var _away := 0.0
var _pattern_phase := 0.0
var _fib_speed := 1.0
var _drift_from := 0.5
var _euler_dir := 1.0
var _zeta_i := 2
var _next_zeta_i := 3
var _teleport_grace := 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Palette.mono_font


func _tier_in_cycle() -> int:
	return WorldLaws.tier_in_cycle(Depth.current_tier)


func band_width() -> float:
	var base: float = BAND_BY_CYCLE[_tier_in_cycle() - 1]
	var sync_mult := 1.0
	if sub:
		var fit: Variant = sub.get("fitting")
		if fit != null and fit.get("pilot_lock_band_mult") != null:
			sync_mult = float(fit.get("pilot_lock_band_mult"))
	return base * (1.35 if Game.upgrade == "drill2" else 1.0) * sync_mult


func fill_rate() -> float:
	return FILL * (1.45 if Game.upgrade == "drill2" else 1.0)


func _band_speed_mult() -> float:
	return SPEED_BY_CYCLE[_tier_in_cycle() - 1]


## Prompt shown by the HUD when a deposit is in range and no lock is running.
func prompt() -> String:
	if active or not sub or not deposits or bool(Game.get("descent_active")):
		return ""
	var d: Dictionary = deposits.call("nearest", sub.position, RANGE_PX)
	return "" if d.is_empty() else "[F] PHASE-LOCK %s" % d.name


func _play_tick(pitch_offset := 0.0) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.call("play_sfx", "lock_tick", 0.04 + pitch_offset, -5.0)


func _step_band(delta: float, in_range: bool) -> void:
	var hw := band_width() * 0.5
	var spd := _band_speed_mult()
	var mineral_id := str(dep.get("mineral", "primeite"))
	_teleport_grace = maxf(0.0, _teleport_grace - delta)

	match mineral_id:
		"fibonite":
			# Smooth spiral acceleration by phi (1.618) each swing, then reset.
			var prev_half := int(floor(_pattern_phase / PI))
			_pattern_phase += delta * 1.15 * spd * _fib_speed
			var cur_half := int(floor(_pattern_phase / PI))
			if cur_half != prev_half:
				_fib_speed *= PHI
				if _fib_speed > 4.5:
					_fib_speed = 1.0
				if in_range:
					_play_tick()
			band_center = clampf(0.5 + sin(_pattern_phase) * (0.5 - hw) * 0.88, hw, 1.0 - hw)
			band_target = band_center
		"eulerium":
			# Exponential drift: slow start, then fast surge toward the next target.
			var cycle_dur := 2.1 / spd
			_step_t += delta
			if _step_t >= cycle_dur:
				_step_t = 0.0
				_drift_from = band_center
				if band_center > 0.72:
					_euler_dir = -1.0
				elif band_center < 0.28:
					_euler_dir = 1.0
				else:
					_euler_dir = 1.0 if randf() < 0.5 else -1.0
				band_target = clampf(band_center + _euler_dir * randf_range(0.28, 0.52), hw, 1.0 - hw)
				if in_range:
					_play_tick()
			var u := clampf(_step_t / cycle_dur, 0.0, 1.0)
			var exp_ease := (exp(3.2 * u) - 1.0) / (exp(3.2) - 1.0)
			band_center = clampf(lerpf(_drift_from, band_target, exp_ease), hw, 1.0 - hw)
		"mandelbrite":
			# Nested jitter: small rapid wobbles riding inside wide slow waves.
			_pattern_phase += delta * spd
			var macro := sin(_pattern_phase * 1.15) * 0.28
			var mid := sin(_pattern_phase * 2.9 + 0.7) * 0.075
			var micro := sin(_pattern_phase * 7.5) * 0.042
			band_center = clampf(0.5 + macro + mid + micro, hw, 1.0 - hw)
			band_target = band_center
		"zetacite":
			# Critical-line teleports between discrete zeta-zero nodes (next target telegraphed).
			_step_t -= delta
			if _step_t <= 0.0:
				_zeta_i = _next_zeta_i
				_next_zeta_i = (_zeta_i + randi_range(1, ZETA_NODES.size() - 1)) % ZETA_NODES.size()
				band_center = clampf(ZETA_NODES[_zeta_i], hw, 1.0 - hw)
				band_target = clampf(ZETA_NODES[_next_zeta_i], hw, 1.0 - hw)
				_step_t = 1.35 / spd
				_teleport_grace = 0.35
				if in_range:
					_play_tick(0.03)
		_:
			# Primeite: steady prime-interval steps ([2, 3, 5, 7, 11] * 0.25s).
			_step_t -= delta
			if _step_t <= 0.0:
				_prime_i = (_prime_i + 1) % PRIMES.size()
				_step_t = PRIMES[_prime_i] * 0.25
				band_target = clampf(band_center + randf_range(-0.45, 0.45), hw, 1.0 - hw)
				if in_range:
					_play_tick()
			band_center = lerpf(band_center, band_target, 1.0 - exp(-3.0 * delta))


func _process(delta: float) -> void:
	if not sub or not deposits or Game.docked or bool(Game.get("descent_active")):
		if active:
			active = false
			lock_ended.emit("abandoned")
			queue_redraw()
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

	_step_band(delta, in_range)

	var inside := in_range and absf(marker - band_center) <= band_width() * 0.5
	if inside:
		yield_v += fill_rate() * delta
	elif _teleport_grace <= 0.0:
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
	var k := _tier_in_cycle()
	yield_v = 0.0
	timer = TIMER_BY_CYCLE[k - 1]
	marker = 0.5
	marker_vel = 0.0
	band_center = 0.5
	band_target = 0.5
	perfect = true
	noise_s = 0.0
	_away = 0.0
	_prime_i = 0
	_pattern_phase = 0.0
	_fib_speed = 1.0
	_drift_from = 0.5
	_euler_dir = 1.0 if randf() < 0.5 else -1.0
	_zeta_i = 2
	_next_zeta_i = 3
	_teleport_grace = 0.0
	var mineral_id := str(dep.get("mineral", "primeite"))
	if mineral_id == "eulerium":
		_step_t = 0.0
		var hw := band_width() * 0.5
		band_target = clampf(0.5 + _euler_dir * 0.35, hw, 1.0 - hw)
	elif mineral_id == "zetacite":
		_step_t = 1.35 / _band_speed_mult()
		band_target = ZETA_NODES[_next_zeta_i]
	else:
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
				AgentSystemScript.record_event("perfect_locks", 1)
			Game.note("locks_completed")
			AgentSystemScript.record_event("locks", 1)
			AgentSystemScript.record_event("mine_ore", ore)
			AgentSystemScript.record_event("mine_mineral", ore, false, str(dep.get("mineral", "primeite")))
			deposits.call("mine", dep, ore, perfect)
		"timed_out":
			var ore: int = int(floor(dep.amount * yield_v))
			Game.note("locks_timed_out")
			if ore > 0:
				AgentSystemScript.record_event("mine_ore", ore)
				AgentSystemScript.record_event("mine_mineral", ore, false, str(dep.get("mineral", "primeite")))
				deposits.call("mine", dep, ore, false)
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
	UiText.draw_window_bg(self, panel)
	if noise_k > 0.01:
		draw_rect(panel, Color(Palette.AMBER, 0.05 * noise_k * pulse))
		var wave := fmod(Depth.time * (0.85 + noise_k * 1.15), 1.0)
		draw_rect(panel.grow(wave * 8.0), Color(Palette.AMBER, 0.28 * noise_k * (1.0 - wave)), false, 1.0)
	var border_col := Palette.TEAL.lerp(Palette.AMBER, noise_k * (0.35 + 0.45 * pulse))
	draw_rect(panel, Color(border_col, 0.4 + 0.35 * noise_k * pulse), false, 1.0 + 0.8 * noise_k)
	var yb := "▓".repeat(int(yield_v * 12)) + "░".repeat(12 - int(yield_v * 12))
	var mineral_id := str(dep.get("mineral", "primeite"))
	var tier_num := int(dep.get("mineral_tier", Depth.current_tier))
	var header := "%s  ·  %s · TIER %s" % [dep.name, mineral_id.to_upper(), WorldLaws.roman(tier_num)]
	draw_string(_font, Vector2(x0, y0 - 10), header, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.TEAL)
	draw_string(_font, Vector2(x0 + width - 20 * cw, y0 - 10), "YIELD %s %3d%%" % [yb, int(yield_v * 100)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.FOAM)
	# The bar.
	var hw := band_width() * 0.5
	var bar := ""
	var mk := clampi(int(marker * (BAR_CHARS - 1)), 0, BAR_CHARS - 1)
	var next_zk := -1
	if mineral_id == "zetacite":
		next_zk = clampi(int(band_target * (BAR_CHARS - 1)), 0, BAR_CHARS - 1)
	for i in BAR_CHARS:
		var u := (i + 0.5) / BAR_CHARS
		if i == mk:
			bar += "╪"
		elif absf(u - band_center) <= hw:
			bar += "═"
		elif i == next_zk:
			bar += "◇"
		else:
			bar += "·"
	var away := sub.position.distance_to(dep.pos) > BREAK_PX
	var bar_col := Palette.AMBER if away else Palette.TEAL
	draw_string(_font, Vector2(x0, y0 + 22), "│" + bar + "│", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, bar_col)
	draw_string(_font, Vector2(x0 + (mk + 1) * cw, y0 + 46), "^", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Palette.AMBER)
	if next_zk >= 0:
		draw_string(_font, Vector2(x0 + (next_zk + 1) * cw, y0 + 46), "◇", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Palette.AMBER, 0.75))
	var lock := "PERFECT ●" if perfect else "PERFECT ○"
	var noise_lvl := clampi(int(round(noise_k * 3.0)), 0, 3)
	var noise_bar := "▓".repeat(noise_lvl) + "░".repeat(3 - noise_lvl)
	var line := "%s  hold [F] to rise  NOISE %s  TIMER %04.1f s" % [lock, noise_bar, maxf(timer, 0.0)]
	if away:
		line = "!! OUT OF RANGE: RETURN TO THE DEPOSIT  (%.1f s)" % (AWAY_LIMIT_S - _away)
	var line_col := Palette.AMBER if away else Palette.FOAM.lerp(Palette.AMBER, noise_k * 0.45 * pulse)
	draw_string(_font, Vector2(x0, y0 + 76), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, line_col)
