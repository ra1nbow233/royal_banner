extends SceneTree

const Trial := preload("res://scripts/battle/drill.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)


func _run() -> void:
	var trial := preload("res://scenes/border_trial.tscn").instantiate() as Trial
	root.add_child(trial)
	current_scene = trial
	await process_frame
	await process_frame

	var roster := {}
	for person in trial.registry.all():
		roster[person.role] = roster.get(person.role, 0) + 1
	check(roster == {"spear": 12, "archer": 8, "prince": 1}, "01 basic roster")

	var registry := UnitRegistry.new()
	for index in range(UnitRegistry.LIMIT):
		var faction: String = UnitRegistry.FACTIONS[index % UnitRegistry.FACTIONS.size()]
		registry.spawn(faction, "spear", Vector2i.ZERO)
	var rejects_all := true
	for faction in UnitRegistry.FACTIONS:
		rejects_all = rejects_all and registry.spawn(faction, "spear", Vector2i.ZERO) == null
	check(registry.count() == 200 and rejects_all, "T02 mixed factions share a hard cap")
	registry.remove(1)
	var replacement := registry.spawn("ally", "spear", Vector2i.ZERO)
	check(replacement != null and replacement.id == 201 and registry.count() == 200,
		"Released slot is reusable without reusing stable IDs")

	var point := Vector2(10.2, 12.3)
	check(Trial.inverse_projection(Trial.project_ground(point)).is_equal_approx(point),
		"Projection round trip")
	var nav := trial.navigation
	check(nav.find_path(Vector2i(10, 11), Vector2i(10, 17)).is_empty(), "Wall cells reject paths")
	check(nav.find_path(Vector2i(10, 11), Vector2i(-1, 0)).is_empty(), "Off-map cells reject paths")
	var path := nav.find_path(Vector2i(10, 11), Vector2i(31, 11))
	var valid: bool = not path.is_empty() and path.back() == Vector2i(31, 11)
	var gate := false
	var bridge := false
	for cell in path:
		valid = valid and nav.is_walkable(cell)
		gate = gate or (cell.y == 17 and cell.x in [15, 16])
		bridge = bridge or (cell.x == 27 and cell.y in [20, 21])
	check(valid and gate and bridge, "Path uses the gate and bridge while avoiding obstacles")

	var center := trial.get_global_transform_with_canvas() * (
		Trial.project_ground(trial.prince.ground) - Vector2(0, 21))
	send_mouse(MOUSE_BUTTON_LEFT, true, center)
	send_mouse(MOUSE_BUTTON_LEFT, false, center)
	check(trial.selected.keys() == [trial.prince.id], "Input selects prince by sprite position")
	var before := trial.get_global_transform_with_canvas().affine_inverse() * center
	send_mouse(MOUSE_BUTTON_WHEEL_UP, true, center)
	trial.camera.force_update_scroll()
	var after := trial.get_global_transform_with_canvas().affine_inverse() * center
	check(trial.camera.zoom.x > 0.92 and before.is_equal_approx(after), "Wheel zoom preserves the cursor anchor")
	send_mouse(MOUSE_BUTTON_LEFT, true, center)
	send_mouse(MOUSE_BUTTON_LEFT, false, center)
	check(trial.selected.keys() == [trial.prince.id], "Click mapping stays accurate after zoom")
	var target := Vector2i(14, 13)
	var target_screen := trial.get_global_transform_with_canvas() * Trial.project_ground(Vector2(target))
	send_mouse(MOUSE_BUTTON_RIGHT, true, target_screen)
	check(trial.marker == target, "Right-click maps to the intended ground cell after zoom")
	var begin := Vector2(INF, INF)
	var end := Vector2(-INF, -INF)
	for person in trial.registry.all():
		var screen := trial.get_global_transform_with_canvas() * (
			Trial.project_ground(person.ground) - Vector2(0, 21))
		begin = begin.min(screen - Vector2(20, 20))
		end = end.max(screen + Vector2(20, 20))
	send_mouse(MOUSE_BUTTON_LEFT, true, end)
	send_mouse(MOUSE_BUTTON_LEFT, false, begin)
	check(trial.selected.size() == 21, "Reversed drag selects the full roster")
	trial.select_at(center, center, true)
	check(trial.selected.size() == 21, "Shift preserves selection")
	check(not trial.issue_move(Vector2i(10, 17)), "Blocked order is rejected")
	check(trial.issue_move(Vector2i(29, 19)), "Group move accepted")
	trial.simulate(1.0 / 30)
	check(nav.pending_count() == 5, "Shared navigation dispatch budget")
	check(trial.issue_move(Vector2i(18, 24)) and nav.pending_count() == 21,
		"New order replaces pending destinations")
	for tick in range(360):
		trial.simulate(1.0 / 30)
	var occupied := {}
	var settled := true
	for person in trial.registry.all():
		occupied[person.ground] = true
		settled = settled and person.waypoint == person.path.size()
	check(nav.pending_count() == 0 and settled and occupied.size() == 21,
		"All 21 units reach distinct destinations")

	trial._toggle_stress()
	check(trial.registry.count() == 200, "Playable stress toggle adds exactly 179 units")
	for person in trial.registry.all():
		trial.selected[person.id] = true
	trial.issue_move(Vector2i(32, 23))
	for tick in range(900):
		trial.simulate(1.0 / 30)
	occupied.clear()
	settled = true
	for person in trial.registry.all():
		occupied[person.ground] = true
		settled = settled and person.waypoint == person.path.size()
	check(settled and nav.pending_count() == 0 and occupied.size() == 200,
		"200-unit movement drains queue and reaches distinct destinations")
	trial._toggle_stress()
	check(trial.registry.count() == 21 and trial.selected.size() == 21, "Stress cleanup preserves the roster")

	print("V0.1: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)


func send_mouse(button: MouseButton, down: bool, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = point
	event.global_position = point
	root.push_input(event, true)
