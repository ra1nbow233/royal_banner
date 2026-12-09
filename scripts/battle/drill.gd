extends Node2D

const TILE := Vector2(64, 32)
const FIXED_STEP := 1.0 / 30.0
const DRAG_THRESHOLD := 7.0
const CAPTION := "左键单选／拖动框选 · Shift 追加 · 右键移动 · WASD 平移 · 滚轮缩放 · F 定位王子 · M 全图"
const PALETTE := [Color("#637255"), Color("#69785a"), Color("#6e7a5c"), Color("#647557")]
const GOLD := Color("#f1d38c")

var layout: DrillMap
var navigation: NavigationService
var ground_layer := MeshInstance2D.new()
var map_bounds: Rect2
var scenery: Dictionary[Vector2i, String] = {}
var overview_layer := MeshInstance2D.new()
var overview_people := MultiMeshInstance2D.new()
var registry := UnitRegistry.new()
var selected: Dictionary[int, bool] = {}
var camera := Camera2D.new()
var prince: DrillPerson
var message := "选择部队，穿过南门或从木墙外侧绕行。"
var marker := Vector2i(-1, -1)
var _drag_start := Vector2.ZERO
var _dragging := false
var _clock := 0.0
var _title: Label
var _summary: Label
var _map_picker: OptionButton
var _population: SpinBox
var _mixed: CheckButton
var _feedback: Label
var _overlay: ColorRect


func _ready() -> void:
	add_child(ground_layer)
	ground_layer.z_index = -2
	add_child(overview_layer)
	overview_layer.z_index = -1
	overview_layer.hide()
	add_child(overview_people)
	overview_people.hide()
	overview_people.multimesh = _make_overview_people()
	add_child(camera)
	_make_hud()
	apply_scenario(0, 21, false)


