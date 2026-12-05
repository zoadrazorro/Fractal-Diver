extends Label
## Terminal-style HUD readout: tier/sublevel/biome, depth, hull defences,
## Engine Charge & Desperation multiplier, portal lock/dive cues, and alerts.

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const ArtifactSystemScript := preload("res://scripts/world/artifact_system.gd")

const CARGO_RISK_THRESHOLD := 25
const TRENCH_PORTAL_RADIUS_M := 65.0
const UP_CURRENT_RADIUS_M := 42.0

var sub: Node
var trench_markers: Node
var main_ref: Node
var artifact_ctrl: Node = null
var _panel: StyleBoxFlat
var _alert: Label
var _bg_layer: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font", Palette.mono_font)
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_color", Palette.TEAL)
	position = Vector2(20, 16)
	_panel = StyleBoxFlat.new()
	_panel.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_panel.border_color = Color(Palette.TEAL, 0.35)
	_panel.set_border_width_all(1)
	_panel.set_content_margin_all(10)
	add_theme_stylebox_override("normal", _panel)

	_bg_layer = Control.new()
	_bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.show_behind_parent = true
	_bg_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_layer.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, size)
		_bg_layer.draw_rect(r, Color(Palette.NAVY, 0.78), true)
		UiText.draw_window_bg(_bg_layer, r)
	)
	add_child(_bg_layer)
	resized.connect(_bg_layer.queue_redraw)

	_alert = Label.new()
	_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert.add_theme_font_override("font", Palette.mono_font)
	_alert.add_theme_font_size_override("font_size", 15)
	_alert.add_theme_color_override("font_color", Palette.AMBER)
	var ap := StyleBoxFlat.new()
	ap.bg_color = Color(Palette.NAVY, 0.86)
	ap.border_color = Color(Palette.AMBER, 0.7)
	ap.set_border_width_all(1)
	ap.set_content_margin_all(6)
	_alert.add_theme_stylebox_override("normal", ap)
	_alert.visible = false
	add_child(_alert)


func _bar(v: float, n: int, on := "#", off := ".") -> String:
	var k := clampi(int(round(clampf(v, 0.0, 1.0) * n)), 0, n)
	return "[" + on.repeat(k) + off.repeat(n - k) + "]"


func _sub_stat_max(prop: String, const_prop: String, fallback: float) -> float:
	if not sub:
		return fallback
	var v: Variant = sub.get(prop)
	if v != null and float(v) > 0.0:
		return float(v)
	var cv: Variant = sub.get(const_prop)
	if cv != null and float(cv) > 0.0:
		return float(cv)
	return fallback


## Determine portal action cue from TrenchMarkers if wired, else directly from Game.layout.
func _portal_cue(world_pos: Vector2) -> Dictionary:
	if Game.in_artifact():
		if artifact_ctrl != null and artifact_ctrl.has_method("prompt"):
			var ap := String(artifact_ctrl.call("prompt", world_pos))
			if ap != "":
				return {"text": ap, "ready": not ap.begins_with("JUMP GATE LOCKED")}
		var beacon_armed := not Game.restore_beacon.is_empty()
		return {
			"text": "RESTORE BEACON ARMED (STRATUM %d)" % int(Game.restore_beacon.get("stratum", 1)) if beacon_armed else "[B] PLANT RESTORE BEACON",
			"ready": false,
		}
	if bool(Game.get("descent_active")):
		return {"text": "DESCENDING — TRENCH LOCK ACTIVE", "ready": false}
	if trench_markers and trench_markers.has_method("nearest_portal"):
		var portal: Dictionary = trench_markers.call("nearest_portal", world_pos)
		if not portal.is_empty():
			var k := String(portal.get("kind", ""))
			if k == "up":
				return {"text": "[E] UP-CURRENT", "ready": true}
			if k == "great":
				return {"text": "[Q] ENTER GREAT TRENCH", "ready": true}
			return {"text": "[Q] DIVE TRENCH", "ready": true}
		if trench_markers.has_method("prompt"):
			var p := String(trench_markers.call("prompt", world_pos))
			if p != "":
				return {"text": p, "ready": false}

	if Game.layout == null:
		return {"text": "DIVE LOCKED: NO TRENCH", "ready": false}

	var pos_m := world_pos / AbyssField.PX_PER_M
	if Game.layout.has_great_trench:
		if pos_m.distance_to(Game.layout.great_trench_pos_m) <= TRENCH_PORTAL_RADIUS_M:
			return {"text": "[Q] ENTER GREAT TRENCH", "ready": true}

	for tr in Game.layout.dive_trenches:
		var mouth: Vector2 = tr.mouth
		var tail: Vector2 = tr.tail
		var seg := tail - mouth
		var len_sq := seg.length_squared()
		var t := clampf((pos_m - mouth).dot(seg) / maxf(len_sq, 1.0), 0.0, 1.0)
		var closest := mouth + seg * t
		if pos_m.distance_to(mouth) <= TRENCH_PORTAL_RADIUS_M or pos_m.distance_to(closest) <= TRENCH_PORTAL_RADIUS_M * 0.85:
			return {"text": "[Q] DIVE TRENCH", "ready": true}

	for up in Game.layout.up_currents:
		if pos_m.distance_to(up.pos as Vector2) <= UP_CURRENT_RADIUS_M:
			return {"text": "[E] UP-CURRENT", "ready": true}

	return {"text": "DIVE LOCKED: NO TRENCH", "ready": false}


