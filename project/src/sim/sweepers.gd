class_name Sweepers
extends RefCounted
## Shares the paths out among the sweepers. Everybody gets one piece that hangs together, and all pieces hold about the same amount of work: a spot where rubbish often falls counts
## for more, so there are more brooms near the food. A sweeper goes for what lies near and for what lies long, never for what somebody else is on the way to, helps next door when
## its own piece is clean, and waits in the middle of its piece, where the next rubbish is the shortest way off.
## Working out the pieces goes on over several steps, a little at a time. It starts again when paths or sweepers change, and now and then because the rubbish falls elsewhere.

const SLICE := 90                 # path cells looked at in one step
const AGAIN := 40.0               # seconds until the pieces are made again
const LOOK := 260                 # path cells a sweeper looks through for the nearest rubbish

var crowd: Crowd = null
var who: Array[Guest] = []        # the sweepers. Piece number 3 belongs to number 3
var post: Array[int] = []         # the middle of each piece, or -1 as long as somebody has none
var area := PackedInt32Array()    # path cell -> number of the piece, or -1
var grime := PackedFloat32Array() # path cell -> how much has fallen there lately
var taken := {}                   # dirty cell -> the sweeper who is on the way there
var waits := 8.0                  # how long rubbish lies before somebody comes, in seconds
var busy := 0.5                   # how much of their time they have something to do
var ready := false                # all pieces are made
var made := 0                     # goes up whenever the pieces change
var _shut := {}                   # dirty cells that nobody can get to
var _again := 0.0
# making the pieces
var _left := 0                    # how often still
var _own := PackedInt32Array()
var _from := PackedInt32Array()
var _order: Array[PackedInt32Array] = []
var _head := PackedInt32Array()
var _sum := PackedFloat32Array()
var _s := 0
var _level := 0.0
var _alive := false
var _mean := 1.0

func _init(c: Crowd) -> void: crowd = c

func add(g: Guest) -> void:
	who.append(g)
	post.append(-1)
	redo()
func drop(g: Guest) -> void:
	var s := who.find(g)
	if s < 0: return
	_let(g)
	who.remove_at(s)
	post.remove_at(s)
	for c in area.size(): if area[c] >= s: area[c] = -1 if area[c] == s else area[c] - 1
	made += 1
	redo()
## Paths or sweepers have changed.
func redo() -> void:
	_left = 3
	_own.clear()
	_shut.clear()

## Something has fallen on this path cell.
func soil(c: int, t: float) -> void:
	if not crowd.dirty.has(c): crowd.dirty[c] = t
	if c >= grime.size(): grime.resize(crowd.park.net.cell.size())
	grime[c] += 1.0
## And somebody has cleaned it.
func clean(c: int, t: float) -> void:
	if crowd.dirty.has(c): waits = lerpf(waits, minf(t - float(crowd.dirty[c]), 240.0), 0.06)
	crowd.dirty.erase(c)
	_let(taken.get(c))
func _let(g: Guest) -> void: # it is no longer on the way to anything
	if g == null or g.goal < 0: return
	if taken.get(g.goal) == g: taken.erase(g.goal)
	g.goal = -1
	g.trail.clear()

# ---- one sweeper, whenever it has made a step: where to now? The next path cell, -1 to stay for a moment, -2 when there is nothing to go by yet.
func next(g: Guest, c: int, t: float) -> int:
	var net := crowd.park.net
	if g.goal >= 0 and not _dirty(g.goal): _let(g)
	if not crowd.dirty.is_empty() and (g.goal < 0 or t > g.think):
		g.think = t + 3.0
		_choose(g, c, t)
	busy = lerpf(busy, 1.0 if g.goal >= 0 else 0.0, 0.2 / (who.size() * 4.0 + 1.0))
	if g.goal >= 0:
		var n := _towards(g, c)
		if n >= 0: return n
		if n == -2: _shut[g.goal] = 1
		_let(g)
		if n == -1: return -1
	var s := who.find(g)
	if s < 0 or post[s] < 0: return -2
	var way := crowd._way(post[s])
	if way.size() <= c: return -1
	if way[c] > 4: return -2 # no way there: the paths were cut in two
	if way[c] < 4 and (piece(c) != s or crowd._far(post[s], c) > 2): return net.link[c * 4 + way[c]]
	if crowd.R.randf() < 0.55: return -1
	for i in 4: # a few steps about, so that nobody stands there like a post
		var o := net.link[c * 4 + crowd.R.randi() % 4]
		if o >= 0 and net.queue[o] == 0 and piece(o) == s: return o
	return -1
