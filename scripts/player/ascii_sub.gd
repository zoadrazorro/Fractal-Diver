extends Node2D
## The ASCII submarine: a fragile, human-readable terminal cursor diving into
## raw geometry. Twin-stick: left stick / WASD moves, mouse / right stick aims.

signal hull_changed(integrity: float)
signal rim_crossed(chirality: float)
signal died

# Facing right. '*' = animated propeller, 'o' = the tiny pilot.
const HULL := [
	"    __/^\\__     ",
	"*=[==(o)====]=> ",
	"    '-\\_/-'     ",
]
const DENSE := "@#W%"
const SPARSE := ":.-"
const CORRUPT := "░▒▓?"
const PROP := "-\\|/"
const MIRROR := {">": "<", "<": ">", "[": "]", "]": "[", "(": ")", ")": "(", "/": "\\", "\\": "/"}
const FONT_SIZE := 24
const AMBIENT := 0.6
const KEY_LIGHT_DIR := Vector2(-0.6, -0.8)   # weak light from up-left
const KEY_LIGHT := 0.28

@export var max_speed := 560.0       # px/s (18 px = 1 m → ~31 m/s)
@export var boost_mult := 1.75
@export var accel := 1500.0
@export var current_push := 110.0

var velocity := Vector2.ZERO
var aim_dir := Vector2.RIGHT
var aim_point := Vector2.ZERO
var facing := 1.0
var tilt := 0.0
var thrust := 0.0
var hull_integrity := 1.0
# Diver Mk I defence layers (GDD §11): shield → armour → structure.
const MAX_SHIELD := 150.0
const MAX_ARMOR := 200.0
const MAX_STRUCT := 200.0
const SHIELD_REGEN := 14.0
const SHIELD_DELAY := 3.0
var shield := MAX_SHIELD
var armor := MAX_ARMOR
var structure := MAX_STRUCT
var _since_hit := 99.0
var _hit_flash := 0.0
var _contact_t := 0.0
## Collision probes in hull-local space (bow toward +x), matching _draw_backing.
const HULL_PROBES := [
	Vector2(0, 0), Vector2(86, 0), Vector2(-86, 0),
	Vector2(55, -11), Vector2(55, 11), Vector2(10, -16), Vector2(10, 16),
	Vector2(-45, -15), Vector2(-45, 15), Vector2(-15, -32), Vector2(-15, 32),
]
var _contact_dir := Vector2.RIGHT
## +1 = original handedness, -1 = mirror image (after crossing the rim).
var chirality := 1.0

var _font: Font
var _cell := Vector2(11, 19)
var _corrupt := {}
var _corrupt_timer := 0.0
var _prop_phase := 0.0
var _using_stick := false
var _scrape_cooldown := 0.0


