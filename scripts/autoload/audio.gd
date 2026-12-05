extends Node
## Global audio manager for Fractal Diver (GDD §23 M7 / §5.5 Silent Running).
## Creates Music (-8 dB) and SFX (-2 dB) buses under Master, loads WAV streams,
## configures seamless music loops, manages a 12-voice SFX pool, crossfades
## between exploration / dock / silent music states, and binds world signals.

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const MUSIC_BUS_DB := -8.0
const SFX_BUS_DB := -2.0
const SFX_POOL_SIZE := 12
const CROSSFADE_SPEED := 1.25   # ~0.8 s full fade
const SILENT_DB := -80.0

const MUSIC_FILES := {
	"explore": "res://audio/music/sunlit_lattice.wav",
	"dock": "res://audio/music/primus_dock.wav",
	"cantor_drop": "res://audio/music/cantor_drop.wav",
	"descent": "res://audio/music/descent_rush.wav",
}

const SFX_FILES := {
	"sonar_ping": "res://audio/sfx/sonar_ping.wav",
	"dart_fire": "res://audio/sfx/dart_fire.wav",
	"dart_hit": "res://audio/sfx/dart_hit.wav",
	"pilotfish_zap": "res://audio/sfx/pilotfish_zap.wav",
	"lock_tick": "res://audio/sfx/lock_tick.wav",
	"lock_complete": "res://audio/sfx/lock_complete.wav",
	"lock_perfect": "res://audio/sfx/lock_perfect.wav",
	"lock_fail": "res://audio/sfx/lock_fail.wav",
	"krill_bite": "res://audio/sfx/krill_bite.wav",
	"krill_pop": "res://audio/sfx/krill_pop.wav",
	"shield_break": "res://audio/sfx/shield_break.wav",
	"hull_hit": "res://audio/sfx/hull_hit.wav",
	"rim_flip": "res://audio/sfx/rim_flip.wav",
	"dock_chime": "res://audio/sfx/dock_chime.wav",
	"undock_tide": "res://audio/sfx/undock_tide.wav",
	"trench_dive": "res://audio/sfx/trench_dive.wav",
	"up_current": "res://audio/sfx/up_current.wav",
	"laser_pulse": "res://audio/sfx/laser_pulse.wav",
	"crystal_drop": "res://audio/sfx/crystal_drop.wav",
	"whale_call_1": "res://audio/sfx/whale_call_1.wav",
	"whale_call_2": "res://audio/sfx/whale_call_2.wav",
	"whale_call_deep": "res://audio/sfx/whale_call_deep.wav",
	"ocean_bed": "res://audio/sfx/ocean_bed.wav",
	"ocean_bubbles": "res://audio/sfx/ocean_bubbles.wav",
	"ocean_surge": "res://audio/sfx/ocean_surge.wav",
	"hull_creak": "res://audio/sfx/hull_creak.wav",
	"turbine_hum": "res://audio/sfx/turbine_hum.wav",
	"turbine_boost": "res://audio/sfx/turbine_boost.wav",
	"sonic_pulse": "res://audio/sfx/sonic_pulse.wav",
}

const LOOPING_SFX := ["ocean_bed", "turbine_hum", "turbine_boost"]
const WHALE_CALLS := ["whale_call_1", "whale_call_2", "whale_call_deep"]
const AMBIENT_FADE_SPEED := 4.0
const TURBINE_SLEW_SPEED := 5.0

## When true (GDD §5.5 Silent Running), music stays silenced while SFX remain active.
var silent_running := false:
	set(value):
		silent_running = value
		_apply_music_target()

var music_state := "explore"

var _music_streams: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor := 0

var _music_players: Array[AudioStreamPlayer] = []
var _music_gains: Array[float] = [0.0, 0.0]
var _music_track_ids: Array[String] = ["", ""]
var _active_music_idx := 0
var _target_track_id := ""

var _last_lock_sfx_ms := -10000
var _bound_world_id := 0
var _phase_lock_ref: Node
var _sub_ref: Node
var _descent_ref: Node

var _ocean_player: AudioStreamPlayer
var _turbine_hum_player: AudioStreamPlayer
var _turbine_boost_player: AudioStreamPlayer
var _ocean_gain := 0.0
var _turbine_drive := 0.0
var _turbine_hum_gain := 0.0
var _turbine_boost_gain := 0.0
var _whale_timer := 8.0
var _ocean_accent_timer := 6.0


func _ready() -> void:
	# Keep music crossfades and dock/undock chimes responsive while DockScreen pauses the tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_load_streams()
	_build_pools()
	set_music_state(music_state)


