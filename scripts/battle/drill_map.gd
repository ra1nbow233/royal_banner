class_name DrillMap
extends RefCounted

const SPACING := 2
const CELLS_PER_PERSON := 11
const NAMES := ["边境试炼", "河谷哨堡", "双桥石堡", "山口要塞"]
const SIZES := [Vector2i(36, 30), Vector2i(60, 48), Vector2i(96, 76), Vector2i(132, 104)]

var title: String
var size: Vector2i
var blocked: Dictionary[Vector2i, String] = {}
var trees: Array[Vector2i] = []
var surfaces: Dictionary[Vector2i, String] = {}
var gates: Array[Rect2i] = []
var bridges: Array[Rect2i] = []
var labels: Dictionary[Vector2i, String] = {}
var garrison: Rect2i
var maneuver: Rect2i
var muster: Rect2i
var logistics: Rect2i
var prince_cell: Vector2i
var spawn_slots: Array[Vector2i]
var enemy_slots: Array[Vector2i]
var capacity: int
var usable_cells: int


func _init(index: int = 0) -> void:
	title = NAMES[index]
	size = SIZES[index]
	if index == 0:
		_border()
	else:
		_fort()
	trees = trees.filter(func(cell: Vector2i) -> bool: return not blocked.has(cell))
	spawn_slots = _spaced_slots(garrison)
	spawn_slots.append_array(_spaced_slots(maneuver))
	enemy_slots = _spaced_slots(muster)
	usable_cells = _walkable_area(garrison) + _walkable_area(maneuver) + _walkable_area(muster) + _walkable_area(logistics)
	# Reserve room for circulation and for both sides to regroup.
	capacity = mini(UnitRegistry.LIMIT, mini(spawn_slots.size(), usable_cells / CELLS_PER_PERSON))


func _border() -> void:
	garrison = Rect2i(9, 7, 12, 10)
	maneuver = Rect2i(8, 20, 14, 8)
	muster = Rect2i(29, 17, 6, 10)
	logistics = Rect2i(1, 17, 5, 5)
	gates = [Rect2i(15, 17, 2, 1)]
	bridges = [Rect2i(27, 20, 1, 2)]
	_paint(garrison, "yard")
	_paint(Rect2i(15, 13, 2, 9), "road")
	_paint(Rect2i(13, 20, 23, 2), "road")
	_wall(Rect2i(8, 6, 14, 12), "wall")
	_water(Rect2i(27, 0, 1, size.y))
	for cell in [Vector2i(4, 9), Vector2i(5, 9), Vector2i(5, 10), Vector2i(31, 14),
			Vector2i(32, 15), Vector2i(31, 15), Vector2i(23, 24), Vector2i(24, 25)]:
		trees.append(cell)
	prince_cell = Vector2i(15, 13)


