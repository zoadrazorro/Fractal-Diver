class_name BiomeDef
extends RefCounted

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
## Depth-defined biome definitions (GDD §4.7):
##   - 11 biomes across Tiers I..V (and repeating by tier-in-cycle k in NG+)
##   - Shared CPU/GPU morphology parameters for AbyssField & flow.gdshaderinc
##   - 6-step colour ramp + deposit tint + marine snow + contrast enforcement (>= 1.8:1)

const BIOME_SPECS := {
	"sunlit_lattice": {
		"title": "SUNLIT LATTICE SHELF",
		"warp": 0.18, "ridge": 0.35, "thr": 0.565, "persist": 0.68, "macro": 0.16,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.0, "fog_len": 18.0,
		"water": Color("#061c22"), "deep_water": Color("#0b2a31"),
		"reef_shadow": Color("#134540"), "reef": Color("#1d5e52"),
		"rim": Color("#9ff0d8"), "highlight": Color("#e6fff6"),
		"deposit_tint": Color("#7ff5e3"), "snow": Color("#d8fff6"),
		"cell": 0.38, "surface": "grain", "julia": 0.35, "current": "", "current_amt": 0.0, "caustics": 1.0,
		"julia_c": Vector2(-0.8, 0.156),
	},
	"cantor_drop": {
		"title": "CANTOR DROP",
		"warp": 0.22, "ridge": 0.48, "thr": 0.420, "persist": 0.76, "macro": 0.14,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.72,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.35, "fog_len": 15.0,
		"water": Color("#07090f"), "deep_water": Color("#0e121c"),
		"reef_shadow": Color("#2c2a3a"), "reef": Color("#4a4660"),
		"rim": Color("#f0f0ea"), "highlight": Color("#ffffff"),
		"deposit_tint": Color("#2de2c4"), "snow": Color("#c9ccd6"),
		"cell": 0.0, "surface": "strata", "julia": 0.6, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(-0.70176, -0.3842),
	},
	"twilight_spiral": {
		"title": "TWILIGHT SPIRAL REEFS",
		"warp": 0.26, "ridge": 0.56, "thr": 0.555, "persist": 0.70, "macro": 0.16,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.58, "radial": 0.0, "bias": 0.0, "flow_mult": 1.45, "fog_len": 14.0,
		"water": Color("#090a26"), "deep_water": Color("#11133d"),
		"reef_shadow": Color("#4f1a55"), "reef": Color("#8a2f7e"),
		"rim": Color("#ffd9a8"), "highlight": Color("#ffe29a"),
		"deposit_tint": Color("#ffd23f"), "snow": Color("#ffe8b3"),
		"cell": 0.0, "surface": "contour", "julia": 0.7, "current": "gyre", "current_amt": 0.45, "caustics": 0.0,
		"julia_c": Vector2(-0.4, 0.6),
	},
	"midnight_julia": {
		"title": "MIDNIGHT JULIA GARDENS",
		"warp": 0.34, "ridge": 0.68, "thr": 0.515, "persist": 0.72, "macro": 0.16,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.15,
		"spiral": 0.20, "radial": 0.0, "bias": 0.0, "flow_mult": 1.30, "fog_len": 12.0,
		"water": Color("#040714"), "deep_water": Color("#0a1029"),
		"reef_shadow": Color("#391a5e"), "reef": Color("#592b8f"),
		"rim": Color("#2de2c4"), "highlight": Color("#d8fff6"),
		"deposit_tint": Color("#2de2c4"), "snow": Color("#7ff5e3"),
		"cell": 0.0, "surface": "grain", "julia": 1.0, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(0.285, 0.01),
	},
	"leviathan_rift": {
		"title": "LEVIATHAN RIFT",
		"warp": 0.24, "ridge": 0.88, "thr": 0.545, "persist": 0.68, "macro": 0.20,
		"aniso": Vector2(1.75, 0.52), "rect": 0.0, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.55, "fog_len": 11.0,
		"water": Color("#0b0608"), "deep_water": Color("#160b10"),
		"reef_shadow": Color("#3d1019"), "reef": Color("#6e1d2f"),
		"rim": Color("#f2b8b5"), "highlight": Color("#ffe3dc"),
		"deposit_tint": Color("#ff9e5e"), "snow": Color("#c9a9a6"),
		"cell": 0.0, "surface": "strata", "julia": 0.5, "current": "shear", "current_amt": 0.7, "caustics": 0.0,
		"julia_c": Vector2(-0.835, -0.2321),
	},
	"menger_halls": {
		"title": "MENGER HALLS",
		"warp": 0.08, "ridge": 0.20, "thr": 0.650, "persist": 0.68, "macro": 0.12,
		"aniso": Vector2(1.0, 1.0), "rect": 0.72, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.20, "fog_len": 13.0,
		"water": Color("#0d1020"), "deep_water": Color("#161a30"),
		"reef_shadow": Color("#333d45"), "reef": Color("#4f5d66"),
		"rim": Color("#7fd8ff"), "highlight": Color("#e6f7ff"),
		"deposit_tint": Color("#70e8ff"), "snow": Color("#cce8ff"),
		"cell": 0.0, "surface": "grid", "julia": 0.5, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(0.355, 0.355),
	},
	"koch_glacier": {
		"title": "KOCH GLACIER",
		"warp": 0.12, "ridge": 0.45, "thr": 0.545, "persist": 0.74, "macro": 0.14,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.72, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.25, "fog_len": 15.0,
		"water": Color("#07132b"), "deep_water": Color("#0e2247"),
		"reef_shadow": Color("#2b456e"), "reef": Color("#496d9e"),
		"rim": Color("#8ef2eb"), "highlight": Color("#ffffff"),
		"deposit_tint": Color("#8ef2eb"), "snow": Color("#ffffff"),
		"cell": 0.0, "surface": "facets", "julia": 0.25, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(-0.54, 0.54),
	},
	"hilbert_labyrinth": {
		"title": "HILBERT LABYRINTH",
		"warp": 0.05, "ridge": 0.80, "thr": 0.625, "persist": 0.70, "macro": 0.10,
		"aniso": Vector2(1.0, 1.0), "rect": 0.58, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.50, "fog_len": 10.5,
		"water": Color("#041417"), "deep_water": Color("#082429"),
		"reef_shadow": Color("#154a52"), "reef": Color("#236e78"),
		"rim": Color("#9cf5c2"), "highlight": Color("#d8fff6"),
		"deposit_tint": Color("#5dff7a"), "snow": Color("#a8f7e6"),
		"cell": 0.0, "surface": "grid", "julia": 0.5, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(-0.1, 0.651),
	},
	"hadal_void": {
		"title": "HADAL VOID",
		"warp": 0.30, "ridge": 0.45, "thr": 0.555, "persist": 0.65, "macro": 0.14,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.15,
		"spiral": 0.0, "radial": 0.0, "bias": 0.0, "flow_mult": 1.40, "fog_len": 9.5,
		"water": Color("#03040c"), "deep_water": Color("#070a1a"),
		"reef_shadow": Color("#1a2440"), "reef": Color("#2c3d66"),
		"rim": Color("#a9c4ff"), "highlight": Color("#f0fcff"),
		"deposit_tint": Color("#d8fff6"), "snow": Color("#f0fcff"),
		"cell": 0.0, "surface": "grain", "julia": 0.4, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(-0.8, 0.156),
	},
	"voidwhale_commons": {
		"title": "VOIDWHALE COMMONS",
		"warp": 0.38, "ridge": 0.28, "thr": 0.585, "persist": 0.66, "macro": 0.18,
		"aniso": Vector2(1.15, 0.88), "rect": 0.0, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.22, "radial": 0.0, "bias": 0.0, "flow_mult": 1.65, "fog_len": 8.5,
		"water": Color("#090314"), "deep_water": Color("#120726"),
		"reef_shadow": Color("#431d70"), "reef": Color("#622f9e"),
		"rim": Color("#9e7bff"), "highlight": Color("#e5d8ff"),
		"deposit_tint": Color("#b699ff"), "snow": Color("#d7c4ff"),
		"cell": 0.55, "surface": "grain", "julia": 0.8, "current": "gyre", "current_amt": 0.3, "caustics": 0.0,
		"julia_c": Vector2(-0.70176, -0.3842),
	},
	"seedbed": {
		"title": "THE SEEDBED",
		"warp": 0.15, "ridge": 0.72, "thr": 0.560, "persist": 0.72, "macro": 0.12,
		"aniso": Vector2(1.0, 1.0), "rect": 0.0, "hex": 0.0, "cantor": 0.0,
		"spiral": 0.0, "radial": 0.72, "bias": 0.0, "flow_mult": 1.30, "fog_len": 14.0,
		"water": Color("#050a1c"), "deep_water": Color("#0b1533"),
		"reef_shadow": Color("#38475c"), "reef": Color("#647c94"),
		"rim": Color("#c2ede6"), "highlight": Color("#d8fff6"),
		"deposit_tint": Color("#d8fff6"), "snow": Color("#d8fff6"),
		"cell": 0.0, "surface": "contour", "julia": 0.6, "current": "", "current_amt": 0.0, "caustics": 0.0,
		"julia_c": Vector2(0.0, 0.0),
	},
}

