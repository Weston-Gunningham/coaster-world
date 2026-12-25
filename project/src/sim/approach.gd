class_name Approach
extends RefCounted
## How people get to a ride and away from it: a queue line folded up beside the door, long enough for what the ride can carry, that ends at the nearest path,
## and an ordinary path from the way out. Where the only way to the door leads past the way out, the line ends at the path from there. Where there is no room to wait at all,
## ordinary path leads to both. Works it out only. lay() carries it out with the same actions a player has.

const CORNER := 0.55                 # what a bend counts, in pieces of path
const FAR := 0.11                    # what a step away from the door counts, for pieces of the line
const SHORT := 4.0                   # what a piece that the line is too short counts, when places are compared
const LONG := 70.0                   # nobody walks farther than this from the door to a path
const NEAR := 26.0                   # and when there are many places to choose from, not farther than this

var park: Park
var r: Ride
var also := {}                       # room that something not built yet is going to take, tile -> [[from, to]]
var line: Array[Vector2i] = []       # the queue line, door first
var goal := Vector2i(-1, -1)         # the piece of path where it ends
var lead: Array[Vector2i] = []       # ordinary path from the end of the line to there, when it is far
var exit: Array[Vector2i] = []       # ordinary path from the way out, with the piece it ends at
var drop: Array[Vector3i] = []       # pieces of an old path to the door that nobody needs any more
var why := ""                        # no way in at all
var why_out := ""                    # no way out
var tight := false                   # the door lies right on a path that others need: no room for a line
var joined := false                  # the way out lies on a path already
var shares := false                  # the line ends at the path from the way out
var plain := false                   # no line, there is no room for one
var want := 0                        # pieces the line should have
var level := 0
var score := 0.0
var long := LONG
var _shut := {}                      # tiles where nobody may wait: ways in and out
var _spare := {}                     # tiles with path that only this ride uses
var _open := {}                      # what _free() said before
var _held := {}                      # tiles kept for the way out
var _moved := 0
var _lies := {}                      # how the line lies now: tile -> [level, ramp]
var _seen := {}
var _via := {}                       # path that is going to be laid first, and may be joined: tile -> level
var _map: Ground = null              # what _look() said before
var _around: Approach = null         # what the ground is like without this ride
var _steps: Planner.Steps = null     # how far it is to a path at the very least

## How many guests should be able to wait: what a ride takes along in about 45 seconds, but at least one full load. Measured in the sample park: with longer lines guests ride
## less often, because they stand around for the favourites. With shorter ones they are turned away.
static func crowd(ride: Ride) -> int:
	var lap := float(ride.result.get("time", 40)) / maxi(1, ride.trains) + 6.0 if ride.sort == "track" else float(ride.def.run) / ride.fast() + 9.0
	return clampi(roundi(ride.seats() * clampf(45.0 / maxf(lap, 1.0), 1.0, 2.5)), 12, 48)
static func pieces(guests: int) -> int: return ceili(guests * Crowd.GAP + 0.1)
## What a line of so many pieces counts at the very least, see _tile(): nobody can wait nearer to the door than right around it.
static func least(count: int) -> float:
	var v := float(count); var left := count - 1; var d := 1
	while left > 0: v += mini(left, d * 2 + 1) * d * FAR; left -= d * 2 + 1; d += 1
	return v
static func room(count: int) -> int: return int((count - 0.1) / Crowd.GAP) if count > 0 else 5

## guests: how many should find room. tiles_: what a ride that is not built yet will cover, as Planner.link() wants it.
## moved: the number of a ride that is going to stand here instead of where it stands now. far: nobody walks farther than this. around: see survey().
static func plan(p: Park, ride: Ride, tiles_ := {}, guests := -1, moved := 0, far := LONG, around: Approach = null) -> Approach:
	var best: Approach = null; var known := {}; var try := 0; var map := Ground.new(Vector2i(ride.door.x, ride.door.y)); var barred := false
	while try < 13: # 0 to 7: the way out laid first, or the way in, and the line may start off in any direction. 8 to 11: the line ends at the way out. 12: no line
		if try == 2 and (best.tight or best.why != "" or (best.line.size() + best.lead.size() >= best.want and best.why_out == "")): try = 8 # good enough
		if try >= 8 and (best.tight or best.fails() == 0): break
		if try < 8 and try % 2 == 0 and barred: try += 1; continue
		var a := Approach.new(); a.park = p; a.r = ride; a.also = tiles_; a._open = known; a._map = map; a._moved = moved; a._around = around; a._steps = around._steps if around else null; a.long = far; a.want = pieces(guests if guests > 0 else crowd(ride))
		a.shares = try >= 8 and try < 12; a.plain = try == 12; a._work(a.shares or (try < 8 and try % 2 == 0), try / 2 - 1 if try < 8 else (try - 9 if a.shares else -1))
		if best == null or a.fails() < best.fails() or (a.fails() == best.fails() and a.score < best.score - 0.01): best = a
		# A search in vain takes longest. So whatever cannot do better is left out
		if try == 0:
			barred = a.why != "" # the way out is in the way in, wherever the line starts off
			if a.why_out != "" and not a.tight: try = 11 # nobody gets out, unless along the way in
		if try == 8 and a.why != "": try = 11
		try += 1
	return best
