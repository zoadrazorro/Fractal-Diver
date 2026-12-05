extends Node2D
## Assembles the three-layer render stack and wires all M2/M3 systems:
##   pixel fractal abyss (SubViewport, 1/4 res) -> vector life -> ASCII sub
##   -> UI -> CRT post pass.

const AbyssShader := preload("res://shaders/abyss.gdshader")
const CrtShader := preload("res://shaders/crt.gdshader")
const RibbonsScript := preload("res://scripts/world/current_ribbons.gd")
const NautilusScript := preload("res://scripts/creatures/nautilus.gd")
const TrenchMarkersScript := preload("res://scripts/world/trench_markers.gd")
const DescentModeScript := preload("res://scripts/descent/descent_mode.gd")
const BubblesScript := preload("res://scripts/player/ascii_bubbles.gd")
const SubScript := preload("res://scripts/player/ascii_sub.gd")
const SonarScript := preload("res://scripts/player/sonar.gd")
const DepthMeterScript := preload("res://scripts/ui/depth_meter.gd")
const TitleCardScript := preload("res://scripts/ui/title_card.gd")
const MinimapScript := preload("res://scripts/ui/minimap.gd")
const DepositsScript := preload("res://scripts/world/deposits.gd")
const StationScript := preload("res://scripts/world/station.gd")
const KrillScript := preload("res://scripts/creatures/krill_swarm.gd")
const SierpinskiRayScript := preload("res://scripts/creatures/sierpinski_ray.gd")
const MengerCubeScript := preload("res://scripts/creatures/menger_cube.gd")
const JuliaAnglerScript := preload("res://scripts/creatures/julia_angler.gd")
const CantorJellyScript := preload("res://scripts/creatures/cantor_jelly.gd")
const HilbertEelScript := preload("res://scripts/creatures/hilbert_eel.gd")
const WeaponsScript := preload("res://scripts/player/weapons.gd")
const PilotfishScript := preload("res://scripts/player/pilotfish.gd")
const PhaseLockScript := preload("res://scripts/player/phase_lock.gd")
const DockScreenScript := preload("res://scripts/ui/dock_screen.gd")
const FittingScreenScript := preload("res://scripts/ui/fitting_screen.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const PIXEL_SHRINK := 4   # 1920x1080 -> 480x270 fractal

var abyss_mat: ShaderMaterial
var sub: Node2D
var sonar: Node2D
var title_card: Control
var camera: Camera2D
var deposits: Node2D
var station: Node2D
var trench_markers: Node2D
var descent_mode: Node2D
var krill: Node2D
var enemy_nodes: Array[Node2D] = []
var weapons: Node2D
var pilotfish: Node2D
var phase_lock: Control
var dock_screen: Control
var fitting_screen: Control
var depth_meter: Label
var prompt_label: Label


func _ready() -> void:
	process_priority = 100   # update shader uniforms after the sub has moved
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	RenderingServer.set_default_clear_color(Depth.biome.water)
	_build_abyss()
	_build_world()
	_build_ui()
	Audio.bind_world(self)
	_build_crt()
	Game.disc_built.connect(func(_t: int, _s: int) -> void:
		if abyss_mat:
			abyss_mat.set_shader_parameter("channel_tex", Game.channels.texture)
	)
	Depth.sublevel_changed.connect(func(_t: int, _s: int, b: BiomeDefScript) -> void:
		RenderingServer.set_default_clear_color(b.water)
	)
	title_card.call("show_zone", "oceanic_abyss")


func _build_abyss() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.stretch_shrink = PIXEL_SHRINK
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(svc)
	var sv := SubViewport.new()
	sv.disable_3d = true
	svc.add_child(sv)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	abyss_mat = ShaderMaterial.new()
	abyss_mat.shader = AbyssShader
	rect.material = abyss_mat
	sv.add_child(rect)


func _build_world() -> void:
	add_child(RibbonsScript.new())
	add_child(NautilusScript.new())
	trench_markers = TrenchMarkersScript.new()
	add_child(trench_markers)
	station = StationScript.new()
	add_child(station)
	deposits = DepositsScript.new()
	add_child(deposits)

	krill = KrillScript.new()
	add_child(krill)
	enemy_nodes = [krill]
	for escript in [CantorJellyScript, SierpinskiRayScript, MengerCubeScript, JuliaAnglerScript, HilbertEelScript]:
		var emgr: Node2D = escript.new()
		add_child(emgr)
		enemy_nodes.append(emgr)

	var bubbles: Node2D = BubblesScript.new()
	add_child(bubbles)
	sonar = SonarScript.new()
	add_child(sonar)
	sub = SubScript.new()
	add_child(sub)
	descent_mode = DescentModeScript.new()
	add_child(descent_mode)
	weapons = WeaponsScript.new()
	add_child(weapons)
	pilotfish = PilotfishScript.new()
	add_child(pilotfish)
	camera = Camera2D.new()   # rigid follow; the sub's own inertia does the smoothing
	sub.add_child(camera)
	camera.make_current()

	bubbles.set("sub", sub)
	sonar.set("sub", sub)
	deposits.set("sonar", sonar)
	deposits.set("sub", sub)
	station.set("sub", sub)
	trench_markers.set("sub", sub)
	descent_mode.set("sub", sub)
	descent_mode.set("camera", camera)
	for emgr in enemy_nodes:
		emgr.set("sub", sub)
	weapons.set("sub", sub)
	weapons.set("krill", krill)
	weapons.set("enemy_nodes", enemy_nodes)
	pilotfish.set("sub", sub)
	pilotfish.set("krill", krill)
	pilotfish.set("enemy_nodes", enemy_nodes)

	sub.connect("died", _on_died)
	station.connect("dock_requested", _on_dock)
	descent_mode.connect("descent_finished", _on_descent_finished)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	depth_meter = DepthMeterScript.new()
	depth_meter.set("sub", sub)
	depth_meter.set("trench_markers", trench_markers)
	layer.add_child(depth_meter)
	var minimap: Control = MinimapScript.new()
	minimap.set("sub", sub)
	minimap.set("deposits", deposits)
	layer.add_child(minimap)
	phase_lock = PhaseLockScript.new()
	phase_lock.set("sub", sub)
	phase_lock.set("deposits", deposits)
	layer.add_child(phase_lock)
	for emgr in enemy_nodes:
		emgr.set("lock", phase_lock)
	station.set("lock", phase_lock)
	prompt_label = Label.new()
	prompt_label.add_theme_font_override("font", Palette.mono_font)
	prompt_label.add_theme_font_size_override("font_size", 20)
	prompt_label.add_theme_color_override("font_color", Palette.AMBER)
	prompt_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.position.y -= 60
	prompt_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	layer.add_child(prompt_label)
	dock_screen = DockScreenScript.new()
	dock_screen.connect("undocked", func() -> void:
		if sub and sub.has_method("refresh_fitting"):
			sub.call("refresh_fitting")
	)
	layer.add_child(dock_screen)
	fitting_screen = FittingScreenScript.new()
	fitting_screen.set("sub", sub)
	fitting_screen.connect("fitting_changed", func() -> void:
		if sub and sub.has_method("refresh_fitting"):
			sub.call("refresh_fitting")
	)
	layer.add_child(fitting_screen)
	title_card = TitleCardScript.new()
	layer.add_child(title_card)


func _build_crt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = CrtShader
	rect.material = m
	layer.add_child(rect)


func _on_dock() -> void:
	var s: Dictionary = Game.finish_expedition("docked")
	sub.call("repair_full")
	dock_screen.call("open", s)


func _on_died() -> void:
	if descent_mode and bool(descent_mode.get("active")):
		descent_mode.call("_cleanup_inactive")
	var s: Dictionary = Game.finish_expedition("died")
	var st_sub: int = WorldLawsScript.station_sublevel(Depth.current_tier)
	if Depth.current_sublevel != st_sub:
		Depth.set_sublevel(Depth.current_tier, st_sub, true)
		deposits.call("regenerate")
	sub.call("respawn_at", Game.station_pos + Vector2(0, 14.0 * AbyssField.PX_PER_M))
	dock_screen.call("open", s)


func _on_descent_finished(target_tier: int, target_sublevel: int, lane: int, survivors: int, clean: bool) -> void:
	Depth.set_sublevel(target_tier, target_sublevel, true)
	var arrival := Vector2.ZERO
	if Game.layout != null and not Game.layout.landing_basins.is_empty():
		var best := Game.layout.landing_basins[0]
		for lb in Game.layout.landing_basins:
			if int(lb.get("lane", 1)) == lane:
				best = lb
				break
		arrival = (best.pos as Vector2) * AbyssField.PX_PER_M
	elif Game.layout != null and Game.layout.has_station:
		arrival = Game.station_pos + Vector2(0, 14.0 * AbyssField.PX_PER_M)
	sub.position = arrival
	sub.set("velocity", Vector2.ZERO)
	deposits.call("regenerate")
	if clean:
		Game.qbits += 50 * target_tier
		Game.qbits_changed.emit(Game.qbits)
		Game.add_crystal(target_tier, 1)
		Audio.play_sfx("crystal_drop", 0.02, 0.0)
	if survivors > 0:
		krill.call("spawn_near", sub.position, mini(survivors, 6))
	title_card.call("show_zone", Depth.biome.id)


func _ascend_up_current() -> void:
	var t := Depth.current_tier
	var s := Depth.current_sublevel
	if s > 0:
		s -= 1
	elif t > 1:
		t -= 1
		s = WorldLawsScript.sublevel_count(t) - 1
	else:
		return
	Depth.set_sublevel(t, s, true)
	var arrival := Vector2.ZERO
	if Game.layout != null:
		if Game.layout.has_station:
			arrival = Game.station_pos + Vector2(0, 14.0 * AbyssField.PX_PER_M)
		elif not Game.layout.dive_trenches.is_empty():
			arrival = (Game.layout.dive_trenches[0].mouth as Vector2) * AbyssField.PX_PER_M
	sub.position = arrival
	sub.set("velocity", Vector2.ZERO)
	deposits.call("regenerate")
	Audio.play_sfx("up_current", 0.03, 0.0)
	title_card.call("show_zone", Depth.biome.id)


func _process(_delta: float) -> void:
	var in_descent := bool(descent_mode and descent_mode.get("active"))
	var modal := Game.docked or (fitting_screen != null and fitting_screen.visible)
	if not modal and not in_descent and sub and not bool(phase_lock.get("active")):
		var portal: Dictionary = trench_markers.call("nearest_portal", sub.position)
		if not portal.is_empty():
			var kind := str(portal.get("kind", ""))
			if kind in ["dive", "great"] and Input.is_action_just_pressed("dive"):
				descent_mode.call("start_descent", portal, Depth.current_tier, Depth.current_sublevel)
			elif kind == "up" and Input.is_action_just_pressed("ascend"):
				_ascend_up_current()

	var p := ""
	if not in_descent:
		p = phase_lock.call("prompt")
		if p == "":
			p = station.call("prompt")
		if p == "":
			p = trench_markers.call("prompt", sub.position)
	prompt_label.text = p

	var cu: Array = Game.cove_uniforms()
	abyss_mat.set_shader_parameter("fd_oct_off", AbyssField.octave_offsets(Depth.zoom_log, Game.seed_key(), Game.tide_key()))
	abyss_mat.set_shader_parameter("seed", Game.seed_key())
	abyss_mat.set_shader_parameter("t_reef", Depth.reef_time)
	if abyss_mat.get_shader_parameter("channel_tex") == null:
		abyss_mat.set_shader_parameter("channel_tex", Game.channels.texture)
	abyss_mat.set_shader_parameter("tide", Game.tide_key())
	abyss_mat.set_shader_parameter("clear_pts", cu[0])
	abyss_mat.set_shader_parameter("clear_amp", cu[1])
	abyss_mat.set_shader_parameter("clear_n", cu[2])
	var zf := floorf(Depth.zoom_log)
	abyss_mat.set_shader_parameter("t", Depth.time)
	abyss_mat.set_shader_parameter("cam", camera.get_screen_center_position() / AbyssField.UNIT)
	abyss_mat.set_shader_parameter("map_r", AbyssField.R_UNITS)
	abyss_mat.set_shader_parameter("z_floor", zf)
	abyss_mat.set_shader_parameter("z_fract", Depth.zoom_log - zf)
	abyss_mat.set_shader_parameter("warp_amt", Depth.warp_amt)
	abyss_mat.set_shader_parameter("ridge_mix", Depth.ridge_mix)
	abyss_mat.set_shader_parameter("threshold", Depth.reef_threshold)
	abyss_mat.set_shader_parameter("julia_c", Depth.julia_c)
	abyss_mat.set_shader_parameter("fd_persist", Depth.persist)
	abyss_mat.set_shader_parameter("fd_macro_gain", Depth.macro_gain)
	abyss_mat.set_shader_parameter("fd_aniso", Depth.aniso)
	abyss_mat.set_shader_parameter("fd_rect_mix", Depth.rect_mix)
	abyss_mat.set_shader_parameter("fd_hex_mix", Depth.hex_mix)
	abyss_mat.set_shader_parameter("fd_cantor_mix", Depth.cantor_mix)
	abyss_mat.set_shader_parameter("fd_spiral_amt", Depth.spiral_amt)
	abyss_mat.set_shader_parameter("fd_radial_amt", Depth.radial_amt)
	abyss_mat.set_shader_parameter("fd_density_bias", Depth.density_bias)
	var b: BiomeDefScript = Depth.biome
	abyss_mat.set_shader_parameter("col_water", Vector3(b.water.r, b.water.g, b.water.b))
	abyss_mat.set_shader_parameter("col_water_deep", Vector3(b.deep_water.r, b.deep_water.g, b.deep_water.b))
	abyss_mat.set_shader_parameter("col_reef_shadow", Vector3(b.reef_shadow.r, b.reef_shadow.g, b.reef_shadow.b))
	abyss_mat.set_shader_parameter("col_reef", Vector3(b.reef.r, b.reef.g, b.reef.b))
	abyss_mat.set_shader_parameter("col_rim", Vector3(b.rim.r, b.rim.g, b.rim.b))
	abyss_mat.set_shader_parameter("col_highlight", Vector3(b.highlight.r, b.highlight.g, b.highlight.b))
	abyss_mat.set_shader_parameter("view_size", get_viewport_rect().size / PIXEL_SHRINK)
	abyss_mat.set_shader_parameter("sonar_pos", sonar.call("field_pos"))
	abyss_mat.set_shader_parameter("sonar_r", sonar.call("field_radius"))
	abyss_mat.set_shader_parameter("sonar_a", float(sonar.get("alpha")))