func apply_scenario(index: int, count: int, mixed: bool) -> bool:
	if index < 0 or index >= DrillMap.SIZES.size() or count < 21:
		return false
	var candidate := DrillMap.new(index)
	if count > candidate.capacity:
		message = "地图建议上限为 %d 人。请减少人数或选择更大的地图。" % candidate.capacity
		_refresh_hud()
		return false
	var enemy_count := count / 2 if mixed else 0
	var army_count := count - enemy_count
	if mixed and (index == 0 or army_count < 21 or enemy_count > candidate.enemy_slots.size()):
		message = "双阵营演练需中型以上地图及至少 41 人。"
		_refresh_hud()
		return false

	layout = candidate
	scenery = layout.blocked.duplicate()
	for cell in layout.trees:
		scenery[cell] = "tree"
	navigation = NavigationService.new(layout)
	registry = UnitRegistry.new()
	selected.clear()
	_dragging = false
	_overlay.hide()
	marker = Vector2i(-1, -1)
	_clock = 0.0
	var occupied := {}
	prince = registry.spawn("player", "prince", layout.prince_cell)
	occupied[layout.prince_cell] = true
	if index == 0:
		for rect in [Rect2i(10, 9, 4, 3), Rect2i(16, 9, 4, 2)]:
			var role := "spear" if rect.position.x == 10 else "archer"
			for y in range(rect.position.y, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					var cell := Vector2i(x, y)
					occupied[cell] = true
					registry.spawn("player", role, cell)
	var friendly := registry.count()
	for cell in layout.spawn_slots:
		if friendly >= army_count:
			break
		if not occupied.has(cell) and (index != 0 or layout.maneuver.has_point(cell)):
			var role := "archer" if friendly >= 13 and friendly < 21 else "spear"
			registry.spawn("player", role, cell)
			friendly += 1
	for i in range(enemy_count):
		registry.spawn("enemy", "spear", layout.enemy_slots[i])

	var far := Vector2(layout.size - Vector2i.ONE)
	map_bounds = Rect2(Vector2(-far.y * TILE.x / 2 - 32, -60),
		Vector2((far.x + far.y) * TILE.x / 2 + 64, (far.x + far.y) * TILE.y / 2 + 76))
	camera.zoom = Vector2.ONE * 0.92
	camera.position = project_ground(Vector2(16, 14) if index == 0 else Vector2(layout.prince_cell))
	camera.force_update_scroll()
	ground_layer.mesh = _terrain_mesh()
	overview_layer.mesh = _overview_mesh()
	overview_layer.hide()
	overview_people.hide()
	queue_redraw()
	_map_picker.select(index)
	_population.set_value_no_signal(count)
	_mixed.set_pressed_no_signal(mixed)
	message = "我军 %d 人 · 敌军 %d 人。按 M 查看全图。" % [friendly, enemy_count]
	_title.text = "王旗归来  /  " + layout.title
	_refresh_hud()
	return true


static func project_ground(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * TILE.x / 2, (cell.x + cell.y) * TILE.y / 2)


static func inverse_projection(point: Vector2) -> Vector2:
	return Vector2(point.x / TILE.x + point.y / TILE.y, point.y / TILE.y - point.x / TILE.x)


func _physics_process(delta: float) -> void:
	var direction := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	camera.position += direction.normalized() * 620.0 * delta / camera.zoom.x
	_limit_camera()
	_clock += delta
	while _clock >= FIXED_STEP:
		_clock -= FIXED_STEP
		simulate(FIXED_STEP)
	_update_overview()
	queue_redraw()


func simulate(delta: float) -> void:
	var batch := navigation.take_batch()
	for id in batch:
		var person := registry.find(id)
		if person != null:
			person.assign_path(navigation.find_path(Vector2i(person.ground.round()), batch[id]))
	for person in registry.all():
		person.advance(delta)


func _limit_camera() -> void:
	camera.position = camera.position.clamp(map_bounds.position, map_bounds.end)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _dragging:
		_dragging = false
		_overlay.hide()


func _input(event: InputEvent) -> void:
	if _dragging and event is InputEventMouseMotion:
		var rect := Rect2(_drag_start, event.position - _drag_start).abs()
		_overlay.position = rect.position
		_overlay.size = rect.size
		_overlay.visible = rect.size.length() >= DRAG_THRESHOLD
	if _dragging and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dragging = false
		_overlay.hide()
		select_at(_drag_start, event.position, event.shift_pressed)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F:
				camera.zoom = Vector2.ONE * 0.92
				camera.position = project_ground(prince.ground)
			KEY_M:
				camera.zoom = Vector2.ONE * _overview_zoom()
				camera.position = map_bounds.get_center()
	if not event is InputEventMouseButton or not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			_drag_start = event.position
			_dragging = true
		MOUSE_BUTTON_RIGHT:
			var world_point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			issue_move(Vector2i(inverse_projection(world_point).round()))
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			var before: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			var factor := 1.16 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16
			camera.zoom = Vector2.ONE * clampf(camera.zoom.x * factor, _overview_zoom(), 1.7)
			camera.force_update_scroll()
			var after: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			camera.position += before - after
			_limit_camera()


func select_at(start: Vector2, finish: Vector2, append: bool) -> void:
	if not append:
		selected.clear()
	var rect := Rect2(start, finish - start).abs()
	var box := start.distance_to(finish) >= DRAG_THRESHOLD
	var closest: DrillPerson
	var distance := INF
	var canvas := get_global_transform_with_canvas()
	for person in registry.all():
		if person.faction != "player":
			continue
		var feet := project_ground(person.ground)
		var center := canvas * (feet - Vector2(0, 21))
		if box:
			if rect.has_point(center):
				selected[person.id] = true
		else:
			var offset := finish - center
			if absf(offset.x) <= 14 * camera.zoom.x and absf(offset.y) <= 24 * camera.zoom.y:
				if offset.length_squared() <= distance:
					distance = offset.length_squared()
					closest = person
	if closest != null:
		selected[closest.id] = true
	_refresh_hud()


func issue_move(anchor: Vector2i) -> bool:
	if selected.is_empty():
		message = "请先选中我军。"
		_refresh_hud()
		return false
	if not navigation.is_walkable(anchor):
		message = "目标受阻，请选择道路或空地。"
		_refresh_hud()
		return false
	var reserved := {}
	for person in registry.all():
		if not selected.has(person.id):
			var cell := Vector2i(person.ground.round())
			var last: Vector2i = cell if person.path.is_empty() else person.path.back()
			reserved[cell] = true
			reserved[navigation.pending_destination(person.id, last)] = true
	var slots := navigation.formation(anchor, selected.size(), reserved)
	if slots.size() != selected.size():
		message = "目标附近没有足够的站位。"
		_refresh_hud()
		return false
	# Closest units take the closest remaining slots, reducing crossed routes.
	var ids := selected.keys()
	var index := 0
	for slot in slots:
		var best := 0
		var distance := INF
		for candidate in range(ids.size()):
			var ground := registry.find(ids[candidate]).ground
			var cost := ground.distance_squared_to(Vector2(slot))
			if cost < distance:
				best = candidate
				distance = cost
		navigation.request(ids.pop_at(best), slot)
		index += 1
	marker = anchor
	message = "已下达移动命令 · %d 人" % index
	_refresh_hud()
	return true


func _overview_zoom() -> float:
	var available := get_viewport_rect().size - Vector2(48, 225)
	return clampf(minf(available.x / map_bounds.size.x, available.y / map_bounds.size.y), 0.08, 0.92)


func _apply_controls() -> void:
	_population.apply()
	apply_scenario(_map_picker.selected, int(_population.value), _mixed.button_pressed)
	_population.get_line_edit().release_focus()


func _make_hud() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var screen := Control.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font = preload("res://assets/drill_font.otf")
	theme.default_font_size = 17
	screen.theme = theme

	var header := PanelContainer.new()
	screen.add_child(header)
	header.position = Vector2(24, 22)
	header.add_theme_stylebox_override("panel", _panel())
	var stack := VBoxContainer.new()
	header.add_child(stack)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 28)
	_title.add_theme_color_override("font_color", GOLD)
	stack.add_child(_title)
	_summary = Label.new()
	stack.add_child(_summary)

	var settings := PanelContainer.new()
	screen.add_child(settings)
	settings.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	settings.offset_left = -485
	settings.offset_right = -24
	settings.offset_top = 22
	settings.add_theme_stylebox_override("panel", _panel())
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 8)
	settings.add_child(options)
	_map_picker = OptionButton.new()
	_map_picker.focus_mode = Control.FOCUS_NONE
	for name in ["小型", "中型", "大型", "超大型"]:
		_map_picker.add_item(name)
	options.add_child(_map_picker)
	_population = SpinBox.new()
	_population.min_value = 21
	_population.max_value = UnitRegistry.LIMIT
	_population.value = 21
	_population.suffix = "人"
	_population.custom_minimum_size.x = 102
	options.add_child(_population)
	_mixed = CheckButton.new()
	_mixed.focus_mode = Control.FOCUS_NONE
	_mixed.text = "双阵营"
	options.add_child(_mixed)
	var apply := Button.new()
	apply.focus_mode = Control.FOCUS_NONE
	apply.text = "开始演练"
	apply.pressed.connect(_apply_controls)
	options.add_child(apply)
	_population.get_line_edit().text_submitted.connect(func(_text: String) -> void: _apply_controls.call_deferred())
	_map_picker.item_selected.connect(func(index: int) -> void:
		var candidate := DrillMap.new(index)
		message = "%s · 建议上限 %d 人。选择人数后开始演练。" % [candidate.title, candidate.capacity]
		_refresh_hud())

	var footer := PanelContainer.new()
	screen.add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 24
	footer.offset_right = -24
	footer.offset_top = -100
	footer.offset_bottom = -22
	footer.add_theme_stylebox_override("panel", _panel())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	footer.add_child(row)
	var instructions := VBoxContainer.new()
	instructions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(instructions)
	var controls := Label.new()
	controls.text = CAPTION
	instructions.add_child(controls)
	_feedback = Label.new()
	_feedback.add_theme_color_override("font_color", GOLD)
	instructions.add_child(_feedback)
	_overlay = ColorRect.new()
	_overlay.color = Color(0.9, 0.81, 0.47, 0.23)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.hide()
	screen.add_child(_overlay)