func fails() -> int: return int(why != "") + int(why_out != "") # which of the two doors nobody can reach
func worth() -> float: return score + maxi(0, want - line.size() - 1) * SHORT # to compare places: the lower the better
func extra() -> int: return line.size() + lead.size() + maxi(0, exit.size() - 1) - want # pieces of path that a better place might not need
## The track with its platform on the other side of the station, when guests have a much better way from there. Otherwise null.
static func other_side(p: Park, ride: Ride, now: Approach, around: Approach = null) -> Ride:
	if now.fails() == 0 and not now.tight and now.line.size() >= now.want - 1 and now.extra() < 6: return null
	var o := ride.turned()
	if p.platform_blocked(o) != "" or p.on_a_line(o) != "": return null
	var a := plan(p, o, Planner.ground_of(o), -1, 0, LONG, around)
	if a.fails() > now.fails() or (a.fails() == now.fails() and a.worth() > now.worth() - 4.0): return null
	return o if Park.through_platform(o, Track.cells(o.line, o.list, o.def.has("under"))) == "" else null
## Knows the ground around a tile as it is now. Whoever tries many places for a new ride hands it to every plan(), so that each tile is looked at once.
static func survey(p: Park, mid: Vector2i, steps: Planner.Steps) -> Approach:
	var a := Approach.new(); a.park = p; a._map = Ground.new(mid); a._steps = steps
	for q: Ride in p.rides.values(): a._shut[Vector2i(q.door.x, q.door.y)] = true; a._shut[Vector2i(q.out.x, q.out.y)] = true
	return a
## Adds to o the tiles around the doors of this ride from which nobody would get to a path, even if it were not here. Whoever looks for a place need not look there again.
static func cut_off(p: Park, ride: Ride, o: Dictionary, far := LONG) -> void:
	var home := p.inside_gate()
	for d: Vector3i in [ride.door, ride.out]:
		if home < 0 or o.has(Vector2i(d.x, d.y)): continue
		var a := Approach.new(); a.park = p; a.r = ride; a.plain = true; a.long = far; a._doors(); a._route(Vector2i(d.x, d.y), d.z, p.net.field(home).far, false, -1, o)

func _doors() -> void: # where nobody may wait
	for q: Ride in park.rides.values():
		if q.id == r.id or q.id == _moved: continue
		_shut[Vector2i(q.door.x, q.door.y)] = true; _shut[Vector2i(q.out.x, q.out.y)] = true
	_shut[Vector2i(r.out.x, r.out.y)] = true
