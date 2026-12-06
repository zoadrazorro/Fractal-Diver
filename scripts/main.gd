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
const HabitationPodsScript := preload("res://scripts/world/habitation_pods.gd")
const KrillScript := preload("res://scripts/creatures/krill_swarm.gd")
const SierpinskiRayScript := preload("res://scripts/creatures/sierpinski_ray.gd")
const MengerCubeScript := preload("res://scripts/creatures/menger_cube.gd")
const JuliaAnglerScript := preload("res://scripts/creatures/julia_angler.gd")
const CantorJellyScript := preload("res://scripts/creatures/cantor_jelly.gd")
const HilbertEelScript := preload("res://scripts/creatures/hilbert_eel.gd")
const ApollonianGrouperScript := preload("res://scripts/creatures/apollonian_grouper.gd")
const BayesianBarracudaScript := preload("res://scripts/creatures/bayesian_barracuda.gd")
const Tier3FaunaScript := preload("res://scripts/creatures/tier3_fauna.gd")
const Tier4FaunaScript := preload("res://scripts/creatures/tier4_fauna.gd")
const Tier34MinibossesScript := preload("res://scripts/creatures/tier3_4_minibosses.gd")
const DeepBossesScript := preload("res://scripts/creatures/deep_bosses.gd")
const TheDiverBelowScript := preload("res://scripts/creatures/the_diver_below.gd")
const AlephBossScript := preload("res://scripts/creatures/aleph_boss.gd")
const NpcDiverScript := preload("res://scripts/creatures/npc_diver.gd")
const LootDropsScript := preload("res://scripts/world/loot_drops.gd")
const WeaponsScript := preload("res://scripts/player/weapons.gd")
const PilotfishScript := preload("res://scripts/player/pilotfish.gd")
const PhaseLockScript := preload("res://scripts/player/phase_lock.gd")
const DockScreenScript := preload("res://scripts/ui/dock_screen.gd")
const FittingScreenScript := preload("res://scripts/ui/fitting_screen.gd")
const InventoryScreenScript := preload("res://scripts/ui/inventory_screen.gd")
const AgentMissionScript := preload("res://scripts/ui/agent_mission.gd")
const NpcCommsScript := preload("res://scripts/ui/npc_comms.gd")
const MainMenuScript := preload("res://scripts/ui/main_menu.gd")
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")
const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const ArtifactControllerScript := preload("res://scripts/world/artifact_controller.gd")
const AlephNullRunScript := preload("res://scripts/world/aleph_null_run.gd")
const ReliquaryArchiveScreenScript := preload("res://scripts/ui/reliquary_archive_screen.gd")
const AtlasScreenScript := preload("res://scripts/ui/atlas_screen.gd")

const PIXEL_SHRINK := 4   # 1920x1080 -> 480x270 fractal
const WARP_SPOOL_S := 10.0

