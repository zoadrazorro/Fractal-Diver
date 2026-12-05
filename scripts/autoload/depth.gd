extends Node
## Depth is the single source of truth for "how deep are we".
## Depth drives tier/sublevel addressing, biome morphology, biome palette, and difficulty.

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const BiomeDefScript := preload("res://scripts/world/biome_def.gd")

signal band_changed(band: int)
signal sublevel_changed(tier: int, sublevel: int, biome: BiomeDefScript)

const METERS_PER_ZOOM := 400.0      # one zoom octave = 400 m of depth
const BAND_SIZE := 1.5              # zoom octaves per depth band (600 m)
const AUTO_DIVE_RATE := 0.0         # the Abyss holds still unless you dive
const DIVE_RATE := 0.06             # octaves / s at full dive input (~24 m/s)
const ZOOM_CENTER := Vector2.ZERO   # the Eye: diving zooms toward map centre
const TIER_FLOORS := [1000.0, 2500.0, 4500.0, 7000.0]   # GDD §4.1 (Cycle 0)

var zoom_log := 1.0                 # 400 m -> Tier I Mid (Station Primus)
var last_dz := 0.0
var dive_input := 0.0               # -1 (ascend) .. 1 (dive); written by the sub
var dive_enabled := false           # M2 slice: diving happens only inside Dive Trenches
var time := 0.0
## Reef shapes breathe on a much slower clock than the currents, so walls
## hold still while you navigate. Shader gets the same value as t_reef.
const REEF_TIME_SCALE := 0.1
var reef_time: float:
	get:
		return time * REEF_TIME_SCALE
var band := 0

var current_tier := 1
var current_sublevel := 1
var biome: BiomeDefScript = BiomeDefScript.for_sublevel(1, 1)

# Active biome morphology & look (kept synced with `biome`).
var warp_amt := 0.18
var ridge_mix := 0.35
var reef_threshold := 0.565
var persist := 0.68
var macro_gain := 0.16
var aniso := Vector2.ONE
var rect_mix := 0.0
var hex_mix := 0.0
var cantor_mix := 0.0
var spiral_amt := 0.0
var radial_amt := 0.0
var density_bias := 0.0
var cell_mix := 0.0
var julia_c := Vector2(-0.8, 0.156)
var tint := Color(1, 1, 1)

var depth_m: float:
	get:
		return zoom_log * METERS_PER_ZOOM


func _ready() -> void:
	_apply_biome(BiomeDefScript.for_sublevel(current_tier, current_sublevel))


func _process(delta: float) -> void:
	time += delta
	var rate := AUTO_DIVE_RATE + (dive_input * DIVE_RATE if dive_enabled else 0.0)
	var prev := zoom_log
	zoom_log = maxf(0.0, zoom_log + rate * delta)
	last_dz = zoom_log - prev
	if dive_enabled and absf(last_dz) > 1e-6:
		var loc: Dictionary = WorldLawsScript.location_at_depth(depth_m)
		if loc.tier != current_tier or loc.sublevel != current_sublevel:
			current_tier = loc.tier
			current_sublevel = loc.sublevel
			_apply_biome(BiomeDefScript.for_sublevel(current_tier, current_sublevel))
			sublevel_changed.emit(current_tier, current_sublevel, biome)
	var b := int(floor(zoom_log / BAND_SIZE))
	if b != band:
		band = b
		band_changed.emit(b)


## Jump directly to a specific (tier, sublevel) disc and rebuild its channel layout.
func set_sublevel(t: int, s: int, rebuild_world: bool = true) -> void:
	current_tier = maxi(1, t)
	current_sublevel = clampi(s, 0, WorldLawsScript.sublevel_count(current_tier) - 1)
	var d: float = WorldLawsScript.station_depth_m(current_tier) if current_sublevel == WorldLawsScript.station_sublevel(current_tier) \
		else WorldLawsScript.sublevel_mid_depth(current_tier, current_sublevel)
	zoom_log = d / METERS_PER_ZOOM
	last_dz = 0.0
	_apply_biome(BiomeDefScript.for_sublevel(current_tier, current_sublevel))
	if rebuild_world:
		Game.build_disc(current_tier, current_sublevel)
	sublevel_changed.emit(current_tier, current_sublevel, biome)


