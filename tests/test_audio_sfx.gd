extends SceneTree
## Verifies pixel-crushed oceanic SFX, whale calls, and thrust-driven turbine loops.

var _f := 0
var _main: Node2D
var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS " + msg)
	else:
		print("FAIL " + msg)
		_fails += 1


func _process(_delta: float) -> bool:
	_f += 1
	if _f == 1:
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		return false
	if _f < 3:
		return false

	var audio := root.get_node("Audio")
	var game := root.get_node("Game")
	var sub := _main.get("sub") as Node2D

	# 1. All new SFX streams loaded and looping SFX configured.
	var expected_ids := [
		"ocean_bed", "ocean_bubbles", "ocean_surge", "hull_creak",
		"whale_call_1", "whale_call_2", "whale_call_deep",
		"turbine_hum", "turbine_boost",
	]
	var streams: Dictionary = audio.get("_sfx_streams")
	for id: String in expected_ids:
		_check(streams.has(id) and streams[id] != null, "loaded sfx: " + id)

	for loop_id: String in ["ocean_bed", "turbine_hum", "turbine_boost"]:
		var wav := streams.get(loop_id) as AudioStreamWAV
		_check(wav != null and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_end > 0,
			"loop configured: " + loop_id)

	# 2. Idle underwater: ocean bed fades in, turbines remain off.
	game.docked = false
	paused = false
	sub.velocity = Vector2.ZERO
	sub.thrust = 0.0
	for _i in 20:
		audio._process(0.05)
	var ocean_p := audio.get("_ocean_player") as AudioStreamPlayer
	var hum_p := audio.get("_turbine_hum_player") as AudioStreamPlayer
	var boost_p := audio.get("_turbine_boost_player") as AudioStreamPlayer
	_check(ocean_p != null and ocean_p.playing and float(audio.get("_ocean_gain")) > 0.15,
		"ocean_bed plays underwater")
	_check(hum_p != null and not hum_p.playing, "turbine_hum silent when idle")
	_check(boost_p != null and not boost_p.playing, "turbine_boost silent when idle")

	# 3. Cruise thrust: turbine_hum engages and pitches up.
	sub.thrust = 1.0
	for _i in 15:
		audio._process(0.05)
	_check(hum_p.playing and float(audio.get("_turbine_hum_gain")) > 0.20,
		"turbine_hum plays at cruise thrust")
	var cruise_pitch := hum_p.pitch_scale
	_check(cruise_pitch > 1.0, "turbine_hum pitch rises at cruise (%.2f)" % cruise_pitch)

	# 4. Boost thrust: turbine_boost engages and pitch rises further.
	sub.thrust = 1.75
	for _i in 15:
		audio._process(0.05)
	_check(boost_p.playing and float(audio.get("_turbine_boost_gain")) > 0.20,
		"turbine_boost engages at high thrust")
	_check(hum_p.pitch_scale > cruise_pitch, "turbine_hum pitch increases on boost")

	# 5. Whale calls and oceanic accents play cleanly, including in silent_running.
	audio.silent_running = true
	audio.play_whale_call()
	audio.play_sfx("ocean_bubbles", 0.08, -6.0)
	audio.play_sfx("ocean_surge", 0.08, -6.0)
	audio.play_sfx("hull_creak", 0.08, -6.0)
	var pool: Array = audio.get("_sfx_pool")
	var active_voices := 0
	for p: AudioStreamPlayer in pool:
		if p.playing:
			active_voices += 1
	_check(active_voices >= 4, "whale & oceanic one-shots play on SFX pool (%d)" % active_voices)
	_check(ocean_p.playing and hum_p.playing, "oceanic & turbine SFX remain active in silent_running")

	# 6. Docking silences oceanic bed and turbines.
	game.docked = true
	for _i in 20:
		audio._process(0.05)
	_check(not ocean_p.playing and not hum_p.playing and not boost_p.playing,
		"docking fades out and stops ocean_bed & turbines")

	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
