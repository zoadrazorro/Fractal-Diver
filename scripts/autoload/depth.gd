extends Node
## Depth is the single source of truth for "how deep are we".
## The zoom into the fractal IS the dive; depth drives difficulty and variety.
## M1 only feeds visuals; later spawners / mineral tables / module tiers read
## difficulty() and tier().

signal band_changed(band: int)

const METERS_PER_ZOOM := 400.0      # one zoom octave = 400 m of depth
const BAND_SIZE := 1.5              # zoom octaves per depth band (600 m)
const AUTO_DIVE_RATE := 0.0         # the Abyss holds still unless you dive
const DIVE_RATE := 0.06             # octaves / s at full dive input (~24 m/s)
const ZOOM_CENTER := Vector2.ZERO   # the Eye: diving zooms toward map centre
const TIER_FLOORS := [1000.0, 2500.0, 4500.0, 7000.0]   # GDD §4.1

const JULIA_CS := [
	Vector2(-0.8, 0.156), Vector2(-0.4, 0.6), Vector2(0.285, 0.01),
	Vector2(-0.70176, -0.3842), Vector2(-0.835, -0.2321), Vector2(0.355, 0.355),
	Vector2(-0.54, 0.54), Vector2(-0.1, 0.651),
]
const TINTS := [
	Color(1.0, 1.0, 1.0), Color(1.3, 0.8, 1.1), Color(0.8, 0.9, 1.35),
	Color(0.85, 1.25, 1.1), Color(1.35, 0.95, 0.75),
]

var zoom_log := 0.0
var last_dz := 0.0
var dive_input := 0.0   # -1 (ascend) .. 1 (dive); written by the sub
var dive_enabled := false   # M2 slice: the First Expedition stays at the surface
var time := 0.0
## Reef shapes breathe on a much slower clock than the currents, so walls
## hold still while you navigate. Shader gets the same value as t_reef.
const REEF_TIME_SCALE := 0.1
var reef_time: float:
	get:
		return time * REEF_TIME_SCALE
var band := 0

# Variety parameters (blended between bands).
var warp_amt := 0.25
var ridge_mix := 0.5
var reef_threshold := 0.565
var julia_c := Vector2(-0.8, 0.156)
var tint := Color(1, 1, 1)

var _band_cache := {}

var depth_m: float:
	get:
		return zoom_log * METERS_PER_ZOOM


func _process(delta: float) -> void:
	time += delta
	var rate := AUTO_DIVE_RATE + (dive_input * DIVE_RATE if dive_enabled else 0.0)
	var prev := zoom_log
	zoom_log = maxf(0.0, zoom_log + rate * delta)
	last_dz = zoom_log - prev
	_update_variety()
	var b := int(floor(zoom_log / BAND_SIZE))
	if b != band:
		band = b
		band_changed.emit(b)


## Unbounded difficulty scalar: 0 at the surface, +1 per 1000 m.
func difficulty() -> float:
	return depth_m / 1000.0


## Abyss tier at the current depth (1..5), per GDD §4.1.
func tier() -> int:
	var t := 1
	for f in TIER_FLOORS:
		if depth_m >= f:
			t += 1
	return t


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
	var d := AbyssField.density_disc(p, reef_time, zoom_log, warp_amt, ridge_mix, Game.seed_key(), Game.tide_key())
	return d - Game.cove_clearing(q) - Game.channels.carve_field(q)


## Density without coves (used to place deposits on natural reef margins).
func raw_density_at(world_pos: Vector2) -> float:
	var p := to_field(world_pos)
	var d := AbyssField.density_disc(p, reef_time, zoom_log, warp_amt, ridge_mix, Game.seed_key(), Game.tide_key())
	return d - Game.channels.carve_field(AbyssField.wrap_disc(p, AbyssField.R_UNITS))


## Current velocity in field units / s at a world point (slack at the rim).
func flow_at(world_pos: Vector2) -> Vector2:
	return AbyssField.flow_disc(to_field(world_pos), time)


## Scale a world point with this frame's zoom (the Bloom).
func bloom(world_pos: Vector2) -> Vector2:
	return AbyssField.zoom_point(world_pos, ZOOM_CENTER, zoom_factor())


func _band_params(b: int) -> Dictionary:
	if _band_cache.has(b):
		return _band_cache[b]
	var p: Dictionary
	if b == 0:
		# Surface waters: calm, open, classic violet.
		p = {"warp": 0.18, "ridge": 0.35, "thr": 0.57, "julia": JULIA_CS[0], "tint": TINTS[0]}
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(b * 7919 + 17)
		p = {
			"warp": rng.randf_range(0.15, 0.4) + minf(0.25, b * 0.02),
			"ridge": rng.randf_range(0.15, 0.9),
			"thr": rng.randf_range(0.56, 0.585),
			"julia": JULIA_CS[rng.randi() % JULIA_CS.size()],
			"tint": TINTS[rng.randi() % TINTS.size()],
		}
	_band_cache[b] = p
	return p


func _update_variety() -> void:
	var pos := zoom_log / BAND_SIZE
	var b := int(floor(pos))
	var t := smoothstep(0.75, 1.0, pos - b)
	var a: Dictionary = _band_params(b)
	var n: Dictionary = _band_params(b + 1)
	warp_amt = lerpf(a.warp, n.warp, t)
	ridge_mix = lerpf(a.ridge, n.ridge, t)
	reef_threshold = lerpf(a.thr, n.thr, t)
	julia_c = (a.julia as Vector2).lerp(n.julia, t)
	tint = (a.tint as Color).lerp(n.tint, t)
