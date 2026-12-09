extends Node2D

const TILE := Vector2(64, 32)
const FIXED_STEP := 1.0 / 30.0
const DRAG_THRESHOLD := 7.0
const CAPTION := "左键单选／拖动框选 · Shift 追加 · 右键移动 · WASD 平移 · 滚轮缩放 · F 定位王子"
const PALETTE := [Color("#637255"), Color("#69785a"), Color("#6e7a5c"), Color("#647557")]
const GOLD := Color("#f1d38c")

var navigation := NavigationService.new()
var registry := UnitRegistry.new()
var selected: Dictionary[int, bool] = {}
var camera := Camera2D.new()
var prince: DrillPerson
var stress_ids: Array[int] = []
var message := "选择部队，穿过南门或从木墙外侧绕行。"
var marker := Vector2i(-1, -1)
var _drag_start := Vector2.ZERO
var _dragging := false
var _clock := 0.0
var _summary: Label
var _feedback: Label
var _overlay: ColorRect


func _ready() -> void:
	add_child(camera)
	camera.zoom = Vector2.ONE * 0.92
	for rect in [Rect2i(10, 9, 4, 3), Rect2i(16, 9, 4, 2)]:
		var role := "spear" if rect.position.x == 10 else "archer"
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				registry.spawn("player", role, Vector2i(x, y))
	prince = registry.spawn("player", "prince", Vector2i(15, 13))
	camera.position = project_ground(Vector2(16, 14))
	_make_hud()
	_refresh_hud()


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
	camera.position = camera.position.clamp(Vector2(-900, -30), Vector2(1090, 1050))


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
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		camera.position = project_ground(prince.ground)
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
			camera.zoom = Vector2.ONE * clampf(camera.zoom.x * factor, 0.62, 1.7)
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
	var slots := navigation.formation(anchor, selected.size())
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


func _toggle_stress() -> void:
	if not stress_ids.is_empty():
		for id in stress_ids:
			navigation.cancel(id)
			selected.erase(id)
			registry.remove(id)
		stress_ids.clear()
		message = "已清除压力测试人物。"
	else:
		var cells := navigation.formation(Vector2i(14, 23), UnitRegistry.LIMIT)
		var occupied := {}
		for person in registry.all():
			occupied[Vector2i(person.ground.round())] = true
		for cell in cells:
			if occupied.has(cell):
				continue
			var person := registry.spawn("player", "spear", cell)
			if person == null:
				break
			stress_ids.append(person.id)
		var excess := registry.spawn("enemy", "spear", Vector2i(0, 0))
		assert(excess == null)
		message = "已填满 200 人 · 第 201 人生成已拒绝。"
	_refresh_hud()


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
	var title := Label.new()
	title.text = "王旗归来  /  边境试炼"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", GOLD)
	stack.add_child(title)
	_summary = Label.new()
	stack.add_child(_summary)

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
	var button := Button.new()
	button.text = "切换 200 人测试"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_toggle_stress)
	row.add_child(button)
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
	_summary.text = "V0.1 · 已选 %d · 在场 %d / %d" % [selected.size(), registry.count(), UnitRegistry.LIMIT]
	_feedback.text = message


func _draw() -> void:
	for y in range(NavigationService.SIZE.y):
		for x in range(NavigationService.SIZE.x):
			var cell := Vector2i(x, y)
			var color: Color = PALETTE[(x * 13 + y * 17 + x * y) % PALETTE.size()]
			if x == 27 and navigation.blocked.has(cell):
				color = Color("#3d686e") if y % 3 == 0 else Color("#416f74")
			elif (x in [15, 16] and y >= 13 and y <= 21) or (y in [20, 21] and x >= 13):
				color = Color("#a38b63")
			if Rect2i(9, 7, 12, 10).has_point(cell) and color in PALETTE:
				color = color.lerp(Color("#a39574"), 0.36)
			var center := project_ground(Vector2(cell))
			draw_colored_polygon(_diamond(center), color)
	if marker.x >= 0:
		var outline := _diamond(project_ground(Vector2(marker)))
		outline.append(outline[0])
		draw_polyline(outline, GOLD, 2, true)
	var ordered: Array[Dictionary] = []
	for cell in navigation.blocked:
		var kind := navigation.blocked[cell]
		if kind != "water":
			var point := project_ground(Vector2(cell))
			ordered.append({"point": point, "kind": kind})
	for person in registry.all():
		ordered.append({"point": project_ground(person.ground), "kind": "person", "person": person})
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.point.y < b.point.y)
	for item in ordered:
		var point: Vector2 = item.point
		match item.kind:
			"wall":
				_draw_wall(point)
			"tree":
				_draw_tree(point)
			"person":
				_draw_person(point, item.person)


func _diamond(center: Vector2) -> PackedVector2Array:
	return PackedVector2Array([center + Vector2(-32, 0), center + Vector2(0, -16),
		center + Vector2(32, 0), center + Vector2(0, 16)])


func _draw_wall(point: Vector2) -> void:
	var base := _diamond(point)
	var top := _diamond(point - Vector2(0, 41))
	draw_colored_polygon(PackedVector2Array([base[0], base[3], top[3], top[0]]), Color("#5a4636"))
	draw_colored_polygon(PackedVector2Array([base[3], base[2], top[2], top[3]]), Color("#786047"))
	draw_colored_polygon(top, Color("#b09367"))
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
