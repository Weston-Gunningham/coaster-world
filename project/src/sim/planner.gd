class_name Planner
extends RefCounted
## Works out where things can go: paths that climb hills by themselves, the shortest way from a door to the nearest path, free spots for rides.
## Only suggests. Everything it suggests still goes through Park.act().

static func level_of(park: Park, x: int, y: int) -> int: # the level a path would lie on here
	var L := park.land; return maxi(L.height(x, y), L.water[y * Land.N + x]) if Land.inside(x, y) else 0

## The tiles from a to b: along the longer side first, then the other.
static func corner(a: Vector2i, b: Vector2i, across_first := false) -> Array[Vector2i]:
	var o: Array[Vector2i] = [a]; var p := a; var d := (b - a).sign(); var long_x := absi(b.x - a.x) >= absi(b.y - a.y)
	if across_first: long_x = not long_x
	for leg in 2:
		if (leg == 0) == long_x:
			while p.x != b.x: p.x += d.x; o.append(p)
		else:
			while p.y != b.y: p.y += d.y; o.append(p)
	return o

static func way(a: Vector2i, b: Vector2i) -> int: # 0..3, or -1
	var q := b - a
	for d in 4: if q.x == Land.DX[d] and q.y == Land.DY[d]: return d
	return -1

## Gives every tile of a route a level and a slope. from: the level where it starts. fixed: aim for this level instead of the ground.
## Answers [x, y, level, ramp] four by four, as do_path wants it.
static func slopes(park: Park, route: Array[Vector2i], from: int, fixed := -1) -> Array:
	var o := []; var cur := from; var n := route.size(); var net := park.net
	for i in n:
		var p := route[i]; var before := way(route[i - 1], p) if i > 0 else -1; var after := way(p, route[i + 1]) if i < n - 1 else -1
		if before < 0: before = after
		if after < 0: after = before
		var own := fixed if fixed >= 0 else level_of(park, p.x, p.y); var nxt := own
		if i < n - 1: nxt = fixed if fixed >= 0 else level_of(park, route[i + 1].x, route[i + 1].y)
		var there: int = net.at.get(Vector3i(p.x, p.y, cur), -1)
		if i < n - 1:
			for l in net.columns.get(route[i + 1], []): if absi(l - cur) <= 1: nxt = l # meet a path that is already there
		if there >= 0 and net.ramp[there] > 3: o.append_array([p.x, p.y, cur, 255]); continue
		if there >= 0: # already a slope here: walk over it
			var r := net.ramp[there]; o.append_array([p.x, p.y, cur, r])
			if r == after: cur += 1
			continue
		var low: int = net.at.get(Vector3i(p.x, p.y, cur - 1), -1)
		if low >= 0 and net.ramp[low] == (after + 2) % 4 and before == after: o.append_array([p.x, p.y, cur - 1, net.ramp[low]]); cur -= 1; continue
		var straight := before == after and before >= 0
		if straight and own < cur and nxt < cur: cur -= 1; o.append_array([p.x, p.y, cur, (after + 2) % 4])
		elif straight and nxt > cur: o.append_array([p.x, p.y, cur, after]); cur += 1
		else: o.append_array([p.x, p.y, cur, 255])
	return o

static func free_at(park: Park, x: int, y: int, lv: int, also := {}, skip := 0) -> bool:
	if park.ours(x, y) != "": return false
	for e in also.get(Vector2i(x, y), []): if lv * 2 < e[1] and lv * 2 + 5 > e[0]: return false
	var c := park.clash(x, y, lv * 2, lv * 2 + 5, skip); return c == 0 or c == -2

