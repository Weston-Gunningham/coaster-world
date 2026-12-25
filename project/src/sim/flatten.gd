class_name Flatten
extends RefCounted
## Takes the hills and the rivers out of a park from before there was flat land. Everything built comes down to one level as far as that goes. What crosses
## over something else stays above it, and the paths up there keep the slopes they need. Nothing goes: rides, paths, lines, decor and people stay.
##
## How high things stand is a set of rules of one kind, "this at least so much above that": a bridge above what passes under it, a path as high as the door
## it leads to, a slope of one level a tile. The park as it is keeps them all, so there is an answer, and the lowest one is the flattest.

const BASE := Land.GROUND
const REACH := 10.5                  # a lake with swans on it stays, so far round their boathouse
const NONE := -1

var _p: Park
var _net: PathNet
var _way := PackedInt32Array()       # the direction in which a piece of path may slope, or NONE
var _root := PackedInt32Array()      # everything that is always equally high has one number. First the four sides of each piece of path, then the gate, the rides, and tiles with decor
var _high := PackedInt32Array()      # how high that is now
var _rules := PackedInt32Array()     # upper, lower, how much higher at least: three by three
var _gate := 0
var _ride := {}                      # ride number -> its number here
var _decor := {}                     # Vector2i -> its number here

## The same park on flat, dry land, packed like a save. Empty when there is none.
static func of(p: Park) -> Dictionary: return Flatten.new()._work(p)
func _work(p: Park) -> Dictionary:
	_p = p
	_net = p.net
	_gate = _net.size() * 4
	var n := _gate + 1
	for id in p.rides:
		_ride[id] = n
		n += 1
	for e: Array in p.decor.values():
		var k := Vector2i(e[1], e[2])
		if not _decor.has(k):
			_decor[k] = n
			n += 1
	_root.resize(n)
	for i in n: _root[i] = i
	_paths()
	_doors()
	_crossings()
	return _packed() if _solve() else {}

func _find(i: int) -> int:
	while _root[i] != i:
		_root[i] = _root[_root[i]]
		i = _root[i]
	return i
func _same(a: int, b: int) -> void: _root[_find(a)] = _find(b)
func _above(upper: int, lower: int, by: int) -> void: _rules.append_array([upper, lower, by])

# ================================================================ the rules
## Which sides of a piece have a height of their own.
func _sides(i: int) -> PackedInt32Array: return PackedInt32Array([i * 4]) if _way[i] == NONE else PackedInt32Array([i * 4 + _way[i], i * 4 + (_way[i] + 2) % 4])
func _paths() -> void:
	var flat := {} # pieces that have to stay level: at a door, and in the gate
	for r: Ride in _p.rides.values():
		for e: Vector3i in [r.door, r.out]:
			var i := _net.find(e.x, e.y, e.z, 1)
			if i >= 0: flat[i] = true
	var g := _p.land.gate
	var lv := _p.street
	_way.resize(_net.size())
	for i in _net.size():
		_way[i] = NONE
		var c := _net.cell[i]
		if c.x < 0: continue
		var street := c.x == g.x and c.y >= g.y - 1 and c.z == lv
		if _net.ramp[i] < 4: _way[i] = _net.ramp[i]
		elif not street and not flat.has(i) and _net.extra[i] == 0 and _net.mask(i) in [5, 10]: _way[i] = 0 if _net.mask(i) == 5 else 1
		if _way[i] == NONE:
			for d in 3: _same(i * 4, i * 4 + d + 1)
		else:
			var s := _sides(i)
			_above(s[0], s[1], -1)
			_above(s[1], s[0], -1)
		if street: _same(i * 4, _gate)
	for i in _net.size():
		for d in 4: if _net.link[i * 4 + d] >= 0: _same(i * 4 + d, _net.link[i * 4 + d] * 4 + (d + 2) % 4)
func _doors() -> void:
	for r: Ride in _p.rides.values():
		for e: Vector3i in [r.door, r.out]:
			var i := _net.find(e.x, e.y, e.z, 1)
			if i < 0: continue
			for s in _sides(i): # as high as the ride, or as near to it as it is now
				var now := _net.edge(i, s % 4) if _way[i] != NONE else _net.cell[i].z
				_above(s, _ride[r.id], -absi(now - r.z))
				_above(_ride[r.id], s, -absi(now - r.z))