## Mapping (tier_in_cycle, sublevel) -> {id, sub_idx, span}.
const SUBLEVEL_MAP := {
	1: [
		{"id": "sunlit_lattice", "sub_idx": 0, "span": 2},
		{"id": "sunlit_lattice", "sub_idx": 1, "span": 2},
		{"id": "cantor_drop", "sub_idx": 0, "span": 1},
	],
	2: [
		{"id": "twilight_spiral", "sub_idx": 0, "span": 3},
		{"id": "twilight_spiral", "sub_idx": 1, "span": 3},
		{"id": "twilight_spiral", "sub_idx": 2, "span": 3},
	],
	3: [
		{"id": "midnight_julia", "sub_idx": 0, "span": 2},
		{"id": "midnight_julia", "sub_idx": 1, "span": 2},
		{"id": "leviathan_rift", "sub_idx": 0, "span": 1},
	],
	4: [
		{"id": "menger_halls", "sub_idx": 0, "span": 3},
		{"id": "menger_halls", "sub_idx": 1, "span": 3},
		{"id": "menger_halls", "sub_idx": 2, "span": 3},
		{"id": "koch_glacier", "sub_idx": 0, "span": 1},
		{"id": "hilbert_labyrinth", "sub_idx": 0, "span": 2},
		{"id": "hilbert_labyrinth", "sub_idx": 1, "span": 2},
	],
	5: [
		{"id": "hadal_void", "sub_idx": 0, "span": 2},
		{"id": "hadal_void", "sub_idx": 1, "span": 2},
		{"id": "voidwhale_commons", "sub_idx": 0, "span": 3},
		{"id": "voidwhale_commons", "sub_idx": 1, "span": 3},
		{"id": "voidwhale_commons", "sub_idx": 2, "span": 3},
		{"id": "seedbed", "sub_idx": 0, "span": 1},
	],
}

