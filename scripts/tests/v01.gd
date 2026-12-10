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

	_test_map_scale(trial)
	_test_forest_movement(trial)
	_test_forest_layers(trial)

	print("V%s: %d/%d passed" % [ProjectSettings.get_setting("application/config/version"), checks - failures, checks])
	quit(1 if failures else 0)


func _test_map_scale(trial: Trial) -> void:
	var previous_capacity := 0
	for index in range(4):
		var layout := DrillMap.new(index)
		var sized: bool = layout.size == DrillMap.SIZES[index]
		var walkable := NavigationService.new(layout)
		var open_cells := walkable.formation(layout.prince_cell, layout.capacity)
		check(sized and open_cells.size() == layout.capacity and layout.capacity >= previous_capacity,
			"Map %d area-derived capacity %d" % [index, layout.capacity])
		previous_capacity = layout.capacity
		var valid := trial.apply_scenario(index, layout.capacity, false)
		var occupied := {}
		var has_clearance := true
		for person in trial.registry.all():
			var cell := Vector2i(person.ground)
			for other: Vector2i in occupied:
				if index > 0 and other.distance_squared_to(cell) < 4:
					has_clearance = false
			occupied[cell] = true
			valid = valid and walkable.is_walkable(cell)
		check(valid and occupied.size() == layout.capacity and has_clearance,
			"Map %d fits its maximum population at unique deployment cells" % index)

	check(trial.apply_scenario(0, 21, false), "Preserve the teaching scenario")
	check(not trial.apply_scenario(0, 200, false) and trial.registry.count() == 21,
		"Small map rejects 200 without changing the active scenario")
	trial._map_picker.select(2)
	trial._population.get_line_edit().text = "200"
	trial._mixed.set_pressed_no_signal(true)
	trial._apply_controls()
	check(trial.layout.size == DrillMap.SIZES[2] and trial.registry.count() == 200,
		"Start accepts the typed troop count and independently chosen map")
	trial._map_picker.select(0)
	trial._apply_controls()
	check(trial.layout.size == DrillMap.SIZES[2] and trial.registry.count() == 200,
		"Changing the map does not silently lower the count or replace the active drill")
	var castle := trial.layout
	var nav := trial.navigation
	var deployed := [0, 0]
	for person in trial.registry.all():
		if person.faction == "player" and castle.garrison.has_point(Vector2i(person.ground)):
			deployed[0] += 1
		if person.faction == "enemy" and castle.muster.has_point(Vector2i(person.ground)):
			deployed[1] += 1
	check(deployed == [100, 100], "100 garrison and 100 enemy muster cells")
	check(castle.gates.size() == 4 and castle.bridges.size() == 2 and castle.logistics.get_area() > 150,
		"Castle has reserve logistics, four entrances and alternate crossings")
	check(not nav.find_path(castle.prince_cell, castle.logistics.get_center()).is_empty(),
		"Logistics reserve is accessible from garrison")
	var far := Vector2i(castle.size.x - 3, castle.size.y - 4)
	var long_path := nav.find_path(castle.prince_cell, far)
	check(long_path.size() >= 80 and long_path.back() == far, "Long route reaches far bank")

	# Seal other exits and one bridge in a test copy to force the narrow eastern route.
	var narrow := DrillMap.new(2)
	var gate := narrow.gates[1]
	var bridge := narrow.bridges[0]
	for exit in [narrow.gates[0], narrow.gates[2], narrow.gates[3], narrow.bridges[1]]:
		for y in range(exit.position.y, exit.end.y):
			for x in range(exit.position.x, exit.end.x):
				narrow.blocked[Vector2i(x, y)] = "wall"
	check(trial.apply_scenario(2, 200, false), "Large castle admits 200 controllable figures")
	# The first 100 represent a garrison at the far side of the narrow exit.
	trial.navigation = NavigationService.new(narrow)
	var tested: Array[DrillPerson] = []
	for person in trial.registry.all():
		if castle.garrison.has_point(Vector2i(person.ground)) and tested.size() < 100:
			trial.selected[person.id] = true
			tested.append(person)
	check(trial.issue_move(castle.muster.get_center()), "Issue 100-person cross-map order")
	trial.simulate(1.0 / 30)
	check(trial.navigation.pending_count() == 84, "Narrow route keeps the 16-path tick budget")
	for tick in range(3300):
		trial.simulate(1.0 / 30)
	var endpoints := {}
	var crossed := true
	for person in tested:
		var used_gate := false
		var used_bridge := false
		for cell in person.path:
			used_gate = used_gate or gate.has_point(cell)
			used_bridge = used_bridge or bridge.has_point(cell)
		var stop := Vector2i(person.ground)
		crossed = crossed and used_gate and used_bridge and person.waypoint == person.path.size()
		for other: Vector2i in endpoints:
			crossed = crossed and other.distance_squared_to(stop) >= 4
		endpoints[stop] = true
	check(crossed and endpoints.size() == 100 and trial.navigation.pending_count() == 0,
		"100 figures cross narrow gate and bridge, finish with two-cell spacing")

	trial.apply_scenario(3, 200, false)
	for person in trial.registry.all():
		trial.selected[person.id] = true
	var target := trial.layout.muster.get_center()
	check(trial.issue_move(target), "XL map accepts a 200-person move across the river")
	for tick in range(3600):
		trial.simulate(1.0 / 30)
	endpoints.clear()
	var positions_valid := true
	for person in trial.registry.all():
		endpoints[person.ground] = true
		positions_valid = positions_valid and person.waypoint == person.path.size()
	check(positions_valid and endpoints.size() == 200 and trial.navigation.pending_count() == 0,
		"200 planned routes complete with distinct positions on the XL map")
	var overview := InputEventKey.new()
	overview.physical_keycode = KEY_M
	overview.pressed = true
	root.push_input(overview, true)
	trial.camera.force_update_scroll()
	var actual := trial.get_global_transform_with_canvas() * trial.map_bounds
	check(root.get_visible_rect().encloses(actual), "XL overview frames the complete playable map")
	trial.camera.position = trial.map_bounds.end + Vector2(500, 500)
	trial._limit_camera()
	check(trial.camera.position == trial.map_bounds.end, "Camera bounds track the XL terrain")
	overview.physical_keycode = KEY_F
	root.push_input(overview, true)
	check(trial.camera.position.is_equal_approx(Trial.project_ground(trial.prince.ground)),
		"Camera returns from overview to command scale and follows the prince")