var abyss_mat: ShaderMaterial
var sub: Node2D
var sonar: Node2D
var title_card: Control
var camera: Camera2D
var deposits: Node2D
var station: Node2D
var habitation_pods: Node2D
var trench_markers: Node2D
var descent_mode: Node2D
var artifact_ctrl: Node2D
var krill: Node2D
var grouper: Node2D
var barracuda: Node2D
var tier3_fauna: Node2D
var tier4_fauna: Node2D
var tier34_minibosses: Node2D
var deep_bosses: Node2D
var the_diver_below: Node2D
var aleph_boss: Node2D
var npc_divers: Node2D
var loot_drops: Node2D
var enemy_nodes: Array[Node2D] = []
var weapons: Node2D
var pilotfish: Node2D
var phase_lock: Control
var dock_screen: Control
var fitting_screen: Control
var inventory_screen: Control
var reliquary_screen: Control
var atlas_screen: Control
var agent_mission: Control
var npc_comms: Control
var main_menu: Control
var depth_meter: Label
var prompt_label: Label
var warp_spool_t := -1.0
var _warp_dmg_snap := 0.0
var _chart_sample_t := 0.0
var _crt_rect: ColorRect
var _crt_mat: ShaderMaterial
var seed_arena: Dictionary = {}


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
	habitation_pods = HabitationPodsScript.new()
	add_child(habitation_pods)
	deposits = DepositsScript.new()
	add_child(deposits)
	loot_drops = LootDropsScript.new()
	add_child(loot_drops)

	krill = KrillScript.new()
	add_child(krill)
	enemy_nodes = [krill]
	for escript in [
		CantorJellyScript, SierpinskiRayScript, MengerCubeScript, JuliaAnglerScript,
		HilbertEelScript, ApollonianGrouperScript, BayesianBarracudaScript,
		Tier3FaunaScript, Tier4FaunaScript, Tier34MinibossesScript, DeepBossesScript,
		TheDiverBelowScript, AlephBossScript,
	]:
		var emgr: Node2D = escript.new()
		add_child(emgr)
		enemy_nodes.append(emgr)
		if escript == ApollonianGrouperScript:
			grouper = emgr
		elif escript == BayesianBarracudaScript:
			barracuda = emgr
		elif escript == Tier3FaunaScript:
			tier3_fauna = emgr
		elif escript == Tier4FaunaScript:
			tier4_fauna = emgr
		elif escript == Tier34MinibossesScript:
			tier34_minibosses = emgr
		elif escript == DeepBossesScript:
			deep_bosses = emgr
		elif escript == TheDiverBelowScript:
			the_diver_below = emgr
		elif escript == AlephBossScript:
			aleph_boss = emgr

	npc_divers = NpcDiverScript.new()
	add_child(npc_divers)

	var bubbles: Node2D = BubblesScript.new()
	add_child(bubbles)
	sonar = SonarScript.new()
	add_child(sonar)
	sub = SubScript.new()
	add_child(sub)
	descent_mode = DescentModeScript.new()
	add_child(descent_mode)
	artifact_ctrl = ArtifactControllerScript.new()
	add_child(artifact_ctrl)
	weapons = WeaponsScript.new()
	add_child(weapons)
	pilotfish = PilotfishScript.new()
	add_child(pilotfish)
	camera = Camera2D.new()   # rigid follow; the sub's own inertia does the smoothing
	sub.add_child(camera)
	camera.make_current()

	bubbles.set("sub", sub)
	sonar.set("sub", sub)
	sonar.set("enemy_nodes", enemy_nodes)
	deposits.set("sonar", sonar)
	deposits.set("sub", sub)
	loot_drops.set("sub", sub)
	station.set("sub", sub)
	habitation_pods.set("sub", sub)
	trench_markers.set("sub", sub)
	descent_mode.set("sub", sub)
	descent_mode.set("camera", camera)
	for emgr in enemy_nodes:
		emgr.set("sub", sub)
		emgr.set("loot_drops", loot_drops)
	npc_divers.set("sub", sub)
	npc_divers.set("sonar", sonar)
	npc_divers.set("loot_drops", loot_drops)
	npc_divers.set("grouper_node", grouper)
	weapons.set("sub", sub)
	weapons.set("krill", krill)
	weapons.set("enemy_nodes", enemy_nodes)
	weapons.set("npc_divers", npc_divers)
	weapons.set("deep_bosses", deep_bosses)
	pilotfish.set("sub", sub)
	pilotfish.set("krill", krill)
	pilotfish.set("enemy_nodes", enemy_nodes)
	pilotfish.set("deposits", deposits)

	sub.connect("died", _on_died)
	station.connect("dock_requested", _on_dock)
	habitation_pods.connect("dock_requested", _on_pod_dock)
	descent_mode.connect("descent_finished", _on_descent_finished)
	artifact_ctrl.connect("dive_ended", _on_artifact_dive_ended)
	if the_diver_below != null:
		the_diver_below.connect("phase_changed", _on_seed_phase_changed)
		the_diver_below.connect("seed_boss_defeated", _on_seed_boss_defeated)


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
	habitation_pods.set("lock", phase_lock)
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
	dock_screen.set("sub", sub)
	dock_screen.connect("undocked", func() -> void:
		if sub and sub.has_method("refresh_fitting"):
			sub.call("refresh_fitting")
	)
	fitting_screen = FittingScreenScript.new()
	fitting_screen.set("sub", sub)
	fitting_screen.connect("fitting_changed", func() -> void:
		if sub and sub.has_method("refresh_fitting"):
			sub.call("refresh_fitting")
	)
	agent_mission = AgentMissionScript.new()
	agent_mission.set("sub", sub)
	agent_mission.set("krill", krill)
	agent_mission.set("fitting_screen", fitting_screen)
	npc_comms = NpcCommsScript.new()
	npc_comms.set("sub", sub)
	npc_comms.set("grouper_node", grouper)
	npc_comms.set("trench_markers", trench_markers)
	npc_divers.connect("hail_requested", func(d: Dictionary) -> void:
		npc_comms.call("open_for", d)
	)
	main_menu = MainMenuScript.new()
	main_menu.connect("slot_started", _on_slot_started)
	dock_screen.connect("main_menu_requested", func() -> void:
		main_menu.call("open_menu")
	)
	inventory_screen = InventoryScreenScript.new()
	inventory_screen.set("sub", sub)
	inventory_screen.connect("dive_artifact_requested", func(idx: int) -> void:
		inventory_screen.call("close")
		if artifact_ctrl != null:
			artifact_ctrl.call("begin_artifact_run", idx, false)
	)
	reliquary_screen = ReliquaryArchiveScreenScript.new()
	atlas_screen = AtlasScreenScript.new()
	atlas_screen.set("sub", sub)
	atlas_screen.set("deposits", deposits)
	var rel_blk: Array[Control] = [dock_screen, fitting_screen, inventory_screen, atlas_screen, npc_comms, main_menu]
	reliquary_screen.set("blocked_nodes", rel_blk)
	var atl_blk: Array[Control] = [dock_screen, fitting_screen, inventory_screen, reliquary_screen, npc_comms, main_menu]
	atlas_screen.set("blocked_nodes", atl_blk)
	reliquary_screen.connect("aleph_run_requested", func() -> void:
		if artifact_ctrl != null and artifact_ctrl.has_method("begin_aleph_null_run"):
			var res: Dictionary = artifact_ctrl.call("begin_aleph_null_run")
			if bool(res.get("ok", false)) and Audio.has_method("set_music_state"):
				Audio.call("set_music_state", "aleph_null")
	)
	reliquary_screen.connect("singularity_tier_warp_requested", _on_singularity_tier_warp)
	reliquary_screen.connect("singularity_artifact_warp_requested", _on_singularity_artifact_warp)
	reliquary_screen.connect("ng_plus_requested", _on_ng_plus_requested)
	var blk: Array[Control] = [dock_screen, fitting_screen, npc_comms, main_menu, reliquary_screen, atlas_screen]
	inventory_screen.set("blocked_nodes", blk)
	depth_meter.set("main_ref", self)
	depth_meter.set("artifact_ctrl", artifact_ctrl)
	# The zone title card sits over the HUD but under every panel, so opening the
	# inventory, fitting, comms or dock mid-reveal never hides the panel's text.
	title_card = TitleCardScript.new()
	artifact_ctrl.set("sub", sub)
	artifact_ctrl.set("deposits", deposits)
	artifact_ctrl.set("loot_drops", loot_drops)
	artifact_ctrl.set("dock_screen", dock_screen)
	artifact_ctrl.set("title_card", title_card)
	artifact_ctrl.set("enemy_nodes", enemy_nodes)
	artifact_ctrl.set("grouper_node", grouper)
	artifact_ctrl.set("barracuda_node", barracuda)
	artifact_ctrl.set("deep_bosses", deep_bosses)
	artifact_ctrl.set("aleph_boss", aleph_boss)
	layer.add_child(title_card)
	layer.add_child(agent_mission)
	layer.add_child(dock_screen)
	layer.add_child(fitting_screen)
	layer.add_child(inventory_screen)
	layer.add_child(atlas_screen)
	layer.add_child(reliquary_screen)
	layer.add_child(npc_comms)
	layer.add_child(main_menu)


