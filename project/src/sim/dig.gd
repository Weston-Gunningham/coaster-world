class_name Dig
extends RefCounted
## One lake or one hill that somebody has ordered: which tiles it takes, how deep or how high each of them gets, what that costs and how far the diggers are.
## Only flat land has them. Nothing that stands goes: a lake runs round a ride and under a path that crosses it, a hill leaves room for both.
## Tiles are plain numbers here, y * Land.N + x, always row by row.

const LEAST := 6                # tiles
const MOST := 1200
const DEEP := 5                 # levels below the lawn, in the middle of a lake
const HIGH := 22                # levels above it
const SNOWY := 11               # from here on up there is snow on a rocky one, where it is not too warm for that
const SITE := -4                # who holds a tile in Park.busy while the diggers are there
const STYLES := ["round", "rock", "table"]
const POUR := 0.85              # when the water comes in: this far through the work
const LAKES := ["Willow Pond", "Mirror Lake", "Lily Lake", "Otter Lake", "Moonlight Lake", "Pebble Pond", "Heron Lake", "Paddle Lake", "Sunset Lake", "Dragonfly Pond", "Silver Lake", "Frog Pond"]
const HILLS := ["Sunny Hill", "Echo Hill", "Picnic Hill", "Windy Hill", "Goat Rock", "Eagle Rock", "Cloud Peak", "Lookout Hill", "Badger Hill", "Old Baldy", "Kite Hill", "Thunder Rock"]

var id := 0
var kind := "lake"
var title := ""
var style := ""                 # of a hill
var top := 4                    # how many levels a hill may rise
var bed := {}                   # tile -> level of the ground: what is finished
var plan := {}                  # the same for what the crew is working on
var job := "new"                # new, more (another shape), or nothing
var from_t := 0.0               # real time the crew started and will finish
var done_t := 0.0
var spent := 0.0
var bill := 0.0                 # what the work that goes on now has cost
var stage := -1                 # not saved: how far the ground is
var _steps := 0

func left(now: float) -> float: return maxf(0.0, done_t - now)
func progress(now: float) -> float: return 1.0 if done_t <= from_t else clampf((now - from_t) / (done_t - from_t), 0.0, 1.0)
func shape() -> Dictionary: return plan if job != "" else bed
func size() -> int: return shape().size()
func box() -> Rect2i:
	var o := Rect2i()
	for all: Dictionary in [bed, plan]:
		for i: int in all:
			var r := Rect2i(i % Land.N, i / Land.N, 1, 1)
			o = r if o.size.x == 0 else o.merge(r)
	return o
## The tile nearest to its middle.
func heart() -> int:
	var all := shape()
	if all.is_empty(): return 0
	var m := Vector2.ZERO
	for i: int in all: m += Vector2(i % Land.N, i / Land.N)
	m /= all.size()
	var best: int = all.keys()[0]
	for i: int in all: if Vector2(i % Land.N, i / Land.N).distance_squared_to(m) < Vector2(best % Land.N, best / Land.N).distance_squared_to(m): best = i
	return best
func middle() -> Vector3:
	var i := heart()
	return Vector3(i % Land.N + 0.5, maxi(Land.GROUND, int(shape().get(i, Land.GROUND))) * Land.STEP, i / Land.N + 0.5)
## Where one can stand around it, one spot beside each piece of its edge.
func rim() -> PackedVector2Array:
	var all := bed.duplicate()
	all.merge(plan)
	var o := PackedVector2Array()
	for i: int in sorted(all):
		for q in 4:
			if not all.has(i + Land.DY[q] * Land.N + Land.DX[q]): o.append(Vector2(i % Land.N + 0.5 + Land.DX[q] * 0.85, i / Land.N + 0.5 + Land.DY[q] * 0.85))
	return o

# ================================================================ how the ground gets there
## The tiles that the crew changes.
func changes() -> PackedInt32Array:
	var o := PackedInt32Array()
	for i: int in plan: if not bed.has(i) or bed[i] != plan[i]: o.append(i)
	for i: int in bed: if not plan.has(i): o.append(i)
	return o
## 0 when they start. The ground goes down or up by one level each time, and at the end the water rises.
func stage_at(now: float) -> int:
	if _steps == 0: for i in changes(): _steps = maxi(_steps, absi(int(plan.get(i, Land.GROUND)) - int(bed.get(i, Land.GROUND))))
	var q := minf(progress(now), 0.9999)
	if kind == "hill": return int(q * (_steps + 1))
	return int(q / POUR * (_steps + 1)) if q < POUR else _steps + 1 + int((q - POUR) / (1.0 - POUR) * _steps)
