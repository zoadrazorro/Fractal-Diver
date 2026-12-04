extends Node
## Strict deep-sea palette shared by every layer (fractal, vector, ASCII, UI).

const NAVY := Color("#060b1f")
const NAVY_DEEP := Color("#0d1636")
const VIOLET_DEEP := Color("#24123f")
const VIOLET := Color("#3b1f5c")
const TEAL := Color("#2de2c4")
const AMBER := Color("#ffb000")
const FOAM := Color("#d8fff6")

var mono_font: SystemFont


func _init() -> void:
	mono_font = SystemFont.new()
	mono_font.font_names = PackedStringArray([
		"DejaVu Sans Mono", "Liberation Mono", "Noto Sans Mono",
		"Ubuntu Mono", "Consolas", "Courier New", "monospace",
	])