func _work(out_first: bool, start: int) -> void:
	var net := park.net; level = r.door.z; var door := Vector2i(r.door.x, r.door.y); var out := Vector2i(r.out.x, r.out.y); _doors()
	var i := net.find(door.x, door.y, level, 1); var home := park.inside_gate(); var far: PackedInt32Array = net.field(home).far if home >= 0 else PackedInt32Array()
	if i >= 0:
		level = net.cell[i].z
		for c in (park.line_of(r) if net.queue[i] == 1 else _stub(i)): _spare[Vector2i(net.cell[c].x, net.cell[c].y)] = c
		tight = not _spare.has(door)
	var o := net.find(out.x, out.y, r.out.z, 1); joined = o >= 0 and net.queue[o] == 0 and home >= 0 and far[o] < 1 << 20
	if tight:
		if not joined: _leave(out, far)
		score = _rate(); return
	if out_first and not joined: _leave(out, far)
	if shares: _comes(exit, r.out.z)
	var way := _route(door, level, far, not plain, [0, 1, 3][start] if start >= 0 else -1)
	if way.is_empty(): why = "There is no clear way to a path from here."
	else:
		goal = way[-1]; way.resize(way.size() - 1)
		if plain: lead = way; way.append(goal); _comes(way, level); joined = joined or _via.has(out)
		elif way.size() > want + 3: line = way.slice(0, want); lead = way.slice(want)
		else: line = way
		for q in lead: _held[q] = true
	if not out_first and not joined: _leave(out, far)
	if why == "" and lead.is_empty() and not plain: _fold()
	# whatever is left of the old way to the door goes
	for q: Vector2i in _spare: if not line.has(q) and not lead.has(q) and not exit.has(q) and net.queue[_spare[q]] == 0: drop.append(net.cell[_spare[q]])
	score = _rate()

func _leave(out: Vector2i, far: PackedInt32Array) -> void:
	for q in line: _held[q] = true
	exit = _route(out, r.out.z, far, false)
	for q in line: _held.erase(q)
	if exit.is_empty(): why_out = "There is no clear way from the way out to a path."
	else: for q in exit.slice(0, -1): _held[q] = true

func _comes(way: Array[Vector2i], lv: int) -> void: # this path is there by then. Where it is level, others may join it
	var c := Planner.slopes(park, way, lv) if way.size() > 1 else []
	for i in range(0, c.size() - 4, 4): if c[i + 3] > 3: _via[Vector2i(c[i], c[i + 1])] = int(c[i + 2])

## Path that leads to this door only: from the door on, as long as nothing else hangs on it.
func _stub(i: int) -> PackedInt32Array:
	var net := park.net; var o := PackedInt32Array(); var last := -1; var out := Vector2i(r.out.x, r.out.y)
	while i >= 0 and net.queue[i] == 0 and net.links(i) <= (1 if last < 0 else 2) and net.extra[i] == 0 and net.cell[i].x != park.land.gate.x:
		var q := Vector2i(net.cell[i].x, net.cell[i].y)
		if q == out or (_shut.has(q) and last >= 0): break
		if last < 0 and _shut.has(q): return o # another ride has its door here too
		o.append(i); var next := -1
		for d in 4: var n := net.link[i * 4 + d]; if n >= 0 and n != last: next = n
		last = i; i = next
	return o

## Could a piece of path lie here? 0: no, 1: yes, 2: this ride has one there now.
func _free(q: Vector2i, lv: int) -> int:
	var k := Vector3i(q.x, q.y, lv)
	if _open.has(k): return _open[k]
	var v := 1 if _spare.has(q) else 0
	if v == 1: v = 2
	elif Planner.free_at(park, q.x, q.y, lv, also, _moved) and (q.y < park.land.gate.y - 1 or q.x != park.land.gate.x): v = 1
	_open[k] = v; return v
## What it costs to use a tile, on top of the walk: gardens somebody planted, wild trees, uneven ground.
func _dear(q: Vector2i, lv: int) -> float:
	var v := 0.0; var L := park.land; var i := q.y * Land.N + q.x
	if L.tree[i] > 0: v += 0.25
	if park.on_tile.has(q): v += 2.5
	if L.water[i] > L.h[i]: return v + 1.5 # a boardwalk, but rather along a lake than across it
	v += absi(L.h[i] - lv) * 1.4
	return v

## What the tiles round about are like for a path. Asked once, for all tries.
class Ground:
	const R := 84                    # farther than anybody walks (LONG), and the length of a platform more
	const W := R * 2 + 1
	var x0 := 0
	var y0 := 0
	var info := PackedInt32Array()   # 0: not asked yet. 1: asked, 2: path could lie here, 4: path that may be joined, 8: somebody's way in or out. From 16 on: what it costs on top, in twentieths
	var level := PackedByteArray()
	func _init(q: Vector2i) -> void:
		x0 = q.x - R
		y0 = q.y - R
		info.resize(W * W)
		level.resize(W * W)
	func covers(q: Vector2i) -> bool: return absi(q.x - x0 - R) < 14 and absi(q.y - y0 - R) < 14
	func at(q: Vector2i) -> int: return (q.y - y0) * W + q.x - x0 if q.x >= x0 and q.y >= y0 and q.x < x0 + W and q.y < y0 + W else -1
	func tile(i: int) -> Vector2i: return Vector2i(x0 + i % W, y0 + i / W)