func _ready() -> void:
	_font = Palette.mono_font
	var sz := _font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	_cell = Vector2(sz.x, FONT_SIZE * 1.05)
	add_to_group("player_sub")
	position = Game.STATION_POS + Vector2(0, 14.0 * AbyssField.PX_PER_M)   # just below Primus
	aim_point = position + Vector2(200, 0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_using_stick = false


func _process(delta: float) -> void:
	_handle_movement(delta)
	_handle_aim(delta)
	Depth.dive_input = Input.get_axis("ascend", "dive")

	if Input.is_action_just_pressed("debug_hurt"):
		take_damage(80.0, "debug")
	if Input.is_action_just_pressed("debug_repair"):
		repair_full()
	_since_hit += delta
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_contact_t = maxf(0.0, _contact_t - delta)
	if _since_hit > SHIELD_DELAY:
		shield = minf(MAX_SHIELD, shield + SHIELD_REGEN * delta)

	_prop_phase += delta * (4.0 + thrust * 20.0)
	_tick_corruption(delta)
	queue_redraw()


func take_damage(amount: float, source: String) -> void:
	if Game.docked or structure <= 0.0:
		return
	Game.note_damage(amount, source)
	_since_hit = 0.0
	_hit_flash = 0.12
	var rest := amount
	var s_used := minf(shield, rest)
	shield -= s_used
	rest -= s_used
	var a_used := minf(armor, rest)
	armor -= a_used
	rest -= a_used
	structure = maxf(0.0, structure - rest)
	set_integrity(structure / MAX_STRUCT)
	if structure <= 0.0:
		died.emit()


func repair_full() -> void:
	shield = MAX_SHIELD
	armor = MAX_ARMOR
	structure = MAX_STRUCT
	set_integrity(1.0)


func respawn_at(pos: Vector2) -> void:
	position = pos
	velocity = Vector2.ZERO
	repair_full()


func set_integrity(v: float) -> void:
	hull_integrity = clampf(v, 0.0, 1.0)
	if hull_integrity >= 1.0:
		_corrupt.clear()
	hull_changed.emit(hull_integrity)


## World-space point behind the propeller (for bubbles).
func exhaust_point() -> Vector2:
	var back := Vector2(-facing * (HULL[0].length() * 0.5 + 0.5) * _cell.x, 0)
	return position + back.rotated(tilt * facing)


func _handle_movement(delta: float) -> void:
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var top := max_speed * (boost_mult if Input.is_action_pressed("boost") else 1.0)
	var target := move * top
	var rate := accel if move != Vector2.ZERO else accel * 0.35   # glide when idle
	velocity = velocity.move_toward(target, rate * delta)
	thrust = clampf(velocity.length() / max_speed, 0.0, 2.0)

	var current := Depth.flow_at(position) * current_push
	position += (velocity + current) * delta

	# Reef collision: probes around the drawn hull silhouette (not just the
	# centre), each pushed out along the local density gradient.
	_scrape_cooldown -= delta
	var thr := Depth.reef_threshold   # exactly the drawn reef edge
	var rot := tilt * facing
	var push := Vector2.ZERO
	var deepest := 0.0
	for lp in HULL_PROBES:
		var wp := position + Vector2(lp.x * signf(facing), lp.y * chirality).rotated(rot)
		var d := Depth.density_at(wp)
		if d <= thr:
			continue
		var e := 6.0
		var grad := Vector2(Depth.density_at(wp + Vector2(e, 0)) - d, Depth.density_at(wp + Vector2(0, e)) - d)
		if grad.length_squared() < 1e-10:
			grad = wp - position   # flat interior: push straight back toward the hull centre
			grad = grad if grad.length_squared() > 0.0 else Vector2.UP
		var out := -grad.normalized()
		push += out * (d - thr)
		deepest = maxf(deepest, d - thr)
	if push != Vector2.ZERO:
		var out := push.normalized()
		_contact_t = 0.25
		_contact_dir = -out
		position += out * minf(deepest * 6000.0 + 80.0, 900.0) * delta
		var into := velocity.dot(-out)
		if into > 0.0:
			velocity += out * into * 1.4
			if into > 260.0 and _scrape_cooldown <= 0.0:
				take_damage(10.0, "reef")
				_scrape_cooldown = 0.5

	# The rim of the Abyss Disc is glued to its antipode (real projective
	# plane): cross it and you re-emerge opposite, mirrored.
	if position.length() > AbyssField.MAP_RADIUS_PX:
		var at_rim := position
		position = AbyssField.wrap_disc(position, AbyssField.MAP_RADIUS_PX)
		velocity = AbyssField.mirror_velocity(velocity, at_rim)
		chirality = -chirality
		rim_crossed.emit(chirality)


func _handle_aim(delta: float) -> void:
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick.length() > 0.3:
		_using_stick = true
		aim_dir = stick.normalized()
		aim_point = position + aim_dir * 240.0
	elif not _using_stick:
		aim_point = get_global_mouse_position()
		var to := aim_point - position
		if to.length() > 4.0:
			aim_dir = to.normalized()
	if absf(aim_dir.x) > 0.15:
		facing = signf(aim_dir.x)
	var target_tilt := clampf(atan2(aim_dir.y, absf(aim_dir.x)), -0.45, 0.45)
	tilt = lerpf(tilt, target_tilt, 1.0 - exp(-10.0 * delta))


func _tick_corruption(delta: float) -> void:
	if hull_integrity >= 1.0:
		return
	_corrupt_timer -= delta
	if _corrupt_timer > 0.0:
		return
	_corrupt_timer = 0.08
	var chance := (1.0 - hull_integrity) * 0.55
	for r in HULL.size():
		var row: String = HULL[r]
		for c in row.length():
			if row[c] == " ":
				continue
			var key := Vector2i(c, r)
			if randf() < chance:
				_corrupt[key] = CORRUPT[randi() % CORRUPT.length()]
			elif randf() < 0.5:
				_corrupt.erase(key)


func _light_at(n_world: Vector2) -> float:
	var l := AMBIENT + KEY_LIGHT * n_world.dot(KEY_LIGHT_DIR.normalized())
	for src in get_tree().get_nodes_in_group("abyss_light"):
		var lp: Vector2 = src.call("light_position")
		var radius: float = src.call("light_radius")
		var energy: float = src.call("light_energy")
		var to := lp - position
		var dist := to.length()
		if dist < radius and dist > 0.001:
			var att := 1.0 - dist / radius
			l += energy * att * att * maxf(0.0, n_world.dot(to / dist)) * 1.6
			l += energy * att * 0.15
	return l


func _draw() -> void:
	# Aim reticle (unrotated).
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var rp := to_local(aim_point)
	draw_string(_font, rp + Vector2(-_cell.x * 0.5, FONT_SIZE * 0.35), "+",
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE + 4, Palette.AMBER)
	for k in 4:
		var o := Vector2.RIGHT.rotated(k * PI * 0.5 + Depth.time * 1.5) * 14.0
		draw_string(_font, rp + o + Vector2(-3, 4), ".", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
				Color(Palette.AMBER, 0.7))

	# Reef contact flare (world-aligned): amber arc + sparks on the side touching reef.
	if _contact_t > 0.0:
		var a0 := _contact_dir.angle()
		var k := _contact_t / 0.25
		draw_arc(Vector2.ZERO, 58.0, a0 - 0.7, a0 + 0.7, 16, Color(Palette.AMBER, 0.85 * k), 3.0, true)
		for j in 3:
			var sp := _contact_dir.rotated((j - 1) * 0.45) * (64.0 + (1.0 - k) * 26.0)
			draw_string(_font, sp + Vector2(-5, 6), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.AMBER, k))

	# Hull.
	var rot := tilt * facing
	draw_set_transform(Vector2.ZERO, rot, Vector2(1.0, chirality))
	var w: int = HULL[0].length()
	var h: int = HULL.size()
	_draw_backing(w, h)
	var prop_ch := PROP[int(_prop_phase) % PROP.length()]
	for r in h:
		var row: String = HULL[r]
		for c in w:
			var src_c := c if facing > 0.0 else w - 1 - c
			var ch := row[src_c]
			if ch == " ":
				continue
			if facing < 0.0 and MIRROR.has(ch):
				ch = MIRROR[ch]
			var local := Vector2((c - (w - 1) * 0.5) * _cell.x, (r - (h - 1) * 0.5) * _cell.y)
			var col: Color
			var key := Vector2i(src_c, r)
			if ch == "o":
				col = Palette.AMBER
			elif ch == "*":
				ch = prop_ch
				col = Palette.FOAM.lerp(Palette.AMBER, 0.3)
			elif _corrupt.has(key):
				ch = _corrupt[key]
				col = Palette.AMBER if randf() < 0.7 else Palette.FOAM
			else:
				var n_local := Vector2(local.x / (w * 0.5 * _cell.x), local.y / (h * 0.5 * _cell.y) * 1.6)
				var n_world := n_local.normalized().rotated(rot)
				var l := _light_at(n_world)
				var hsh := (src_c * 7 + r * 13) % 4
				if l > 0.82:
					ch = DENSE[hsh % DENSE.length()]
				elif l < 0.36:
					ch = SPARSE[hsh % SPARSE.length()]
				col = Palette.TEAL.darkened(0.35).lerp(Palette.FOAM, clampf((l - 0.35) / 0.7, 0.0, 1.0))
			draw_string(_font, local + Vector2(-_cell.x * 0.5, FONT_SIZE * 0.35), ch,
					HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)