func _test_forest_movement(trial: Trial) -> void:
	var trees_walkable := true
	var obstacles_solid := true
	for index in range(DrillMap.SIZES.size()):
		var map := DrillMap.new(index)
		var nav := NavigationService.new(map)
		trees_walkable = trees_walkable and not map.trees.is_empty()
		for cell in map.trees:
			trees_walkable = trees_walkable and nav.is_walkable(cell)
		for cell in map.blocked:
			obstacles_solid = obstacles_solid and not nav.is_walkable(cell)
	check(trees_walkable, "Every tree cell on all four maps is walkable")
	check(obstacles_solid, "Walls, water, rocks and stores still block movement")
	var border := DrillMap.new(0)
	var path := NavigationService.new(border).find_path(Vector2i(3, 9), Vector2i(6, 9))
	check(path.size() == 4 and path.has(Vector2i(4, 9)) and path.has(Vector2i(5, 9)),
		"Teaching-map path crosses trees without detouring")

	trial.apply_scenario(2, 21, false)
	var target := Vector2i(13, 9)
	for person in trial.registry.all():
		trial.selected[person.id] = true
	check(trial.layout.trees.has(target) and trial.issue_move(target),
		"Group move accepts a destination with a tree inside the forest")
	for tick in range(1200):
		trial.simulate(1.0 / 30)
	var occupied := {}
	var finished := true
	for person in trial.registry.all():
		occupied[Vector2i(person.ground)] = true
		finished = finished and person.waypoint == person.path.size()
	check(finished and occupied.size() == 21 and occupied.has(target),
		"Entire group arrives with individual positions including the forest target")


func _test_forest_layers(trial: Trial) -> void:
	var tree := Vector2(13, 9)
	var sprite := trial.person_sprites[trial.prince.id]
	var ordered := trial.tree_layer.z_index < trial.near_layer.z_index
	var mesh := trial.tree_layer.mesh
	for offset in [Vector2(-0.04, 0), Vector2.ZERO, Vector2(0.04, 0)]:
		trial.prince.ground = tree + offset
		trial._update_visual_positions()
		ordered = ordered and sprite.position.is_equal_approx(Trial.project_ground(trial.prince.ground))
		ordered = ordered and trial.tree_layer.mesh == mesh
		ordered = ordered and sprite.get_parent() == trial.near_layer
	check(ordered and trial.near_layer.visible, "Trees remain behind retained soldiers across shared ground depth")
	var first_texture: Texture2D
	var shared := true
	for person in trial.registry.all():
		if person.role == "spear":
			var texture := trial.person_sprites[person.id].texture
			if first_texture == null:
				first_texture = texture
			shared = shared and first_texture == texture
	check(first_texture != null and shared, "Near-view spearmen reuse their cached sprite texture")


func send_mouse(button: MouseButton, down: bool, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = point
	event.global_position = point
	root.push_input(event, true)