## The cheapest way from a tile to any ordinary path. Empty when it already lies on one, or there is no way.
## also: room that something not built yet is going to take, tile -> [[from, to]].
static func link(park: Park, a: Vector2i, level: int, most := 70, also := {}) -> Array:
	var net := park.net
	for l in net.columns.get(a, []): if absi(l - level) <= 1 and net.queue[net.at[Vector3i(a.x, a.y, l)]] == 0: return []
	if not free_at(park, a.x, a.y, level_of(park, a.x, a.y), also): return []
	var cost := { a: 0.0 }; var back := {}; var open := [[0.0, a]]; var goal := Vector2i(-1, -1)
	while not open.is_empty():
		var next: Array = Track._pull(open); var c: float = next[0]; var p: Vector2i = next[1]
		if c > cost.get(p, INF): continue
		var done := false
		if p != a:
			for l in net.columns.get(p, []):
				var i: int = net.at[Vector3i(p.x, p.y, l)]
				if net.queue[i] == 0 and net.ramp[i] > 3 and park.inside_gate() >= 0: done = true
		if done: goal = p; break
		if c > most: break
		var here := level_of(park, p.x, p.y)
		for d in 4:
			var q := p + Vector2i(Land.DX[d], Land.DY[d])
			if cost.get(q, INF) <= c + 1.0 or not Land.inside(q.x, q.y): continue # already reached as cheaply
			var is_goal := false
			for l in net.columns.get(q, []): var i: int = net.at[Vector3i(q.x, q.y, l)]; if net.queue[i] == 0 and net.ramp[i] > 3 and absi(l - here) <= 1: is_goal = true
			var lv := level_of(park, q.x, q.y)
			if not is_goal and not free_at(park, q.x, q.y, lv, also): continue
			var turn := 0.0 if not back.has(p) or q - p == p - (back[p] as Vector2i) else 0.7; var e := c + 1.0 + absi(lv - here) * 2.2 + turn + (1.5 if park.land.wet(q.x, q.y) else 0.0) # rather along a lake than across it
			if e < cost.get(q, INF): cost[q] = e; back[q] = p; Track._push(open, [e, q])
	if goal.x < 0: return []
	var route: Array[Vector2i] = [goal]
	while back.has(route[-1]): route.append(back[route[-1]])
	route.reverse(); return slopes(park, route, level)

## Joins a stall to the paths, or a ride: with a queue line and a way out. Answers "" or why nobody can get in.
## doer: who carries out the actions, when they must go by way of the game (sounds, other players).
## shown: the plan that the player has just seen for a ride in this place. Then exactly that is laid.
static func connect_ride(park: Park, r: Ride, style := 0, doer := Callable(), shown: Approach = null) -> String:
	if not doer.is_valid(): doer = park.act
	if shown and shown.r.door == r.door and shown.r.out == r.out and park._afford(shown.price()) == "":
		shown.r = r
		return shown.lay(doer, style)
	if r.sort != "shop":
		for guests: int in [-1, 14]: # a short line when there is little money
			var a := Approach.plan(park, r, {}, guests)
			if park._afford(a.price()) == "": return a.lay(doer, style)
	var why := ""; var did := false # the plain way: ordinary path to every loose door
	for p: Vector3i in [r.door, r.out] if r.sort != "shop" else [r.door]:
		var c := link(park, Vector2i(p.x, p.y), p.z)
		if c.is_empty():
			if park.net.find(p.x, p.y, p.z, 1) < 0: why = "There is no clear way to a path from here."
			continue
		var no: String = doer.call({ a = "path", c = c, s = style, k = 1 })
		if no != "": why = no
		else: did = true
	return "" if did else why
## The tiles a ride covers, as link() wants them.
static func ground_of(r: Ride) -> Dictionary:
	if r.sort == "track": return room_of(r)
	var o := {}; for j in range(r.y, r.y + r.d): for i in range(r.x, r.x + r.w): o[Vector2i(i, j)] = [[r.z * 2, (r.z + int(r.def.get("h", 5))) * 2]]
	return o
## How many free rows lie between the front of a ride and the path before it: 0 when its door lies on one, -1 when there is none near.
static func rows(park: Park, r: Ride) -> int:
	var d := r.ahead(); var q := Vector2i(r.door.x, r.door.y); var net := park.net
	for k in 6:
		for l: int in net.columns.get(q, []): return k if absi(l - r.z) <= 1 and net.queue[net.at[Vector3i(q.x, q.y, l)]] == 0 else -1
		q += Vector2i(Land.DX[d], Land.DY[d])
	return -1