## Whatever passes over something else has to go on doing so, with as much room between them as they need, or as little as they have now.
func _crossings() -> void:
	for k: Vector2i in _p.busy:
		var all: Array = _p.busy[k].filter(func(e: Array) -> bool: return e[2] != -2)
		if not all.is_empty():
			for n in _p.on_tile.get(k, []): all.append([_p.decor[n][6] * 2, _p.decor[n][6] * 2 + 6, -2])
		for a in all.size():
			for b in all.size():
				if all[a][2] == all[b][2] or all[a][0] <= all[b][0]: continue
				for u: Array in _parts(k, all[a], 0):
					for l: Array in _parts(k, all[b], 1): _above(u[0], l[0], mini(ceili((l[1] - u[1]) / 2.0), u[2] - l[2]))
## The lowest (0) or the highest (1) points of something: [its number, how many half levels it is from there, how high that is now]
func _parts(k: Vector2i, e: Array, end: int) -> Array:
	if not Park.is_path(e[2]):
		var z := _stands(e)
		return [[_who(k, e[2]), e[end] - z * 2, z]]
	var o := []
	var i: int = _net.at[Vector3i(k.x, k.y, -1000 - e[2])]
	for s in _sides(i): o.append([s, end * 5, _net.edge(i, s % 4) if _way[i] != NONE else _net.cell[i].z])
	return o
func _who(k: Vector2i, owner: int) -> int: return _gate if owner == -3 else (_decor[k] if owner == -2 else _ride[owner])
func _stands(e: Array) -> int: return int(e[0]) / 2 if e[2] < 0 else (_p.rides[e[2]] as Ride).z

## The lowest heights that keep all rules. Starts with everything on the ground and lifts what is too low, until nothing is.
func _solve() -> bool:
	_high.resize(_root.size())
	_high.fill(BASE)
	for k in _rules.size(): if k % 3 < 2: _rules[k] = _find(_rules[k])
	var again := true
	while again:
		again = false
		for k in range(0, _rules.size(), 3):
			var least := _high[_rules[k + 1]] + _rules[k + 2]
			if _high[_rules[k]] >= least: continue
			if least > Land.TOP: return false
			_high[_rules[k]] = least
			again = true
	return true

# ================================================================ the park that comes out
func _packed() -> Dictionary:
	var o := _p.pack()
	o.erase("firm") # rides and tracks have to find their ground anew
	var lv := {}                       # Vector3i of a piece of path -> [its level now, its slope now]
	var here := {}                     # the same the other way round: Vector3i now -> number
	for i in _net.size():
		var c := _net.cell[i]
		if c.x < 0: continue
		var s := _sides(i)
		var a := _high[_find(s[0])]
		var b := _high[_find(s[s.size() - 1])]
		lv[c] = [mini(a, b), 255 if a == b else (_way[i] if a > b else (_way[i] + 2) % 4)]
		here[Vector3i(c.x, c.y, mini(a, b))] = i
	var paths: Array = o.net
	for k in range(0, paths.size() - 7, 8):
		var c := Vector3i(paths[k], paths[k + 1], paths[k + 2])
		var now: Array = lv[c]
		var i: int = _net.at[c]
		paths[k + 2] = now[0]
		paths[k + 4] = now[1]
		if _net.queue[i] == 1: continue
		for d in 4: # paths side by side that a step parted are one now
			if _net.link[i * 4 + d] >= 0: continue
			var e := PathNet.rim(Vector3i(c.x, c.y, now[0]), now[1], d)
			if e == -99: continue
			for l in [e, e - 1]:
				var q: int = here.get(Vector3i(c.x + Land.DX[d], c.y + Land.DY[d], l), -1)
				if q >= 0 and _net.queue[q] == 0 and PathNet.rim(Vector3i(0, 0, l), lv[_net.cell[q]][1], (d + 2) % 4) == e: paths[k + 7] = int(paths[k + 7]) | (1 << d)
	for q: Dictionary in o.rides:
		var up := _high[_find(_ride[int(q.id)])] - int(q.z)
		q.z = int(q.z) + up
		if q.has("track"): q.track[2] = int(q.track[2]) + up * 2
	for e: Array in o.decor: e[7] = _high[_find(_decor[Vector2i(e[2], e[3])])]
	for q in [[o.guests.list, 16], [o.guests.mess, 5]]: # people and their rubbish go along with the path they are on
		for k in range(0, q[0].size() - q[1] + 1, q[1]):
			var now: Variant = lv.get(Vector3i(q[0][k], q[0][k + 1], q[0][k + 2]))
			if now: q[0][k + 2] = now[0]
	o.land = _land().pack()
	for bed: Dictionary in _lakes: # they belong to the player like any other lake: with a name, and one can change them
		var d := Dig.new()
		d.id = int(o.next)
		o.next = d.id + 1
		d.kind = "lake"
		d.job = "" # finished long ago
		d.title = "Swan Lake" if o.digs.is_empty() else "Swan Lake %d" % (o.digs.size() + 1)
		d.bed = bed
		o.digs.append(d.pack())
	return o