func _fort() -> void:
	# All rectangles are in the same 64×32 terrain grid as the teaching map.
	var x := size.x
	var y := size.y
	var keep := Rect2i(x / 6, y / 5, x / 2, y / 2)
	var river_x := x * 3 / 4
	var lane_x := keep.get_center().x
	var lane_y := keep.get_center().y
	var south := keep.end.y
	var east := keep.end.x
	var bridge_width := 3
	var bridge_y := lane_y - 4
	var lower_crossing := south + y / 8
	gates = [Rect2i(lane_x - 2, south - 1, 5, 1), Rect2i(east - 1, bridge_y, 1, 3),
		Rect2i(keep.position.x, lane_y + 3, 1, 2), Rect2i(lane_x - 4, keep.position.y, 3, 1)]
	bridges = [Rect2i(river_x, bridge_y, 3, bridge_width), Rect2i(river_x, lower_crossing, 3, 4)]
	garrison = Rect2i(keep.position + Vector2i(2, 2), Vector2i(keep.size.x / 2 - 4, keep.size.y - 5))
	logistics = Rect2i(Vector2i(lane_x + 4, keep.position.y + 3),
		Vector2i(east - lane_x - 7, lane_y - keep.position.y - 6))
	muster = Rect2i(river_x + 5, y / 4, x - river_x - 7, y / 2)
	maneuver = Rect2i(keep.position.x + 1, south + 2, east - keep.position.x - 2, y / 4 - 2)
	prince_cell = garrison.get_center()

	_paint(keep.grow(-1), "yard")
	_paint(garrison, "garrison")
	_paint(logistics, "supply")
	_paint(muster, "muster")
	_paint(maneuver, "exercise")
	_paint(Rect2i(lane_x - 2, keep.position.y, 5, y - keep.position.y), "road")
	_paint(Rect2i(lane_x, bridge_y, x - lane_x, 3), "road")
	_paint(Rect2i(lane_x, lower_crossing, x - lane_x, 4), "road")
	_paint(Rect2i(0, lane_y + 3, lane_x, 2), "road")
	_paint(Rect2i(lane_x - 4, 0, 3, keep.position.y + 1), "road")
	_wall(keep, "stone" if x >= 96 else "wall")
	_water(Rect2i(river_x, 0, 3, y))

	# Tree cover is scenery. Only rocky outcrops restrict movement on the flanks.
	_grove(Rect2i(2, 3, keep.position.x - 4, lane_y - 5))
	_grove(Rect2i(2, lane_y + 9, keep.position.x - 4, y - lane_y - 11))
	_grove(Rect2i(east + 2, 4, river_x - east - 3, bridge_y - 7))
	_grove(Rect2i(river_x + 5, y - 9, x - river_x - 8, 6))
	if x >= 96:
		for offset in [Vector2i(1, 1), Vector2i(logistics.size.x - 3, 1)]:
			_fill_blocked(Rect2i(logistics.position + offset, Vector2i(2, 2)), "store")
		_fill_blocked(Rect2i(Vector2i(east + 2, lane_y + 3),
			Vector2i(river_x - east - 4, 4)), "rock")
	if x >= 120:
		_fill_blocked(Rect2i(Vector2i(keep.position.x + 4, 4),
			Vector2i(keep.size.x / 3, 4)), "rock")
		var outpost := Rect2i(4, south + 6, keep.position.x - 8, 13)
		_paint(outpost, "yard")
		_fill_blocked(Rect2i(outpost.position, Vector2i(2, outpost.size.y)), "stone")
		_fill_blocked(Rect2i(outpost.position, Vector2i(outpost.size.x, 2)), "stone")
		_paint(Rect2i(1, south + 1, lane_x, 4), "road")
		var ford := Rect2i(river_x, keep.position.y - 6, 3, 3)
		bridges.append(ford)
		_paint(Rect2i(lane_x, ford.position.y, x - lane_x, 3), "road")
		_water(ford)
		labels[outpost.get_center()] = "外哨据点"
	labels[garrison.position + Vector2i(2, 0)] = "驻军庭院"
	labels[muster.position + Vector2i(2, 0)] = "敌军集结区"
	labels[logistics.position + Vector2i(2, 0)] = "后勤预留区"
	labels[maneuver.position + Vector2i(2, 0)] = "机动演练区"


func _paint(rect: Rect2i, kind: String) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			surfaces[Vector2i(x, y)] = kind


func _fill_blocked(rect: Rect2i, kind: String) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			blocked[Vector2i(x, y)] = kind


func _wall(rect: Rect2i, kind: String) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if x == rect.position.x or x == rect.end.x - 1 or y == rect.position.y or y == rect.end.y - 1:
				blocked[Vector2i(x, y)] = kind
	for gate in gates:
		for y in range(gate.position.y, gate.end.y):
			for x in range(gate.position.x, gate.end.x):
				blocked.erase(Vector2i(x, y))


func _water(rect: Rect2i) -> void:
	_fill_blocked(rect, "water")
	for bridge in bridges:
		_paint(bridge, "bridge")
		for y in range(bridge.position.y, bridge.end.y):
			for x in range(bridge.position.x, bridge.end.x):
				blocked.erase(Vector2i(x, y))


func _grove(rect: Rect2i) -> void:
	_paint(rect, "grove")
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if (x * 11 + y * 7 + x * y) % 7 < 2:
				trees.append(Vector2i(x, y))


func _spaced_slots(rect: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y, SPACING):
		for x in range(rect.position.x, rect.end.x, SPACING):
			var cell := Vector2i(x, y)
			if not blocked.has(cell) and cell.distance_squared_to(prince_cell) >= SPACING * SPACING:
				cells.append(cell)
	return cells


func _walkable_area(rect: Rect2i) -> int:
	var total := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if not blocked.has(Vector2i(x, y)):
				total += 1
	return total
