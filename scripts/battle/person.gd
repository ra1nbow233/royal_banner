class_name DrillPerson
extends RefCounted

const SPEEDS := {"spear": 2.5, "archer": 2.6, "prince": 2.6}

var id: int
var faction: String
var role: String
var ground: Vector2
var path: Array[Vector2i] = []
var waypoint := 0


func _init(person_id: int, team: String, kind: String, cell: Vector2i) -> void:
	id = person_id
	faction = team
	role = kind
	ground = Vector2(cell)


func assign_path(route: Array[Vector2i]) -> void:
	path = route
	# A replaced order starts by returning to the nearest cell center.
	waypoint = 0


func advance(delta: float) -> void:
	var distance := float(SPEEDS[role]) * delta
	while waypoint < path.size() and distance > 0.0:
		var target := Vector2(path[waypoint])
		var remaining := ground.distance_to(target)
		if remaining > distance:
			ground = ground.move_toward(target, distance)
			return
		ground = target
		waypoint += 1
		distance -= remaining
