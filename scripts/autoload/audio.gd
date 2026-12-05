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
}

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