var id := "sunlit_lattice"
var title := "SUNLIT LATTICE SHELF"
var sub_idx := 0
var span := 1
var cycle := 0

# Morphology parameters
var warp_amt := 0.18
var ridge_mix := 0.35
var reef_threshold := 0.565
var persist := 0.68
var macro_gain := 0.16
var aniso := Vector2(1.0, 1.0)
var rect_mix := 0.0
var hex_mix := 0.0
var cantor_mix := 0.0
var spiral_amt := 0.0
var radial_amt := 0.0
var density_bias := 0.0
var flow_mult := 1.0
var fog_len := 18.0
var julia_c := Vector2(-0.8, 0.156)
var cell_mix := 0.0          # Worley basins (coral pockets / cavern chambers); twin field
var current_mode := ""       # "", "gyre" or "shear": biome current (CPU only, gameplay)
var current_amt := 0.0

# Visual-only surface (abyss.gdshader): never affects collision, so no twin.
const SURFACES := ["grain", "contour", "grid", "facets", "strata"]
var surface := "grain"
var julia_amt := 1.0         # open-water Julia filigree strength
var caustics := 0.0          # sunlit caustic web in open water

# 6-step colour ramp + deposit tint + marine snow
var water := Color("#0a122e")
var deep_water := Color("#122048")
var reef_shadow := Color("#3c225e")
var reef := Color("#5c3887")
var rim := Color("#2de2c4")
var highlight := Color("#d8fff6")
var deposit_tint := Color("#2de2c4")
var snow := Color("#d8fff6")


## Build the BiomeDef for global tier T and sublevel index s.
static func for_sublevel(tier: int, sublevel: int) -> BiomeDef:
	var c: int = WorldLawsScript.tier_cycle(tier)
	var k: int = WorldLawsScript.tier_in_cycle(tier)
	var rows: Array = SUBLEVEL_MAP[k]
	var s := clampi(sublevel, 0, rows.size() - 1)
	var entry: Dictionary = rows[s]
	var b := from_id(entry.id, entry.sub_idx, entry.span, c)
	return b