func _look(i: int, far: PackedInt32Array) -> int:
	var q := _map.tile(i); var v := 1; var j := _around._map.at(q) if _around else -1
	if j >= 0:
		v = _around._map.info[j]
		if v == 0: v = _around._look(j, far)
		var lv := _around._map.level[j]; _map.level[i] = lv
		if v & 2 and also.has(q): for e in also[q]: if lv * 2 < e[1] and lv * 2 + 5 > e[0]: v = v & 8 | 1; break
		if q.x == r.out.x and q.y == r.out.y: v |= 8
		_map.info[i] = v; return v
	if Land.inside(q.x, q.y):
		var lv := Planner.level_of(park, q.x, q.y); _map.level[i] = lv
		if _shut.has(q): v |= 8
		if _goal(q, far) and not _via.has(q): v |= 4
		elif _free(q, lv) > 0: v |= 2 | roundi(_dear(q, lv) * 20.0) << 4
	_map.info[i] = v; return v
func _meets(i: int, here: int) -> bool: # is the path there as high as we are?
	var q := _map.tile(i)
	if _via.has(q) and absi(_via[q] - here) <= 1: return true
	for l: int in park.net.columns.get(q, []): if absi(l - here) <= 1: return true
	return false

## The cheapest way from a door to a path that can be reached from the way in. waiting: for the queue line. start: which way the first step goes, 0 straight on, 1 right, 3 left.
## With the piece of path at its end, or nothing. seen: gets all tiles of a search in vain, but for the outermost. Costs are whole numbers here, twentieths of a piece of path, so that every cost has a list of its own and nothing needs sorting.
## When it is known how far it is to a path at the very least, that counts in the order: the search heads for the path instead of looking everywhere.
func _route(from: Vector2i, lv: int, far: PackedInt32Array, waiting: bool, start := -1, seen := {}) -> Array[Vector2i]:
	var o: Array[Vector2i] = []
	if _free(from, lv) == 0 or _held.has(from) or (waiting and _shut.has(from)): return o # another ride has its door on the same tile: nobody waits there
	if _map == null or not _map.covers(from): _map = Ground.new(from)
	var W := Ground.W; var size := W * W; var most := int(long * 20.0); var turn := roundi(CORNER * 20.0); var info := _map.info; var level_ := _map.level
	var cost := PackedInt32Array(); cost.resize(size); cost.fill(1 << 20); var by := PackedByteArray(); by.resize(size); var kept := PackedByteArray(); kept.resize(size) # 1: for something else, 2: path that is there by then
	for q: Vector2i in _held: var i := _map.at(q); if i >= 0: kept[i] = 1
	for q: Vector2i in _via: var i := _map.at(q); if i >= 0: kept[i] = 2
	var a := _map.at(from); var door := _map.at(Vector2i(r.door.x, r.door.y)) if not waiting and not plain else -1; var first := (r.ahead() + start) % 4 if start >= 0 else -1; var end := -1
	var steps := PackedInt32Array(); for d in 4: steps.append(Land.DX[d] + Land.DY[d] * W)
	var hint := _steps if _via.is_empty() else null; var rest := PackedInt32Array(); rest.resize(size); if hint: rest[a] = hint.least(from.x, from.y) * 20
	if rest[a] > most: return o
	var lists := []; lists.resize(most + 1); lists[rest[a]] = [a]; cost[a] = 0; by[a] = 4
	for f in range(rest[a], most + 1):
		if lists[f] == null: continue
		for p: int in lists[f]:
			var c := cost[p]
			if c + rest[p] != f: continue
			if p != a and (kept[p] == 2 or info[p] & 4): end = p; break
			var here: int = level_[p] if p != a else lv; var came := by[p]
			for d in 4:
				var q := p + steps[d]
				if cost[q] <= c + 20 or (first >= 0 and p == a and d != first): continue
				var v := info[q]; var e := c + 20
				if v == 0: v = _look(q, far)
				if kept[q] == 2 or v & 4:
					if not _meets(q, here): continue
					if v & 8: e += 24 # others come and go there
				else:
					if kept[q] == 1 or v & 2 == 0 or q == door or (waiting and v & 8): continue
					if v & 8: e += 80
					e += absi(level_[q] - here) * 44 + (v >> 4)
				if came != d and came < 4: e += turn
				if e >= cost[q]: continue
				cost[q] = e; by[q] = d
				if hint: rest[q] = hint.least(_map.x0 + q % W, _map.y0 + q / W) * 20; e += rest[q]
				if e > most: continue
				if lists[e] == null: lists[e] = [q]
				else: lists[e].append(q)
		if end >= 0: break
	if end < 0:
		for c in most / 2: if lists[c] != null: for p: int in lists[c]: seen[_map.tile(p)] = true
		return o
	while end != a: o.append(_map.tile(end)); end -= steps[by[end]]
	o.append(from); o.reverse(); return o