## A free place for a ride near a path: { x, y, r, cost } or {}. near: where to look from. Rides stand two steps back from the path, so that a queue line fits in between.
static func fit(park: Park, k: String, near: Vector2i, R: RandomNumberGenerator = null) -> Dictionary:
	var cells := []; var net := park.net
	for p: Vector3i in net.at:
		var i: int = net.at[p]
		if net.queue[i] == 1 or net.ramp[i] < 4 or p.y > park.land.gate.y - 2: continue
		cells.append([Vector2(p.x - near.x, p.y - near.y).length_squared() + (R.randf() * 60.0 if R else 0.0), p])
	cells.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); var r := Ride.new().setup(k); var shop := Catalog.SHOPS.has(k); var second := {}; var tries := 0; var most := -1; var cut := {}; var around: Approach = null
	for q in (cells if not shop else []):
		var p: Vector3i = q[1]
		for turn in 8:
			var rot := turn % 4; var back := 2 - turn / 4; r.place(0, 0, p.z, rot); var a := r.ahead(); var x: int = p.x - r.door.x - Land.DX[a] * back; var y: int = p.y - r.door.y - Land.DY[a] * back
			r.place(x, y, p.z, rot)
			if cut.has(Vector2i(r.door.x, r.door.y)) or cut.has(Vector2i(r.out.x, r.out.y)) or rows(park, r) != back: continue
			var c := park.may_place(k, x, y, rot)
			if c.why != "" or c.z != p.z: continue
			if tries == 1: around = Approach.survey(park, near, Steps.new(park, near, 40)) # the first one is good nearly always
			var way := Approach.plan(park, r, ground_of(r), -1, 0, Approach.NEAR, around); var o := { x = x, y = y, r = rot, cost = c.cost }; tries += 1
			if way.fails() == 0:
				if way.line.size() >= way.want - 1: return o
				if way.line.size() > most: most = way.line.size(); second = o
			else: Approach.cut_off(park, r, cut, Approach.NEAR)
			if tries >= 12: return second
	if not second.is_empty(): return second
	for q in cells:
		var p: Vector3i = q[1]
		for rot in 4:
			r.place(0, 0, 0, rot); var x: int = p.x - r.door.x; var y: int = p.y - r.door.y
			if net.find(p.x + r.out.x - r.door.x, p.y + r.out.y - r.door.y, p.z) < 0: continue
			var busy := false # keep doors free of other doors, and do not block a path's end
			for o: Ride in park.rides.values(): if o.sort != "track" and ((o.door.x == p.x and o.door.y == p.y) or (o.out.x == p.x and o.out.y == p.y)) and not shop: busy = true
			if busy: continue
			var c := park.may_place(k, x, y, rot)
			if c.why == "" and c.z == p.z: return { x = x, y = y, r = rot, cost = c.cost }
	return {}

## The room a track takes, seen from its first station tile, once for each way it can face.
class Shape:
	var way := 0
	var x := PackedInt32Array()
	var y := PackedInt32Array()
	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	func _init(k: String, words: PackedStringArray, w: int) -> void:
		way = w
		var under := Catalog.TRACKS[k].has("under") as bool
		var h := Track.Head.on(Vector2i(256, 256), 7 if under else 2, w)
		var all := Track.cells(Track.line(h, words), words, under)
		var far := {} # the outermost tiles first: they are the ones most often in the way
		for c in all:
			for e in [["a", c[0]], ["b", -c[0]], ["c", c[1]], ["d", -c[1]]]:
				if not far.has(e[0]) or e[1] > far[e[0]][0]: far[e[0]] = [e[1], c]
		for q in far.values(): _add(q[1])
		for c in all: _add(c)
	func _add(c: Array) -> void:
		x.append(c[0] - 256)
		y.append(c[1] - 256)
		lo.append(c[2])
		hi.append(c[3])
	func fits(park: Park, t: Vector2i, level: int) -> bool:
		var own := park.land.own
		var ground := park.land.h
		var busy := park.busy
		var up := level * 2
		for i in x.size():
			var a := t.x + x[i]
			var b := t.y + y[i]
			if a < 0 or b < 0 or a >= Land.N or b >= Land.N or own[(b >> 4) * Land.PN + (a >> 4)] == 0: return false
			var from := lo[i] + up
			var to := hi[i] + up
			var g := ground[b * Land.N + a] * 2
			if from < 2 or (from < g - 4 and to > g - 1): return false
			var q: Variant = busy.get(Vector2i(a, b))
			if q != null: for e in q: if e[2] != -2 and from < e[1] and to > e[0]: return false
		return true
	## How many of its tiles lie above or below another track or ride, or have something that somebody planted.
	func amid(park: Park, t: Vector2i) -> int:
		var o := {}
		for i in x.size():
			var c := Vector2i(t.x + x[i], t.y + y[i])
			if o.has(c): continue
			var n := int(park.on_tile.has(c))
			for e in park.busy.get(c, []): if e[2] > 0: n = 1
			o[c] = n
		return o.values().count(1)
	func room(t: Vector2i, level: int) -> Dictionary: # as link() wants it
		var o := {}
		for i in x.size():
			var q := t + Vector2i(x[i], y[i])
			if not o.has(q): o[q] = []
			o[q].append([lo[i] + level * 2, hi[i] + level * 2])
		return o