func _panel() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#192620f2")
	style.border_color = Color("#857752")
	style.set_border_width_all(1)
	style.set_content_margin_all(12)
	return style


func _refresh_hud() -> void:
	_summary.text = "V%s · 已选 %d · 在场 %d / %d · %d × %d 格" % [
		ProjectSettings.get_setting("application/config/version"), selected.size(),
		registry.count(), layout.capacity, layout.size.x, layout.size.y]
	_feedback.text = message


func _terrain_mesh() -> ArrayMesh:
	var colors := {"water": Color("#416f74"), "bridge": Color("#af9470"),
		"road": Color("#a38b63"), "yard": Color("#8a866a"), "garrison": Color("#788c71"),
		"muster": Color("#997c60"), "supply": Color("#9b9069"), "exercise": Color("#718663"),
		"grove": Color("#53684c")}
	var vertices := PackedVector2Array()
	var palette := PackedColorArray()
	var triangles := PackedInt32Array()
	for y in range(layout.size.y):
		for x in range(layout.size.x):
			var cell := Vector2i(x, y)
			var color: Color = PALETTE[(x * 13 + y * 17 + x * y) % PALETTE.size()]
			var surface: String = layout.surfaces.get(cell, "")
			if layout.blocked.get(cell) == "water":
				surface = "water"
			if colors.has(surface):
				color = color.lerp(colors[surface], 0.78)
			var start := vertices.size()
			vertices.append_array(_diamond(project_ground(Vector2(cell))))
			for corner in range(4):
				palette.append(color)
			for corner in [0, 1, 2, 0, 2, 3]:
				triangles.append(start + corner)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = palette
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _overview_mesh() -> ArrayMesh:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var cells := scenery.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
	var materials := {"stone": Color("#a8a697"), "wall": Color("#b09367"),
		"rock": Color("#96978c"), "store": Color("#cbab83")}
	for cell in cells:
		var point := project_ground(Vector2(cell))
		var kind := scenery[cell]
		if kind == "tree":
			_append_face(vertices, colors, _diamond(point), Color("#42543e"))
			_append_face(vertices, colors, PackedVector2Array([point - Vector2(0, 61),
				point + Vector2(17, -19), point + Vector2(0, -12), point + Vector2(-17, -19)]),
				Color("#4c654f"))
		elif kind != "water":
			var base := _diamond(point)
			var top := _diamond(point - Vector2(0, 41))
			var color: Color = materials[kind]
			_append_face(vertices, colors, PackedVector2Array([base[0], base[3], top[3], top[0]]), color.darkened(0.43))
			_append_face(vertices, colors, PackedVector2Array([base[3], base[2], top[2], top[3]]), color.darkened(0.25))
			_append_face(vertices, colors, top, color)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _append_face(vertices: PackedVector2Array, colors: PackedColorArray,
		face: PackedVector2Array, color: Color) -> void:
	for index in [0, 1, 2, 0, 2, 3]:
		vertices.append(face[index])
		colors.append(color)


