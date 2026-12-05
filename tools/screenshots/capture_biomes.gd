extends SceneTree
## One screenshot of the sub in every biome, parked in open channel water and
## clear of the reef. Run with a display:
##   $GODOT --path . -s tools/screenshots/capture_biomes.gd [-- --out=/abs/dir]
## Writes biome_NN_<id>.png plus biomes_contact_sheet.png to
## docs/screenshots/biomes/ (or --out). Scripted runs never write save data.
##
## Spot choice per disc: sample points along ChannelNet centrelines (inside the
## fully carved channel core), aim the sub along the channel, and keep only
## poses where every hull probe, at several headings and with a safety margin,
## sits well below the reef threshold. Among those, prefer spots with reef
## walls filling about 40% of the frame. At capture time the real collision
## overlap (`_penetration`) is measured again and printed.

const BIOMES := [
	[1, 1], [1, 2], [2, 0], [3, 0], [3, 2], [4, 0], [4, 3], [4, 4], [5, 0], [5, 2], [5, 5],
]
const SETTLE_FRAMES := 40
const MARGIN := 0.05   # probes must sit this far below the reef threshold

var main: Node
var depth: Node
var game: Node
var out_dir := "res://docs/screenshots/biomes"
var frame := 0
var idx := 0
var hold := -1
var spot := Vector2.ZERO
var heading := Vector2.RIGHT
var shots: Array[String] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(Vector2i(1920, 1080))


func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		depth = root.get_node("Depth")
		game = root.get_node("Game")
		game.persist_enabled = false
		AudioServer.set_bus_mute(0, true)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
		return false
	if frame == 20 and main.main_menu.visible:
		main.main_menu.call("start_new_slot", 1)   # persist is off: no slot is written
	if frame < 30:
		return false
	if frame == 30:
		main.agent_mission.call("skip_mission")
	if hold < 0:
		if idx >= BIOMES.size():
			_contact_sheet()
			print("[biomes] done: %d shots in %s" % [shots.size(), ProjectSettings.globalize_path(out_dir)])
			quit()
			return true
		_enter(BIOMES[idx][0], BIOMES[idx][1])
		hold = 0
		return false
	# Hold the pose while the frame settles: no drift, no enemies, aimed down the channel.
	hold += 1
	_pin()
	if hold < SETTLE_FRAMES:
		return false
	_capture()
	hold = -1
	idx += 1
	return false


func _enter(t: int, s: int) -> void:
	depth.set_sublevel(t, s, true)
	main.deposits.call("regenerate")
	main.loot_drops.call("clear_drops")
	main.title_card.call("dismiss")
	var res := _channel_spot()
	spot = res[0]
	heading = res[1]
	main.sub.call("respawn_at", spot)
	_pin()


func _pin() -> void:
	var sub: Node2D = main.sub
	sub.position = spot
	sub.set("velocity", Vector2.ZERO)
	sub.set("_using_stick", true)
	sub.set("aim_dir", heading)
	sub.set("aim_point", spot + heading * 240.0)
	sub.set("hull_rating", 9)   # photo pass: no crush-depth damage or glitching on deep discs
	sub.call("repair_full")
	main.krill.get("krill").clear()
	for m in main.enemy_nodes:
		if m != main.krill and m.get("enemies") is Array:
			(m.get("enemies") as Array).clear()


## Clear at every probe, for several headings and a slightly larger hull.
func _clear_pose(p: Vector2) -> bool:
	var thr: float = depth.reef_threshold - MARGIN
	for a in 8:
		var rot := a * TAU / 8.0
		for lp in main.sub.HULL_PROBES:
			if depth.density_at(p + (lp as Vector2).rotated(rot) * 1.25) >= thr:
				return false
	return true


func _channel_spot() -> Array:
	var net = game.channels
	var rng := RandomNumberGenerator.new()
	rng.seed = 7151 + idx
	var best := Vector2.ZERO
	var best_dir := Vector2.RIGHT
	var best_score := -1.0
	var px_m := AbyssField.PX_PER_M
	var segs: Array = net.segments
	for i in 360:
		if segs.is_empty():
			break
		var seg: Array = segs[rng.randi() % segs.size()]
		var a_m: Vector2 = seg[0]
		var b_m: Vector2 = seg[1]
		var p_m := a_m.lerp(b_m, rng.randf_range(0.2, 0.8))
		if p_m.length() > 1250.0 or net.sample_m(p_m) > 6.0:
			continue
		var p := p_m * px_m
		if not _clear_pose(p):
			continue
		var reef := 0
		for j in 36:
			var q := p + Vector2.from_angle(j * TAU / 36.0) * (320.0 + 170.0 * float(j % 4))
			if depth.density_at(q) >= depth.reef_threshold:
				reef += 1
		var score := 1.0 - absf(float(reef) / 36.0 - 0.4)
		if score > best_score:
			best_score = score
			best = p
			var dir := (b_m - a_m).normalized()
			best_dir = dir if dir.x >= 0.0 else -dir
	if best_score < 0.0:
		push_warning("[biomes] no clear channel spot on T%d s%d" % [depth.current_tier, depth.current_sublevel])
	return [best, best_dir]


func _capture() -> void:
	var sub: Node2D = main.sub
	var pen: float = sub.call("_penetration", sub.position, sub.get("facing"), sub.get("tilt"))
	var chan_m: float = game.channels.sample_m(sub.position / AbyssField.PX_PER_M)
	var b = depth.biome
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1920, 1080):
		img.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
	var path := out_dir.path_join("biome_%02d_%s.png" % [idx + 1, b.id])
	img.save_png(path)
	shots.append(path)
	print("[biomes] T%d s%d %-18s overlap %.4f  channel %.1f m from centre  %s" % [
		depth.current_tier, depth.current_sublevel, b.id, pen, chan_m,
		"OK" if pen == 0.0 else "COLLIDING"])


func _contact_sheet() -> void:
	var cols := 4
	var tw := 480
	var th := 270
	var rows := int(ceil(shots.size() / float(cols)))
	var sheet := Image.create(tw * cols, th * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		var im := Image.load_from_file(shots[i])
		im.resize(tw, th, Image.INTERPOLATE_BILINEAR)
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(0, 0, tw, th), Vector2i((i % cols) * tw, (i / cols) * th))
	sheet.save_png(out_dir.path_join("biomes_contact_sheet.png"))