static var _last := [] # the track asked for last, its shapes, the ride, and on which sides it can have its platform: when there is no room near by, somebody asks again for a place farther off
static var _around := {}             # steps from where somebody looks, for each reach: [steps, what they count]
const PLANS := 10                    # so many places are looked at closely, the most hopeful first
const AMID := 2.0                    # what a tile above or below another ride counts, in pieces of path. A coaster may cross another one, but nobody wants it lost in there
## A free place for a finished track design: { s, flip } or {}. Of all places around it takes the one where guests have the shortest ways in and out, with a whole queue line if there is room for one.
## A place far from where somebody looks has to be that much better. lost: there is no place around with a way in and a way out.
static func fit_track(park: Park, k: String, words: PackedStringArray, near: Vector2i, flip := false, reach := 26, plans := PLANS) -> Dictionary:
	var name := k + " " + " ".join(words)
	if _last.is_empty() or _last[0] != name:
		_last = [name, [Shape.new(k, words, 0), Shape.new(k, words, 1), Shape.new(k, words, 2), Shape.new(k, words, 3)], Ride.new().setup(k), []]
		_last[2].lay(Track.Head.on(near, 100, 0), words, false) # how it runs does not depend on the place
		var cells := Track.cells(_last[2].line, words, _last[2].def.has("under"))
		for side: bool in [false, true]:
			_last[2].stand(_last[2].start, side)
			_last[3].append(_last[2].result.ok and Park.tangled(_last[2], cells) == "" and Park.through_platform(_last[2], cells) == "")
	var shapes: Array = _last[1]
	var r: Ride = _last[2]
	var sides: Array = [flip, not flip].filter(func(v: bool) -> bool: return _last[3][int(v)])
	if sides.is_empty(): return {}
	if not _around.has(reach): # every tile near by, and every fourth farther off, nearest first. A step counts a third of a piece of path, and as much as a whole one when it leads out of sight
		var l: Array[Vector2i] = []
		for j in range(-reach, reach + 1): for i in range(-reach, reach + 1): if maxi(absi(i), absi(j)) < 7 or (i % 2 == 0 and j % 2 == 0): l.append(Vector2i(i, j))
		l.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
		var c := PackedFloat32Array()
		for q in l: c.append(q.length() * 0.3 + maxf(0.0, q.length() - 10.0) * 0.7)
		_around[reach] = [l, c]
	var spots: Array[Vector2i] = _around[reach][0]
	var away: PackedFloat32Array = _around[reach][1]
	var last := r.stations() - 1
	var want := Approach.pieces(Approach.crowd(r))
	var whole := Approach.least(want)
	var steps := Steps.new(park, near, reach + last + 3)
	var around := Approach.survey(park, near, steps)
	var ways := []            # each way it can face, with each side: [shape, side, from its first tile to the door, and to the way out]
	var doors := PackedInt32Array()
	var outs := PackedInt32Array()
	var extra := PackedFloat32Array()
	for q: Shape in shapes:
		for side: bool in sides:
			var a := (q.way + (3 if side else 1)) % 4
			var door := Vector2i(Land.DX[a], Land.DY[a]) * 2
			var out := door + Vector2i(Land.DX[q.way], Land.DY[q.way]) * last
			ways.append([q, side, door, out])
			doors.append(door.y * steps.w + door.x)
			outs.append(out.y * steps.w + out.x)
			extra.append(0.0 if side == flip else 0.5)
	var far := steps.n
	var open := PackedByteArray() # could somebody stand before a door here? 1: yes, 2: no, 3: there is a path
	open.resize(far.size())
	var lists := []           # places, sorted by the least that their ways can cost, in quarters of a piece of path: number of the spot * 8 + number of the way
	var known := {}           # does it fit there? -1: no, otherwise what counts on top because of other rides
	var cut := {}             # tiles from which nobody gets anywhere
	var seen := []            # for each way: places that were looked at closely, and how much worse than hoped they were. It will be the same right beside them
	for e in ways: seen.append([])
	var late := {}            # places that were put off because of that
	var barred := 0
	var next := 0
	var best := {}
	var least := INF
	var i := int(whole * 4.0)
	while i * 0.25 + 1.0 < least and plans > 0 and barred < 400: # for less than one piece of path nobody has to look on
		while next < spots.size() and whole + away[next] < (i + 1) * 0.25: # nothing farther off can come before this
			var t := near + spots[next]
			if park.ours(t.x, t.y) == "":
				var here := (t.y - steps.y0) * steps.w + t.x - steps.x0
				for e in ways.size():
					var a := here + doors[e]
					var b := here + outs[e]
					if open[a] == 0: open[a] = _open(park, steps.tile(a))
					if open[a] == 2: continue
					if open[b] == 0: open[b] = _open(park, steps.tile(b))
					if open[b] == 2: continue
					var first := far[a]
					var n := maxi(i, int(((whole + maxi(0, first - want) + (1.1 if first < want else 0.0) if first > 0 else want * Approach.SHORT) + far[b] + away[next] + extra[e]) * 4.0))
					if n >= 4000: continue
					if lists.size() <= n: lists.resize(n + 1)
					if lists[n] == null: lists[n] = [next * 8 + e]
					else: lists[n].append(next * 8 + e)
			next += 1
		if i >= lists.size():
			if next >= spots.size(): break
			i += 1
			continue
		for c: int in (lists[i] if lists[i] != null else []):
			var e := c & 7
			var id := c >> 1 if sides.size() > 1 else c
			if known.get(id, 0.0) < 0.0: continue
			var t := near + spots[c >> 3]
			var w: Array = ways[e]
			if not cut.is_empty() and (cut.has(t + w[2]) or cut.has(t + w[3])):
				barred += 1
				continue
			var q: Shape = w[0]
			var level := park.land.height(t.x, t.y)
			var here := (t.y - steps.y0) * steps.w + t.x - steps.x0
			if (open[here + doors[e]] == 3 and not _open_at(park, t + w[2], level)) or (open[here + outs[e]] == 3 and not _open_at(park, t + w[3], level)): continue
			if not known.has(id): known[id] = q.amid(park, t) * AMID if q.fits(park, t, level) else -1.0
			if known[id] < 0.0: continue
			if not late.has(c):
				var worse: float = known[id]
				for o: Array in seen[e]: if maxi(absi(o[0].x - t.x), absi(o[0].y - t.y)) < 4: worse = maxf(worse, o[1])
				if worse > 1.0:
					late[c] = true
					var n := i + int(worse * 3.0)
					if lists.size() <= n: lists.resize(n + 1)
					if lists[n] == null: lists[n] = [c]
					else: lists[n].append(c)
					continue
			var h := Track.Head.on(t, level * 2 + r.deck(), q.way)
			r.stand(h, w[1])
			if park.platform_blocked(r) != "" or park.on_a_line(r) != "": continue
			var room := q.room(t, level)
			for p in r.platform(): room[p] = room.get(p, []) + [[r.z * 2, r.z * 2 + 6]]
			var way := Approach.plan(park, r, room, -1, 0, Approach.LONG, around)
			plans -= 1
			if way.fails() == 0:
				var v: float = way.worth() + away[c >> 3] + extra[e] + known[id]
				seen[e].append([t, v - i * 0.25])
				if v < least:
					least = v
					best = { s = [h.x2, h.z2, h.y, h.way], flip = w[1], cost = float(r.value()) }
			else:
				Approach.cut_off(park, r, cut)
				seen[e].append([t, 30.0])
			if plans <= 0: break
		i += 1
	if not best.is_empty(): return best
	for n in spots.size(): # nobody gets to it anywhere. So any place where it can stand
		var t: Vector2i = near + spots[n]
		if park.ours(t.x, t.y) != "": continue
		var level := park.land.height(t.x, t.y)
		for e in ways.size():
			var w: Array = ways[e]
			var q: Shape = w[0]
			var id := (n * 8 + e) >> 1 if sides.size() > 1 else n * 8 + e
			if not known.has(id): known[id] = 0.0 if q.fits(park, t, level) else -1.0
			if known[id] < 0.0: continue
			var h := Track.Head.on(t, level * 2 + r.deck(), q.way)
			r.stand(h, w[1])
			if park.platform_blocked(r) == "" and park.on_a_line(r) == "": return { s = [h.x2, h.z2, h.y, h.way], flip = w[1], cost = float(r.value()), lost = true }
	return {}