func _build_crt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_crt_rect = ColorRect.new()
	_crt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crt_mat = ShaderMaterial.new()
	_crt_mat.shader = CrtShader
	_crt_rect.material = _crt_mat
	layer.add_child(_crt_rect)
	if Game.has_signal("accessibility_changed") and not Game.is_connected("accessibility_changed", _apply_accessibility):
		Game.connect("accessibility_changed", _apply_accessibility)
	_apply_accessibility()


func _apply_accessibility() -> void:
	if _crt_rect != null:
		_crt_rect.visible = Game.crt_enabled
	if _crt_mat != null:
		var k := clampf(Game.crt_intensity, 0.0, 1.0)
		_crt_mat.set_shader_parameter("curvature", 0.05 * k)
		_crt_mat.set_shader_parameter("scanline", 0.20 * k)
		_crt_mat.set_shader_parameter("aberration", 1.40 * k)
		_crt_mat.set_shader_parameter("bloom", 0.60 * k)
		_crt_mat.set_shader_parameter("vignette", 0.40 * k)
	if prompt_label != null:
		prompt_label.add_theme_color_override("font_color", Palette.FOAM if Game.high_contrast_hud else Palette.AMBER)
		prompt_label.add_theme_font_size_override("font_size", roundi(20.0 * Game.font_scale))


