class_name UnitRegistry
extends RefCounted

const LIMIT := 200
const FACTIONS := ["player", "ally", "enemy"]

var _next_id := 1
var _people: Dictionary[int, DrillPerson] = {}


func spawn(faction: String, role: String, cell: Vector2i) -> DrillPerson:
	if count() >= LIMIT or faction not in FACTIONS or not DrillPerson.SPEEDS.has(role):
		return null
	var person := DrillPerson.new(_next_id, faction, role, cell)
	_people[_next_id] = person
	_next_id += 1
	return person


func remove(id: int) -> void:
	_people.erase(id)


func find(id: int) -> DrillPerson:
	return _people.get(id)


func all() -> Array[DrillPerson]:
	return _people.values()


func count() -> int:
	return _people.size()