## The level of a tile at a stage.
func level_at(i: int, n: int) -> int:
	var was: int = bed.get(i, Land.GROUND)
	var to: int = plan.get(i, Land.GROUND)
	if kind == "lake":
		if to > was: return to # the lorries come first
		if to < was and _shore(i): return was # a dam, until everything is ready
	return was + clampi(to - was, -n, n)
func _shore(i: int) -> bool: # next to water that stays
	if bed.is_empty() or bed.has(i): return false
	for q in AROUND: if bed.has(i + q) and plan.has(i + q): return true
	return false
func water_at(i: int, n: int) -> int:
	if kind != "lake" or not plan.has(i): return 0
	if bed.has(i): return Land.GROUND
	return Land.GROUND + n - _steps * 2 if n > _steps and not _shore(i) else 0
func again() -> void: # the crew starts afresh
	stage = -1
	_steps = 0

# ================================================================ which tiles, and how high
const AROUND := [-Land.N - 1, -Land.N, -Land.N + 1, -1, 1, Land.N - 1, Land.N, Land.N + 1]
static func number(x: int, y: int) -> int: return y * Land.N + x
## Rows of tiles, [y, first x, last x] three by three, as actions send them. Whatever makes no sense is left out.
static func cells(rows: Array) -> PackedInt32Array:
	var seen := {}
	for k in range(0, rows.size() - 2, 3):
		var y := int(rows[k])
		if y < 1 or y > Land.N - 2: continue
		for x in range(maxi(1, int(rows[k + 1])), mini(Land.N - 2, int(rows[k + 2])) + 1): seen[number(x, y)] = true
		if seen.size() > MOST * 4: break
	return sorted(seen)
static func sorted(all: Dictionary) -> PackedInt32Array:
	var o := PackedInt32Array(all.keys())
	o.sort()
	return o
static func rows(all: PackedInt32Array) -> Array:
	var o := []
	for i in all:
		var n := o.size()
		if n > 0 and o[n - 3] == i / Land.N and o[n - 1] == i % Land.N - 1: o[n - 1] += 1
		else: o.append_array([i / Land.N, i % Land.N, i % Land.N])
	return o

## What becomes of a wish. bed: tile -> level. out: tile -> what is in the way there (land, gate, dig, ride, path, thin). why: a sentence when it cannot be done at all.
static func draw(p: Park, kind_: String, want: PackedInt32Array, style_ := "round", top_ := 4, me := 0) -> Dictionary:
	var L := p.land
	var g := L.gate
	var asked := {}
	for i in want: asked[i] = true
	var out := {}
	var room := {}                  # tile -> how many levels down or up are free there
	var held := {}                  # tile -> level: something stands on this hill already
	var firm := standing(p)
	var most := DEEP if kind_ == "lake" else clampi(top_, 1, HIGH)
	if me > 0 and kind_ == "hill":
		for i: int in (p.digs[me] as Dig).bed: if firm.has(i) or _path_on(p, i): held[i] = L.h[i]
	for i in want:
		var x := i % Land.N
		var y := i / Land.N
		if held.has(i): continue
		if not L.owned(x, y): out[i] = "land"
		elif _at_gate(g, x, y): out[i] = "gate"
		elif p.dug.get(i, me) != me: out[i] = "dig"
		elif firm.has(i): out[i] = "ride"
		else:
			var n := most
			for e: Array in p.busy.get(Vector2i(x, y), []):
				if e[2] == -3: out[i] = "gate"
				elif Park.is_path(e[2]): # one that crosses a lake becomes a bridge, one beside it keeps its ground
					var z: int = -1000 - e[2]
					if kind_ == "hill": n = mini(n, z - 1 - Land.GROUND)
					elif z < Land.GROUND or (z == Land.GROUND and not _within(asked, i) and not (me > 0 and (p.digs[me] as Dig).bed.has(i))): n = 0
					if n < 1: out[i] = "path"
				elif e[2] > 0:
					if kind_ == "hill":
						if e[1] >= Land.GROUND * 2: n = mini(n, e[0] / 2 - 1 - Land.GROUND)
					elif e[0] < Land.GROUND * 2: n = mini(n, Land.GROUND - (int(e[1]) + 2) / 2)
					if n < 1: out[i] = "ride"
			if not out.has(i): room[i] = n
	for i: int in held: room[i] = 0
	# nothing narrower than two tiles
	var thin := []
	for i: int in room:
		var fat := held.has(i)
		for q: Array in [[1, Land.N], [-1, Land.N], [1, -Land.N], [-1, -Land.N]]: fat = fat or (room.has(i + q[0]) and room.has(i + q[1]) and room.has(i + q[0] + q[1]))
		if not fat: thin.append(i)
	for i: int in thin:
		room.erase(i)
		out[i] = "thin"
	var o := { bed = _heap(room, held, kind_, style_), out = out, why = "" }
	if room.size() > MOST: o.why = "That is too big for one go. %d tiles is the most." % MOST
	elif room.size() < LEAST: o.why = "There is no room for it here." if want.size() >= LEAST else "Make it bigger."
	return o
