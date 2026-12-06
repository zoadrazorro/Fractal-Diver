class_name LootDrops
extends Node2D
## World pickup beacons (GDD §14.1):
##   - `¤` Wallet Qbit clusters (lost on death until banked at Station)
##   - `◈` Standard / Uncommon / Magic module drops with vertical rarity light beams
##   - `♦` Data Crystal shards

const LootGenScript := preload("res://scripts/economy/loot_gen.gd")
const AgentSystemScript := preload("res://scripts/quests/agent_system.gd")
const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")

const PICKUP_R := 54.0
## Scales every random enemy drop chance (M2 playtest 2026-12-05: drops were
## too plentiful, cut 60%). Guaranteed rewards (minibosses, killed Drifters,
## mining crystals) don't roll, so they ignore it.
const DROP_RATE := 0.4
const DESPAWN_S := 120.0

var sub: Node2D
var drops: Array[Dictionary] = []
var _toasts: Array[Dictionary] = []


## One random drop roll: true with probability `chance` x DROP_RATE.
static func roll(chance: float) -> bool:
	return randf() < chance * DROP_RATE


func clear_drops() -> void:
	drops.clear()
	_toasts.clear()
	queue_redraw()


func _sub_sf_qf() -> Vector2:
	if sub == null:
		return Vector2.ZERO
	var fit: Variant = sub.get("fitting")
	if fit == null:
		return Vector2.ZERO
	return Vector2(float(fit.get("salvage_find")), float(fit.get("qbit_find")))


func spawn_qbits(pos: Vector2, amount: int) -> void:
	if amount <= 0:
		return
	var qf := _sub_sf_qf().y
	var scaled := roundi(float(amount) * (1.0 + maxf(0.0, qf) * 0.01))
	drops.append({
		"kind": "qbits",
		"pos": pos + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0)),
		"amount": maxi(1, scaled),
		"t": 0.0,
		"color": Palette.AMBER,
		"glyph": "¤",
		"label": "+%d ¤ wallet qb" % maxi(1, scaled),
	})


func spawn_crystal(pos: Vector2, tier: int, count: int = 1) -> void:
	drops.append({
		"kind": "crystal",
		"pos": pos + Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0)),
		"tier": tier,
		"count": count,
		"t": 0.0,
		"color": Palette.FOAM,
		"glyph": "♦",
		"label": "+%d T%d Data Crystal" % [count, tier],
	})


func spawn_module(pos: Vector2, tier: int, forced_rarity: String = "", identified: bool = false, min_rarity: String = "") -> Dictionary:
	var sf := _sub_sf_qf().x
	var item := LootGenScript.roll_module(tier, forced_rarity, identified, int(Time.get_ticks_usec()) ^ int(pos.x), sf, min_rarity)
	var col := LootGenScript.rarity_color(str(item.rarity))
	drops.append({
		"kind": "module",
		"pos": pos + Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 24.0)),
		"item": item,
		"t": 0.0,
		"color": col,
		"glyph": "◈",
		"label": LootGenScript.display_name(item),
	})
	return item


func spawn_artifact(pos: Vector2, tier: int, elite: bool = false) -> Dictionary:
	var art := ArtifactSystemScript.roll_artifact(tier, elite, int(Time.get_ticks_usec()) ^ int(pos.x))
	var col := ArtifactSystemScript.rarity_color(str(art.get("rarity", "common")))
	drops.append({
		"kind": "artifact",
		"pos": pos + Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 24.0)),
		"artifact": art,
		"t": 0.0,
		"color": col,
		"glyph": "❖",
		"label": "%s [T%d %s]" % [str(art.get("title", "ARTIFACT")), int(art.get("tier", tier)), str(art.get("rarity", "common")).to_upper()],
	})
	return art


func spawn_cryptic_figure(pos: Vector2, fig_id: String = "", tier: int = 1, category: String = "abyss") -> void:
	drops.append({
		"kind": "figure",
		"pos": pos + Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0)),
		"fig_id": fig_id,
		"category": category,
		"tier": tier,
		"t": 0.0,
		"color": Color("#ffd15c"),
		"glyph": "Ω",
		"label": "CRYPTIC FIGURE %s" % (fig_id.to_upper() if fig_id != "" else "T%d" % tier),
	})