static func _open(park: Park, q: Vector2i) -> int: return 3 if park.net.columns.has(q) else (1 if free_at(park, q.x, q.y, level_of(park, q.x, q.y)) else 2)
static func _open_at(park: Park, q: Vector2i, level: int) -> bool: return park.net.find(q.x, q.y, level, 1) >= 0 or free_at(park, q.x, q.y, level_of(park, q.x, q.y))
## How many steps it is, at the very least, from any tile round about to a path that guests get to.
class Steps:
	var x0 := 0
	var y0 := 0
	var w := 0
	var n := PackedInt32Array()
	func _init(park: Park, mid: Vector2i, r: int) -> void:
		x0 = mid.x - r
		y0 = mid.y - r
		w = r * 2 + 1
		n.resize(w * w)
		n.fill(9999)
		var net := park.net
		var home := park.inside_gate()
		if home < 0: return
		var far: PackedInt32Array = net.field(home).far
		for p: Vector3i in net.at:
			var i: int = net.at[p]
			if net.queue[i] == 1 or net.ramp[i] < 4 or far[i] >= 1 << 20: continue
			var x := clampi(p.x - x0, 0, w - 1) # what lies outside counts from the edge
			var y := clampi(p.y - y0, 0, w - 1)
			n[y * w + x] = mini(n[y * w + x], absi(p.x - x0 - x) + absi(p.y - y0 - y))
		for y in w:
			for x in w:
				var i := y * w + x
				var v := n[i]
				if x > 0: v = mini(v, n[i - 1] + 1)
				if y > 0: v = mini(v, n[i - w] + 1)
				n[i] = v
		for y in range(w - 1, -1, -1):
			for x in range(w - 1, -1, -1):
				var i := y * w + x
				var v := n[i]
				if x < w - 1: v = mini(v, n[i + 1] + 1)
				if y < w - 1: v = mini(v, n[i + w] + 1)
				n[i] = v
	func tile(i: int) -> Vector2i: return Vector2i(x0 + i % w, y0 + i / w)
	func least(x: int, y: int) -> int:
		var a := clampi(x - x0, 0, w - 1)
		var b := clampi(y - y0, 0, w - 1)
		return maxi(0, n[b * w + a] - absi(x - x0 - a) - absi(y - y0 - b))
