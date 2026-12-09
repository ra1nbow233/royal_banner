class_name NavigationService
extends RefCounted

const SIZE := Vector2i(36, 30)
const REQUESTS_PER_TICK := 16
const STEPS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var _grid := AStarGrid2D.new()
var _pending: Dictionary[int, Vector2i] = {}
var blocked: Dictionary[Vector2i, String] = {}


func _init() -> void:
	_grid.region = Rect2i(Vector2i.ZERO, SIZE)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_grid.update()
	for y in range(SIZE.y):
		if y not in [20, 21]:
			blocked[Vector2i(27, y)] = "water"
	for x in range(8, 22):
		if x not in [15, 16]:
			blocked[Vector2i(x, 17)] = "wall"
		blocked[Vector2i(x, 6)] = "wall"
	for y in range(7, 17):
		blocked[Vector2i(8, y)] = "wall"
		blocked[Vector2i(21, y)] = "wall"
	for cell in [Vector2i(4, 9), Vector2i(5, 9), Vector2i(5, 10), Vector2i(31, 14),
			Vector2i(32, 15), Vector2i(31, 15), Vector2i(23, 24), Vector2i(24, 25)]:
		blocked[cell] = "tree"
	for cell in blocked:
		_grid.set_point_solid(cell)


func is_walkable(cell: Vector2i) -> bool:
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


func find_path(start: Vector2i, finish: Vector2i) -> Array[Vector2i]:
	if not is_walkable(start) or not is_walkable(finish):
		return []
	return _grid.get_id_path(start, finish)


func formation(anchor: Vector2i, count: int) -> Array[Vector2i]:
	var destinations: Array[Vector2i] = []
	if not is_walkable(anchor) or count <= 0:
		return destinations
	var frontier: Array[Vector2i] = [anchor]
	var visited := {anchor: true}
	var cursor := 0
	while cursor < frontier.size() and destinations.size() < count:
		var cell := frontier[cursor]
		cursor += 1
		destinations.append(cell)
		for step: Vector2i in STEPS:
			var neighbor := cell + step
			if not visited.has(neighbor) and is_walkable(neighbor):
				visited[neighbor] = true
				frontier.append(neighbor)
	return destinations


func request(id: int, finish: Vector2i) -> void:
	_pending[id] = finish


func cancel(id: int) -> void:
	_pending.erase(id)


func pending_count() -> int:
	return _pending.size()


func take_batch() -> Dictionary[int, Vector2i]:
	var batch: Dictionary[int, Vector2i] = {}
	var ids := _pending.keys()
	for index in range(mini(ids.size(), REQUESTS_PER_TICK)):
		var id: int = ids[index]
		batch[id] = _pending[id]
		_pending.erase(id)
	return batch