static func from_id(biome_id: String, sub_in_biome: int = 0, biome_span: int = 1, ng_cycle: int = 0) -> BiomeDef:
	var sp: Dictionary = BIOME_SPECS.get(biome_id, BIOME_SPECS["sunlit_lattice"])
	var b := BiomeDef.new()
	b.id = biome_id
	b.title = sp.title
	b.sub_idx = sub_in_biome
	b.span = biome_span
	b.cycle = ng_cycle

	b.warp_amt = sp.warp
	b.ridge_mix = sp.ridge
	b.reef_threshold = sp.thr
	b.persist = sp.persist
	b.macro_gain = sp.macro
	b.aniso = sp.aniso
	b.rect_mix = sp.rect
	b.hex_mix = sp.hex
	b.cantor_mix = sp.cantor
	b.spiral_amt = sp.spiral
	b.radial_amt = sp.radial
	b.density_bias = sp.bias
	b.flow_mult = sp.flow_mult
	b.fog_len = sp.fog_len
	b.julia_c = sp.julia_c
	b.cell_mix = sp.get("cell", 0.0)
	b.current_mode = sp.get("current", "")
	b.current_amt = sp.get("current_amt", 0.0)
	b.surface = sp.get("surface", "grain")
	b.julia_amt = sp.get("julia", 1.0)
	b.caustics = sp.get("caustics", 0.0)

	b.water = sp.water
	b.deep_water = sp.deep_water
	b.reef_shadow = sp.reef_shadow
	b.reef = sp.reef
	b.rim = sp.rim
	b.highlight = sp.highlight
	b.deposit_tint = sp.deposit_tint
	b.snow = sp.snow

	# GDD §4.7: each deeper sublevel of the same biome darkens water ~8% and cools reef slightly.
	if sub_in_biome > 0:
		var dark_factor := pow(0.92, float(sub_in_biome))
		b.water = Color(b.water.r * dark_factor, b.water.g * dark_factor, b.water.b * dark_factor, 1.0)
		b.deep_water = Color(b.deep_water.r * dark_factor, b.deep_water.g * dark_factor, b.deep_water.b * dark_factor, 1.0)
		var cool := Color(0.75, 0.90, 1.10)
		var cool_t := minf(0.18, 0.08 * float(sub_in_biome))
		b.reef = b.reef.lerp(Color(b.reef.r * cool.r, b.reef.g * cool.g, minf(1.0, b.reef.b * cool.b)), cool_t)
		b.reef_shadow = b.reef_shadow.lerp(Color(b.reef_shadow.r * cool.r, b.reef_shadow.g * cool.g, minf(1.0, b.reef_shadow.b * cool.b)), cool_t)
		if biome_id == "twilight_spiral":
			b.spiral_amt += 0.14 * float(sub_in_biome)
		b.caustics *= 0.5   # sunlight thins out below the first sublevel

	# Subtle current intensification across NG+ orders while preserving readability.
	if ng_cycle > 0:
		b.flow_mult *= 1.0 + 0.06 * float(mini(ng_cycle, 8))

	b.enforce_contrast(1.8)
	return b


## Linearize a single sRGB channel per IEC 61966-2-1.
static func _srgb_to_linear(c: float) -> float:
	if c <= 0.04045:
		return c / 12.92
	return pow((c + 0.055) / 1.055, 2.4)


static func _linear_to_srgb(l: float) -> float:
	var c := clampf(l, 0.0, 1.0)
	if c <= 0.0031308:
		return c * 12.92
	return 1.055 * pow(c, 1.0 / 2.4) - 0.055


## WCAG relative luminance in [0, 1].
static func luminance(col: Color) -> float:
	return 0.2126 * _srgb_to_linear(col.r) + 0.7152 * _srgb_to_linear(col.g) + 0.0722 * _srgb_to_linear(col.b)