func piece(c: int) -> int: return area[c] if c < area.size() else -1 # a path may be newer than the pieces
func _dirty(c: int) -> bool:
	var net := crowd.park.net
	return crowd.dirty.has(c) and c < net.cell.size() and (net.litter[c] > 0 or net.puddle[c] > 0 or net.full[c] > 5)
## The rubbish that is worth the most for the shortest way. That in the own piece comes first, that next door only when the one next door is busy.
func _choose(g: Guest, c: int, t: float) -> void:
	var net := crowd.park.net
	var s := who.find(g)
	var here := net.cell[c]
	var best := INF
	var pick := -1
	var can := {}
	for q: int in crowd.dirty:
		if _shut.has(q) or taken.get(q, g) != g: continue
		var a := piece(q)
		var more := 0.0
		if ready and a != s and a >= 0:
			var o := who[a]
			if o.goal < 0 or o.goal == q: continue # it will see to that itself
			more = 999.0 # only when it is clean at home
		var p := net.cell[q]
		more -= minf((t - float(crowd.dirty[q])) * 0.12, 18.0) + (3.0 if q == g.goal else 0.0)
		can[q] = more
		var far := absi(p.x - here.x) + absi(p.y - here.y) + more
		if far < best:
			best = far
			pick = q
	if pick < 0: return
	# the real way counts, so look round from here
	best = INF
	var came := { c: -1 }
	var todo := PackedInt32Array([c])
	var steps := PackedInt32Array([0])
	var h := 0
	var near := -1
	while h < todo.size() and h < LOOK:
		var i := todo[h]
		if steps[h] - 21.0 > best: break # nothing further off can be better
		if can.has(i) and steps[h] + can[i] < best:
			best = steps[h] + can[i]
			near = i
		for d in 4:
			var o := net.link[i * 4 + d]
			if o < 0 or came.has(o): continue
			came[o] = i
			todo.append(o)
			steps.append(steps[h] + 1)
		h += 1
	if near >= 0: pick = near
	if pick == g.goal and not g.trail.is_empty(): return
	_let(g)
	g.goal = pick
	taken[pick] = g
	if near < 0: return # far away: a field shows the way, see _towards()
	while near != c:
		g.trail.append(near)
		near = came[near]
	g.trail.reverse()
func _towards(g: Guest, c: int) -> int: # one step nearer. -1: wait, the way is not worked out yet. -2: there is none
	var net := crowd.park.net
	if g.trail.is_empty():
		var way := crowd._way(g.goal)
		if way.size() <= c: return -1
		return net.link[c * 4 + way[c]] if way[c] < 4 else -2
	var n := g.trail[0]
	for d in 4:
		if net.link[c * 4 + d] == n:
			g.trail.remove_at(0)
			return n
	g.trail.clear() # the path has changed
	return -1

# ---- the pieces
func step(t: float) -> void:
	if who.is_empty(): return
	if _left == 0:
		if t < _again: return
		for i in grime.size(): grime[i] *= 0.75
		_left = 1
		_own.clear()
	if _own.is_empty(): _begin()
	if _own.is_empty() or not _grow(): return
	_done(t)
func _begin() -> void: # every piece starts at its middle and grows from there
	var net := crowd.park.net
	var gate := crowd.park.inside_gate()
	if gate < 0: return
	var far: PackedInt32Array = net.field(gate).far
	if grime.size() < net.cell.size(): grime.resize(net.cell.size())
	var all := 0.0
	for v in grime: all += v
	_mean = all / maxf(1.0, net.at.size()) + 0.04
	_own.resize(net.cell.size())
	_own.fill(-1)
	_from.resize(net.cell.size())
	_from.fill(-1)
	_order.clear()
	_head.resize(who.size())
	_head.fill(0)
	_sum.resize(who.size())
	_sum.fill(0.0)
	for s in who.size():
		_order.append(PackedInt32Array())
		var c := post[s]
		if c >= far.size() or (c >= 0 and (net.cell[c].x < 0 or far[c] >= 1 << 20)): post[s] = -1 # its path is gone
		elif c >= 0 and _own[c] >= 0: post[s] = -1 # two in one place
		elif c >= 0: _claim(s, c, -1)
	if post.max() < 0:
		post[0] = gate
		_claim(0, gate, -1)
	_s = 0
	_level = 4.0
	_alive = false
