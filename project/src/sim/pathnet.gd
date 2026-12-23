class_name PathNet
extends RefCounted
## Every piece of path and how they join. A cell is x, y and a level; a sloping cell goes up one level towards its ramp direction.
## Queue lines only join end to end. A field answers "which way next?" for one goal from everywhere at once.

const BENCH := 1; const BIN := 2; const LAMP := 4; const PLANTER := 8; const SPEAKER := 16; const SMASHED := 32
const STYLES := ["brick", "slab", "plank", "mint", "slate", "candy"]
var at := {}                              # Vector3i(x, y, level) -> number
var cell: Array[Vector3i] = []
var link := PackedInt32Array()            # four per cell, -1 = nothing there
var style := PackedByteArray()
var queue := PackedByteArray()            # 1 = queue line
var ramp := PackedByteArray()             # 0..3, or 255 when level
var extra := PackedByteArray()
var side := PackedByteArray()             # which edge the furniture stands on
var litter := PackedByteArray()
var puddle := PackedByteArray()           # somebody was sick here
var full := PackedByteArray()             # how full the bin is
var nice := PackedByteArray()             # how pretty the surroundings are
var free := PackedInt32Array()
var version := 0
var fields := {}
var columns := {}                         # Vector2i -> levels that have a path

func size() -> int: return cell.size()
func has(p: Vector3i) -> bool: return at.has(p)
func spot(i: int) -> Vector3: var c := cell[i]; return Vector3(c.x + 0.5, (c.z + (0.5 if ramp[i] < 4 else 0.0)) * Land.STEP, c.y + 0.5)
## The path at a tile nearest to a level, or -1.
func find(x: int, y: int, level: int, slack := 0) -> int:
	for d in slack + 1:
		if at.has(Vector3i(x, y, level + d)): return at[Vector3i(x, y, level + d)]
		if at.has(Vector3i(x, y, level - d)): return at[Vector3i(x, y, level - d)]
	return -1

func put(p: Vector3i, s: int, q: bool, r := 255, prev := -1) -> int:
	var i: int
	if at.has(p): i = at[p]; _cut(i)
	elif free.is_empty():
		i = cell.size(); cell.append(p); for k in 4: link.append(-1)
		for a in [style, queue, ramp, extra, side, litter, puddle, full, nice]: a.append(0)
	else: i = free[free.size() - 1]; free.resize(free.size() - 1); cell[i] = p; extra[i] = 0; litter[i] = 0; puddle[i] = 0; full[i] = 0; nice[i] = 0
	at[p] = i; style[i] = s; queue[i] = 1 if q else 0; ramp[i] = r; side[i] = 0
	var col := Vector2i(p.x, p.y)
	if not columns.has(col): columns[col] = [p.z]
	elif not columns[col].has(p.z): columns[col].append(p.z)
	join(i, prev); touch(); return i

func drop(p: Vector3i) -> void:
	if not at.has(p): return
	var i: int = at[p]; _cut(i); at.erase(p); free.append(i); cell[i] = Vector3i(-1, -1, -1); extra[i] = 0; queue[i] = 0; litter[i] = 0; puddle[i] = 0
	var col := Vector2i(p.x, p.y); columns[col].erase(p.z)
	if columns[col].is_empty(): columns.erase(col)
	touch()

func touch() -> void: version += 1   # old fields stay usable until somebody works them out again
func fresh(goal: int) -> bool: return fields.has(goal) and fields[goal].v == version
func _cut(i: int) -> void:
	for d in 4:
		var o := link[i * 4 + d]
		if o >= 0: link[o * 4 + (d + 2) % 4] = -1; link[i * 4 + d] = -1

func edge(i: int, d: int) -> int: # height of the side facing d, or -99 when a slope blocks it
	var r := ramp[i]
	if r > 3 or r == (d + 2) % 4: return cell[i].z
	return cell[i].z + 1 if r == d else -99

func beside(i: int, d: int) -> int:
	var e := edge(i, d)
	if e == -99: return -1
	var c := cell[i]; var x: int = c.x + Land.DX[d]; var y: int = c.y + Land.DY[d]
	for l in [e, e - 1]:
		var o: int = at.get(Vector3i(x, y, l), -1)
		if o >= 0 and edge(o, (d + 2) % 4) == e: return o
	return -1

func links(i: int) -> int: return int(link[i * 4] >= 0) + int(link[i * 4 + 1] >= 0) + int(link[i * 4 + 2] >= 0) + int(link[i * 4 + 3] >= 0)

