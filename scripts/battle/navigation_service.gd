class_name NavigationService
extends RefCounted

const REQUESTS_PER_TICK := 16
const STEPS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var _grid := AStarGrid2D.new()
var _pending: Dictionary[int, Vector2i] = {}
var blocked: Dictionary[Vector2i, String] = {}


func _init(layout: DrillMap) -> void:
	_grid.region = Rect2i(Vector2i.ZERO, layout.size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_grid.update()
	blocked = layout.blocked
	for cell in blocked:
		_grid.set_point_solid(cell)


func is_walkable(cell: Vector2i) -> bool:
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


func find_path(start: Vector2i, finish: Vector2i) -> Array[Vector2i]:
	if not is_walkable(start) or not is_walkable(finish):
		return []
	return _grid.get_id_path(start, finish)


func formation(anchor: Vector2i, count: int, reserved: Dictionary = {}) -> Array[Vector2i]:
	var destinations: Array[Vector2i] = []
	if not is_walkable(anchor) or count <= 0:
		return destinations
	var frontier: Array[Vector2i] = [anchor]
	var visited := {anchor: true}
	var cursor := 0
	while cursor < frontier.size() and destinations.size() < count:
		var cell := frontier[cursor]
		cursor += 1
		var offset := cell - anchor
		if offset.x % DrillMap.SPACING == 0 and offset.y % DrillMap.SPACING == 0 and not reserved.has(cell):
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


func pending_destination(id: int, fallback: Vector2i) -> Vector2i:
	return _pending.get(id, fallback)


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
