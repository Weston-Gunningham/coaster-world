class_name Bystanders
extends Node3D
## Everybody on foot, seen from a seat. The nearest get bodies with all their details, all others a simple one.
## PeopleView hands every step on to step() while its near is set.

const AWAY := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, -900, 0))
var view: PeopleView
var _near := MultiMeshInstance3D.new()
var _reach := 14.0
var _at := {}                        # number of somebody -> their place in _near
var _free: Array = []
var _wait := 0.0

func setup(people: PeopleView) -> Bystanders:
	view = people
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.custom_aabb = view.folk.custom_aabb
	_near.multimesh = mm
	_near.custom_aabb = view.folk.custom_aabb
	_near.material_override = view.mat
	add_child(_near)
	view.near = self
	return self
## So many can be near.
func able(most: int) -> void:
	_give_back()
	_reach = 9.0 + most * 0.25
	_near.multimesh.instance_count = 0
	_near.multimesh.mesh = Figure.standing(most > 12)
	_near.multimesh.instance_count = most
	for i in most: _near.multimesh.set_instance_transform(i, AWAY)
	_free = range(most)
	_wait = 0.0
func leave() -> void:
	view.near = null
	_give_back()
func _give_back() -> void:
	for i: int in _at: view.folk.multimesh.set_instance_transform(i, _near.multimesh.get_instance_transform(_at[i]))
	_at.clear()
## Another park: nobody we know is there.
func forget() -> void:
	for i: int in _at: _near.multimesh.set_instance_transform(_at[i], AWAY)
	_at.clear()
	_free = range(_near.multimesh.instance_count)

func step(i: int, t: Transform3D) -> bool: # false when they are not near
	if not _at.has(i): return false
	_near.multimesh.set_instance_transform(_at[i], t)
	return true

func look(eye: Vector3, dt: float) -> void:
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.25
	var l := []
	var far := _reach * _reach
	for g: Guest in view.park.crowd.people:
		if g.mode == Guest.RIDE or g.i >= PeopleView.CREW: continue
		var d := g.to.distance_squared_to(eye)
		if d < far: l.append([d, g.i])
	for c: Array in view._crew.values():
		for g: Guest in c:
			var d := g.to.distance_squared_to(eye)
			if d < far: l.append([d, g.i])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var stay := {}
	for q in l.slice(0, _near.multimesh.instance_count): stay[q[1]] = 1
	for i: int in _at.keys():
		if stay.has(i): continue
		view.folk.multimesh.set_instance_transform(i, _near.multimesh.get_instance_transform(_at[i]))
		_near.multimesh.set_instance_transform(_at[i], AWAY)
		_free.append(_at[i])
		_at.erase(i)
	for i: int in stay:
		if _at.has(i) or _free.is_empty(): continue
		_at[i] = _free.pop_back()
		_near.multimesh.set_instance_transform(_at[i], view.folk.multimesh.get_instance_transform(i))
		view.folk.multimesh.set_instance_transform(i, AWAY)