## How deep or high every tile gets. room: tile -> levels at most.
static func _heap(room: Dictionary, held: Dictionary, kind_: String, style_: String) -> Dictionary:
	var all := sorted(room)
	var o := {}
	# how far each tile is from the edge, in steps in all eight directions. So no tile is more than one level off from the next, and the banks are slopes
	var far := {}
	var ease := kind_ == "lake" or style_ == "round"
	var edge := 0 if kind_ == "lake" else 1 # a hill starts at the level of the lawn
	for back in 2:
		var by: Array = [-1, -Land.N - 1, -Land.N, -Land.N + 1] if back == 0 else [1, Land.N + 1, Land.N, Land.N - 1]
		for k in all.size():
			var i := all[k] if back == 0 else all[all.size() - 1 - k]
			var d: int = far.get(i, room[i] + edge if ease and not held.has(i) else 9999)
			for q: int in by: d = mini(d, int(far.get(i + q, 0)) + 1)
			far[i] = d
	for i in all:
		var d: int = far[i]
		if held.has(i): o[i] = held[i]
		elif kind_ == "lake": o[i] = Land.GROUND - d
		else:
			var up := d - 1
			if style_ == "table": up = room[i]
			elif style_ == "rock": up = clampi((d * 26 + dice((i % Land.N) / 2, i / Land.N / 2) % 21 - 16) / 10, 0, room[i])
			o[i] = Land.GROUND + up
	return o
## A ready-made shape where nothing is in its way.
static func alone(k: String, wide := 0) -> Dictionary:
	var s: Dictionary = SHAPES[k]
	var room := {}
	for q in stamp(k, wide if wide > 0 else int(s.size), 7): room[number(q.x + 256, q.y + 256)] = DEEP if s.kind == "lake" else int(s.top)
	return _heap(room, {}, s.kind, s.get("style", "round"))
## The four corners of a tile that is only planned, like Land.corners.
static func corners(all: Dictionary, i: int) -> Vector4i:
	var a: int = all.get(i, Land.GROUND)
	var up := a + 1
	var q := []
	for o: int in AROUND: q.append(int(all.get(i + o, Land.GROUND)) == up) # in the order nw n ne w e sw s se
	return Vector4i(up if q[0] or q[1] or q[3] else a, up if q[1] or q[2] or q[4] else a, up if q[4] or q[6] or q[7] else a, up if q[3] or q[5] or q[6] else a)
static func _within(asked: Dictionary, i: int) -> bool:
	for q: int in AROUND: if not asked.has(i + q): return false
	return true
static func _path_on(p: Park, i: int) -> bool:
	for l: int in p.net.columns.get(Vector2i(i % Land.N, i / Land.N), []): if l == p.land.h[i]: return true
	return false
## The tiles that rides, stalls and platforms stand on -> how high.
static func standing(p: Park) -> Dictionary:
	var o := {}
	for r: Ride in p.rides.values():
		if r.sort == "track":
			for q in r.platform(): o[number(q.x, q.y)] = r.z
		else:
			for y in range(r.y, r.y + r.d): for x in range(r.x, r.x + r.w): o[number(x, y)] = r.z
	return o
## The same number for the same tile, everywhere and always.
static func dice(x: int, y: int) -> int:
	var q := (x * 7349 + y * 12653 + 1013) & 0xffff
	q = (q * 31153 + 12289) & 0xfffff
	return (q >> 5) & 0x3fff

