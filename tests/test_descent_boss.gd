extends SceneTree
## Verifies M3.2b Recursor Fry splitting, Fold Ray core targeting, and Great Trench Depth Warden miniboss.
##   $GODOT --headless --path . -s tests/test_descent_boss.gd   -> "DONE fails=0"

var _f := 0
var _fails := 0
var _main: Node2D


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
		return false
	if _f < 3:
		return false

	var dm: Node2D = _main.descent_mode
	var cryptids: Node2D = dm.get("cryptids")

	# Start a Great Trench Descent from Tier I Low -> Tier II
	var portal := {"kind": "great", "pos": _main.sub.position}
	dm.start_descent(portal, 1, 2)
	_check("Great trench sets is_great_trench", dm.is_great_trench)

	# 1. Recursor Fry splits once into 2 mini fry when destroyed
	cryptids.call("reset")
	cryptids.call("spawn_cryptid", "recursor_fry", Vector2(0, 0), -10.0, 1)
	var hits1 := int(cryptids.call("damage_local", Vector2(0, 0), 10.0, 50.0))
	var minis := 0
	for c in cryptids.cryptids:
		if str((c as Dictionary).get("kind", "")) == "recursor_fry_mini":
			minis += 1
	_check("Recursor Fry splits once into 2 mini fry on kill", hits1 == 1 and minis == 2)

	# Killing a mini fry does not split further
	var mini_pos := ((cryptids.cryptids[0] as Dictionary).pos) as Vector2
	cryptids.call("damage_local", mini_pos, 5.0, 50.0)
	var after_minis := 0
	for c in cryptids.cryptids:
		if str((c as Dictionary).get("kind", "")) == "recursor_fry_mini":
			after_minis += 1
	_check("Mini fry dies without re-splitting", after_minis == 1)

	# 2. Fold Ray wing glance vs core hit
	cryptids.call("reset")
	var ray: Dictionary = cryptids.call("spawn_cryptid", "fold_ray", Vector2(0, 0), -10.0, 1)
	var hp0 := float(ray.hp)
	cryptids.call("damage_local", Vector2(56.0, 0.0), 4.0, 10.0)
	var wing_dmg := hp0 - float(ray.hp)
	var hp1 := float(ray.hp)
	cryptids.call("damage_local", Vector2(0.0, 0.0), 4.0, 10.0)
	var core_dmg := hp1 - float(ray.hp)
	_check("Fold Ray wings deflect shots while amber core takes full damage", wing_dmg < 3.0 and is_equal_approx(core_dmg, 10.0))

	# 3. Depth Warden blocks Great Trench at progress >= 0.78 until >= 2 segments broken
	cryptids.call("reset")
	dm.progress = 0.90
	dm._process(0.1)
	_check("Depth Warden spawns on Great Trench at >=78%", bool(cryptids.call("warden_is_active")) and bool(cryptids.call("warden_is_blocking")))
	dm.progress = 0.99
	dm._process(0.05)
	_check("Depth Warden blocks extraction while intact (clamps <= 0.94)", dm.active and dm.progress <= 0.94 + 1e-4)

	var segs: Array = cryptids.warden.get("segments", [])
	for idx in 2:
		var sd := segs[idx] as Dictionary
		var sp: Vector2 = cryptids.call("_warden_seg_pos", sd)
		cryptids.call("damage_local", sp, 8.0, 120.0)
	cryptids.call("step_warden", 0.05, dm._sub_local)
	_check("Breaking 2 segments unblocks breach", int(cryptids.call("warden_broken_count")) == 2 and not bool(cryptids.call("warden_is_blocking")))

	dm.progress = 1.0
	dm._process(0.05)
	_check("Breaching Depth Warden finishes Great Trench into Tier II", not dm.active and dm.warden_breached and root.get_node("Depth").current_tier == 2)

	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
	return true