func _goal(q: Vector2i, far: PackedInt32Array) -> bool:
	if _via.has(q): return true
	if _spare.has(q): return false
	var net := park.net
	for l in net.columns.get(q, []):
		var i: int = net.at[Vector3i(q.x, q.y, l)]
		if net.queue[i] == 0 and net.ramp[i] > 3 and i < far.size() and far[i] < 1 << 20: return true
	return false

## May somebody wait here? Only on the level of the door, and next to nobody's way.
func _wait(q: Vector2i) -> bool: return Land.inside(q.x, q.y) and not _shut.has(q) and not _held.has(q) and _free(q, level) > 0 and absi(park.land.height(q.x, q.y) - level) <= 1
func _tile(q: Vector2i) -> float:
	if _seen.has(q): return _seen[q]
	var v := 1.0 + _dear(q, level) + FAR * (absi(q.x - r.door.x) + absi(q.y - r.door.y))
	for d in 4: if park.net.columns.has(q + Vector2i(Land.DX[d], Land.DY[d])) and not _spare.has(q + Vector2i(Land.DX[d], Land.DY[d])): v += 0.3 # leaves less room along the path
	_seen[q] = v; return v

## Makes the line longer, a pair of pieces at a time: somewhere two pieces in a row step aside together. What already stands aside goes on, so that straight lanes come out.
func _fold() -> void:
	while line.size() < want and grow(): pass
func grow() -> bool:
	var best := 1e9; var at := -1; var by := Vector2i.ZERO; var n := line.size()
	for i in n:
		var a := line[i]; var b := line[i + 1] if i < n - 1 else goal
		if b.x < 0 or absi(a.x - b.x) + absi(a.y - b.y) != 1 or not _flat(a) or (i < n - 1 and not _flat(b)): continue
		var side := Vector2i(b.y - a.y, b.x - a.x)
		for s: Vector2i in [side, -side]:
			var a2 := a + s; var b2 := b + s
			if line.has(a2) or not _wait(a2): continue
			if i < n - 1:
				if line.has(b2) or not _wait(b2): continue
			elif not park.net.columns.has(b2) or not _goal(b2, park.net.field(park.inside_gate()).far) or not park.net.columns[b2].has(level): continue # the last piece moves on along the path
			var v := _tile(a2) + CORNER * (_bends(i, a2, b2) - _bends(i, a, b))
			v = (v + _tile(b2)) * 0.5 if i < n - 1 else v + 0.35
			if v < best: best = v; at = i; by = s
	if at < 0: return false
	if at == n - 1: line.append(line[at] + by); goal += by
	else:
		var b2 := line[at + 1] + by
		line.insert(at + 1, line[at] + by); line.insert(at + 2, b2)
	return true
func _flat(q: Vector2i) -> bool: return _lies[q] == [level, 255] if _lies.has(q) else absi(park.land.height(q.x, q.y) - level) <= 1
func _bends(i: int, a: Vector2i, b: Vector2i) -> int: # bends around the pieces i and i + 1 when the line goes there by way of a and b
	var l: Array[Vector2i] = []
	if i > 0: l.append(line[i - 1])
	l.append(line[i])
	if a != line[i]: l.append(a); l.append(b)
	if i < line.size() - 1: l.append(line[i + 1])
	else: l.append(goal if a == line[i] else b)
	if i < line.size() - 2: l.append(line[i + 2])
	elif i == line.size() - 2: l.append(goal)
	var o := 0
	for k in range(2, l.size()): if l[k] - l[k - 1] != l[k - 1] - l[k - 2]: o += 1
	return o

