extends Node2D
## Logarithmic Nautilus (ambient in M1): a razor-wire vector spiral shell
## r = a·e^(bθ) wrapped around a boiling, pixelated Julia-set eye.
## It drifts with the current and grows as the zoom carries us past it.

const JuliaCore := preload("res://shaders/julia_core.gdshader")
const TURNS := 2.6
const BASE_A := 5.0
const CORE_PX := 56.0

var scale_s := 1.0
var spin := 0.0
var _b := 0.2
var _fade := 0.0
var _swim := Vector2.ZERO
var _core: ColorRect
var _core_mat: ShaderMaterial


func _ready() -> void:
	add_to_group("abyss_light")
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	_core_mat = ShaderMaterial.new()
	_core_mat.shader = JuliaCore
	_core_mat.set_shader_parameter("seed", randf())
	_core = ColorRect.new()
	_core.material = _core_mat
	_core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_core)
	_respawn(true)


func light_position() -> Vector2:
	return global_position


func light_radius() -> float:
	return 360.0 * scale_s


func light_energy() -> float:
	return 0.9 * _fade


func _respawn(first: bool) -> void:
	var v := Depth.view_rect()
	var c := v.get_center()
	if first:
		position = c + Vector2(380, -160)
		scale_s = 0.7
	else:
		position = c + Vector2(randf_range(-0.4, 0.4) * v.size.x, randf_range(-0.4, 0.4) * v.size.y)
		scale_s = randf_range(0.2, 0.45)
	_fade = 0.0
	_swim = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(15, 35)


func _process(delta: float) -> void:
	position = Depth.bloom(position)
	scale_s *= Depth.zoom_factor()
	position += (Depth.flow_at(position) * 45.0 + _swim) * delta
	spin += delta * 0.25
	# "Breathing" spiral: b oscillates, tightening the shell.
	_b = 0.2 + 0.025 * sin(Depth.time * 1.7)
	_fade = minf(_fade + delta * 0.8, 1.0)

	if scale_s > 5.0 or scale_s < 0.05 or not Depth.view_rect().grow(900.0).has_point(position):
		_respawn(false)

	var core_size := CORE_PX * scale_s
	_core.size = Vector2.ONE * core_size
	_core.position = -_core.size * 0.5
	_core_mat.set_shader_parameter("pulse", 0.3 * sin(Depth.time * 3.0) * _fade)
	_core.modulate.a = _fade
	queue_redraw()


func _spiral_point(theta: float) -> Vector2:
	var r := BASE_A * scale_s * exp(_b * theta)
	return Vector2.RIGHT.rotated(theta + spin) * r


func _draw() -> void:
	var a := _fade
	var shell := Color(Palette.TEAL, 0.9 * a)
	var septa := Color(Palette.TEAL, 0.45 * a)
	var width := clampf(1.4 * sqrt(scale_s), 1.0, 3.0)
	var steps := 120
	var max_t := TURNS * TAU
	var pts := PackedVector2Array()
	for i in steps + 1:
		pts.append(_spiral_point(max_t * i / steps))
	draw_polyline(pts, shell, width, true)
	# Chamber walls (septa) between successive whorls.
	var th := max_t - 1.6 * PI
	while th < max_t:
		var outer := _spiral_point(th)
		var inner := _spiral_point(th - TAU)
		var mid := (outer + inner) * 0.5 + (outer - inner).orthogonal() * 0.18
		draw_polyline(PackedVector2Array([inner, mid, outer]), septa, width * 0.7, true)
		th += 0.6
	# Tentacles trailing from the aperture.
	var mouth := _spiral_point(max_t)
	var back := -mouth.normalized()
	var side := back.orthogonal()
	for k in 6:
		var tp := PackedVector2Array()
		var off := (k - 2.5) * 6.0 * scale_s
		for j in 10:
			var u := j / 9.0
			var wave := sin(Depth.time * 3.0 + k + u * 5.0) * 10.0 * scale_s * u
			tp.append(mouth + side * (off + wave) + back.rotated(PI) * u * 70.0 * scale_s)
		draw_polyline(tp, Color(Palette.FOAM, 0.4 * a), maxf(1.0, width * 0.6), true)
