extends Node2D
## Dart Torpedo Tube (Light, Tier I): fast, lightly homing, small splash.

const COOLDOWN := 0.35
const SPEED := 950.0
const LIFE := 1.6
const DAMAGE := 8.0
const SPLASH_R := 52.0
const SPLASH_DMG := 4.0
const HOMING_R := 320.0

var sub: Node2D
var krill: Node2D
var _cd := 0.0
var darts: Array[Dictionary] = []
var bursts: Array[Dictionary] = []


func _process(delta: float) -> void:
	if not sub or Game.docked:
		return
	_cd -= delta
	if Input.is_action_pressed("fire") and _cd <= 0.0 and Game.darts > 0:
		_cd = COOLDOWN
		Game.darts -= 1
		Game.note("darts_fired")
		var dir: Vector2 = sub.get("aim_dir")
		darts.append({"pos": sub.position + dir * 60.0, "vel": dir * SPEED + sub.get("velocity") * 0.3, "life": LIFE})
		_play_sfx("dart_fire", 0.06, -2.0)

	for i in range(darts.size() - 1, -1, -1):
		var d := darts[i]
		d.life -= delta
		var target: Dictionary = krill.call("nearest", d.pos, HOMING_R) if krill else {}
		if not target.is_empty():
			var want: Vector2 = (target.pos - d.pos).normalized() * SPEED
			d.vel = (d.vel as Vector2).lerp(want, 1.0 - exp(-4.0 * delta))
		var prev_pos: Vector2 = d.pos
		d.pos += d.vel * delta + Depth.flow_at(d.pos) * 35.0 * delta
		var hit := false
		if not target.is_empty() and d.pos.distance_to(target.pos) < 20.0:
			target.hp -= DAMAGE
			target.hit = 0.15
			hit = true
		else:
			var mid_pos := prev_pos.lerp(d.pos, 0.5)
			if Depth.density_at(mid_pos) > Depth.reef_threshold:
				d.pos = mid_pos
				hit = true   # detonates on the reef
			elif Depth.density_at(d.pos) > Depth.reef_threshold:
				hit = true   # detonates on the reef
		if hit or d.life <= 0.0:
			if krill:
				krill.call("damage_area", d.pos, SPLASH_R, SPLASH_DMG)
			bursts.append({"pos": d.pos, "t": 0.0})
			if hit:
				_play_sfx("dart_hit", 0.08, -2.0)
			darts.remove_at(i)
	for i in range(bursts.size() - 1, -1, -1):
		bursts[i].t += delta
		if bursts[i].t > 0.35:
			bursts.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var font := Palette.mono_font
	for d in darts:
		var v: Vector2 = d.vel
		draw_set_transform(d.pos, v.angle(), Vector2.ONE)
		draw_string(font, Vector2(-14, 6), "=>", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.AMBER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for b in bursts:
		var k: float = b.t / 0.35
		var n := 8
		for j in n:
			var p: Vector2 = b.pos + Vector2.RIGHT.rotated(TAU * j / n) * SPLASH_R * k
			draw_string(font, p + Vector2(-5, 6), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.AMBER, 1.0 - k))


func _play_sfx(id: String, pitch_jitter: float, vol_db: float) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.call("play_sfx", id, pitch_jitter, vol_db)