func _on_slot_started(_slot_idx: int, _is_new: bool) -> void:
	warp_spool_t = -1.0
	if loot_drops and loot_drops.has_method("clear_drops"):
		loot_drops.call("clear_drops")
	var st_sub := WorldLawsScript.station_sublevel(Depth.current_tier)
	var arrival := Vector2.ZERO
	if Game.layout != null and Game.layout.has_station:
		arrival = Game.station_pos + Vector2(0, 14.0 * AbyssField.PX_PER_M)
	elif Game.layout != null and not Game.layout.dive_trenches.is_empty():
		arrival = (Game.layout.dive_trenches[0].mouth as Vector2) * AbyssField.PX_PER_M
	if sub:
		sub.call("refresh_fitting")
		sub.call("respawn_at", arrival)
	if deposits and deposits.has_method("regenerate"):
		deposits.call("regenerate")
	if krill:
		krill.get("krill").clear()
	for emgr in enemy_nodes:
		if emgr != krill and emgr.get("enemies") is Array:
			(emgr.get("enemies") as Array).clear()
	if npc_divers and npc_divers.has_method("_respawn_for_disc"):
		npc_divers.call("_respawn_for_disc")
	if agent_mission and agent_mission.has_method("sync_with_game"):
		agent_mission.call("sync_with_game")
	seed_arena = {}
	if camera != null:
		camera.zoom = Vector2.ONE
	if Depth.current_sublevel == st_sub and Depth.biome != null:
		title_card.call("show_zone", Depth.biome.id)
	_check_enter_the_seed()


func _on_dock() -> void:
	warp_spool_t = -1.0
	if camera != null:
		camera.zoom = Vector2.ONE
	var s: Dictionary = Game.finish_expedition("docked")
	sub.call("repair_full")
	title_card.call("dismiss")
	dock_screen.call("open", s)


func _on_pod_dock(pod: Dictionary) -> void:
	warp_spool_t = -1.0
	Game.dock_pod(pod)
	title_card.call("dismiss")
	dock_screen.call("open_pod", pod)


func _on_died() -> void:
	warp_spool_t = -1.0
	if descent_mode and bool(descent_mode.get("active")):
		descent_mode.call("_cleanup_inactive")
	if Game.has_method("in_artifact") and Game.in_artifact() and artifact_ctrl != null:
		if bool(artifact_ctrl.call("restore_from_beacon")):
			sub.call("refresh_fitting")
			sub.call("repair_full")
			return
	var s: Dictionary = Game.finish_expedition("died")
	var st_sub: int = WorldLawsScript.station_sublevel(Depth.current_tier)
	if Depth.current_sublevel != st_sub:
		Depth.set_sublevel(Depth.current_tier, st_sub, true)
		deposits.call("regenerate")
	if loot_drops and loot_drops.has_method("clear_drops"):
		loot_drops.call("clear_drops")
	sub.call("refresh_fitting")
	sub.call("respawn_at", Game.station_pos + Vector2(0, 14.0 * AbyssField.PX_PER_M))
	title_card.call("dismiss")
	dock_screen.call("open", s)