## Where a ride whose door lies right on a path could stand instead, a step or two back, with room for a line: { x, y, r } or nothing.
static func step_back(p: Park, ride: Ride) -> Dictionary:
	if ride.sort != "ride" or ride.job != "": return {}
	var a := ride.ahead(); var o := Ride.new().setup(ride.key); var side := Vector2i(Land.DY[a], Land.DX[a]); var second := {}
	for back in [2, 3, 1]:
		for s in [0, 1, -1, 2, -2]:
			var x: int = ride.x - Land.DX[a] * back + side.x * s; var y: int = ride.y - Land.DY[a] * back + side.y * s
			var c := p.may_place(ride.key, x, y, ride.rot, ride.id)
			if c.why != "": continue
			o.place(x, y, c.z, ride.rot); var w := plan(p, o, Planner.ground_of(o), -1, ride.id)
			if w.tight or w.why != "" or w.why_out != "": continue
			if w.line.size() >= w.want - 1: return { x = x, y = y, r = ride.rot }
			if second.is_empty() and w.line.size() > 2: second = { x = x, y = y, r = ride.rot }
	return second

# ---- a line that is there already
## Its pieces, to be made longer or shorter. Null when there is none.
static func of(p: Park, ride: Ride) -> Approach:
	var l := p.line_of(ride); var net := p.net
	if l.is_empty(): return null
	var a := Approach.new(); a.park = p; a.r = ride; a.level = net.cell[l[0]].z; a._doors()
	for i in l: var q := Vector2i(net.cell[i].x, net.cell[i].y); a.line.append(q); a._spare[q] = i; a._lies[q] = [net.cell[i].z, int(net.ramp[i])]
	for d in 4: var o := net.link[l[-1] * 4 + d]; if o >= 0 and net.queue[o] == 0: a.goal = Vector2i(net.cell[o].x, net.cell[o].y); a._lies[a.goal] = [net.cell[o].z, int(net.ramp[o])]
	return a
func _as_is() -> Array: # as do_queue wants it
	var o := []; var way: Array[Vector2i] = line.duplicate()
	if goal.x >= 0: way.append(goal)
	for q in way: var z: Array = _lies.get(q, [level, 255]); o.append_array([q.x, q.y, z[0], z[1]])
	return o
## A little longer: a pair of pieces steps aside. Nothing when there is no room.
static func longer(p: Park, ride: Ride) -> Array:
	var a := of(p, ride)
	if a == null or a.line.size() > Park.LINE - 2: return []
	if a.grow(): return a._as_is()
	if a.goal.x >= 0: return []
	for t in [0, 1, 3]: # it leads nowhere yet: straight on
		var d: int = (Planner.way(a.line[-2], a.line[-1]) if a.line.size() > 1 else ride.ahead()) + t; var q := a.line[-1] + Vector2i(Land.DX[d % 4], Land.DY[d % 4])
		if not a.line.has(q) and a._wait(q): a.line.append(q); return a._as_is()
	return []
## A little shorter: where it doubles back, the outermost pair goes, or its end moves up along the path.
static func shorter(p: Park, ride: Ride) -> Array:
	var a := of(p, ride)
	if a == null or a.line.size() < 2: return []
	var best := 0.0; var at := -1
	for i in a.line.size() - 3:
		var q := a.line[i]; var w := a.line[i + 3]
		if absi(q.x - w.x) + absi(q.y - w.y) != 1 or not a._flat(q) or not a._flat(w): continue
		var v := (a._tile(a.line[i + 1]) + a._tile(a.line[i + 2])) * 0.5 + CORNER * (a._corners(a.line) - a._corners(a.line.slice(0, i + 1) + a.line.slice(i + 3)))
		if v > best: best = v; at = i
	if at >= 0: a.line.remove_at(at + 1); a.line.remove_at(at + 1); return a._as_is()
	for i in a.line.size() - 4: # or it goes around a free tile
		var q := a.line[i]; var w := a.line[i + 4]
		if absi(q.x - w.x) + absi(q.y - w.y) != 2 or not a._flat(q) or not a._flat(w): continue
		for d in 4:
			var m := q + Vector2i(Land.DX[d], Land.DY[d])
			if absi(m.x - w.x) + absi(m.y - w.y) != 1 or a.line.has(m) or not a._wait(m): continue
			a.line[i + 1] = m; a.line.remove_at(i + 2); a.line.remove_at(i + 2); return a._as_is()
	var far: PackedInt32Array = p.net.field(p.inside_gate()).far; var e := a.line[-2]
	if a.goal.x >= 0 and a._flat(e):
		for d in 4:
			var q := e + Vector2i(Land.DX[d], Land.DY[d])
			if p.net.columns.has(q) and a._goal(q, far) and p.net.columns[q].has(a.level): a.line.resize(a.line.size() - 1); a.goal = q; a._lies[q] = [a.level, 255]; return a._as_is()
	return []