func _make_overview_people() -> MultiMesh:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	_append_face(vertices, colors, PackedVector2Array([Vector2(-10, -38), Vector2(10, -38),
		Vector2(8, -1), Vector2(-8, -1)]), Color.WHITE)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_2D
	instances.use_colors = true
	instances.mesh = mesh
	instances.instance_count = UnitRegistry.LIMIT
	instances.visible_instance_count = 0
	return instances


func _update_overview() -> void:
	var show_overview := camera.zoom.x < 0.45
	overview_layer.visible = show_overview
	overview_people.visible = show_overview
	if not show_overview:
		return
	var people := registry.all()
	var instances := overview_people.multimesh
	for i in range(people.size()):
		var person := people[i]
		instances.set_instance_transform_2d(i, Transform2D(0.0, project_ground(person.ground)))
		var color := Color("#d97069") if person.faction == "player" else Color("#78abc9")
		if selected.has(person.id) or person.role == "prince":
			color = GOLD
		instances.set_instance_color(i, color)
	instances.visible_instance_count = people.size()


func _draw() -> void:
	if layout == null:
		return
	var ordered: Array[Dictionary] = []
	var visible := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	visible = visible.grow(95)
	if not overview_layer.visible:
		for cell in scenery:
			var kind := scenery[cell]
			var point := project_ground(Vector2(cell))
			if kind != "water" and visible.has_point(point):
				ordered.append({"point": point, "kind": kind})
	if marker.x >= 0:
		var outline := _diamond(project_ground(Vector2(marker)))
		outline.append(outline[0])
		draw_polyline(outline, GOLD, 2, true)
	if not overview_people.visible:
		for person in registry.all():
			var point := project_ground(person.ground)
			if visible.has_point(point):
				ordered.append({"point": point, "kind": "person", "person": person})
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.point.y < b.point.y)
	for item in ordered:
		var point: Vector2 = item.point
		match item.kind:
			"wall":
				_draw_wall(point, Color("#786047"))
			"stone":
				_draw_wall(point, Color("#79776b"))
			"rock":
				_draw_wall(point, Color("#696b60"))
			"store":
				_draw_wall(point, Color("#9d7453"))
			"tree":
				_draw_tree(point)
			"person":
				_draw_person(point, item.person)


	for cell in layout.labels:
		var point := project_ground(Vector2(cell))
		if visible.has_point(point):
			var font := preload("res://assets/drill_font.otf")
			var label: String = layout.labels[cell]
			var font_size := roundi(19.0 / camera.zoom.x)
			var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var origin := point - Vector2(0, 6.0 / camera.zoom.x)
			draw_rect(Rect2(origin - Vector2(5, font_size), Vector2(width + 10, font_size + 5)), Color("#1d2925e8"))
			draw_string(font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, GOLD)