func _on_descent_finished(target_tier: int, target_sublevel: int, lane: int, survivors: int, clean: bool) -> void:
	Depth.set_sublevel(target_tier, target_sublevel, true)
	AgentSystemScript.record_event("reach_tier", target_tier, true)
	AgentSystemScript.record_event("descent", 1)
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
	Game.add_xp(50 * target_tier if clean else 30 * target_tier, "descent")
	if bool(descent_mode.get("warden_breached")):
		Game.add_xp(120 * target_tier, "warden_clear")
		if loot_drops and loot_drops.has_method("spawn_module"):
			loot_drops.call("spawn_module", sub.position + Vector2(64.0, 0.0), target_tier, "rare", false)
	if clean:
		Game.qbits += 50 * target_tier
		Game.qbits_changed.emit(Game.qbits)
		Game.add_crystal(target_tier, 1)
		Audio.play_sfx("crystal_drop", 0.02, 0.0)
	if survivors > 0:
		krill.call("spawn_near", sub.position, mini(survivors, 6))
	if loot_drops != null and loot_drops.has_method("spawn_cryptic_figure"):
		var f_id := ""
		if Game.has_method("collect_figure"):
			# Spawn an uncollected Tier abyss figure near deep landings (Tier II+).
			if target_tier >= 2:
				loot_drops.call("spawn_cryptic_figure", arrival + Vector2(-42.0, 28.0), f_id, target_tier, "abyss")
	title_card.call("show_zone", Depth.biome.id)
	_check_enter_the_seed()


func _ascend_up_current() -> void:
	seed_arena = {}
	if camera != null:
		camera.zoom = Vector2.ONE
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


func _on_artifact_dive_ended(outcome: String, detail: Dictionary) -> void:
	Depth.set_sublevel(Game.current_tier, Game.current_sublevel, true)
	var ret_pos: Vector2 = detail.get("return_pos", Game.station_pos + Vector2(0, 14.0 * AbyssField.PX_PER_M))
	if outcome in ["extracted", "clean_done"]:
		var dt := maxi(1, int(detail.get("tier", Game.current_tier)))
		if Game.has_method("collect_figure_by_category"):
			Game.call("collect_figure_by_category", "artifact", dt, Game.world_seed + dt * 31)
		if Game.has_method("unlock_next_lore_for_tier"):
			Game.call("unlock_next_lore_for_tier", dt)
	if sub != null:
		sub.call("refresh_fitting")
		sub.call("repair_full")
		sub.call("respawn_at", ret_pos)
	if deposits != null and deposits.has_method("regenerate"):
		deposits.call("regenerate")
	if loot_drops != null and loot_drops.has_method("clear_drops"):
		loot_drops.call("clear_drops")
	if title_card != null and Depth.biome != null:
		title_card.call("show_zone", Depth.biome.id)
	_check_enter_the_seed()