## Joins a new cell to its neighbours. A queue line joins the piece before it first, then one more.
func join(i: int, prev := -1) -> void:
	var order := [0, 1, 2, 3]
	if queue[i] == 1:
		if prev >= 0: order.sort_custom(func(a: int, b: int) -> bool: return (beside(i, a) == prev) and not (beside(i, b) == prev))
		else: order.sort_custom(func(a: int, b: int) -> bool: var x := beside(i, a); var y := beside(i, b); return (x >= 0 and queue[x] == 1) and not (y >= 0 and queue[y] == 1))
	for d in order:
		var o := beside(i, d)
		if o < 0 or link[i * 4 + d] >= 0: continue
		if queue[i] == 1 and links(i) >= 2: break
		if queue[o] == 1 and (links(o) >= 2 or (queue[i] == 0 and _touches_plain(o))): continue
		if queue[i] == 1 and queue[o] == 0 and _touches_plain(i): continue
		link[i * 4 + d] = o; link[o * 4 + (d + 2) % 4] = i
func _touches_plain(i: int) -> bool:
	for d in 4: var o := link[i * 4 + d]; if o >= 0 and queue[o] == 0: return true
	return false

## For a goal cell: the direction to walk from every cell (255 = cannot get there), and how far it is.
## People only walk through a queue line when it belongs to that goal; anyone already inside one can always get out.
func field(goal: int) -> Dictionary:
	if fresh(goal): return fields[goal]
	var n := cell.size(); var way := PackedByteArray(); way.resize(n); way.fill(255); var far := PackedInt32Array(); far.resize(n); far.fill(1 << 20)
	var todo := PackedInt32Array([goal]); far[goal] = 0; way[goal] = 4; var head := 0
	while head < todo.size():
		var i := todo[head]; head += 1; var f := far[i] + 1
		if queue[i] == 1 and queue[goal] == 0 : # inside somebody else's queue: only spread further along it
			for d in 4: var o := link[i * 4 + d]; if o >= 0 and queue[o] == 1 and far[o] > f: far[o] = f; way[o] = (d + 2) % 4; todo.append(o)
			continue
		for d in 4:
			var o := link[i * 4 + d]
			if o >= 0 and far[o] > f: far[o] = f; way[o] = (d + 2) % 4; todo.append(o)
	var r := { way = way, far = far, v = version }; fields[goal] = r; return r

## The queue line that starts at a ride's door, door first. Empty when plain path touches the door.
func line_from(door: int) -> PackedInt32Array:
	var out := PackedInt32Array(); var i := door; var last := -1
	while i >= 0 and queue[i] == 1 and out.size() < 200:
		out.append(i); var next := -1
		for d in 4: var o := link[i * 4 + d]; if o >= 0 and o != last and queue[o] == 1 and not out.has(o): next = o; break
		last = i; i = next
	return out

func pack() -> Array:
	var o := []
	for p in at: var i: int = at[p]; o.append_array([p.x, p.y, p.z, style[i] | (queue[i] << 6), ramp[i], extra[i] | (side[i] << 6), litter[i], int(link[i * 4] >= 0) | (int(link[i * 4 + 1] >= 0) << 1) | (int(link[i * 4 + 2] >= 0) << 2) | (int(link[i * 4 + 3] >= 0) << 3)])
	return o
func unpack(a: Array) -> void:
	at.clear(); fields.clear(); cell.clear(); columns.clear(); free.clear(); for q in [link, style, queue, ramp, extra, side, litter, puddle, full, nice]: q.clear()
	var masks := []
	for i in range(0, a.size() - 7, 8):
		var p := Vector3i(int(a[i]), int(a[i + 1]), int(a[i + 2])); var n := cell.size(); cell.append(p); at[p] = n; masks.append(int(a[i + 7])); for k in 4: link.append(-1)
		style.append(int(a[i + 3]) & 63); queue.append((int(a[i + 3]) >> 6) & 1); ramp.append(int(a[i + 4])); extra.append(int(a[i + 5]) & 63); side.append(int(a[i + 5]) >> 6); litter.append(int(a[i + 6])); puddle.append(0); full.append(0); nice.append(0)
		var col := Vector2i(p.x, p.y)
		if columns.has(col): columns[col].append(p.z)
		else: columns[col] = [p.z]
	for i in cell.size():
		for d in 4: if (int(masks[i]) >> d) & 1: link[i * 4 + d] = beside(i, d)
	touch()