func _exit_tree() -> void:
	for p in _sfx_pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for m in _music_players:
		if is_instance_valid(m):
			m.stop()
			m.stream = null
	for lp in [_ocean_player, _turbine_hum_player, _turbine_boost_player]:
		if is_instance_valid(lp):
			lp.stop()
			lp.stream = null
	_sfx_streams.clear()
	_music_streams.clear()


func _setup_buses() -> void:
	_ensure_bus(MUSIC_BUS, MUSIC_BUS_DB)
	_ensure_bus(SFX_BUS, SFX_BUS_DB)


func _ensure_bus(bus_name: StringName, vol_db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")
	AudioServer.set_bus_volume_db(idx, vol_db)


func _load_streams() -> void:
	for state_key: String in MUSIC_FILES:
		var path: String = MUSIC_FILES[state_key]
		if not ResourceLoader.exists(path):
			continue
		var stream := load(path) as AudioStream
		if stream is AudioStreamWAV:
			_configure_wav_loop(stream as AudioStreamWAV)
		if stream:
			_music_streams[state_key] = stream

	for sfx_id: String in SFX_FILES:
		var path: String = SFX_FILES[sfx_id]
		if not ResourceLoader.exists(path):
			continue
		var stream := load(path) as AudioStream
		if stream is AudioStreamWAV and sfx_id in LOOPING_SFX:
			_configure_wav_loop(stream as AudioStreamWAV)
		if stream:
			_sfx_streams[sfx_id] = stream


## Ensure imported WAV music loops cleanly over its full PCM sample count.
func _configure_wav_loop(wav: AudioStreamWAV) -> void:
	# Use get_length() * mix_rate so QOA/ADPCM-compressed imports (compress/mode=2)
	# get their true decoded sample count rather than compressed byte count.
	var sample_count := roundi(wav.get_length() * float(wav.mix_rate))
	if sample_count <= 0:
		var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var channels := 2 if wav.stereo else 1
		sample_count = int(wav.data.size() / maxi(1, bytes_per_sample * channels))
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count


func _build_pools() -> void:
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "SFX_%02d" % i
		p.bus = SFX_BUS
		add_child(p)
		_sfx_pool.append(p)

	for i in 2:
		var m := AudioStreamPlayer.new()
		m.name = "Music_%d" % i
		m.bus = MUSIC_BUS
		m.volume_db = SILENT_DB
		add_child(m)
		_music_players.append(m)

	_ocean_player = _make_loop_player("OceanBed", "ocean_bed")
	_turbine_hum_player = _make_loop_player("TurbineHum", "turbine_hum")
	_turbine_boost_player = _make_loop_player("TurbineBoost", "turbine_boost")


func _make_loop_player(node_name: String, sfx_id: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = SFX_BUS
	p.volume_db = SILENT_DB
	var stream: AudioStream = _sfx_streams.get(sfx_id)
	if stream != null:
		p.stream = stream
	add_child(p)
	return p


func _process(delta: float) -> void:
	for i in 2:
		var p := _music_players[i]
		var is_active := (i == _active_music_idx) and (_target_track_id != "")
		var target := 1.0 if is_active else 0.0
		_music_gains[i] = move_toward(_music_gains[i], target, CROSSFADE_SPEED * delta)
		if _music_gains[i] <= 0.001:
			p.volume_db = SILENT_DB
			if not is_active and p.playing:
				p.stop()
				_music_track_ids[i] = ""
		else:
			p.volume_db = linear_to_db(_music_gains[i])

	_step_underwater_audio(delta)


func _step_underwater_audio(delta: float) -> void:
	var tree := get_tree()
	var paused := tree != null and tree.paused
	var underwater := _bound_world_id != 0 and is_instance_valid(_sub_ref) and not Game.docked and not paused
	var in_descent := underwater and bool(Game.get("descent_active"))

	# 1. Pixel-crushed oceanic bed loop.
	var target_ocean := (0.26 if in_descent else 0.20) if underwater else 0.0
	_ocean_gain = move_toward(_ocean_gain, target_ocean, AMBIENT_FADE_SPEED * delta)
	_apply_loop_player(_ocean_player, _ocean_gain, 0.94 if in_descent else 1.0)

	# 2. Submarine turbine hum + boost cavitation driven by sub thrust / Descent plunge.
	var target_drive := 0.0
	if underwater:
		var thrust_val := clampf(float(_sub_ref.get("thrust")), 0.0, 2.0)
		if in_descent and is_instance_valid(_descent_ref):
			var spd := clampf(float(_descent_ref.get("speed_ratio")), 0.0, 2.5)
			target_drive = maxf(thrust_val, clampf(spd * 0.55, 0.25, 1.65))
		else:
			target_drive = thrust_val
			if Input.is_action_pressed("boost") and float(_sub_ref.get("charge")) > 0.0 and target_drive > 0.2:
				target_drive = maxf(target_drive, 1.35)
	_turbine_drive = move_toward(_turbine_drive, target_drive, TURBINE_SLEW_SPEED * delta)

	var target_hum := 0.0
	var hum_pitch := 0.78
	if underwater and _turbine_drive > 0.03:
		var h := clampf((_turbine_drive - 0.03) / 0.97, 0.0, 1.0)
		target_hum = 0.06 + 0.22 * pow(h, 0.85)
		hum_pitch = 0.78 + 0.34 * clampf(_turbine_drive, 0.0, 1.75)
	_turbine_hum_gain = move_toward(_turbine_hum_gain, target_hum, AMBIENT_FADE_SPEED * 2.0 * delta)
	_apply_loop_player(_turbine_hum_player, _turbine_hum_gain, hum_pitch)

	var target_boost := 0.0
	var boost_pitch := 0.94
	if underwater and _turbine_drive > 0.95:
		var b := clampf((_turbine_drive - 0.95) / 0.70, 0.0, 1.0)
		target_boost = 0.30 * b
		boost_pitch = 0.94 + 0.28 * b
	_turbine_boost_gain = move_toward(_turbine_boost_gain, target_boost, AMBIENT_FADE_SPEED * 2.0 * delta)
	_apply_loop_player(_turbine_boost_player, _turbine_boost_gain, boost_pitch)

	# 3. Ambient whale calls and pixel-crushed oceanic accents.
	if underwater:
		_whale_timer -= delta
		if _whale_timer <= 0.0:
			play_whale_call()
			_whale_timer = randf_range(16.0, 30.0)
		_ocean_accent_timer -= delta
		if _ocean_accent_timer <= 0.0:
			_play_ocean_accent(in_descent)
			_ocean_accent_timer = randf_range(7.0, 14.0)


func _apply_loop_player(player: AudioStreamPlayer, gain: float, pitch: float) -> void:
	if not is_instance_valid(player) or player.stream == null:
		return
	if gain <= 0.002:
		player.volume_db = SILENT_DB
		if player.playing:
			player.stop()
		return
	player.pitch_scale = clampf(pitch, 0.25, 2.5)
	player.volume_db = linear_to_db(gain)
	if not player.playing:
		player.play()


## Trigger a distant pixel-crushed whale call (biased deeper at lower tiers/sublevels).
func play_whale_call() -> void:
	var deep_bias := Depth.current_tier >= 2 or Depth.current_sublevel >= 2
	var roll := randf()
	var id := "whale_call_deep" if (deep_bias and roll < 0.45) or roll < 0.25 else ("whale_call_1" if roll < 0.62 else "whale_call_2")
	play_sfx(id, 0.10, randf_range(-9.0, -4.5))


func _play_ocean_accent(in_descent: bool) -> void:
	var roll := randf()
	if in_descent or Depth.current_sublevel >= 2:
		if roll < 0.40:
			play_sfx("hull_creak", 0.08, randf_range(-11.0, -7.0))
		elif roll < 0.75:
			play_sfx("ocean_surge", 0.08, randf_range(-12.0, -8.0))
		else:
			play_sfx("ocean_bubbles", 0.10, randf_range(-12.0, -8.0))
	else:
		if roll < 0.50:
			play_sfx("ocean_bubbles", 0.10, randf_range(-13.0, -8.0))
		elif roll < 0.85:
			play_sfx("ocean_surge", 0.08, randf_range(-13.0, -8.5))
		else:
			play_sfx("hull_creak", 0.08, randf_range(-13.0, -9.5))


## Play a pixel SFX from the 12-voice pool with optional pitch jitter and volume offset.
func play_sfx(id: String, pitch_jitter := 0.05, vol_db := 0.0) -> void:
	var stream: AudioStream = _sfx_streams.get(id)
	if stream == null or _sfx_pool.is_empty():
		return
	var player := _acquire_sfx_player()
	player.stream = stream
	player.volume_db = vol_db
	var jitter := absf(pitch_jitter)
	player.pitch_scale = maxf(0.25, 1.0 + (randf_range(-jitter, jitter) if jitter > 0.0 else 0.0))
	player.play()


func _acquire_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_pool:
		if not p.playing:
			return p
	var stolen := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	return stolen


## Switch music between "explore", "dock", "cantor_drop", "descent", and "silent" with smooth crossfading.
func set_music_state(state: String) -> void:
	if state in ["explore", "dock", "cantor_drop", "descent", "silent"]:
		music_state = state
	else:
		music_state = "silent"
	_apply_music_target()


func _apply_music_target() -> void:
	if _music_players.is_empty():
		return
	var desired := "silent" if silent_running else music_state
	if desired == "silent" or not _music_streams.has(desired):
		_target_track_id = ""
		return

	if _target_track_id == desired and _music_players[_active_music_idx].playing:
		return

	_target_track_id = desired
	var cur_p := _music_players[_active_music_idx]
	if _music_track_ids[_active_music_idx] == desired and cur_p.playing:
		return

	var next_idx := 1 - _active_music_idx
	var next_p := _music_players[next_idx]
	next_p.stream = _music_streams[desired]
	next_p.volume_db = SILENT_DB
	_music_gains[next_idx] = 0.0
	_music_track_ids[next_idx] = desired
	next_p.play()
	_active_music_idx = next_idx


## Connect gameplay signals from autoloads and the active world root safely.
func bind_world(world: Node) -> void:
	if world == null:
		return
	var wid := world.get_instance_id()
	if wid == _bound_world_id:
		return
	_bound_world_id = wid

	_connect_safe(Game, &"tide_turned", _on_tide_turned)
	_connect_safe(Game, &"pod_docked", _on_pod_dock_requested)
	_connect_safe(Game, &"pod_undocked", _on_pod_undocked)
	_connect_safe(Game, &"expedition_finished", _on_expedition_finished)
	_connect_safe(Depth, &"sublevel_changed", _on_sublevel_changed)
	if music_state in ["explore", "cantor_drop"] and Depth.biome != null:
		set_music_state(_explore_state_for_biome(Depth.biome))

	var sub_node := world.get("sub") as Node
	_sub_ref = sub_node
	_descent_ref = world.get("descent_mode") as Node
	_whale_timer = randf_range(6.0, 12.0)
	_ocean_accent_timer = randf_range(3.5, 7.0)
	_connect_safe(sub_node, &"rim_crossed", _on_rim_crossed)
	_connect_safe(sub_node, &"died", _on_sub_died)

	var station_node := world.get("station") as Node
	_connect_safe(station_node, &"dock_requested", _on_dock_requested)

	var phase_lock_node := world.get("phase_lock") as Node
	_phase_lock_ref = phase_lock_node
	_connect_safe(phase_lock_node, &"lock_started", _on_lock_started)
	_connect_safe(phase_lock_node, &"lock_ended", _on_lock_ended)

	var deposits_node := world.get("deposits") as Node
	_connect_safe(deposits_node, &"deposit_mined", _on_deposit_mined)


func _connect_safe(obj: Object, sig_name: StringName, cb: Callable) -> void:
	if obj == null or not obj.has_signal(sig_name):
		return
	if not obj.is_connected(sig_name, cb):
		obj.connect(sig_name, cb)


func _explore_state_for_biome(biome_ref: Variant) -> String:
	var biome_id := ""
	if biome_ref is Object:
		biome_id = str(biome_ref.get("id"))
	elif biome_ref is Dictionary:
		biome_id = str(biome_ref.get("id", ""))
	return "cantor_drop" if biome_id == "cantor_drop" else "explore"


func _on_sublevel_changed(_tier: int, _sublevel: int, biome_ref: Variant) -> void:
	var target := _explore_state_for_biome(biome_ref)
	if silent_running:
		music_state = target
		_apply_music_target()
		return
	set_music_state(target)


func _on_tide_turned(_tide: int) -> void:
	play_sfx("undock_tide", 0.02, 0.0)
	set_music_state(_explore_state_for_biome(Depth.biome))


func _on_expedition_finished(_summary: Dictionary) -> void:
	set_music_state("dock")


func _on_rim_crossed(_chirality: float) -> void:
	play_sfx("rim_flip", 0.03, 0.0)


func _on_sub_died() -> void:
	play_sfx("shield_break", 0.02, 0.0)


func _on_dock_requested() -> void:
	play_sfx("dock_chime", 0.01, 0.0)
	set_music_state("dock")


func _on_pod_dock_requested(_pod: Dictionary) -> void:
	play_sfx("dock_chime", 0.01, 0.0)
	set_music_state("dock")


func _on_pod_undocked() -> void:
	play_sfx("undock_tide", 0.02, -4.0)
	set_music_state(_explore_state_for_biome(Depth.biome))


func _on_lock_started() -> void:
	play_sfx("lock_tick", 0.04, -2.0)


func _on_lock_ended(result: String) -> void:
	_last_lock_sfx_ms = Time.get_ticks_msec()
	if result == "completed":
		if is_instance_valid(_phase_lock_ref) and bool(_phase_lock_ref.get("perfect")):
			play_sfx("lock_perfect", 0.02, 0.0)
		else:
			play_sfx("lock_complete", 0.02, 0.0)
	else:
		play_sfx("lock_fail", 0.02, 0.0)


func _on_deposit_mined(_dep: Dictionary) -> void:
	# Avoid double chime when phase_lock already played lock_complete / lock_perfect on the same frame.
	if Time.get_ticks_msec() - _last_lock_sfx_ms > 150:
		play_sfx("lock_complete", 0.02, -1.0)