func _check_enter_the_seed() -> void:
	if Game.has_method("in_artifact") and Game.in_artifact():
		return
	var k := WorldLawsScript.tier_in_cycle(Depth.current_tier)
	if k != 5 or Depth.current_sublevel < 2:
		seed_arena = {}
		if camera != null:
			camera.zoom = Vector2.ONE
		return
	seed_arena = AlephNullRunScript.build_seed_arena(Game.world_seed, Game.ng_cycle)
	var bio: BiomeDef = seed_arena.get("biome") as BiomeDef
	if bio != null:
		Depth.apply_external_biome(bio, Depth.current_tier, Depth.current_sublevel)
	if loot_drops != null and loot_drops.has_method("spawn_cryptic_figure"):
		var raw_figs: Variant = seed_arena.get("cryptic_figures", [])
		if raw_figs is Array:
			for fg in (raw_figs as Array):
				if fg is Dictionary:
					var fid := str((fg as Dictionary).get("id", ""))
					if fid != "" and not Game.collected_figures.has(fid):
						var pos_px: Vector2 = ((fg as Dictionary).get("pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
						loot_drops.call("spawn_cryptic_figure", pos_px, fid, 6, "seed")
	if the_diver_below != null and not bool(the_diver_below.call("has_active_seed")):
		var altar_px: Vector2 = (seed_arena.get("altar_pos_m", Vector2.ZERO) as Vector2) * AbyssField.PX_PER_M
		the_diver_below.call("spawn_seed_boss", altar_px, Depth.current_tier)
	if Audio.has_method("set_music_state"):
		Audio.call("set_music_state", "seed_boss")


func _on_seed_phase_changed(phase: int, _label: String) -> void:
	if camera != null:
		camera.zoom = Vector2(1.22, 1.22) if phase >= 3 else Vector2.ONE
	if title_card != null:
		var zid := "seed_phase_%d" % phase
		if phase >= 3:
			ZoneTitles.register_artifact_title(zid, "RECURSION DETECTED", "Phase III — Sub-pixel Collapse Imminent")
		elif phase == 2:
			ZoneTitles.register_artifact_title(zid, "PHASE II :: MIRROR", "The Diver Below adapts your fitted ordnance")
		else:
			ZoneTitles.register_artifact_title(zid, "PHASE I :: ECHO", "It answers your sonar in inverted symmetry")
		title_card.call("show_zone", zid)


func _on_seed_boss_defeated() -> void:
	if camera != null:
		camera.zoom = Vector2.ONE
	if Game.has_method("complete_seed_boss"):
		Game.call("complete_seed_boss")
	Audio.on_seed_boss_defeated()
	var order := maxi(2, Game.ng_cycle + 2)
	if title_card != null:
		var zid := "seed_victory_%d" % order
		ZoneTitles.register_artifact_title(zid, "OCEANIC FRACTAL ABYSS :: ORDER %d" % order,
				"The Seed conquered. Open Codex [K] -> SINGULARITY / NG+ to Begin Recursion.")
		title_card.call("show_zone", zid)


func _on_singularity_tier_warp(target_tier: int) -> void:
	if not Game.has_method("singularity_warp_to_tier"):
		return
	var res: Dictionary = Game.call("singularity_warp_to_tier", target_tier)
	if not bool(res.get("ok", false)):
		return
	var st_sub := WorldLawsScript.station_sublevel(target_tier)
	Depth.set_sublevel(target_tier, st_sub, true)
	var arrival := Game.station_pos + Vector2(0.0, 14.0 * AbyssField.PX_PER_M)
	if sub != null:
		sub.call("respawn_at", arrival)
	if deposits != null and deposits.has_method("regenerate"):
		deposits.call("regenerate")
	Audio.play_cue("jump_gate", 0.02, 0.0)
	Audio.play_sfx("singularity_warp", 0.03, 0.0)
	if title_card != null and Depth.biome != null:
		title_card.call("show_zone", Depth.biome.id)


func _on_singularity_artifact_warp(art_idx: int) -> void:
	if not Game.has_method("singularity_warp_to_artifact"):
		return
	var res: Dictionary = Game.call("singularity_warp_to_artifact", art_idx)
	if bool(res.get("ok", false)) and artifact_ctrl != null:
		Audio.play_sfx("singularity_warp", 0.03, 0.0)
		artifact_ctrl.call("begin_artifact_run", art_idx, false)


func _on_ng_plus_requested() -> void:
	if not Game.has_method("start_ng_plus"):
		return
	var res: Dictionary = Game.call("start_ng_plus")
	if not bool(res.get("ok", false)):
		return
	seed_arena = {}
	if camera != null:
		camera.zoom = Vector2.ONE
	Depth.set_sublevel(1, WorldLawsScript.station_sublevel(1), true)
	var arrival := Game.station_pos + Vector2(0.0, 14.0 * AbyssField.PX_PER_M)
	if sub != null:
		sub.call("refresh_fitting")
		sub.call("repair_full")
		sub.call("respawn_at", arrival)
	if deposits != null and deposits.has_method("regenerate"):
		deposits.call("regenerate")
	if loot_drops != null and loot_drops.has_method("clear_drops"):
		loot_drops.call("clear_drops")
	var order := Game.ng_cycle + 1
	if title_card != null:
		var zid := "ng_plus_cycle_%d" % order
		ZoneTitles.register_artifact_title(zid, "RECURSION :: CYCLE %d" % order,
				"Primeite^%d awakens · Tiers VI-X unsealed" % order)
		title_card.call("show_zone", zid)


func _process(delta: float) -> void:
	var in_descent := bool(descent_mode and descent_mode.get("active"))
	var in_art := Game.has_method("in_artifact") and Game.in_artifact()
	for abyss_prop in [station, habitation_pods, trench_markers, npc_divers]:
		if abyss_prop != null:
			abyss_prop.visible = not in_art
	var modal := Game.docked or (fitting_screen != null and fitting_screen.visible) or (inventory_screen != null and inventory_screen.visible) or (atlas_screen != null and atlas_screen.visible) or (reliquary_screen != null and reliquary_screen.visible) or (npc_comms != null and npc_comms.visible) or (main_menu != null and main_menu.visible)
	if not modal and not in_descent and sub and not bool(phase_lock.get("active")):
		if not in_art:
			_chart_sample_t += delta
			if _chart_sample_t >= 0.35:
				_chart_sample_t = 0.0
				Game.record_chart_sample(Depth.current_tier, Depth.current_sublevel, sub.position)
			var portal: Dictionary = trench_markers.call("nearest_portal", sub.position)
			if not portal.is_empty():
				var kind := str(portal.get("kind", ""))
				if kind in ["dive", "great"] and Input.is_action_just_pressed("dive"):
					descent_mode.call("start_descent", portal, Depth.current_tier, Depth.current_sublevel)
				elif kind == "up" and Input.is_action_just_pressed("ascend"):
					_ascend_up_current()

		# In-flight Module Hotkeys [1..5] & Overdrive [Ctrl + 1..5] (GDD §21.1).
		var ctrl_held := Input.is_action_pressed("overdrive_modifier")
		for hk in range(1, 6):
			if Input.is_action_just_pressed(StringName("choice_%d" % hk)):
				Game.activate_module_hotkey(hk, ctrl_held)
				if ctrl_held:
					Audio.play_sfx("overdrive_burst", 0.04, 0.0)

		# Charge Cell quick refill ([C]).
		if Input.is_action_pressed("use_charge_cell") and int(Game.consumables.get("charge_cell", 0)) > 0:
			var cur_c := float(sub.get("charge"))
			var max_c := float(sub.get("max_charge"))
			if cur_c < max_c - 5.0:
				Game.consumables["charge_cell"] = int(Game.consumables.get("charge_cell", 0)) - 1
				sub.set("charge", max_c)
				Game.inventory_changed.emit()

		# 10 s Warp Home spool ([T]) to current tier's registered Station (§4.4).
		var has_st := not in_art and (Game.layout == null or Game.layout.has_station)
		if warp_spool_t < 0.0:
			if Input.is_action_pressed("warp_home") and has_st and sub.position.distance_to(Game.station_pos) > 360.0:
				warp_spool_t = WARP_SPOOL_S
				_warp_dmg_snap = float(Game.stats.get("damage_taken", 0.0))
		else:
			if float(Game.stats.get("damage_taken", 0.0)) > _warp_dmg_snap + 0.1 or not has_st:
				warp_spool_t = -1.0   # interrupted by damage
			else:
				warp_spool_t -= delta
				if warp_spool_t <= 0.0:
					warp_spool_t = -1.0
					sub.position = Game.station_pos + Vector2(0.0, 14.0 * AbyssField.PX_PER_M)
					sub.set("velocity", Vector2.ZERO)
					Audio.play_sfx("up_current", 0.02, 0.0)
	else:
		warp_spool_t = -1.0

	if not modal and sub:
		var st_dist_m := int(round(sub.position.distance_to(Game.station_pos) / AbyssField.PX_PER_M))
		AgentSystemScript.record_event("explore_dist", st_dist_m, true)

	var p := ""
	if not in_descent and not modal:
		if in_art and artifact_ctrl != null:
			p = str(artifact_ctrl.call("prompt", sub.position))
		elif npc_divers != null:
			p = str(npc_divers.call("prompt", sub.position))
		if p == "":
			p = phase_lock.call("prompt")
		if not in_art:
			if p == "":
				p = station.call("prompt")
			if p == "":
				p = habitation_pods.call("prompt")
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
	abyss_mat.set_shader_parameter("fd_cell_mix", Depth.cell_mix)
	var b: BiomeDefScript = Depth.biome
	abyss_mat.set_shader_parameter("surface_style", b.surface_index())
	abyss_mat.set_shader_parameter("julia_amt", b.julia_amt)
	abyss_mat.set_shader_parameter("caustics", b.caustics)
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