func _process(_delta: float) -> void:
	if _bg_layer != null:
		_bg_layer.queue_redraw()
	var hull := 1.0
	var world_pos := Vector2.ZERO
	var pos := Vector2.ZERO
	var chir := "L"
	var sh := 1.0
	var sh_raw := 1.0
	var ar := 1.0
	var dist := 0.0

	if sub:
		hull = float(sub.get("hull_integrity"))
		world_pos = (sub as Node2D).position
		pos = world_pos / AbyssField.PX_PER_M
		chir = "L" if float(sub.get("chirality")) > 0.0 else "R (mirrored)"
		sh_raw = float(sub.get("shield"))
		sh = sh_raw / _sub_stat_max("max_shield", "MAX_SHIELD", 150.0)
		ar = float(sub.get("armor")) / _sub_stat_max("max_armor", "MAX_ARMOR", 200.0)
		dist = world_pos.distance_to(Game.station_pos) / AbyssField.PX_PER_M

	var tier_str := WorldLawsScript.roman(Depth.current_tier)
	var sub_str := WorldLawsScript.sublevel_name(Depth.current_tier, Depth.current_sublevel).to_upper()
	var biome_str := Depth.biome.title if Depth.biome else "UNKNOWN"
	var station_name := WorldLawsScript.station_name(Depth.current_tier)
	var station_str := "%s %4.0f m" % [station_name, dist] if (Game.layout == null or Game.layout.has_station) else "NO STATION"

	var up: String = Game.UPGRADES[Game.upgrade].name if Game.upgrade != "" else "none"
	var shield_exposed := sub != null and sh_raw <= 0.0
	var sh_str := "[EXPOSED!]" if shield_exposed else _bar(sh, 8, "≈", "·")

	var charge_line := ""
	var desp := 1.0
	if sub and sub.get("charge") != null:
		var max_c: float = maxf(1.0, float(sub.get("max_charge"))) if sub.get("max_charge") != null else 100.0
		var cr: float = clampf(float(sub.call("charge_ratio")) if sub.has_method("charge_ratio") else float(sub.get("charge")) / max_c, 0.0, 1.0)
		desp = float(sub.call("desperation_mult")) if sub.has_method("desperation_mult") else 1.0
		var desp_str := "  ▲DESPERATION ×%.2f" % desp if desp > 1.01 else ""
		charge_line = "CHRG %s %3d%%%s\n" % [_bar(cr, 10, "▓", "░"), int(round(cr * 100.0)), desp_str]

	var weap_v: Variant = Game.get("equipped_weapon")
	var weap_id := String(weap_v) if weap_v != null else "dart"
	var weap_str := ("DART %02d" % Game.darts) if weap_id == "dart" else Game.weapon_short_label(weap_id)
	var cue := _portal_cue(world_pos)
	var cue_str: String = cue.text

	var wallet_qb := int(Game.get("wallet_qbits"))
	var cell_cnt := int(Game.consumables.get("charge_cell", 0)) if Game.get("consumables") is Dictionary else 0
	var cell_str := "   [C]CELL:%d" % cell_cnt if cell_cnt > 0 else ""

	var lv_str := "LV %d (+%d)" % [Game.pilot_level, Game.pilot_unspent] if Game.pilot_unspent > 0 else "LV %d" % Game.pilot_level
	var in_art := Game.in_artifact()
	var top_line := ""
	var right_loc_str := station_str
	var radius_m := AbyssField.MAP_RADIUS_M
	if in_art:
		var art: Dictionary = Game.active_artifact
		var art_title := str(art.get("title", "ARTIFACT"))
		var total_strata := maxi(1, int(art.get("strata_count", 4)))
		var cur_stratum := (int(artifact_ctrl.get("stratum_idx")) + 1) if (artifact_ctrl != null and artifact_ctrl.get("stratum_idx") != null) else clampi(int(art.get("current_stratum", 1)), 1, total_strata)
		var topo := str(art.get("topology", "sphere")).replace("_", " ").to_upper()
		var mods_str := str(art.get("sonar_summary", ""))
		if mods_str == "":
			mods_str = ArtifactSystemScript.sonar_modifier_summary(art.get("modifiers", []))
		mods_str = UiText.clip(Palette.mono_font, mods_str, 480.0, 16)
		top_line = "ART: %s · STRATUM %d/%d · %s · MODS: %s" % [
			art_title, cur_stratum, total_strata, topo, mods_str
		]
		var anchors := int(Game.consumables.get("temporal_anchor", 0)) if Game.get("consumables") is Dictionary else 0
		right_loc_str = "BEACON: SET ([B] OVERWRITE)" if not Game.restore_beacon.is_empty() else "[B] PLANT BEACON (%d ANCHORS)" % anchors
		if sub and sub.get("artifact_radius_px") != null and float(sub.get("artifact_radius_px")) > 0.0:
			radius_m = float(sub.get("artifact_radius_px")) / AbyssField.PX_PER_M
	else:
		top_line = "TIER %s · %s · %s   DEPTH %06.1f m   EXP %02d   TIDE %02d   %s" % [
			tier_str, sub_str, biome_str, Depth.depth_m, Game.expedition_index, Game.tide, lv_str
		]

	var nav_hint := "WASD move · LMB fire · SPACE sonar · F/Q gate · B beacon" if in_art else "WASD move · LMB fire · SPACE sonar · F lock/dock · T warp · V wpn"
	text = "%s\nPOS %+06.0f %+06.0f m   R %04.0f/%04.0f   CHIR %s   %s\nSHLD %s  ARMR %s  HULL %s\n%sCARGO %3d ore   BANK %4d qb   WALLET %3d ¤   %s%s   UTILITY %s   [TAB] FIT/PILOT  [I] INV\n%s  ·  %s" % [
		top_line,
		pos.x, -pos.y, pos.length(), radius_m, chir, right_loc_str,
		sh_str, _bar(ar, 8, "#", "·"), _bar(hull, 8, "=", "-"),
		charge_line,
		Game.cargo_ore, Game.qbits, wallet_qb, weap_str, cell_str, up,
		cue_str, nav_hint,
	]

	var crush_danger := false
	if sub and sub.get("hull_rating") != null:
		crush_danger = Depth.current_tier > int(sub.get("hull_rating")) + 1

	var danger := hull <= 0.35 or shield_exposed or crush_danger
	add_theme_color_override("font_color", Palette.AMBER if danger else Palette.TEAL)
	if _panel:
		_panel.border_color = Color(Palette.AMBER, 0.75) if (danger or cue.ready or Game.cargo_ore >= CARGO_RISK_THRESHOLD) else Color(Palette.TEAL, 0.35)

	if _alert:
		var alerts := PackedStringArray()
		var warp_t := float(main_ref.get("warp_spool_t")) if main_ref and main_ref.get("warp_spool_t") != null else -1.0
		if warp_t > 0.0:
			alerts.append("WARP HOME SPOOLING: %.1fs (DON'T TAKE DAMAGE)" % warp_t)
		if crush_danger:
			alerts.append("! CRUSH DEPTH — HULL RATING EXCEEDED")
		if shield_exposed:
			alerts.append("! ARMOR EXPOSED")
		if cue.ready:
			alerts.append(cue_str)
		if Game.active_contracts.size() > 0:
			var parts := PackedStringArray()
			for ac in Game.active_contracts.slice(0, 2):
				parts.append("%s [%d/%d]" % [str(ac.title), int(ac.get("progress", 0)), int(ac.get("target", 1))])
			var more := " (+%d)" % (Game.active_contracts.size() - 2) if Game.active_contracts.size() > 2 else ""
			alerts.append("CONTRACTS %d/%d: %s%s" % [Game.active_contracts.size(), Game.MAX_CONTRACTS, ", ".join(parts), more])
		if Game.cargo_ore >= CARGO_RISK_THRESHOLD:
			if in_art:
				alerts.append("CARGO %d ore — EXTRACT AT JUMP GATE" % Game.cargo_ore)
			else:
				var has_station_here := Game.layout == null or Game.layout.has_station
				if has_station_here:
					alerts.append("CARGO %d ore — RETURN TO %s (%d m)" % [Game.cargo_ore, station_name, int(round(dist))])
				else:
					var st_sub := WorldLawsScript.station_sublevel(Depth.current_tier)
					if Depth.current_sublevel < st_sub:
						alerts.append("CARGO %d ore — DIVE TRENCH TO %s (1 SUBLEVEL DOWN)" % [Game.cargo_ore, station_name])
					else:
						alerts.append("CARGO %d ore — RIDE UP-CURRENT TO %s" % [Game.cargo_ore, station_name])
		if alerts.is_empty():
			_alert.visible = false
		else:
			_alert.text = "   ·   ".join(alerts)
			_alert.position = Vector2(0.0, size.y + 6.0)
			_alert.visible = true
