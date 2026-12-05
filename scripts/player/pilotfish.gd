extends Node2D
## Pilotfish drone (upgrade option): orbits the sub and snipes enemies across all active managers.

const ORBIT_R := 95.0
const RANGE := 540.0
const FIRE_EVERY := 0.65
const ESCORT_FIRE_EVERY := 0.50
const DAMAGE := 9.0

var sub: Node2D
var krill: Node2D
var enemy_nodes: Array[Node2D] = []

var _angle := 0.0
var _cd := 0.0
var _target: Dictionary = {}
var _tracer: Array = []   # [from, to, t]


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _active_enemies() -> Array[Node2D]:
	if not enemy_nodes.is_empty():
		return enemy_nodes
	if krill:
		return [krill]
	return []


func _nearest_enemy(at: Vector2, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_dist
	for mgr in _active_enemies():
		if mgr == null or not is_instance_valid(mgr) or not mgr.has_method("nearest"):
			continue
		var cand: Dictionary = mgr.call("nearest", at, bd)
		if not cand.is_empty() and cand.has("pos"):
			var d := at.distance_to(cand.pos as Vector2)
			if d < bd:
				bd = d
				best = cand
	return best


func _has_drone() -> bool:
	if Game.upgrade == "drone":
		return true
	var mods: Variant = Game.get("fitted_modules")
	if mods is Array and ("pilotfish" in mods or "pilotfish_drone" in mods):
		return true
	return false


func _process(delta: float) -> void:
	visible = _has_drone()
	if not visible or not sub or Game.docked:
		_target = {}
		_tracer = []
		return
	_angle += delta * 1.6
	var want: Vector2 = sub.position + Vector2.RIGHT.rotated(_angle) * ORBIT_R
	position = position.lerp(want, 1.0 - exp(-8.0 * delta)) if position != Vector2.ZERO else want
	_cd = maxf(0.0, _cd - delta)
	_target = _nearest_enemy(sub.position, RANGE)
	var cadence := ESCORT_FIRE_EVERY if Game.cargo_ore > 0 else FIRE_EVERY
	if _cd <= 0.0 and not _target.is_empty():
		_cd = cadence
		_target.hp -= DAMAGE
		_target.hit = 0.15
		_tracer = [position, _target.pos, 0.09]
		var audio := get_node_or_null("/root/Audio")
		if audio:
			audio.call("play_sfx", "pilotfish_zap", 0.07, -3.0)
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
	if not _target.is_empty() and float(_target.get("hp", 0.0)) > 0.0:
		var tp := to_local(_target.pos)
		var lock_k := 1.0 - clampf(_cd / FIRE_EVERY, 0.0, 1.0)
		var ring_r := lerpf(21.0, 14.0, lock_k)
		var ring_a := 0.45 + 0.45 * lock_k
		draw_arc(tp, ring_r, 0.0, TAU, 24, Color(Palette.TEAL, ring_a), 1.3, true)
		var rot := Depth.time * 1.8
		for j in 4:
			var d := Vector2.RIGHT.rotated(rot + TAU * j / 4.0)
			draw_line(tp + d * (ring_r - 3.0), tp + d * (ring_r + 4.5), Color(Palette.FOAM, 0.45 + 0.45 * lock_k), 1.3, true)
	if not _tracer.is_empty():
		draw_line(to_local(_tracer[0]), to_local(_tracer[1]), Color(Palette.FOAM, 0.9), 1.5, true)