func spawn_lore_chip(pos: Vector2, tier: int = 1, lore_id: String = "") -> void:
	drops.append({
		"kind": "lore",
		"pos": pos + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0)),
		"lore_id": lore_id,
		"tier": tier,
		"t": 0.0,
		"color": Color("#d48cff"),
		"glyph": "✦",
		"label": "LORE ARCHIVE CHIP [T%d]" % tier,
	})


func _process(delta: float) -> void:
	if Game.docked or bool(Game.get("descent_active")):
		return
	for i in range(drops.size() - 1, -1, -1):
		var d := drops[i]
		d.t = float(d.t) + delta
		d.pos = (d.pos as Vector2) + Depth.flow_at(d.pos as Vector2) * 14.0 * delta
		if float(d.t) > DESPAWN_S:
			drops.remove_at(i)
			continue
		if sub and sub.position.distance_to(d.pos as Vector2) <= PICKUP_R:
			_collect(d)
			drops.remove_at(i)
	for i in range(_toasts.size() - 1, -1, -1):
		_toasts[i].t = float(_toasts[i].t) - delta
		if float(_toasts[i].t) <= 0.0:
			_toasts.remove_at(i)
	queue_redraw()


func _collect(d: Dictionary) -> void:
	match str(d.kind):
		"qbits":
			Game.add_wallet_qbits(int(d.amount))
		"crystal":
			Game.add_crystal(int(d.tier), int(d.count))
			Audio.play_sfx("crystal_drop", 0.04, -1.0)
		"module":
			Game.grant_module_item(d.item as Dictionary)
			AgentSystemScript.record_event("pick_drop", 1)
			Audio.play_sfx("lock_complete", 0.04, -2.0)
		"artifact":
			Game.grant_artifact(d.artifact as Dictionary)
			Audio.play_sfx("lock_complete", 0.04, 2.0)
		"figure":
			var fid := str(d.get("fig_id", ""))
			if fid != "" and Game.has_method("collect_figure"):
				Game.collect_figure(fid)
			elif Game.has_method("collect_figure_by_category"):
				Game.collect_figure_by_category(str(d.get("category", "abyss")), int(d.get("tier", 1)), int(Time.get_ticks_usec()))
			Audio.play_cue("lore_chime", 0.02, 2.0)
		"lore":
			var lid := str(d.get("lore_id", ""))
			if lid != "" and Game.has_method("unlock_lore"):
				Game.unlock_lore(lid)
			elif Game.has_method("unlock_next_lore_for_tier"):
				Game.unlock_next_lore_for_tier(int(d.get("tier", 1)))
			Audio.play_cue("lore_chime", 0.02, 0.0)
	_toasts.append({"pos": d.pos, "text": str(d.label), "color": d.color, "t": 2.0})


func _draw() -> void:
	var font := Palette.mono_font
	var t := Depth.time
	for d in drops:
		var pos: Vector2 = d.pos
		var col: Color = d.color
		var pulse := 0.75 + 0.25 * sin(t * 4.0 + pos.x * 0.05)
		# Vertical rarity beacon beam (GDD §14.1).
		draw_line(pos + Vector2(0.0, 12.0), pos + Vector2(0.0, -58.0 * pulse), Color(col, 0.35), 2.0, true)
		draw_circle(pos, 10.0 * pulse, Color(col, 0.16))
		draw_string(font, pos + Vector2(-7.0, 7.0), str(d.glyph), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
		if str(d.kind) in ["module", "artifact", "figure", "lore"]:
			draw_string(font, pos + Vector2(-46.0, 24.0), str(d.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col, 0.9))

	for toast in _toasts:
		var alpha := clampf(float(toast.t) / 2.0, 0.0, 1.0)
		var p := (toast.pos as Vector2) + Vector2(-36.0, -24.0 - (1.0 - alpha) * 28.0)
		draw_string(font, p, str(toast.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(toast.color as Color, alpha))