## Could a path be laid from its doors to the rest of the paths?
static func walks_in(park: Park, r: Ride, also := {}) -> bool: return not footpath(park, r, also).is_empty()
## The room that paths from both doors would take, tile -> [[from, to, -1]]. Empty when somebody could not get in or out.
static func footpath(park: Park, r: Ride, also := {}, most := 70) -> Dictionary:
	var o := {}
	for p: Vector3i in [r.door, r.out]:
		var t := Vector2i(p.x, p.y)
		if park.net.find(p.x, p.y, p.z, 1) >= 0:
			o[t] = o.get(t, [])
			continue
		var c := link(park, t, p.z, most, also)
		if c.is_empty(): return {}
		for i in range(0, c.size(), 4):
			var q := Vector2i(c[i], c[i + 1])
			o[q] = o.get(q, []) + [[int(c[i + 2]) * 2, int(c[i + 2]) * 2 + (5 if int(c[i + 3]) > 3 else 7), -1]]
	return o

## The room a track takes, tile -> [[from, to, which piece]], with its platform (piece -1).
static func room_of(r: Ride) -> Dictionary:
	var o := {}
	for c in Track.cells(r.line, r.list, r.def.has("under")):
		var q := Vector2i(c[0], c[1])
		o[q] = o.get(q, []) + [[c[2], c[3], c[4]]]
	for q in r.platform(): o[q] = o.get(q, []) + [[r.z * 2, r.z * 2 + 6, -1]]
	return o