func _claim(s: int, c: int, from: int) -> void:
	_own[c] = s
	_from[c] = from
	_order[s].append(c)
	_sum[s] += _work(c)
func _work(c: int) -> float: return 1.0 + minf(2.0 * grime[c] / _mean, 14.0)
func _grow() -> bool: # the one with the least work takes the next cell. True when nothing is left to take
	var net := crowd.park.net
	var left := SLICE
	while left > 0:
		if _s == who.size():
			if not _alive: return true
			_s = 0
			_level += 3.0
			_alive = false
		var l := _order[_s]
		while _head[_s] < l.size() and _sum[_s] < _level:
			var c := l[_head[_s]]
			_head[_s] += 1
			left -= 1
			if c * 4 + 3 >= net.link.size(): continue
			for d in 4:
				var o := net.link[c * 4 + d]
				if o >= 0 and o < _own.size() and _own[o] < 0: _claim(_s, o, c)
		if _head[_s] < l.size(): _alive = true
		_s += 1
	return false
func _done(t: float) -> void:
	# whoever has no piece yet starts one where the most work is, as far as possible from the one who does it now
	var new := post.find(-1)
	if new >= 0:
		var most := -1
		for s in who.size(): if _order[s].size() > 1 and (most < 0 or _sum[s] > _sum[most]): most = s
		if most >= 0:
			post[new] = _order[most][-1]
			_own.clear()
			return
		for s in who.size(): if post[s] < 0: post[s] = post[0] if post[0] >= 0 else post.max() # more sweepers than paths: the others wait there and help
	for s in who.size(): post[s] = _middle(s)
	area = _own.duplicate()
	ready = true
	made += 1
	_own.clear()
	_left -= 1
	_again = t + AGAIN
## The place in a piece from where the work is nearest: whichever way one goes from there, less than half of it lies ahead.
func _middle(s: int) -> int:
	var net := crowd.park.net
	var l := _order[s]
	if l.is_empty(): return post[s]
	var below := {}
	for i in range(l.size() - 1, -1, -1):
		var c := l[i]
		below[c] = float(below.get(c, 0.0)) + _work(c)
		if _from[c] >= 0: below[_from[c]] = float(below.get(_from[c], 0.0)) + below[c]
	var at := l[0]
	var half: float = below[at] * 0.5
	var on := true
	while on:
		on = false
		for d in 4:
			var o := net.link[at * 4 + d]
			if o >= 0 and o < _from.size() and _from[o] == at and _own[o] == s and below[o] > half and net.queue[o] == 0:
				at = o
				on = true
				break
	return at

# ---- for the player
const HUES := ["#e2574f", "#4c8ed8", "#f2bc52", "#6cac4c", "#a06cc8", "#3cb8b4", "#f08a3c", "#e07ab0"]
## The paths in the colours of their pieces, for WorldView.mark(). No two pieces that touch have the same colour.
func tiles(only := -1) -> Array:
	var net := crowd.park.net
	var next_to := []
	for s in who.size(): next_to.append({})
	for c in net.cell.size():
		var a := piece(c)
		if a < 0 or net.cell[c].x < 0: continue
		for d in 4:
			var o := net.link[c * 4 + d]
			var b := piece(o) if o >= 0 else -1
			if b >= 0 and b != a: next_to[a][b] = 1
	var hue := []
	for s in who.size():
		var used := {}
		for o: int in next_to[s]: if o < s: used[hue[o]] = 1
		var h := s % HUES.size()
		for i in HUES.size(): if used.has(h): h = (h + 1) % HUES.size()
		hue.append(h)
	var out := []
	for c in net.cell.size():
		var a := piece(c)
		if a >= 0 and net.cell[c].x >= 0 and (only < 0 or a == only): out.append([net.cell[c].x, net.cell[c].y, net.cell[c].z, Color(HUES[hue[a]])])
	return out
func metres(g: Guest) -> int: return area.count(who.find(g)) * 4
func advice() -> String:
	if who.is_empty(): return ""
	var t := "Rubbish lies for about %d s. " % maxi(1, roundi(waits))
	if waits > 40.0: return t + "Hire more of them."
	if waits > 18.0: return t + "One more would help."
	return t + ("You have plenty of them." if busy < 0.3 else "That is quick.")
func doing(g: Guest) -> String:
	if g.mode == Guest.WORK: return "Sweeping"
	if g.goal >= 0: return "Off to clean up" if piece(g.goal) == who.find(g) else "Helping next door"
	return "All clean here"