## WCAG contrast ratio >= 1.0.
static func contrast_ratio(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Guarantee reef-vs-water contrast >= min_ratio (1.8:1) and deposit-vs-both >= min_ratio.
func enforce_contrast(min_ratio: float = 1.8) -> void:
	var lw := luminance(water)
	var lr := luminance(reef)
	var target_l := min_ratio * (lw + 0.05) - 0.05
	if lr < target_l:
		var scale := target_l / maxf(lr, 1e-4)
		var r_lin := _srgb_to_linear(reef.r) * scale
		var g_lin := _srgb_to_linear(reef.g) * scale
		var b_lin := _srgb_to_linear(reef.b) * scale
		reef = Color(_linear_to_srgb(r_lin), _linear_to_srgb(g_lin), _linear_to_srgb(b_lin), 1.0)
		# Keep reef_shadow proportional so interior dither stays distinct from water.
		var s_scale := maxf(1.0, sqrt(scale))
		reef_shadow = Color(
			_linear_to_srgb(_srgb_to_linear(reef_shadow.r) * s_scale),
			_linear_to_srgb(_srgb_to_linear(reef_shadow.g) * s_scale),
			_linear_to_srgb(_srgb_to_linear(reef_shadow.b) * s_scale),
			1.0
		)
	# Ensure deposit_tint stays bright enough to contrast >= min_ratio with both water and reef.
	var l_max := maxf(luminance(water), luminance(reef))
	var dep_target := min_ratio * (l_max + 0.05) - 0.05
	var ld := luminance(deposit_tint)
	if ld < dep_target:
		deposit_tint = deposit_tint.lerp(Palette.FOAM, clampf((dep_target - ld) / maxf(0.9 - ld, 0.05), 0.0, 1.0))


## Shader index of `surface` (abyss.gdshader `surface_style`).
func surface_index() -> int:
	return maxi(0, SURFACES.find(surface))


func morphology_dict() -> Dictionary:
	return {
		"warp_amt": warp_amt,
		"ridge_mix": ridge_mix,
		"reef_threshold": reef_threshold,
		"persist": persist,
		"macro_gain": macro_gain,
		"aniso": aniso,
		"rect_mix": rect_mix,
		"hex_mix": hex_mix,
		"cantor_mix": cantor_mix,
		"spiral_amt": spiral_amt,
		"radial_amt": radial_amt,
		"density_bias": density_bias,
		"cell_mix": cell_mix,
	}


static func lerp_biomes(a: BiomeDef, b: BiomeDef, t: float) -> BiomeDef:
	var out := BiomeDef.new()
	out.id = a.id if t < 0.5 else b.id
	out.title = a.title if t < 0.5 else b.title
	out.warp_amt = lerpf(a.warp_amt, b.warp_amt, t)
	out.ridge_mix = lerpf(a.ridge_mix, b.ridge_mix, t)
	out.reef_threshold = lerpf(a.reef_threshold, b.reef_threshold, t)
	out.persist = lerpf(a.persist, b.persist, t)
	out.macro_gain = lerpf(a.macro_gain, b.macro_gain, t)
	out.aniso = a.aniso.lerp(b.aniso, t)
	out.rect_mix = lerpf(a.rect_mix, b.rect_mix, t)
	out.hex_mix = lerpf(a.hex_mix, b.hex_mix, t)
	out.cantor_mix = lerpf(a.cantor_mix, b.cantor_mix, t)
	out.spiral_amt = lerpf(a.spiral_amt, b.spiral_amt, t)
	out.radial_amt = lerpf(a.radial_amt, b.radial_amt, t)
	out.density_bias = lerpf(a.density_bias, b.density_bias, t)
	out.flow_mult = lerpf(a.flow_mult, b.flow_mult, t)
	out.fog_len = lerpf(a.fog_len, b.fog_len, t)
	out.julia_c = a.julia_c.lerp(b.julia_c, t)
	out.cell_mix = lerpf(a.cell_mix, b.cell_mix, t)
	out.current_mode = a.current_mode if t < 0.5 else b.current_mode
	out.current_amt = lerpf(a.current_amt if a.current_mode == out.current_mode else 0.0,
			b.current_amt if b.current_mode == out.current_mode else 0.0, t)
	out.surface = a.surface if t < 0.5 else b.surface
	out.julia_amt = lerpf(a.julia_amt, b.julia_amt, t)
	out.caustics = lerpf(a.caustics, b.caustics, t)
	out.water = a.water.lerp(b.water, t)
	out.deep_water = a.deep_water.lerp(b.deep_water, t)
	out.reef_shadow = a.reef_shadow.lerp(b.reef_shadow, t)
	out.reef = a.reef.lerp(b.reef, t)
	out.rim = a.rim.lerp(b.rim, t)
	out.highlight = a.highlight.lerp(b.highlight, t)
	out.deposit_tint = a.deposit_tint.lerp(b.deposit_tint, t)
	out.snow = a.snow.lerp(b.snow, t)
	return out
