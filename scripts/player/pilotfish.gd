extends Node2D
## Pilotfish drone (upgrade option): orbits the sub and snipes krill.

const ORBIT_R := 95.0
const RANGE := 460.0
const FIRE_EVERY := 0.9
const DAMAGE := 6.0

var sub: Node2D
var krill: Node2D
var _angle := 0.0
var _cd := 0.0
var _tracer: Array = []   # [from, to, t]


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _process(delta: float) -> void:
	visible = Game.upgrade == "drone"
	if not visible or not sub or Game.docked:
		return
	_angle += delta * 1.6
	var want: Vector2 = sub.position + Vector2.RIGHT.rotated(_angle) * ORBIT_R
	position = position.lerp(want, 1.0 - exp(-8.0 * delta)) if position != Vector2.ZERO else want
	_cd -= delta
	if _cd <= 0.0 and krill:
		var t: Dictionary = krill.call("nearest", sub.position, RANGE)
		if not t.is_empty():
			_cd = FIRE_EVERY
			t.hp -= DAMAGE
			t.hit = 0.15
			_tracer = [position, t.pos, 0.09]
	if not _tracer.is_empty():
		_tracer[2] -= delta
		if _tracer[2] <= 0.0:
			_tracer = []
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	# A small vector chevron fish pointing along its orbit.
	var fwd := Vector2.RIGHT.rotated(_angle + PI / 2.0)
	var side := fwd.orthogonal()
	var pts := PackedVector2Array([fwd * 12.0, -fwd * 8.0 + side * 7.0, -fwd * 4.0, -fwd * 8.0 - side * 7.0, fwd * 12.0])
	draw_polyline(pts, Palette.TEAL, 1.6, true)
	draw_circle(Vector2.ZERO, 2.0, Palette.AMBER)
	if not _tracer.is_empty():
		draw_line(to_local(_tracer[0]), to_local(_tracer[1]), Color(Palette.FOAM, 0.9), 1.5, true)