var _lakes: Array[Dictionary] = []   # tile -> level of the ground under the water

func _land() -> Land:
	var was := _p.land
	var now := Land.new()
	now.make(was.seed_no, was.biome)
	now.own = was.own.duplicate()
	now.gate = was.gate
	for q in was.own.size():
		if was.own[q] != 1: continue
		for y in range(q / Land.PN * Land.PLOT, (q / Land.PN + 1) * Land.PLOT):
			for x in range(q % Land.PN * Land.PLOT, (q % Land.PN + 1) * Land.PLOT): # on our own land the trees stay as they are, and what was painted
				var i := y * Land.N + x
				now.tree[i] = 0 if was.water[i] > was.h[i] else was.tree[i]
				if was.kind[i] != was.born_as(i): now.kind[i] = was.kind[i]
	var g := was.gate
	for y in range(g.y - 5, g.y + 7):
		for x in range(g.x - 2, g.x + 3):
			now.h[y * Land.N + x] = _high[_find(_gate)]
			now.tree[y * Land.N + x] = 0
	for k: Vector2i in _decor: now.h[k.y * Land.N + k.x] = _high[_find(_decor[k])]
	for i in _net.size(): # what passes below the gate, or below a tree, lies in a trench and not in the earth
		var c := _net.cell[i]
		if c.x < 0: continue
		var s := _sides(i)
		var k := c.y * Land.N + c.x
		now.h[k] = mini(now.h[k], mini(_high[_find(s[0])], _high[_find(s[s.size() - 1])]))
	var firm := {} # rides, stalls and platforms stand on the ground
	for r: Ride in _p.rides.values(): for q: Vector2i in Planner.ground_of(r) if r.sort != "track" else r.platform(): firm[q] = true
	for r: Ride in _p.rides.values(): if r.def.has("lake"): _keep_lake(r, now, firm)
	return now
## Swans need their lake. It lies in the lawn now, filled to the brim.
func _keep_lake(r: Ride, now: Land, firm: Dictionary) -> void:
	var was := _p.land
	var m := Vector2(r.x + r.w * 0.5, r.y + r.d * 0.5)
	var todo: Array[Vector2i] = []
	for y in range(r.y - 5, r.y + r.d + 5): for x in range(r.x - 5, r.x + r.w + 5): if was.wet(x, y): todo.append(Vector2i(x, y))
	var seen := {}
	var bed := {}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or not was.wet(c.x, c.y) or m.distance_to(Vector2(c) + Vector2(0.5, 0.5)) > REACH: continue
		seen[c] = true
		for d in 4: todo.append(c + Vector2i(Land.DX[d], Land.DY[d]))
		if firm.has(c): continue
		var i := c.y * Land.N + c.x
		now.h[i] = BASE - clampi(was.water[i] - was.h[i], 1, 5)
		now.water[i] = BASE
		now.kind[i] = was.kind[i]
		now.tree[i] = 0
		bed[i] = now.h[i]
	for i in _lakes.size(): # two boathouses on one lake
		if bed.keys().any(func(q: int) -> bool: return _lakes[i].has(q)):
			_lakes[i].merge(bed)
			return
	if not bed.is_empty(): _lakes.append(bed)
