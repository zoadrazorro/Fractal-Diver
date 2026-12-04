extends Node2D
## Propeller wake: ASCII bubbles that grow . o O ° and ride the current.

const CHARS := [".", "o", "O", "°"]
const FONT_SIZE := 16
const MAX_BUBBLES := 220

var sub: Node2D
var _bubbles: Array[Dictionary] = []
var _acc := 0.0


func _process(delta: float) -> void:
	if sub:
		_acc += delta * (3.0 + float(sub.get("thrust")) * 28.0)
		while _acc >= 1.0 and _bubbles.size() < MAX_BUBBLES:
			_acc -= 1.0
			var back := Vector2(-float(sub.get("facing")), 0).rotated(randf_range(-0.6, 0.6))
			_bubbles.append({
				"pos": sub.call("exhaust_point") + Vector2(randf_range(-4, 4), randf_range(-6, 6)),
				"vel": back * randf_range(60, 140),
				"age": 0.0,
				"life": randf_range(1.6, 3.2),
			})
		_acc = minf(_acc, 1.0)

	for i in range(_bubbles.size() - 1, -1, -1):
		var b := _bubbles[i]
		b.age += delta
		if b.age > b.life:
			_bubbles.remove_at(i)
			continue
		var current: Vector2 = Depth.flow_at(b.pos) * 95.0
		b.vel = (b.vel as Vector2).lerp(current, 1.0 - exp(-1.8 * delta))
		b.pos = Depth.bloom(b.pos + b.vel * delta)
	queue_redraw()


func _draw() -> void:
	var font := Palette.mono_font
	for b in _bubbles:
		var k: float = b.age / b.life
		var ch: String = CHARS[mini(3, int(k * 4.0))]
		var col := Color(Palette.FOAM, (1.0 - k) * 0.85)
		draw_string(font, b.pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