## Why this piece cannot come next, or "". The cells are those of the track so far.
static func piece_blocked(park: Park, k: String, list: PackedStringArray, end: Track.Head, cells: Array, w: String) -> String:
	var def: Dictionary = Catalog.TRACKS[k]
	if int(Track.piece(w).si) != end.slope: return "This piece does not fit onto a slope like that. Level out first."
	var here := end.tile()
	if end.after(w).y / 2 - park.land.height(clampi(here.x, 0, Land.N - 1), clampi(here.y, 0, Land.N - 1)) > int(def.high): return "%s cannot be built that high." % def.name
	var mine := Track.reach(w, end, def.has("under"))
	var no := park.track_blocked(mine)
	if no != "": return no
	var plus := list.duplicate()
	plus.append(w)
	var all := cells.duplicate()
	for c in mine:
		c.append(list.size())
		all.append(c)
	return "The track is in its own way there." if not Track.knot(plus, all).is_empty() else ""

## The rest of a track, back to its station, worked out a little at a time: go() until it says true.
## The footpath to the doors is found first and stays free. The doors move to the other side of the station when guests could only get in there.
## When there is no way from the last piece, it tries again without that piece, and so on.
class WayHome:
	const BACK := 5                      # this many pieces may go
	const LONG := 3000000                # microseconds of looking, then no more pieces are taken back
	var list := PackedStringArray()      # the whole track, closed. Empty when there is no way
	var back := 0                        # pieces of the player that had to go
	var flip := false
	var _park: Park
	var _k := ""
	var _head: Track.Head
	var _own: PackedStringArray          # what the player laid
	var _least := 0                      # the station
	var _chain := false
	var _list: PackedStringArray         # what the search starts from
	var _end: Track.Head
	var _speed := 0.0
	var _spent := 0
	var _sides := []
	var _tries := []                     # [side, room that is taken, speed, how long to look]
	var _now: Track.Homing = null
	var _side := false
	var _kind: Comfort = null            # the last touches
	var _poor := []
	func _init(park: Park, k: String, head: Track.Head, own: PackedStringArray, flip_: bool, chain := false) -> void:
		_park = park
		_k = k
		_head = head
		_own = own
		_chain = chain
		flip = flip_
		while _least < own.size() and own[_least] == "stn": _least += 1
		_start(0)
	func _start(n: int) -> void: # without the last n pieces, and brought level first
		back = n
		_list = _own.slice(0, _own.size() - n)
		var def: Dictionary = Catalog.TRACKS[_k]
		var ln := Track.line(_head, _list)
		var cells := Track.cells(ln, _list, def.has("under"))
		_end = ln.heads[-1]
		while _end.slope != 0:
			var s := _end.slope
			var w: String = Track.STEPS["%d>%d" % [s, s - signi(s)]] + ("+" if _chain and s > 0 else "")
			if Planner.piece_blocked(_park, _k, _list, _end, cells, w) != "": return
			for c in Track.reach(w, _end, def.has("under")):
				c.append(_list.size())
				cells.append(c)
			_list.append(w)
			_end = _end.after(w)
		_speed = Physics.run(def, _list, Track.line(_head, _list), true).get("end", 0.0)
		_sides = [flip, not flip]
	func go(usec: int) -> bool:
		var from := Time.get_ticks_usec()
		var stop := from + usec
		var done := false
		while not done:
			if _kind:
				if _kind.go(maxi(500, stop - Time.get_ticks_usec())):
					if _kind.rides.ok:
						list = _kind.list
						flip = _side
						done = true
					elif back == 0 and _poor.is_empty(): _poor = [_kind.list, _side] # closed, but the train gets stuck
					_kind = null
			elif not _sides.is_empty(): _walk(_sides.pop_front())
			elif _now:
				if _now.go(maxi(500, stop - Time.get_ticks_usec())):
					if not _now.out.is_empty(): _kind = Comfort.new(Catalog.TRACKS[_k], _head, _list + _now.out, _list.size())
					_now = null
			elif not _tries.is_empty(): _begin(_tries.pop_front())
			elif back < BACK and _own.size() - back > _least and _spent < LONG: _start(back + 1)
			else: # better a track that says where the train stops than none
				done = true
				if not _poor.is_empty():
					list = _poor[0]
					flip = _poor[1]
					back = 0
			if Time.get_ticks_usec() > stop: break
		_spent += Time.get_ticks_usec() - from
		return done
	func _walk(side: bool) -> void:
		var r := Ride.new().setup(_k)
		r.lay(_head, _list, side)
		var room := Planner.room_of(r)
		var far := 1.0 if back == 0 else 0.5
		if side == flip: _tries = [[side, room, _speed, int(5000 * far)], [side, room, -1.0, int(4000 * far)]] # the last things to try: nobody thinks of the guests, or of the train
		elif _park.platform_blocked(r) != "": return
		var also := room.duplicate(true)
		for i in range(1, 5): # the train comes in here: no footpath right behind the station
			var q := _head.tile() - Vector2i(Land.DX[_head.way], Land.DY[_head.way]) * i
			also[q] = also.get(q, []) + [[_head.y - 2, _head.y + 4, -1]]
		var walk := Planner.footpath(_park, r, also, 45)
		if walk.is_empty(): return
		var both := room.duplicate(true)
		for q in walk: both[q] = both.get(q, []) + walk[q]
		_tries.insert(_tries.size() - 2, [side, both, _speed, int(7000 * far)])
	func _begin(t: Array) -> void:
		_side = t[0]
		var room: Dictionary = t[1]
		var last := _list.size() - 1
		var park := _park
		var blocked := func(cs: Array) -> bool:
			for c in cs:
				for e in room.get(Vector2i(c[0], c[1]), []): if e[2] < last and c[2] < e[1] and c[3] > e[0]: return true
			return park.track_blocked(cs) != ""
		_now = Track.Homing.new(Catalog.TRACKS[_k], _end, _head, blocked, t[3], t[2])