# ================================================================ money and time
## What it takes to get from one shape to another: [price, seconds].
static func work(was: Dictionary, now: Dictionary, fresh: bool) -> Array:
	var n := 0
	var earth := 0
	for i: int in now:
		if was.has(i) and was[i] == now[i]: continue
		n += 1
		earth += absi(int(now[i]) - int(was.get(i, Land.GROUND)))
	for i: int in was:
		if now.has(i): continue
		n += 1
		earth += absi(int(was[i]) - Land.GROUND)
	if n == 0: return [0.0, 0.0]
	return [roundf(((1500.0 if fresh else 400.0) + n * 30.0 + earth * 6.0) / 50.0) * 50.0, roundf((120.0 if fresh else 60.0) + n * 3.0 + earth * 0.5)]

# ================================================================ ready-made shapes
## Circles: x, y, radius, and -1 at the end for an island. The heart is a formula.
const SHAPES := {
	pond = { kind = "lake", name = "Round pond", size = 9, of = [[0.0, 0.0, 1.0]] },
	kidney = { kind = "lake", name = "Kidney lake", size = 16, of = [[-0.56, 0.12, 0.44], [0.0, -0.16, 0.42], [0.55, 0.10, 0.45]] },
	heart = { kind = "lake", name = "Heart lake", size = 17, of = [] },
	island = { kind = "lake", name = "Island lake", size = 15, of = [[0.0, 0.0, 0.92], [0.55, 0.32, 0.45], [-0.02, 0.02, 0.30, -1]] },
	bend = { kind = "lake", name = "River bend", size = 26, of = [[-0.86, 0.34, 0.14], [-0.70, 0.22, 0.15], [-0.52, 0.05, 0.16], [-0.34, -0.10, 0.17], [-0.12, -0.16, 0.18], [0.10, -0.10, 0.17], [0.28, 0.05, 0.17], [0.46, 0.18, 0.18], [0.66, 0.16, 0.17], [0.84, 0.03, 0.16]] },
	grand = { kind = "lake", name = "Grand lake", size = 27, of = [[-0.45, 0.05, 0.50], [0.15, -0.18, 0.55], [0.55, 0.22, 0.43], [-0.72, -0.30, 0.24], [0.10, 0.34, 0.40]] },
	knoll = { kind = "hill", name = "Grassy hill", size = 13, top = 4, style = "round", of = [[0.0, 0.0, 0.92], [0.45, 0.25, 0.5]] },
	ridge = { kind = "hill", name = "Long ridge", size = 26, top = 4, style = "round", of = [[-0.72, 0.10, 0.28], [-0.40, -0.02, 0.32], [-0.05, -0.08, 0.34], [0.32, 0.0, 0.33], [0.68, 0.10, 0.29]] },
	twins = { kind = "hill", name = "Twin hills", size = 22, top = 5, style = "round", of = [[-0.50, -0.06, 0.48], [0.52, 0.08, 0.44]] },
	mesa = { kind = "hill", name = "Table rock", size = 12, top = 5, style = "table", of = [[-0.18, 0.0, 0.80], [0.40, 0.12, 0.58]] },
	peak = { kind = "hill", name = "Rocky peak", size = 16, top = 18, style = "rock", of = [[0.0, 0.0, 0.88], [0.42, -0.30, 0.50], [-0.40, 0.34, 0.45]] },
	crater = { kind = "hill", name = "Ring of rock", size = 17, top = 6, style = "rock", of = [[0.0, 0.0, 1.0], [0.0, 0.0, 0.46, -1], [0.62, 0.62, 0.42, -1]] },
}
## The tiles of a shape, so many tiles wide, turned by eighths, with its middle on the tile (0, 0).
static func stamp(k: String, wide: int, turn: int) -> Array[Vector2i]:
	var o: Array[Vector2i] = []
	var s: Dictionary = SHAPES[k]
	var half := wide * 0.5
	var reach := ceili(half) + 1
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var q := (Vector2(x, y) + (Vector2(0.5, 0.5) if wide % 2 == 0 else Vector2.ZERO)) / half
			if _in(s.of, q.rotated(turn * PI / -4.0)): o.append(Vector2i(x, y))
	return o
## The order for a ready-made shape with its middle on a tile, for Park.act().
static func order(k: String, wide: int, turn: int, at: Vector2i) -> Dictionary:
	var s: Dictionary = SHAPES[k]
	var all := {}
	for q in stamp(k, wide, turn): if Land.inside(q.x + at.x, q.y + at.y): all[number(q.x + at.x, q.y + at.y)] = true
	return { a = "dig", k = s.kind, r = rows(sorted(all)), style = s.get("style", "round"), top = s.get("top", 4) }
