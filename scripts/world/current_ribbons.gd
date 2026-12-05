extends Node2D
## Vector current ribbons + marine snow, both advected by the shared flow field
## and scaled outward with the zoom so they dive with the fractal.

const COUNT := 36
const TRAIL := 26
const SAMPLE_DT := 0.045
const SNOW := 150

var _ribbons: Array[Dictionary] = []
var _snow: PackedVector2Array = PackedVector2Array()
var _snow_a: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	for i in COUNT:
		var r := _new_ribbon()
		r.age = randf() * r.life
		_ribbons.append(r)
	for i in SNOW:
		_snow.append(_rand_screen())
		_snow_a.append(randf_range(0.15, 0.5))


func _rand_screen() -> Vector2:
	var v := Depth.view_rect()
	return v.position + Vector2(randf() * v.size.x, randf() * v.size.y)


func _new_ribbon() -> Dictionary:
	return {"head": _rand_screen(), "trail": PackedVector2Array(), "age": 0.0,
			"life": randf_range(3.5, 8.0), "tick": 0.0}


func _offscreen(p: Vector2, margin: float) -> bool:
	return not Depth.view_rect().grow(margin).has_point(p)


func _process(delta: float) -> void:
	var speed := 150.0 * (1.0 + 0.4 * minf(Depth.difficulty(), 3.0))
	for i in _ribbons.size():
		var r := _ribbons[i]
		var trail: PackedVector2Array = r.trail
		for j in trail.size():
			trail[j] = Depth.bloom(trail[j])
		var head: Vector2 = Depth.bloom(r.head)
		head += Depth.flow_at(head) * speed * delta
		r.tick += delta
		if r.tick >= SAMPLE_DT:
			r.tick = 0.0
			trail.append(head)
			if trail.size() > TRAIL:
				trail.remove_at(0)
		r.head = head
		r.trail = trail
		r.age += delta
		if r.age > r.life or _offscreen(head, 80.0):
			_ribbons[i] = _new_ribbon()

	for i in _snow.size():
		var p := Depth.bloom(_snow[i])
		p += Depth.flow_at(p) * 35.0 * delta
		# Snow tiles around the camera window so it never runs out.
		var v := Depth.view_rect()
		p = v.position + Vector2(fposmod(p.x - v.position.x, v.size.x), fposmod(p.y - v.position.y, v.size.y))
		_snow[i] = p
	queue_redraw()


func _draw() -> void:
	var snow_col := Depth.biome.snow if Depth.biome else Palette.FOAM
	var rim_col := Depth.biome.rim if Depth.biome else Palette.TEAL
	for r in _ribbons:
		var trail: PackedVector2Array = r.trail
		if trail.size() < 2:
			continue
		var fade := minf(r.age / 0.6, 1.0) * minf((r.life - r.age) / 0.8, 1.0)
		var pts := trail.duplicate()
		pts.append(r.head)
		var cols := PackedColorArray()
		for j in pts.size():
			var k := float(j) / (pts.size() - 1)
			cols.append(Color(rim_col, k * k * 0.75 * fade))
		draw_polyline_colors(pts, cols, 1.6, true)
	for i in _snow.size():
		draw_rect(Rect2(_snow[i], Vector2(2, 2)), Color(snow_col, _snow_a[i]))