## The last touches to a finished track: leans the bends of its last pieces, and turns straights into brakes until nobody is thrown sideways. A little at a time, like the search.
class Comfort:
	const ENOUGH := 2.2                  # from 2.3 on people complain
	var list: PackedStringArray
	var rides := {}                      # how it rides, from physics.gd
	var _type: Dictionary
	var _head: Track.Head
	var _from := 0
	var _spots := []                     # straights still to try
	var _best := {}                      # the best one of this round
	var _rounds := 3
	func _init(type: Dictionary, head: Track.Head, all: PackedStringArray, from: int) -> void:
		_type = type
		_head = head
		_from = from
		list = all.duplicate()
		if type.bank:
			for i in range(from, list.size()):
				var p := Track.piece(list[i])
				if p.group == "curve" and p.turn != 0 and not Track.banked(list[i]): list[i] += "~"
		rides = _run(list)
		_begin()
	func _run(l: PackedStringArray) -> Dictionary: return Physics.run(_type, l, Track.line(_head, l))
	func _begin() -> void:
		_best = {}
		if _rounds == 0 or not rides.ok or rides.lat <= ENOUGH or not Track.allowed(_type, "brk"): return
		_rounds -= 1
		for i in range(_from, list.size()): if list[i] == "st": _spots.append(i)
	func go(usec: int) -> bool:
		var stop := Time.get_ticks_usec() + usec
		while not _spots.is_empty():
			var i: int = _spots.pop_back()
			var l := list.duplicate()
			l[i] = "brk"
			var r := _run(l)
			if r.ok and r.lat < rides.lat - 0.05 and (_best.is_empty() or r.lat < _best.rides.lat): _best = { list = l, rides = r }
			if _spots.is_empty() and not _best.is_empty():
				list = _best.list
				rides = _best.rides
				_begin()
			if Time.get_ticks_usec() > stop: break
		return _spots.is_empty()