func _diamond(center: Vector2) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(-32, 0), center + Vector2(0, -16),
		center + Vector2(32, 0), center + Vector2(0, 16)])


func _draw_wall(point: Vector2, color: Color) -> void:
	var base := _diamond(point)
	var top := _diamond(point - Vector2(0, 41))
	draw_colored_polygon(PackedVector2Array([base[0], base[3], top[3], top[0]]), color.darkened(0.23))
	draw_colored_polygon(PackedVector2Array([base[3], base[2], top[2], top[3]]), color)
	draw_colored_polygon(top, color.lightened(0.33))
	for i in range(1, 5):
		var a := base[0].lerp(base[3], i / 5.0)
		var b := base[3].lerp(base[2], i / 5.0)
		draw_line(a, a - Vector2(0, 41), Color("#49392c"), 1)
		draw_line(b, b - Vector2(0, 41), Color("#554331"), 1)


func _draw_tree(point: Vector2) -> void:
	draw_colored_polygon(_diamond(point), Color("#42543e"))
	draw_line(point, point - Vector2(0, 28), Color("#65503a"), 5)
	for i in range(3):
		var peak := point - Vector2(0, 43 + i * 10)
		var width := 19.0 - i * 4
		var tint := Color("#344d3a").lightened(i * 0.08)
		draw_colored_polygon(PackedVector2Array([peak, peak + Vector2(width, 23),
			peak + Vector2(0, 28), peak + Vector2(-width, 23)]), tint)


func _draw_person(point: Vector2, person: DrillPerson) -> void:
	draw_colored_polygon(PackedVector2Array([point + Vector2(-11, 0), point + Vector2(0, -5),
		point + Vector2(11, 0), point + Vector2(0, 5)]), Color("#21312688"))
	if selected.has(person.id):
		draw_arc(point, 12, 0, TAU, 24, GOLD, 2, true)
	var coat := Color("#b44b50")
	if person.role == "archer":
		coat = Color("#a18859")
	elif person.role == "prince":
		coat = Color("#d74856")
	draw_line(point + Vector2(-4, -1), point + Vector2(-5, -16), Color("#292d2c"), 4)
	draw_line(point + Vector2(4, -1), point + Vector2(5, -16), Color("#292d2c"), 4)
	if person.faction == "enemy":
		coat = Color("#527c9d")
	draw_colored_polygon(PackedVector2Array([point + Vector2(-8, -29), point + Vector2(8, -29),
		point + Vector2(7, -12), point + Vector2(-7, -12)]), coat)
	draw_circle(point + Vector2(0, -33), 6, Color("#c0c6bb"), true, -1, true)
	match person.role:
		"spear":
			draw_line(point + Vector2(9, -10), point + Vector2(13, -45), Color("#d9c9a2"), 2, true)
		"archer":
			draw_arc(point + Vector2(7, -23), 9, -PI / 2, PI / 2, 12, Color("#ead9ae"), 2, true)
		"prince":
			draw_line(point + Vector2(11, -10), point + Vector2(11, -58), GOLD, 2)
			draw_colored_polygon(PackedVector2Array([point + Vector2(11, -57),
				point + Vector2(31, -53), point + Vector2(11, -45)]), coat)