## Apply a custom BiomeDef for procedural Artifact Dive strata (without touching Abyss Disc layout).
func apply_external_biome(b: BiomeDefScript, ext_tier: int, _ext_sub: int = 0) -> void:
	if b == null:
		return
	current_tier = maxi(1, ext_tier)
	_apply_biome(b)
	sublevel_changed.emit(current_tier, current_sublevel, biome)


func _apply_biome(b: BiomeDefScript) -> void:
	biome = b
	warp_amt = b.warp_amt
	ridge_mix = b.ridge_mix
	reef_threshold = b.reef_threshold
	persist = b.persist
	macro_gain = b.macro_gain
	aniso = b.aniso
	rect_mix = b.rect_mix
	hex_mix = b.hex_mix
	cantor_mix = b.cantor_mix
	spiral_amt = b.spiral_amt
	radial_amt = b.radial_amt
	density_bias = b.density_bias
	cell_mix = b.cell_mix
	julia_c = b.julia_c


## Return the BiomeDef for the next deeper sublevel (or next tier's first sublevel).
func next_biome() -> BiomeDefScript:
	var n_sub: int = WorldLawsScript.sublevel_count(current_tier)
	var b: BiomeDefScript = null
	if current_sublevel + 1 < n_sub:
		b = BiomeDefScript.for_sublevel(current_tier, current_sublevel + 1)
	else:
		b = BiomeDefScript.for_sublevel(current_tier + 1, 0)
	return b if b != null else biome


## Unbounded difficulty scalar: 0 at the surface, +1 per 1000 m.
func difficulty() -> float:
	return depth_m / 1000.0


## Global Abyss tier (1 .. infinity) at the current depth, per GDD §4.1 & §20.
func tier() -> int:
	return WorldLawsScript.location_at_depth(depth_m).tier


func zoom_factor() -> float:
	return pow(2.0, last_dz)


## World-space rectangle currently on screen.
func view_rect() -> Rect2:
	var vp := get_viewport()
	var inv := vp.get_canvas_transform().affine_inverse()
	return Rect2(inv * Vector2.ZERO, vp.get_visible_rect().size)


func to_field(world_pos: Vector2) -> Vector2:
	return world_pos / AbyssField.UNIT


func density_at(world_pos: Vector2) -> float:
	var p := to_field(world_pos)
	var q := AbyssField.wrap_disc(p, AbyssField.R_UNITS)
	var d := AbyssField.density_disc(
		p, reef_time, zoom_log, warp_amt, ridge_mix, Game.seed_key(), Game.tide_key(),
		persist, macro_gain, aniso, rect_mix, hex_mix, cantor_mix, spiral_amt, radial_amt, density_bias, cell_mix
	)
	return d - Game.cove_clearing(q) - Game.channels.carve_field(q)


## Density without coves (used to place deposits on natural reef margins).
func raw_density_at(world_pos: Vector2) -> float:
	var p := to_field(world_pos)
	var d := AbyssField.density_disc(
		p, reef_time, zoom_log, warp_amt, ridge_mix, Game.seed_key(), Game.tide_key(),
		persist, macro_gain, aniso, rect_mix, hex_mix, cantor_mix, spiral_amt, radial_amt, density_bias, cell_mix
	)
	return d - Game.channels.carve_field(AbyssField.wrap_disc(p, AbyssField.R_UNITS))


## Current velocity in field units / s at a world point (slack at the rim).
func flow_at(world_pos: Vector2) -> Vector2:
	var f := AbyssField.flow_disc(to_field(world_pos), time, biome.current_mode, biome.current_amt) * biome.flow_mult
	if Game.has_method("in_artifact") and Game.in_artifact():
		var mods: Variant = Game.active_artifact.get("modifiers", [])
		if mods is Array and ("strange_attractor" in (mods as Array)):
			f *= 2.0
	return f


## Scale a world point with this frame's zoom (the Bloom).
func bloom(world_pos: Vector2) -> Vector2:
	return AbyssField.zoom_point(world_pos, ZOOM_CENTER, zoom_factor())