## Vector shading behind the glyphs: a filled hull silhouette (body under the
## middle row, sail under the top row, keel under the bottom row) with a soft
## halo, so the ASCII sub reads solidly against the reef. Built from the glyph
## grid so it always covers the characters.
func _draw_backing(w: int, h: int) -> void:
	var cx := func(c: float) -> float: return (c - (w - 1) * 0.5) * _cell.x * signf(facing)
	var ry := func(r: float) -> float: return (r - (h - 1) * 0.5) * _cell.y
	var stern: float = cx.call(-0.6)
	var bow: float = cx.call(15.4)
	var body_h := _cell.y * 0.78
	# Body: blunt rounded stern, long taper to a pointed bow.
	var body := PackedVector2Array()
	var n := 24
	for i in n + 1:            # top edge, stern -> bow
		var u := float(i) / n
		var x := lerpf(stern, bow, u)
		var taper := 1.0 - pow(maxf(0.0, (u - 0.55) / 0.45), 1.6)
		var round_s := sqrt(clampf(u / 0.08, 0.0, 1.0))
		body.append(Vector2(x, -body_h * taper * round_s))
	for i in range(n, -1, -1):  # bottom edge, bow -> stern
		var u := float(i) / n
		var x := lerpf(stern, bow, u)
		var taper := 1.0 - pow(maxf(0.0, (u - 0.55) / 0.45), 1.6)
		var round_s := sqrt(clampf(u / 0.08, 0.0, 1.0))
		body.append(Vector2(x, body_h * taper * round_s))
	var top: float = ry.call(0.0)
	var bot: float = ry.call(2.0)
	var sail := PackedVector2Array([Vector2(cx.call(3.6), -body_h * 0.6), Vector2(cx.call(4.4), top - _cell.y * 0.62),
			Vector2(cx.call(9.8), top - _cell.y * 0.62), Vector2(cx.call(11.2), -body_h * 0.6)])
	var keel := PackedVector2Array([Vector2(cx.call(3.4), body_h * 0.6), Vector2(cx.call(4.6), bot + _cell.y * 0.55),
			Vector2(cx.call(9.6), bot + _cell.y * 0.55), Vector2(cx.call(10.8), body_h * 0.6)])
	var lit := 1.0 + _hit_flash * 5.0
	# Halo: enlarged soft fills behind everything.
	for g in 3:
		var sc := 1.0 + 0.16 * (3 - g)
		var a := 0.06 * (g + 1) * lit
		for poly in [body, sail, keel]:
			var big := PackedVector2Array()
			for p in poly:
				big.append(Vector2(p.x * (1.0 + (sc - 1.0) * 0.35), p.y * sc))
			draw_colored_polygon(big, Color(Palette.TEAL.lerp(Palette.NAVY, 0.55), a))
	var fill := Color(Palette.NAVY.lerp(Palette.VIOLET_DEEP, 0.45), 0.93)
	draw_colored_polygon(sail, fill)
	draw_colored_polygon(keel, fill)
	draw_colored_polygon(body, fill)
	# Shading: lighter dorsal band (key light from above), darker belly.
	var dorsal := PackedVector2Array()
	for i in n + 1:
		dorsal.append(body[i])
	for i in range(n, -1, -1):
		dorsal.append(Vector2(body[i].x, body[i].y * 0.35))
	draw_colored_polygon(dorsal, Color(Palette.VIOLET, 0.45))
	var edge := Palette.AMBER if _hit_flash > 0.0 else Palette.TEAL
	var ol := body.duplicate()
	ol.append(body[0])
	draw_polyline(ol, Color(edge, 0.8), 1.8, true)
	draw_polyline(sail, Color(edge, 0.65), 1.5, true)
	draw_polyline(keel, Color(edge, 0.5), 1.3, true)
	# Shield bubble when charged.
	if shield > 1.0:
		var sr := Color(Palette.TEAL, 0.10 + 0.12 * shield / MAX_SHIELD + _hit_flash)
		draw_arc(Vector2.ZERO, absf(bow - stern) * 0.62, 0.0, TAU, 48, sr, 1.2, true)