static func _corners(l: Array[Vector2i]) -> int:
	var o := 0
	for k in range(2, l.size()): if l[k] - l[k - 1] != l[k - 1] - l[k - 2]: o += 1
	return o
## Ordinary path from the loose end of a line to the nearest path, or from the door when there is no line. As do_path wants it, or nothing.
static func join(p: Park, ride: Ride) -> Array:
	var a := of(p, ride); var home := p.inside_gate()
	if home < 0: return []
	if a == null: a = Approach.new(); a.park = p; a.r = ride; a._doors()
	var from := a.line[-1] if not a.line.is_empty() else Vector2i(ride.door.x, ride.door.y); var lv: int = a._lies[from][0] if a._lies.has(from) else ride.door.z
	for q in a.line: if q != from: a._held[q] = true
	var way := a._route(from, lv, p.net.field(home).far, false)
	if way.size() < 2: return []
	var c := Planner.slopes(p, way, lv); return c.slice(4) if not a.line.is_empty() else c

func _rate() -> float:
	var v := 0.0; var l: Array[Vector2i] = line.duplicate(); l.append(goal); v += CORNER * (_corners(l) + _corners(exit))
	if why != "": v += 60.0
	if why_out != "": v += 60.0
	for q in line: v += _tile(q)
	for q in lead: v += 1.0 + _dear(q, level)
	for q in exit: v += 1.0 + _dear(q, level)
	return v + maxf(0.0, want - line.size() - lead.size()) * 2.4

## The line as do_queue wants it, with the piece of path at its end.
func cells() -> Array:
	var way: Array[Vector2i] = line.duplicate(); way.append_array(lead)
	if goal.x >= 0: way.append(goal)
	return _levels(way, level)
func _levels(way: Array[Vector2i], lv: int) -> Array: # level as long as the ground allows, then up or down with it
	var o := []; var k := 0
	while k < way.size() - 1 and _flat(way[k]) and lv == level: o.append_array([way[k].x, way[k].y, lv, 255]); k += 1
	if k == 0: return Planner.slopes(park, way, lv)
	var rest: Array[Vector2i] = way.slice(k - 1); return o.slice(0, -4) + Planner.slopes(park, rest, lv)

## What laying it costs, about.
func price() -> float:
	var v := 0.0; var P: float = Catalog.PATHS.brick.cost
	for q in line: if not _spare.has(q): v += Catalog.QUEUE.cost + absi(park.land.height(q.x, q.y) - level) * 6.0
	for q in lead: v += P
	for q in exit.slice(0, -1): v += P
	return v
## Lays everything. doer: who carries out an action. Answers "" or why there is no way in.
func lay(doer: Callable, style := 0) -> String:
	var no := why
	for p in drop: doer.call({ a = "unpath", x = p.x, y = p.y, z = p.z })
	if shares: no = _lay_exit(doer, style, no)
	if plain and not lead.is_empty():
		if not park.line_of(r).is_empty(): doer.call({ a = "queue", id = r.id, c = [] })
		var m: String = doer.call({ a = "path", c = cells(), s = style, k = 1 }); if no == "": no = m
	if not line.is_empty():
		var c := cells(); var n := line.size() * 4
		if lead.is_empty(): no = doer.call({ a = "queue", id = r.id, c = c })
		else: # the end of the line first, then the path that joins it by itself
			no = doer.call({ a = "queue", id = r.id, c = c.slice(0, n) }); var m: String = doer.call({ a = "path", c = c.slice(n), s = style, k = 1 })
			if no == "": no = m
	if not shares: no = _lay_exit(doer, style, no)
	return no if no != "" else why_out
func _lay_exit(doer: Callable, style: int, no: String) -> String:
	if exit.size() < 2: return no
	var m: String = doer.call({ a = "path", c = Planner.slopes(park, exit, r.out.z), s = style, k = 1 })
	return no if no != "" else m
