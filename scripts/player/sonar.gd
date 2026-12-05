extends Node2D
## Sonar ping: an expanding ring of ( ) ~ glyphs that lights up the reef shader.

const DURATION := 1.7
const MAX_RADIUS := 1150.0
const COOLDOWN := 0.8
const FONT_SIZE := 20
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")

var sub: Node2D
var origin := Vector2.ZERO
var radius := 0.0
var alpha := 0.0

var _t := -1.0
var _cool := 0.0


func _process(delta: float) -> void:
	_cool -= delta
	if Input.is_action_just_pressed("sonar") and _cool <= 0.0 and sub and not Game.docked and not bool(Game.get("descent_active")):
		Game.note("sonar_pings")
		AgentSystemScript.record_event("sonar", 1)
		origin = sub.position
		_t = 0.0
		_cool = COOLDOWN
		var audio := get_node_or_null("/root/Audio")
		if audio:
			audio.call("play_sfx", "sonar_ping", 0.03, 0.0)
	if _t >= 0.0:
		_t += delta
		var k := _t / DURATION
		if k >= 1.0:
			_t = -1.0
			alpha = 0.0
		else:
			radius = MAX_RADIUS * (1.0 - pow(1.0 - k, 2.2))
			alpha = 1.0 - k
	origin = Depth.bloom(origin)
	queue_redraw()


## Shader parameters in field units.
func field_pos() -> Vector2:
	return Depth.to_field(origin)


func field_radius() -> float:
	return radius / AbyssField.UNIT


func _draw() -> void:
	if alpha <= 0.0:
		return
	var font := Palette.mono_font
	var count := maxi(12, int(TAU * radius / 26.0))
	for i in count:
		var a := TAU * i / count
		var dir := Vector2.RIGHT.rotated(a)
		var ch := "~"
		if absf(dir.x) > 0.7:
			ch = ")" if dir.x > 0.0 else "("
		var col := Color(Palette.TEAL, alpha).lerp(Color(Palette.FOAM, alpha), 0.3 * alpha)
		draw_string(font, origin + dir * radius + Vector2(-6, 7), ch,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, col)