## Near this tile, where such a shape comes out whole: on land of our own, with a little room to whatever stands there, and not across the way from the gate into the park.
## far: how many steps of two tiles we may go. eye: the way to whoever looks, since something tall hides what lies behind it. It is only a proposal, the player moves it from there.
static func spot(p: Park, shape_: Array[Vector2i], m: Vector2i, far := 7, eye := Vector2i.ZERO) -> Vector2i:
	var half := 0
	for q in shape_: half = maxi(half, maxi(absi(q.x), absi(q.y)))
	var reach := far * 2 + half + 1
	var side := reach * 2 + 1
	var from := m - Vector2i.ONE * reach
	var bad := PackedFloat32Array() # what it costs to lie on each tile
	bad.resize(side * side)
	var g := p.land.gate
	for y in side:
		for x in side:
			var t := from + Vector2i(x, y)
			var i := y * side + x
			if not Land.inside(t.x, t.y) or not p.land.owned(t.x, t.y) or _at_gate(g, t.x, t.y): bad[i] = 4.0
			elif p.busy.has(t) or p.dug.has(number(t.x, t.y)):
				for b in range(maxi(0, y - 1), mini(side, y + 2)):
					for a in range(maxi(0, x - 1), mini(side, x + 2)): bad[b * side + a] = maxf(bad[b * side + a], 2.0)
				bad[i] = 4.0
				var high := 0
				for e: Array in p.busy.get(t, []): high = maxi(high, e[1])
				for n in range(1, int((high * 0.5 - Land.GROUND) * Land.STEP * 1.22) + 1 if eye != Vector2i.ZERO else 0): # one looks down at 30 degrees, along the diagonal
					var a := x - eye.x * n
					var b := y - eye.y * n
					if a >= 0 and b >= 0 and a < side and b < side: bad[b * side + a] = maxf(bad[b * side + a], 1.0)
			elif absi(t.x - g.x) <= 1 and t.y < g.y and t.y > g.y - 24: bad[i] = maxf(bad[i], 1.0)
	var best := m
	var least := INF
	for ring in far + 1: # from the middle outwards, so that most of them can be left alone
		for j in range(-ring, ring + 1):
			for i in range(-ring, ring + 1, 1 if absi(j) == ring else maxi(1, ring * 2)):
				var n := Vector2(i, j).length() * 1.5
				if n >= least: continue
				var c := (reach + j * 2) * side + reach + i * 2
				for q in shape_:
					n += bad[c + q.y * side + q.x]
					if n >= least: break
				if n < least:
					least = n
					best = m + Vector2i(i, j) * 2
	return best
static func _at_gate(g: Vector2i, x: int, y: int) -> bool: return absi(x - g.x) <= 2 and y >= g.y - 6
static func _in(of: Array, q: Vector2) -> bool:
	if of.is_empty(): # a heart. Taller than it is wide: one looks at it from the side
		var x := q.x * 1.17 * 1.35
		var y := 0.22 - q.y * 1.12
		var a := x * x + y * y - 1.0
		return a * a * a - x * x * y * y * y <= 0.0
	var on := false
	for c: Array in of:
		if q.distance_squared_to(Vector2(c[0], c[1])) > float(c[2]) * float(c[2]): continue
		if c.size() > 3: return false
		on = true
	return on

func pack() -> Dictionary:
	var o := { id = id, kind = kind, title = title, style = style, top = top, job = job, from = from_t, done = done_t, spent = spent, bill = bill }
	for q: Array in [["bed", bed], ["plan", plan]]:
		var at := sorted(q[1])
		var lv := PackedByteArray()
		for i in at: lv.append(q[1][i])
		o[q[0]] = [at, lv]
	return o
static func unpack(o: Dictionary) -> Dig:
	var d := Dig.new()
	d.id = int(o.id)
	d.kind = str(o.kind)
	d.title = str(o.title)
	d.style = str(o.style)
	d.top = int(o.top)
	d.job = str(o.job)
	d.from_t = float(o.from)
	d.done_t = float(o.done)
	d.spent = float(o.spent)
	d.bill = float(o.bill)
	for k: String in ["bed", "plan"]:
		var at: PackedInt32Array = o[k][0]
		var lv: PackedByteArray = o[k][1]
		for n in at.size(): d.get(k)[at[n]] = lv[n]
	return d
