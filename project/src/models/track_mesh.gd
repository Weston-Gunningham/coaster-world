class_name TrackMesh
extends RefCounted
## What trains run on: rails, timber, troughs, rivers and roads, with everything that holds them up. Built one piece at a time,
## so the designer only redoes the end of the line and a building crew can lay it piece by piece.
## In a frame of the line x points ahead, y away from the rails, z to the right.

const DS := Track.DS
const DARK := "#3d3f55"; const STEEL := "#b9bdcc"; const WOOD := "#a87a50"; const CREAM := "#fff6e2"; const GOLD := "#f2bc52"

var def := {}
var cols: Array[Color] = []
var list := PackedStringArray()
var ln := {}
var starts := PackedInt32Array()     # first point of every piece, and one more
var ground: Callable                 # (x, z) -> height of the land
var taken: Callable                  # (tile x, tile z, lowest, highest) -> bool, in HU: something stands there
var feet := {}                       # where a leg wanted to stand: x, y of the tile, from, to -> is there room?
var look := ""
var wide := 0.24
var under := false

func setup(d: Dictionary, c: Array[Color], l: PackedStringArray, line: Dictionary, g: Callable, t: Callable) -> TrackMesh:
	def = d; cols = c; list = l; ln = line; ground = g; taken = t; look = d.look; under = d.has("under"); wide = 0.43 if d.car == "barge" else 0.25
	starts.clear(); var who: PackedInt32Array = ln.who; var n := -1
	for i in who.size():
		while n < who[i]: starts.append(maxi(0, i - 1)); n += 1
	starts.append(maxi(0, who.size() - 1)); return self

func frame_at(i: int) -> Transform3D:
	var t: Vector3 = ln.tan[i]; var u: Vector3 = ln.up[i]; return Transform3D(Basis(t, u, t.cross(u)), ln.pos[i])

# the points worth drawing between a and b: close together in bends, far apart on the straight
func _steps(a: int, b: int, most := 8) -> PackedInt32Array:
	var o := PackedInt32Array([a]); var i := a; var tan: PackedVector3Array = ln.tan; var up: PackedVector3Array = ln.up
	var bend := 0.9985 if Kit.fine else 0.992; var lean := 0.997 if Kit.fine else 0.985
	while i < b:
		var j := mini(i + 1, b)
		while j < b and j - i < most and tan[i].dot(tan[j + 1]) > bend and up[i].dot(up[j + 1]) > lean: j += 1
		o.append(j); i = j
	return o

## Pulls a shape along the line. shape: points in z and y; each face looks to the left of the way the points go when you look ahead.
func _pull(k: Kit, st: PackedInt32Array, shape: PackedVector2Array, closed := false) -> void:
	if Kit.fine:
		_draw_out(k, st, shape, closed)
		return
	var pos: PackedVector3Array = ln.pos; var tan: PackedVector3Array = ln.tan; var up: PackedVector3Array = ln.up; var dist: PackedFloat32Array = ln.dist
	var m := shape.size(); var rows: Array[PackedVector3Array] = []
	for i in st:
		var r := tan[i].cross(up[i]); var row := PackedVector3Array()
		for q in shape: row.append(pos[i] + r * q.x + up[i] * q.y)
		rows.append(row)
	var col := Color(k.col.r, k.col.g, k.col.b, 1.0 - k.glow); var w := Vector2(k.pat, k.sway)
	for f in (m if closed else m - 1):
		var g := (f + 1) % m; var tall := shape[f].distance_to(shape[g])
		for s in st.size() - 1:
			var a := rows[s][f]; var b := rows[s + 1][f]; var d := rows[s + 1][g]; var e := rows[s][g]; var nn := (d - a).cross(e - b).normalized(); var u0 := dist[st[s]]; var u1 := dist[st[s + 1]]
			k.v.append(a); k.v.append(d); k.v.append(b); k.v.append(e)
			for q in 4: k.n.append(nn); k.c.append(col); k.w.append(w)
			k.u.append(Vector2(u0, tall)); k.u.append(Vector2(u1, 0)); k.u.append(Vector2(u1, tall)); k.u.append(Vector2(u0, 0))
## The same for the picture from a seat: light runs smoothly along the line, and round a pipe when it is soft.
func _draw_out(k: Kit, st: PackedInt32Array, shape: PackedVector2Array, closed: bool, soft := false) -> void:
	var pos: PackedVector3Array = ln.pos; var tan: PackedVector3Array = ln.tan; var up: PackedVector3Array = ln.up; var dist: PackedFloat32Array = ln.dist
	var m := shape.size()
	var faces := m if closed else m - 1
	var side := PackedVector3Array() # which way each face looks
	var away := PackedFloat32Array([0.0])
	for i in faces:
		var e := shape[(i + 1) % m] - shape[i]
		side.append(Vector3(0, -e.x, e.y).normalized())
		away.append(away[i] + e.length())
	var at := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array() # one ring of corners
	for i in (faces + 1 if soft else faces * 2):
		var q := i if soft else i / 2 + i % 2
		at.append(Vector3(0, shape[q % m].y, shape[q % m].x))
		uv.append(Vector2(0, away[q]))
		nn.append(side[i / 2] if not soft else (side[(i + faces - 1) % faces] + side[i % faces]).normalized() if closed else (side[maxi(i - 1, 0)] + side[mini(i, faces - 1)]).normalized())
	var n := at.size(); var from := k.sv.size()
	for i in st:
		var x := Basis(tan[i], up[i], tan[i].cross(up[i]))
		k.sv.append_array(Transform3D(x, pos[i]) * at); k.sn.append_array(Transform3D(x, Vector3.ZERO) * nn); k.su.append_array(Transform2D(0.0, Vector2(dist[i], 0)) * uv)
	var c := PackedColorArray(); c.resize(n * st.size()); c.fill(Color(k.col.r, k.col.g, k.col.b, 1.0 - k.glow)); k.sc.append_array(c)
	var w := PackedVector2Array(); w.resize(n * st.size()); w.fill(Vector2(k.pat, k.sway)); k.sw.append_array(w)
	var o := PackedInt32Array(); o.resize((st.size() - 1) * faces * 6); var g := 0
	for s in st.size() - 1:
		for i in faces:
			var p := from + s * n + (i if soft else i * 2)
			o[g] = p; o[g + 1] = p + n + 1; o[g + 2] = p + n; o[g + 3] = p; o[g + 4] = p + 1; o[g + 5] = p + n + 1; g += 6
	k.si.append_array(o)
## A rail or a pipe.
func _rod(k: Kit, st: PackedInt32Array, z: float, y: float, r: float, thick := false) -> void:
	if not Kit.fine:
		_pull(k, st, _pipe(z, y, r) if thick else _bar(z, y, r), true)
		return
	var o := PackedVector2Array(); var n := 14 if thick else 9
	for i in n: o.append(Vector2(z, y) + Vector2.from_angle(TAU * i / n) * r)
	_draw_out(k, st, o, true, true)
static func _bar(z: float, y: float, r: float, t := -1.0) -> PackedVector2Array: # a square bar round z, y
	if t < 0.0: t = r
	return PackedVector2Array([Vector2(z + r, y + t), Vector2(z - r, y + t), Vector2(z - r, y - t), Vector2(z + r, y - t)])
static func _pipe(z: float, y: float, r: float) -> PackedVector2Array:
	var o := PackedVector2Array(); for i in 6: var a := TAU * i / 6.0 + PI / 6.0; o.append(Vector2(z + cos(a) * r, y + sin(a) * r))
	return o
func _flat(k: Kit, st: PackedInt32Array, z0: float, z1: float, y: float) -> void: _pull(k, st, PackedVector2Array([Vector2(z1, y), Vector2(z0, y)]))

func _deep(i: int) -> float: var p: Vector3 = ln.pos[i]; return ground.call(p.x, p.z) - p.y   # how far under the ground

## Draws piece i. k takes solid things, w takes running water.
func piece(k: Kit, w: Kit, i: int) -> void:
	if i + 1 >= starts.size(): return
	var a := starts[i]; var b := starts[i + 1]; var st := _steps(a, b); var word: String = Track.piece(list[i]).word; var chain := Track.chained(list[i])
	match look:
		"tube": _tube(k, st, a, b)
		"steel": _steel(k, st, a, b)
		"spine": _spine(k, st, a, b)
		"box": _box(k, st, a, b, word == "bst")
		"wood": _wood(k, st, a, b)
		"mine": _mine(k, st, a, b)
		"flume": _flume(k, w, st, a, b, word)
		"slide": _slide(k, w, st, a, b, i)
		"river": _river(k, w, st, a, b, word)
		"rail": _rail(k, st, a, b)
		"road": _road(k, st, a, b)
	if chain and look != "slide":
		k.paint("#2e2f44", 14); _flat(k, st, -0.03, 0.03, 0.015 if not under else 0.03)
		if look in ["flume", "river"]: k.paint("#5a5d74", 14); _flat(k, st, -wide * 0.7, wide * 0.7, -0.01)
		if look in ["steel", "box", "tube", "wood", "mine"] and not under: _stairs(k, st, a, b)
	elif chain: k.paint("#5a5d74", 14); _flat(k, st, -0.10, 0.10, -0.03)
	match word:
		"brk", "blk":
			k.paint("#f2bc52" if word == "brk" else "#e2574f", 26); var j := a + 1
			while j < b: k.push(frame_at(j)); k.box(Vector3(0, 0.0, 0), Vector3(0.10, 0.07, 0.05)); k.pop(); j += 2
			if word == "blk": k.push(frame_at((a + b) / 2)); k.paint(DARK).box(Vector3(0, -0.02, 0.36), Vector3(0.05, 0.5, 0.05)); k.paint("#6cd46c", 0, 1.0).ball(Vector3(0, 0.44, 0.33), 0.045, 2, 5); k.paint("#e2574f", 0, 1.0).ball(Vector3(0, 0.34, 0.33), 0.045, 2, 5); k.pop()
		"bst":
			for q in 3: k.push(frame_at(a + 1 + q * maxi(1, (b - a) / 3))); k.paint("#a5eedb", 0, 1.0); k.tri(Vector3(0.12, 0.03, 0), Vector3(-0.04, 0.03, -0.11), Vector3(-0.04, 0.03, 0.11)); k.pop()
		"pho":
			k.push(frame_at((a + b) / 2)); k.paint(DARK).beam(Vector3(0, -0.1, 0.45), Vector3(0, 0.75, 0.45), 0.025, 4); k.paint("#f2bc52").box(Vector3(0, 0.72, 0.42), Vector3(0.13, 0.12, 0.17)); k.paint("#eafcff", 0, 1.0).box(Vector3(0, 0.86, 0.36), Vector3(0.10, 0.05, 0.05)); k.pop()
		"fall":
			k.push(frame_at((a + b) / 2)); k.paint("#8f8a9c", 10).box(Vector3(0, -0.15, wide + 0.16), Vector3(0.44, 1.15, 0.22)).box(Vector3(0, -0.15, -wide - 0.16), Vector3(0.44, 1.15, 0.22)).box(Vector3(0, 0.95, 0), Vector3(0.52, 0.22, wide * 2 + 0.6)); k.paint("#6cac4c", 7).box(Vector3(0, 1.17, 0), Vector3(0.40, 0.06, wide * 2 + 0.44)); k.pop()
			if w: w.push(frame_at((a + b) / 2)); w.paint(Color(1.0, 1.0, 0)); _sheet(w, 0.27, 0.95, -0.05, wide); w.pop()
		"churn":
			for q in 5: k.push(frame_at(a + q * maxi(1, (b - a) / 5))); k.paint("#8f8a9c", 10).ball(Vector3(0, 0.0, (wide + 0.12) * (1 if q % 2 else -1)), 0.15, 2, 6, 0.8); k.pop()
	if word == "stn": _station(k, a, b)
	_hold_up(k, i, a, b)
	if Kit.fine: _tunnel(k, a, b)
	else: _portals(k, a, b)

func _sheet(w: Kit, x: float, y1: float, y0: float, h: float) -> void: # falling water, seen from both ends
	for s: float in [1.0, -1.0]:
		var n := w.v.size(); w.quad(Vector3(x * s, y0, h * s), Vector3(x * s, y0, -h * s), Vector3(x * s, y1, -h * s), Vector3(x * s, y1, h * s))
		for j in range(n, w.v.size()): var p := w.xf.affine_inverse() * w.v[j]; w.u[j] = Vector2(-p.y * 2.0, (p.z / h) * 0.5 + 0.5)

func _tube(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0]); _rod(k, st, 0.16, 0, 0.030); _rod(k, st, -0.16, 0, 0.030); k.paint(cols[0].darkened(0.28)); _rod(k, st, 0, -0.10, 0.042); k.paint(cols[1])
	for j in range(a + 1, b, 4): k.push(frame_at(j)); k.beam(Vector3(0, -0.08, 0), Vector3(0, -0.01, 0.16), 0.022, 4).beam(Vector3(0, -0.08, 0), Vector3(0, -0.01, -0.16), 0.022, 4); k.pop()
func _steel(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0]); _rod(k, st, 0.17, 0, 0.032); _rod(k, st, -0.17, 0, 0.032); k.paint(cols[0].darkened(0.12)); _rod(k, st, 0, -0.19, 0.075, true); k.paint(cols[0].lightened(0.28))
	for j in range(a + 1, b, 4): k.push(frame_at(j)); k.beam(Vector3(0, -0.17, 0), Vector3(0, -0.01, 0.17), 0.024, 4).beam(Vector3(0, -0.17, 0), Vector3(0, -0.01, -0.17), 0.024, 4); k.pop()
func _spine(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0]); _rod(k, st, 0.15, 0, 0.028); _rod(k, st, -0.15, 0, 0.028); k.paint(cols[0].darkened(0.10)); _rod(k, st, 0, 0.20, 0.082, true); k.paint(cols[0].lightened(0.28))
	for j in range(a + 1, b, 4): k.push(frame_at(j)); k.beam(Vector3(0, 0.17, 0), Vector3(0, 0.02, 0.15), 0.024, 4).beam(Vector3(0, 0.17, 0), Vector3(0, 0.02, -0.15), 0.024, 4); k.pop()
func _box(k: Kit, st: PackedInt32Array, a: int, b: int, hot: bool) -> void:
	k.paint(cols[0]); _rod(k, st, 0.17, 0, 0.034); _rod(k, st, -0.17, 0, 0.034); _rod(k, st, 0, -0.30, 0.040); k.paint(cols[2] if hot else cols[0].lightened(0.22), 0, 0.6 if hot else 0.0); var side := 1.0
	for j in range(a, b, 4):
		var e := mini(j + 4, b); var A := frame_at(j); var B := frame_at(e); k.beam(A * Vector3(0, -0.29, 0), B * Vector3(0, -0.01, 0.17), 0.018, 3).beam(A * Vector3(0, -0.29, 0), B * Vector3(0, -0.01, -0.17), 0.018, 3).beam(A * Vector3(0, -0.01, 0.17), A * Vector3(0, -0.29, 0), 0.018, 3).beam(A * Vector3(0, -0.01, -0.17), A * Vector3(0, -0.29, 0), 0.018, 3); k.beam(A * Vector3(0, -0.01, -0.17 * side), B * Vector3(0, -0.01, 0.17 * side), 0.016, 3); side = -side
func _wood(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0].darkened(0.10), 9); _pull(k, st, _bar(0.17, -0.07, 0.035, 0.06), true); _pull(k, st, _bar(-0.17, -0.07, 0.035, 0.06), true); k.paint("#8f94ac"); _flat(k, st, 0.13, 0.21, 0.0); _flat(k, st, -0.21, -0.13, 0.0)
	k.paint(cols[0].lightened(0.10), 3); _flat(k, st, 0.27, 0.47, -0.10); _flat(k, st, -0.47, -0.27, -0.10); k.paint(cols[1]); _pull(k, st, _bar(0.47, 0.17, 0.018), true); _pull(k, st, _bar(-0.47, 0.17, 0.018), true)
	for j in range(a, b, 2):
		k.push(frame_at(j)); k.paint(cols[0] if (j / 2) % 3 else cols[0].darkened(0.08), 9).box(Vector3(0, -0.16, 0), Vector3(0.09, 0.045, 0.98))
		if (j - a) % 4 == 0: k.paint(cols[1]).beam(Vector3(0, -0.12, 0.47), Vector3(0, 0.17, 0.47), 0.016, 3).beam(Vector3(0, -0.12, -0.47), Vector3(0, 0.17, -0.47), 0.016, 3)
		k.pop()
func _mine(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0]); _rod(k, st, 0.16, 0, 0.026); _rod(k, st, -0.16, 0, 0.026); k.paint(cols[0].darkened(0.25)); _pull(k, st, _bar(0.16, -0.12, 0.030, 0.04), true); _pull(k, st, _bar(-0.16, -0.12, 0.030, 0.04), true)
	for j in range(a, b, 2): var x := frame_at(j); x.basis = x.basis * Basis(Vector3.UP, sin(j * 12.9) * 0.09); k.push(x); k.paint(WOOD if j % 6 else "#8f6540", 9).box(Vector3(0, -0.075, sin(j * 7.1) * 0.02), Vector3(0.085, 0.05, 0.54)); k.pop()
func _trough(k: Kit, st: PackedInt32Array, h: float, floor_y: float, rim: float, inside: Variant, outside: Variant, pin: int, pout: int, th := 0.05) -> void:
	k.paint(inside, pin); _pull(k, st, PackedVector2Array([Vector2(h, rim), Vector2(h, floor_y), Vector2(-h, floor_y), Vector2(-h, rim)])); k.paint(outside, pout); _pull(k, st, PackedVector2Array([Vector2(-h, rim), Vector2(-h - th, rim), Vector2(-h - th, floor_y - th), Vector2(h + th, floor_y - th), Vector2(h + th, rim), Vector2(h, rim)]))
func _water(w: Kit, st: PackedInt32Array, h: float, y: float, rough: float) -> void:
	if w == null: return
	var pos: PackedVector3Array = ln.pos; var tan: PackedVector3Array = ln.tan; var up: PackedVector3Array = ln.up; var dist: PackedFloat32Array = ln.dist
	for s in st.size() - 1:
		var i := st[s]; var j := st[s + 1]; var r0 := tan[i].cross(up[i]); var r1 := tan[j].cross(up[j]); var fall := clampf(-tan[i].y * 1.3, 0.0, 1.0); var fast := clampf(-tan[j].y * 1.3, 0.0, 1.0); var c0 := Color(clampf(rough + fall, 0, 1), clampf(0.25 + fall, 0, 1), 0); var c1 := Color(clampf(rough + fast, 0, 1), clampf(0.25 + fast, 0, 1), 0); w.col = c0; var a := pos[i] + r0 * h + up[i] * y; var b := pos[j] + r1 * h + up[j] * y; var d := pos[j] - r1 * h + up[j] * y; var e := pos[i] - r0 * h + up[i] * y; var nn := (d - a).cross(e - b).normalized()
		w._v(a, nn, Vector2(dist[i], 1)); w.col = c1; w._v(d, nn, Vector2(dist[j], 0)); w._v(b, nn, Vector2(dist[j], 1)); w.col = c0; w._v(e, nn, Vector2(dist[i], 0))
func _flume(k: Kit, w: Kit, st: PackedInt32Array, a: int, b: int, word: String) -> void:
	_trough(k, st, wide, -0.12, 0.13, cols[0].darkened(0.15), cols[0], 2, 2); _water(w, st, wide - 0.004, -0.02, 0.9 if word == "churn" else 0.1); k.paint(cols[0].darkened(0.3), 9)
	for j in range(a, b, 8): k.push(frame_at(j)); k.box(Vector3(0, -0.20, wide + 0.055), Vector3(0.07, 0.36, 0.05)).box(Vector3(0, -0.20, -wide - 0.055), Vector3(0.07, 0.36, 0.05)); k.pop()
func _slide(k: Kit, w: Kit, st: PackedInt32Array, a: int, b: int, i: int) -> void:
	var c := cols[0] if (i / 2) % 2 == 0 else cols[1]; var inner := PackedVector2Array(); var outer := PackedVector2Array(); var r := 0.31; var y := 0.25
	var m := 15 if Kit.fine else 7
	for q in m: var t := -1.45 + 2.9 * q / (m - 1.0); inner.append(Vector2(-sin(t) * r, y - cos(t) * r)); outer.append(Vector2(sin(t) * (r + 0.035), y - cos(t) * (r + 0.035)))
	k.paint(c.lightened(0.12)); if Kit.fine: _draw_out(k, st, inner, false, true)
	else: _pull(k, st, inner)
	k.paint(c.darkened(0.12)); if Kit.fine: _draw_out(k, st, outer, false, true)
	else: _pull(k, st, outer)
	k.paint(CREAM); _rod(k, st, inner[0].x + 0.015, inner[0].y + 0.01, 0.028); _rod(k, st, inner[-1].x - 0.015, inner[-1].y + 0.01, 0.028); _water(w, st, 0.13, -0.035, 0.35)
	k.push(frame_at(a)); k.paint(CREAM); for q in m - 1: k.beam(Vector3(0, outer[q].y - 0.01, outer[q].x * 1.03), Vector3(0, outer[q + 1].y - 0.01, outer[q + 1].x * 1.03), 0.026, 3)
	k.pop()
func _river(k: Kit, w: Kit, st: PackedInt32Array, a: int, b: int, word: String) -> void:
	_trough(k, st, 0.44, -0.18, 0.10, "#8fb7c4", "#b7a99c", 12, 10, 0.055); _water(w, st, 0.436, -0.03, 1.0 if word == "churn" else 0.42)
	for j in range(a, b, 5):
		k.push(frame_at(j)); var s := 1.0 if (j * 7) % 3 else -1.0; k.paint(["#9d95a6", "#8a8396", "#b3a9b4"][j % 3], 10).ball(Vector3(0, 0.05, s * (0.455 + (j % 2) * 0.02)), 0.085 + (j * 5 % 4) * 0.018, 2, 5, 0.85); k.pop()
func _rail(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint("#a3968c", 10); _pull(k, st, PackedVector2Array([Vector2(0.44, -0.24), Vector2(0.32, -0.08), Vector2(-0.32, -0.08), Vector2(-0.44, -0.24)])); k.paint(cols[1]); _pull(k, st, _bar(0.15, -0.012, 0.020, 0.026), true); _pull(k, st, _bar(-0.15, -0.012, 0.020, 0.026), true)
	for j in range(a, b, 2): k.push(frame_at(j)); k.paint(cols[0] if j % 4 else cols[0].darkened(0.12), 9).box(Vector3(0, -0.085, 0), Vector3(0.10, 0.045, 0.52)); k.pop()
func _road(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0].darkened(0.25) if not Kit.fine else cols[0].lightened(0.10).lerp(Color("#8d8e97"), 0.7), 10 if not Kit.fine else 30); _flat(k, st, -0.42, 0.42, -0.03); k.paint(cols[0].darkened(0.4)); _pull(k, st, PackedVector2Array([Vector2(-0.48, 0.0), Vector2(-0.48, -0.14)])); _pull(k, st, PackedVector2Array([Vector2(0.48, -0.14), Vector2(0.48, 0.0)]))
	for j in range(a, b, 2):
		var e := PackedInt32Array([j, mini(j + 2, b)]); k.paint(cols[1] if (j / 2) % 2 else cols[2]); _pull(k, e, PackedVector2Array([Vector2(0.48, -0.0), Vector2(0.41, -0.012)])); _pull(k, e, PackedVector2Array([Vector2(-0.41, -0.012), Vector2(-0.48, 0.0)]))
		if (j / 2) % 3 == 0: k.paint(CREAM); _flat(k, e, -0.018, 0.018, -0.02)
func _stairs(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	if look != "wood": k.paint("#8f94ac", 16 if Kit.fine else 14); _flat(k, st, 0.27, 0.42, -0.05); _pull(k, st, PackedVector2Array([Vector2(0.27, -0.055), Vector2(0.42, -0.055)])); k.paint(cols[1]); _rod(k, st, 0.42, 0.18, 0.013); for j in range(a, b, 4): k.push(frame_at(j)); k.beam(Vector3(0, -0.05, 0.42), Vector3(0, 0.18, 0.42), 0.012, 3); k.pop()

# ---- what holds it up
func _station(k: Kit, a: int, b: int) -> void:
	var p: Vector3 = ln.pos[(a + b) / 2]; var t: Vector3 = ln.tan[a]; var g: float = ground.call(p.x, p.z); var top := p.y - (0.17 if not under else 1.42); if look in ["flume", "slide", "river"]: top = p.y - 0.17
	var long := Vector3(1.0 if absf(t.x) > 0.5 else 0.98, 0, 1.0 if absf(t.z) > 0.5 else 0.98); k.paint("#b7b0c0", 11).box(Vector3(p.x, g - 0.05, p.z), Vector3(long.x, maxf(0.06, top - g + 0.05), long.z))
	if under: # a frame over the platform carries the rail
		var r := t.cross(Vector3.UP); k.paint(cols[1]); for s: float in [-1.0, 1.0]: k.beam(Vector3(p.x, g, p.z) + r * s * 0.46, Vector3(p.x, p.y + 0.42, p.z) + r * s * 0.46, 0.045, 5)
		k.beam(Vector3(p.x, p.y + 0.42, p.z) - r * 0.46, Vector3(p.x, p.y + 0.42, p.z) + r * 0.46, 0.05, 5); k.beam(Vector3(p.x, p.y + 0.42, p.z), Vector3(p.x, p.y + 0.25, p.z), 0.05, 5)

func _clear(p: Vector3, g: float, top: float) -> bool: return _free(Vector2i(floori(p.x), floori(p.z)), g, top - 3.0 * Track.HU)
func _free(t: Vector2i, from: float, to: float) -> bool:
	var a := floori(from / Track.HU)
	var b := floori(to / Track.HU)
	var no: bool = taken.call(t.x, t.y, a, b)
	feet[Vector4i(t.x, t.y, a, b)] = not no
	return not no
func _leg(foot: Vector3, head: Vector3) -> bool: # is there room for one that runs from here to there?
	var here := Vector2i(floori(foot.x), floori(foot.z))
	var y := foot.y
	var n := maxi(1, ceili(Vector2(head.x - foot.x, head.z - foot.z).length() / 0.05))
	for i in range(1, n + 1):
		var q := foot.lerp(head, float(i) / n)
		var t := Vector2i(floori(q.x), floori(q.z))
		if t == here and i < n: continue
		if not _free(here, y, q.y): return false
		here = t
		y = q.y
	return true
func _hold_up(k: Kit, i: int, a: int, b: int) -> void:
	var word: String = Track.piece(list[i]).word
	if word == "stn": return
	var timber := look in ["wood", "mine"]; var every := 8 if timber else (12 if look in ["flume", "slide", "tube"] else 16); var j := a + (0 if timber else mini(4, (b - a) / 2))
	if look in ["rail", "road", "river"]: _bank(k, a, b)
	while j < b:
		var up: Vector3 = ln.up[j]; var p: Vector3 = ln.pos[j]; var tan: Vector3 = ln.tan[j]
		if up.y > 0.30 or (under and up.y < -0.3):
			var g: float = ground.call(p.x, p.z); var h := p.y - g; var flat := Vector3(tan.x, 0, tan.z)
			if flat.length() > 0.2 and h > (0.22 if not under else 1.0):
				var side := flat.normalized().cross(Vector3.UP)
				if timber: _bent(k, j, p, side, g, h, mini(j + every, b))
				else: _post(k, p, up, side, g, h)
		j += every
const LEAN := 0.075 # how far the legs of a timber frame lean out, for each tile of height
## Where a leg on this side goes, from the middle of the line: its head and its foot. Leaning if there is room, else straight, else further in. Below 0: nowhere.
func _stance(p: Vector3, out: Vector3, top: float, w: float, lean: float) -> Vector2:
	for q: Vector2 in [Vector2(w, w + lean), Vector2(w, w), Vector2(w * 0.5, w * 0.5)]:
		var head := p + out * q.x
		var foot := p + out * q.y
		foot.y = ground.call(foot.x, foot.z)
		head.y = top - 3.0 * Track.HU
		if _leg(foot, head): return q
	return Vector2(-1.0, -1.0)
func _bent(k: Kit, j: int, p: Vector3, side: Vector3, g: float, h: float, e: int) -> void: # a timber frame, tied to the next one
	var top := p.y - 0.17; var c := cols[0] if look == "wood" else Color(WOOD); var up: Vector3 = ln.up[j]; var w0 := 0.40 if look == "wood" else 0.24
	var left := Vector2(-1, -1); var right := left
	if _clear(p, g, top - 0.4):
		left = _stance(p, -side, top - 0.4, w0, LEAN * h)
		right = _stance(p, side, top - 0.4, w0, LEAN * h)
	if left.x < 0.0 or right.x < 0.0: # stand on whatever is below with a cross beam only
		k.paint(c.darkened(0.15), 9).beam(p - side * w0 + Vector3(0, -0.2, 0), p + side * w0 + Vector3(0, -0.2, 0), 0.03, 4)
		return
	var tilt := up.dot(side); var A := p - side * left.x; var B := p + side * right.x; var fa := p - side * left.y; var fb := p + side * right.y
	A.y = top + tilt * left.x; B.y = top - tilt * right.x; fa.y = ground.call(fa.x, fa.z) - 0.05; fb.y = ground.call(fb.x, fb.z) - 0.05
	k.paint(c, 9).beam(fa, A, 0.032, 4).beam(fb, B, 0.032, 4)
	var n := int((top - g) / 0.95); var q: Vector3 = ln.pos[e]; var qt: Vector3 = ln.tan[e]; var qs := Vector3(qt.x, 0, qt.z); var g2: float = ground.call(q.x, q.z)
	var tie := qs.length() > 0.2 and (ln.up[e] as Vector3).y > 0.3 and q.y - g2 > 0.5; var h2 := q.y - 0.17 - g2; var last_l := fa; var last_r := fb
	qs = qs.normalized().cross(Vector3.UP)
	if tie: # how the next one stands
		var no := not _clear(q, g2, q.y - 0.57); var l2 := _stance(q, -qs, q.y - 0.57, w0, LEAN * (q.y - g2)); var r2 := _stance(q, qs, q.y - 0.57, w0, LEAN * (q.y - g2))
		if no or l2.x < 0.0 or r2.x < 0.0: tie = false
		left = l2
		right = r2
	for m in range(1, n + 2):
		var y := g + m * 0.95
		if y > top - 0.12: y = top - 0.1
		var f := clampf((y - g) / maxf(top - g, 0.1), 0, 1); var l := fa.lerp(A, f); var r := fb.lerp(B, f); k.paint(c.darkened(0.12), 9).beam(l, r, 0.022, 4)
		if absf(y - last_l.y) > 0.3:
			k.paint(c.darkened(0.2), 9 if Kit.fine else 0)
			if m % 2 == 1: k.beam(last_l, r, 0.016, 3)
			else: k.beam(last_r, l, 0.016, 3)
		if tie and y < q.y - 0.25 and y > g2 + 0.2:
			var f2 := clampf((y - g2) / maxf(h2, 0.1), 0, 1); k.paint(c.darkened(0.06), 9).beam(l, Vector3(q.x, y, q.z) - qs * lerpf(left.y, left.x, f2), 0.018, 3).beam(r, Vector3(q.x, y, q.z) + qs * lerpf(right.y, right.x, f2), 0.018, 3)
		last_l = l; last_r = r
		if y >= top - 0.11: break
func _post(k: Kit, p: Vector3, up: Vector3, side: Vector3, g: float, h: float) -> void:
	var c := cols[1]; var foot := Vector3(p.x, g - 0.05, p.z)
	match look:
		"spine":
			var s := side if _clear(p + side * 0.75, g, p.y + 1.0) else -side; var base := p + s * 0.72; base.y = ground.call(base.x, base.z) - 0.05
			if not _clear(base, g, p.y): return
			var top := p + up * 0.62 + s * 0.40; k.paint(c).beam(base, Vector3(base.x, top.y - 0.15, base.z), 0.085, 6, 0.065).beam(Vector3(base.x, top.y - 0.17, base.z), p + up * 0.55, 0.06, 5).beam(p + up * 0.55, p + up * 0.26, 0.055, 5); k.paint("#b7b0c0", 11).box(Vector3(base.x, base.y, base.z), Vector3(0.30, 0.14, 0.30)); return
		"flume":
			if not _clear(p, g, p.y - 0.4): return
			var l := _stance(p, -side, p.y - 0.57, wide * 0.8, h * 0.05); var r := _stance(p, side, p.y - 0.57, wide * 0.8, h * 0.05)
			if l.x < 0.0 or r.x < 0.0: return
			var a := p - side * l.x - Vector3(0, 0.17, 0); var b := p + side * r.x - Vector3(0, 0.17, 0); var fa := p - side * l.y; var fb := p + side * r.y; fa.y = ground.call(fa.x, fa.z) - 0.05; fb.y = ground.call(fb.x, fb.z) - 0.05; k.paint(c.lerp(Color(WOOD), 0.65), 9).beam(fa, a, 0.036, 4).beam(fb, b, 0.036, 4).beam(a, b, 0.03, 4); var n := int(h / 1.2)
			for m in n: var f0 := float(m) / n; var f1 := float(m + 1) / n; k.paint(c.lerp(Color(WOOD), 0.65).darkened(0.15)).beam(fa.lerp(a, f0), fb.lerp(b, f1), 0.018, 3).beam(fb.lerp(b, f0), fa.lerp(a, f1), 0.018, 3).beam(fa.lerp(a, f1), fb.lerp(b, f1), 0.02, 4)
			return
	if look in ["rail", "road", "river"]: return
	if not _clear(p, g, p.y - 0.4): return
	var neck := p - up * (0.24 if look == "steel" else (0.32 if look == "box" else 0.10)); var r0 := 0.040 if look == "tube" else (0.05 if look == "slide" else 0.062)
	if h > 4.0 and look in ["steel", "box"]: # two legs, tied together
		var out := minf(1.3, h * 0.10); var a := foot - side * out; var b := foot + side * out; a.y = ground.call(a.x, a.z) - 0.05; b.y = ground.call(b.x, b.z) - 0.05
		if _leg(a, neck - Vector3(0, 0.4, 0)) and _leg(b, neck - Vector3(0, 0.4, 0)):
			k.paint(c).beam(a, neck, 0.085, 6, 0.055).beam(b, neck, 0.085, 6, 0.055); var n := int(h / 2.4); for m in range(1, n): var f := float(m) / n; k.beam(a.lerp(neck, f), b.lerp(neck, f), 0.035, 4); if m > 1: k.beam(a.lerp(neck, float(m - 1) / n), b.lerp(neck, f), 0.02, 3)
			k.paint("#b7b0c0", 11).box(a, Vector3(0.32, 0.15, 0.32)).box(b, Vector3(0.32, 0.15, 0.32)); return
	k.paint(c).beam(foot, Vector3(neck.x, maxf(neck.y - 0.25, g), neck.z), r0 * 1.35, 6 if look != "tube" else 5, r0).beam(Vector3(neck.x, maxf(neck.y - 0.25, g), neck.z), neck, r0, 5); if h > 0.8: k.paint("#b7b0c0", 11).box(Vector3(foot.x, g - 0.05, foot.z), Vector3(0.24, 0.12, 0.24))
func _bank(k: Kit, a: int, b: int) -> void: # walls straight down to the ground when low, arches when high
	var st := _steps(a, b, 4); var h := 0.0; for i in st: h = maxf(h, -_deep(i))
	if h < 0.12: return
	var stone := Color("#b08a78") if look == "rail" else (Color("#b7a99c") if look == "river" else Color("#a39db0")); var half := 0.46 if look != "river" else 0.50; var pos: PackedVector3Array = ln.pos; var tan: PackedVector3Array = ln.tan
	if h < 1.6:
		k.paint(stone, 1 if look == "rail" else 11)
		for s: float in [1.0, -1.0]:
			for q in st.size() - 1:
				var i := st[q]; var j := st[q + 1]; var r0 := Vector3(tan[i].x, 0, tan[i].z).normalized().cross(Vector3.UP) * half * s; var r1 := Vector3(tan[j].x, 0, tan[j].z).normalized().cross(Vector3.UP) * half * s; var A := pos[i] + r0; var B := pos[j] + r1; var top := Vector3(0, -0.10, 0); var A0 := Vector3(A.x, minf(A.y - 0.1, ground.call(A.x, A.z) - 0.1), A.z); var B0 := Vector3(B.x, minf(B.y - 0.1, ground.call(B.x, B.z) - 0.1), B.z)
				if s > 0.0: k.quad(A0, B0, B + top, A + top)
				else: k.quad(B0, A0, A + top, B + top)
	else:
		k.paint(stone, 1 if look == "rail" else 11); _pull(k, st, PackedVector2Array([Vector2(-half, -0.05), Vector2(-half, -0.32), Vector2(half, -0.32), Vector2(half, -0.05)])); var m := (a + b) / 2; var p := pos[m]; var g: float = ground.call(p.x, p.z); var side := Vector3(tan[m].x, 0, tan[m].z).normalized()
		if _clear(p, g, p.y - 0.4): k.push(Transform3D(Basis(side, Vector3.UP, side.cross(Vector3.UP)), Vector3(p.x, g - 0.05, p.z))); k.box(Vector3.ZERO, Vector3(0.34, p.y - 0.3 - g, half * 1.7)); k.box(Vector3(0, p.y - 0.52 - g, 0), Vector3(0.52, 0.22, half * 1.9)); k.pop()

# where the line goes into a hill
func _portals(k: Kit, a: int, b: int) -> void:
	var last := _deep(a) > 0.35
	for j in range(a + 1, b + 1):
		var now := _deep(j) > 0.35
		if now != last:
			var t: Vector3 = ln.tan[j]; var f := Vector3(t.x, 0, t.z)
			if f.length() > 0.3:
				f = f.normalized() * (1.0 if now else -1.0); var p: Vector3 = ln.pos[j]; var low := 0.26 if not under else 1.25; var high := 0.80 if not under else 0.5; var w := 0.50; k.push(Transform3D(Basis(f, Vector3.UP, f.cross(Vector3.UP)), p)) # x goes into the hill
				k.paint("#14121f").quad(Vector3(0.10, -low, -w), Vector3(0.10, -low, w), Vector3(0.10, high, w), Vector3(0.10, high, -w)); k.paint(WOOD if look in ["mine", "wood"] else "#b7b0c0", 9 if look in ["mine", "wood"] else 11).box(Vector3(0.05, -low - 0.3, -w - 0.06), Vector3(0.34, low + high + 0.36, 0.16)).box(Vector3(0.05, -low - 0.3, w + 0.06), Vector3(0.34, low + high + 0.36, 0.16)).box(Vector3(0.05, high, 0), Vector3(0.38, 0.17, w * 2 + 0.40)); k.pop()
		last = now

# ---- through a hill, as one sees it from a seat: walls where the line cuts in, a mouth of stone or timber, and a tunnel with lamps.
# The land leaves room for it, see Chunk.carve(). From above, _portals() is enough.
const SIDE := 0.54                   # from the middle of the line to the wall
const LAMPS := 12                    # points from one lamp to the next
const WALL := 0.17                   # how thick its wall is
var _bores := PackedInt32Array()
func low() -> float: return 1.25 if under else (0.36 if look in ["steel", "box"] else 0.28)
func high() -> float: return 0.50 if under else 0.84
func _timber() -> bool: return look in ["mine", "wood"]
func _hoops() -> bool: return look in ["steel", "box", "tube", "spine"]
## The line at this point, but never leaning to a side: x ahead, z to the right.
func level(i: int) -> Transform3D:
	var t: Vector3 = ln.tan[i]
	var flat := Vector3(t.x, 0, t.z)
	var r := flat.normalized().cross(Vector3.UP) if flat.length() > 0.2 else t.cross(ln.up[i]).normalized()
	return Transform3D(Basis(t, r.cross(t), r), ln.pos[i])
func _over(q: Vector3) -> float: return ground.call(q.x, q.z) - q.y # so much land lies above this place
## What the land does to the line here: 0 it lies below, 1 the line cuts into it, 2 it closes over the line,
## 3 it closes over one side only, as at the edge of a cliff: there the tunnel stands out of the hill.
func bore(i: int) -> int:
	if _bores.is_empty():
		_bores.resize(ln.pos.size())
		_bores.fill(-1)
	if _bores[i] < 0: _bores[i] = _bore(i)
	return _bores[i]
func _bore(i: int) -> int:
	var x := level(i)
	var most := -INF
	for z: float in [0.0, SIDE, -SIDE]: most = maxf(most, _over(x * Vector3(0, 0, z)))
	if most < -1.5: return 0
	var lid := INF
	for q: Vector2 in [Vector2(0, high()), Vector2(SIDE, high() * 0.6), Vector2(-SIDE, high() * 0.6)]: lid = minf(lid, _over(x * Vector3(0, q.y, q.x)))
	if lid > 0.02: return 2
	if most > high() * maxf(x.basis.y.y, 0.0) + 0.15: return 3
	for q: Vector2 in [Vector2(0, -low()), Vector2(SIDE, -low()), Vector2(-SIDE, -low()), Vector2(0, high()), Vector2(SIDE, high() * 0.6), Vector2(-SIDE, high() * 0.6)]: if _over(x * Vector3(0, q.y, q.x)) > 0.02: return 1
	return 0
## How high the land stands so far to the right of the line, measured from the rail.
func _brink(i: int, z: float) -> float:
	var x := level(i)
	var y := -low()
	for n in 3: y += _over(x * Vector3(0, y, z)) / maxf(x.basis.y.y, 0.4)
	return clampf(y, -low(), high() + 0.3)
# Between two points: 0 nothing, 1 a cutting open to the sky, 2 a tunnel. At a cliff it begins one point earlier, so that its mouth stands in front of the rock.
func _kind(a: int, b: int) -> int: return 0 if a + b == 0 else 2 if maxi(a, b) == 3 or (maxi(a, b) == 2 and mini(a, b) != 1) else 1
# Would one see the outside of the tunnel here?
func _bare(i: int) -> bool:
	if bore(i) != 2: return true
	var x := level(i)
	for z: float in [SIDE + WALL, -SIDE - WALL]: if _over(x * Vector3(0, 0, z)) < high() * 0.5: return true
	return false
## Where the land has to make room: boxes along the line as [where, half its size], and the tiles that become a roof.
func room(boxes: Array, roof: Dictionary) -> void:
	for p in starts.size() - 1:
		var i := starts[p]
		while i < starts[p + 1]:
			var j := mini(i + 2, starts[p + 1])
			_room(i, j, boxes, roof)
			i = j
func _room(i: int, j: int, boxes: Array, roof: Dictionary) -> void:
	var a := bore(i)
	var b := bore(j)
	if a >= 2 or b >= 2:
		var y := level(i if a >= 2 else j)
		for z: float in [-SIDE, 0.0, SIDE]:
			var q := y * Vector3(0, 0, z)
			roof[Vector2i(floori(q.x), floori(q.z))] = 1
	if a + b == 0 or (a == 2 and b == 2): return
	var x := level(i)
	var to: Vector3 = ln.pos[j]
	var open := _kind(a, b) == 1
	var up := high() + 0.09 # the edge of a cut is ragged, as wide as a hand. The wall and its rim hide that
	var back := 0.16 if open else 0.10 # boxes that follow a bend leave gaps on its outside
	var on := back
	if open: for z: float in [-SIDE, 0.0, SIDE]: up = maxf(up, maxf(_brink(i, z), _brink(j, z)) + 0.2)
	else: # what stands in front of the mouth goes too
		if a < 2: back = 0.18
		if b < 2: on = 0.18
	var deep := low() + 0.09
	x.origin = (x.origin + to) * 0.5 + x.basis.y * (up - deep) * 0.5 + x.basis.x * (on - back) * 0.5
	boxes.append([x, Vector3(((ln.pos[i] as Vector3).distance_to(to) + on + back) * 0.5, (up + deep) * 0.5, SIDE + 0.09)])

## Where the wall of the tunnel runs, from the floor on the right over the roof to the floor on the left: z, y, and which way it looks.
func _vault() -> Array:
	var o := []
	var h := high()
	if _timber():
		for q: Array in [[SIDE, -low(), -1, 0], [SIDE, h * 0.4, -1, 0], [SIDE, h, -1, 0], [SIDE, h, 0, -1], [0.0, h, 0, -1], [-SIDE, h, 0, -1], [-SIDE, h, 1, 0], [-SIDE, h * 0.4, 1, 0], [-SIDE, -low(), 1, 0]]: o.append([Vector2(q[0], q[1]), Vector2(q[2], q[3])])
		return o
	var from := h * 0.45
	o.append([Vector2(SIDE, -low()), Vector2.LEFT])
	o.append([Vector2(SIDE, (from - low()) * 0.5), Vector2.LEFT])
	for q in 13:
		var a := PI * q / 12.0
		o.append([Vector2(cos(a) * SIDE, from + sin(a) * (h - from)), Vector2(-cos(a), -sin(a) * SIDE / (h - from)).normalized()])
	o.append([Vector2(-SIDE, (from - low()) * 0.5), Vector2.RIGHT])
	o.append([Vector2(-SIDE, -low()), Vector2.RIGHT])
	return o
func _lamp(j: int) -> Vector3: return level(j) * Vector3(0, high() * 0.60, (SIDE - 0.07) * (1.0 if j / LAMPS % 2 else -1.0))
func _tint(j: int) -> Color: return (cols[2] if j / LAMPS % 2 else cols[1]).lerp(Color.WHITE, 0.25) if _hoops() else Color(1.0, 0.78, 0.52)
# what the lamps of the tunnel leave on its wall
func _lit(i: int, at: Vector3, base: Color) -> Color:
	var l := Vector3(0.05, 0.055, 0.07)
	var near := i / LAMPS * LAMPS + LAMPS / 2
	for j: int in [near - LAMPS, near, near + LAMPS]:
		if j < 0 or j >= ln.pos.size() or bore(j) < 2: continue
		var t := _tint(j)
		var d := absf((at - ln.pos[j]).dot(ln.tan[j])) if _hoops() else at.distance_to(_lamp(j))
		var k := 1.25 / (1.0 + pow(d / (0.20 if _hoops() else 0.34), 2.0))
		l += Vector3(t.r * t.r, t.g * t.g, t.b * t.b) * k
	return Color(base.r * minf(pow(l.x, 0.49), 1.15), base.g * minf(pow(l.y, 0.49), 1.15), base.b * minf(pow(l.z, 0.49), 1.15))
func _tunnel(k: Kit, a: int, b: int) -> void:
	var i := a
	while i < b:
		var j := mini(i + 2, b)
		var m := bore(i)
		var n := bore(j)
		var what := _kind(m, n)
		if what == 1:
			_cutting(k, i, j)
			if n == 2: _mouth(k, j, 1.0)
			elif m == 2: _mouth(k, i, -1.0)
		elif what == 2:
			_inside(k, i, j)
			if _bare(i) or _bare(j): _outside(k, i, j)
			if m < 2: _mouth(k, i, 1.0)
			if n < 2: _mouth(k, j, -1.0)
		i = j
# Where the tunnel stands out of the hill: a hood of stone or timber on a thick floor.
func _outside(k: Kit, i: int, j: int) -> void:
	var v := _vault()
	var x := level(i)
	var y := level(j)
	k.paint("#8a6242" if _timber() else "#b98f7c" if look == "rail" else "#b4aebf", 9 if _timber() else 1 if look == "rail" else 11)
	for q in v.size() - 1:
		var p := _rim(v[q][0])
		var r := _rim(v[q + 1][0])
		if not p.is_equal_approx(r): _face(k, x * Vector3(0, p.y, p.x), y * Vector3(0, p.y, p.x), y * Vector3(0, r.y, r.x), x * Vector3(0, r.y, r.x), x.basis * -Vector3(0, v[q][1].y, v[q][1].x))
	var lo := -low()
	var s := _rim(v[0][0]).x
	for z: float in [-s, s]: _face(k, x * Vector3(0, lo - 0.3, z), y * Vector3(0, lo - 0.3, z), y * Vector3(0, lo, z), x * Vector3(0, lo, z), x.basis.z * z)
	_face(k, x * Vector3(0, lo - 0.3, -s), y * Vector3(0, lo - 0.3, -s), y * Vector3(0, lo - 0.3, s), x * Vector3(0, lo - 0.3, s), -x.basis.y)
func _rim(q: Vector2) -> Vector2: # the outside of the wall at this place of the inside
	var h := high()
	return Vector2(q.x * (SIDE + 0.12) / SIDE, h + 0.12 if q.y > h - 0.001 else q.y) if _timber() else _ring(q, h)
func _inside(k: Kit, i: int, j: int) -> void:
	var v := _vault()
	var x := level(i)
	var y := level(j)
	var base := Color("#a87a50") if _timber() else Color("#b08a78") if look == "rail" else Color("#7f86a6") if _hoops() else Color("#a7a1b0")
	var far := 0.0
	for q in v.size() - 1:
		var p: Vector2 = v[q][0]
		var r: Vector2 = v[q + 1][0]
		var on := far + p.distance_to(r)
		if p == r: continue
		var c := [x * Vector3(0, p.y, p.x), y * Vector3(0, p.y, p.x), y * Vector3(0, r.y, r.x), x * Vector3(0, r.y, r.x)]
		var nn := [x.basis * Vector3(0, v[q][1].y, v[q][1].x), y.basis * Vector3(0, v[q][1].y, v[q][1].x), y.basis * Vector3(0, v[q + 1][1].y, v[q + 1][1].x), x.basis * Vector3(0, v[q + 1][1].y, v[q + 1][1].x)]
		var l := [_lit(i, c[0], base), _lit(j, c[1], base), _lit(j, c[2], base), _lit(i, c[3], base)]
		_glowing(k, c, nn, l, Vector2(ln.dist[i], far), Vector2(ln.dist[j], on), 3 if _timber() else 1 if look == "rail" else 12 if _hoops() else 11)
		far = on
	var f := [x * Vector3(0, -low(), -SIDE), y * Vector3(0, -low(), -SIDE), y * Vector3(0, -low(), SIDE), x * Vector3(0, -low(), SIDE)]
	_glowing(k, f, [x.basis.y, y.basis.y, y.basis.y, x.basis.y], [_lit(i, f[0], base), _lit(j, f[1], base), _lit(j, f[2], base), _lit(i, f[3], base)], Vector2(ln.dist[i], 0), Vector2(ln.dist[j], SIDE * 2.0), 34)
	for q in range(i, j): if q % LAMPS == LAMPS / 2 and bore(q) >= 2: _light(k, q)
# four corners, the first two and the last two side by side along the line. They bring their own light, whatever the time of the day.
func _glowing(k: Kit, p: Array, nn: Array, c: Array, u0: Vector2, u1: Vector2, pat: int) -> void:
	var out: bool = (p[1] - p[0]).cross(p[3] - p[0]).dot(nn[0]) > 0.0
	var u := [u0, Vector2(u1.x, u0.y), u1, Vector2(u0.x, u1.y)]
	for q: int in ([0, 2, 1, 3] if out else [0, 2, 3, 1]):
		k.v.append(p[q])
		k.n.append(nn[q])
		k.c.append(Color(c[q].r, c[q].g, c[q].b, 0.0))
		k.u.append(u[q])
		k.w.append(Vector2(pat, -1.0))
func _light(k: Kit, j: int) -> void:
	var x := level(j)
	if _hoops():
		k.paint(_tint(j), 0, 1.0, -1.0)
		k.push(x)
		var v := _vault()
		for q in v.size() - 1:
			if v[q][0] == v[q + 1][0]: continue
			var p: Vector2 = v[q][0] + v[q][1] * 0.02
			var r: Vector2 = v[q + 1][0] + v[q + 1][1] * 0.02
			k.beam(Vector3(0, p.y, p.x), Vector3(0, r.y, r.x), 0.016)
		k.pop()
		return
	var at := _lamp(j)
	var side := x.basis.z * (1.0 if j / LAMPS % 2 else -1.0)
	k.paint("#3a3b48", 14, 0.0, -1.0).beam(at + side * 0.07 + Vector3(0, 0.05, 0), at + Vector3(0, 0.07, 0), 0.008)
	k.beam(at + Vector3(0, 0.07, 0), at + Vector3(0, 0.03, 0), 0.006)
	k.paint("#ffe2b0", 0, 1.0, -1.0).ball(at, 0.034, 5, 10)
	if _timber(): # posts and a beam carry the roof
		k.paint("#8a6240", 9, 0.12, -1.0).push(x)
		for s: float in [-1.0, 1.0]: k.box(Vector3(0.12, -low(), s * (SIDE - 0.03)), Vector3(0.10, low() + high(), 0.08))
		k.box(Vector3(0.12, high() - 0.10, 0), Vector3(0.12, 0.10, SIDE * 2.0), false).pop()
func _cutting(k: Kit, i: int, j: int) -> void:
	var x := level(i)
	var y := level(j)
	var pat := 9 if _timber() else 1 if look == "rail" else 11
	var wall := Color("#94694a") if _timber() else Color("#b08a78") if look == "rail" else Color("#a39db0")
	var lo := -low()
	k.paint("#8d8178", 34)
	_face(k, x * Vector3(0, lo, -SIDE), y * Vector3(0, lo, -SIDE), y * Vector3(0, lo, SIDE), x * Vector3(0, lo, SIDE), x.basis.y)
	for s: float in [-1.0, 1.0]:
		var h0 := _brink(i, s * SIDE)
		var h1 := _brink(j, s * SIDE)
		if maxf(h0, h1) <= lo + 0.01: continue
		if bore(i) == 2: h0 = maxf(h0, high() + 0.1)
		if bore(j) == 2: h1 = maxf(h1, high() + 0.1)
		k.paint(wall, pat)
		_face(k, x * Vector3(0, lo, s * SIDE), y * Vector3(0, lo, s * SIDE), y * Vector3(0, h1 + 0.04, s * SIDE), x * Vector3(0, h0 + 0.04, s * SIDE), x.basis.z * -s)
		k.paint(wall.lightened(0.18), pat) # and a rim that lies on the grass
		var out := SIDE + 0.17
		_face(k, x * Vector3(0, h0 + 0.04, s * SIDE), y * Vector3(0, h1 + 0.04, s * SIDE), y * Vector3(0, _brink(j, s * out) + 0.03, s * out), x * Vector3(0, _brink(i, s * out) + 0.03, s * out), Vector3.UP)
func _face(k: Kit, a: Vector3, b: Vector3, d: Vector3, e: Vector3, look_: Vector3) -> void:
	if (b - a).cross(d - a).dot(look_) + (d - a).cross(e - a).dot(look_) > 0.0: k.quad(a, b, d, e)
	else: k.quad(b, a, e, d)
## The mouth. into: 1 when the hill lies ahead, -1 when it lies behind.
func _mouth(k: Kit, i: int, into: float) -> void:
	var x := level(i)
	if into < 0.0: x.basis = Basis(-x.basis.x, x.basis.y, -x.basis.z)
	k.push(x)
	var h := high()
	var lo := -low()
	if _timber():
		k.paint("#9a6c46", 9)
		for s: float in [-1.0, 1.0]: k.box(Vector3(0.02, lo - 0.2, s * (SIDE + 0.06)), Vector3(0.24, h - lo + 0.2, 0.18), false)
		k.box(Vector3(0.02, h, 0), Vector3(0.28, 0.20, SIDE * 2.0 + 0.62), false)
		k.box(Vector3(0.02, lo - 0.3, 0), Vector3(0.22, 0.30, (SIDE + 0.12) * 2.0), false)
		k.paint("#ffd79a", 0, 1.0).ball(Vector3(-0.17, h + 0.03, 0), 0.045, 3, 7)
		k.pop()
		return
	var v := _vault()
	var pat := 1 if look == "rail" else 11
	k.paint("#cfc9d6" if look != "rail" else "#c79c86", pat)
	for q in v.size() - 1: # each stone of the ring: front, inside, outside
		var a: Vector2 = v[q][0]
		var b: Vector2 = v[q + 1][0]
		var ao := _ring(a, h)
		var bo := _ring(b, h)
		_face(k, Vector3(-0.10, a.y, a.x), Vector3(-0.10, b.y, b.x), Vector3(-0.10, bo.y, bo.x), Vector3(-0.10, ao.y, ao.x), Vector3.LEFT)
		_face(k, Vector3(-0.10, a.y, a.x), Vector3(-0.10, b.y, b.x), Vector3(0.02, b.y, b.x), Vector3(0.02, a.y, a.x), Vector3(0, v[q][1].y, v[q][1].x))
		_face(k, Vector3(-0.10, ao.y, ao.x), Vector3(-0.10, bo.y, bo.x), Vector3(0.24, bo.y, bo.x), Vector3(0.24, ao.y, ao.x), Vector3(0, -v[q][1].y, -v[q][1].x))
	k.box(Vector3(0.05, lo - 0.3, 0), Vector3(0.30, 0.30, (SIDE + WALL) * 2.0), false)
	k.paint("#ece7ef" if look != "rail" else "#e0c0ac", pat).box(Vector3(-0.09, h - 0.02, 0), Vector3(0.10, 0.22, 0.15), false).pop()
func _ring(q: Vector2, h: float) -> Vector2: # the outside of that ring: nearly a square, so that it hides the corners of the hole
	if q.y <= h * 0.45: return Vector2(q.x + WALL * signf(q.x), q.y)
	var a := atan2((q.y - h * 0.45) / (h * 0.55), q.x / SIDE)
	return Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.45) * (SIDE + WALL), h * 0.45 + pow(maxf(sin(a), 0.0), 0.45) * (h * 0.55 + WALL))

## Boarding deck beside the station: planks, a fence with a way in and a way out, steps, and a roof.
static func platform(k: Kit, r: Ride) -> void:
	var tiles := r.platform(); var n := tiles.size(); if n == 0: return
	var f := Vector3(Land.DX[r.start.way], 0, Land.DY[r.start.way]); var q := r._side(); var s := Vector3(Land.DX[q], 0, Land.DY[q]); var y := r.z * Land.STEP; var top := 0.42; var a := cols_of(r, 0); var b := cols_of(r, 1)
	k.push(Transform3D(Basis(f, Vector3.UP, f.cross(Vector3.UP)), Vector3(tiles[0].x + 0.5, y, tiles[0].y + 0.5))); var o := 1.0 if s.dot(f.cross(Vector3.UP)) > 0 else -1.0 # o: outwards along z
	k.paint("#c9a07a", 3).box(Vector3((n - 1) * 0.5, 0, 0), Vector3(n, top, 0.98)); k.paint(GOLD).box(Vector3((n - 1) * 0.5, top, -o * 0.45), Vector3(n - 0.04, 0.012, 0.06))
	for i in n:
		var gap := i == 0 or i == n - 1
		if gap: # steps up from the path, and a little arch: green for in, red for out
			k.paint("#b7b0c0", 11).box(Vector3(i, 0, o * 0.62), Vector3(0.62, top * 0.33, 0.26)).box(Vector3(i, 0, o * 0.54), Vector3(0.62, top * 0.68, 0.16)); k.paint(CREAM); for e: float in [-0.36, 0.36]: k.box(Vector3(i + e, top, o * 0.44), Vector3(0.05, 0.66, 0.05))
			k.paint("#4fae6a" if i == 0 else "#e2574f").box(Vector3(i, top + 0.60, o * 0.44), Vector3(0.80, 0.17, 0.07))
		else: k.paint(CREAM).box(Vector3(i, top + 0.10, o * 0.45), Vector3(1.0, 0.03, 0.03)).box(Vector3(i, top + 0.22, o * 0.45), Vector3(1.0, 0.03, 0.03)); for e: float in [-0.33, 0.0, 0.33]: k.box(Vector3(i + e, top, o * 0.45), Vector3(0.04, 0.24, 0.04))
		if i % 2 == 0 or i == n - 1: k.paint(CREAM).beam(Vector3(i, top, o * 0.12), Vector3(i, top + 1.12, o * 0.12), 0.03, 4)
	var hh := top + 1.12
	for i in n * 2: # striped roof
		var x := -0.5 + i * 0.5; k.paint(a if i % 2 == 0 else b.lerp(Color(CREAM), 0.4)); k.quad(Vector3(x, hh, 0.52), Vector3(x + 0.5, hh, 0.52), Vector3(x + 0.5, hh + 0.24, 0), Vector3(x, hh + 0.24, 0)); k.quad(Vector3(x + 0.5, hh, -0.52), Vector3(x, hh, -0.52), Vector3(x, hh + 0.24, 0), Vector3(x + 0.5, hh + 0.24, 0)); k.quad(Vector3(x, hh - 0.09, 0.52), Vector3(x + 0.5, hh - 0.09, 0.52), Vector3(x + 0.5, hh, 0.52), Vector3(x, hh, 0.52)); k.quad(Vector3(x + 0.5, hh - 0.09, -0.52), Vector3(x, hh - 0.09, -0.52), Vector3(x, hh, -0.52), Vector3(x + 0.5, hh, -0.52))
	k.paint(CREAM); k.tri(Vector3(-0.5, hh, -0.52), Vector3(-0.5, hh, 0.52), Vector3(-0.5, hh + 0.24, 0)); k.tri(Vector3(n - 0.5, hh, 0.52), Vector3(n - 0.5, hh, -0.52), Vector3(n - 0.5, hh + 0.24, 0)); k.paint("#ffe9a8", 0, 1.0); for i in n: k.ball(Vector3(i, hh - 0.08, 0), 0.05, 2, 5)
	k.pop()
static func cols_of(r: Ride, i: int) -> Color: return r.cols[mini(i, r.cols.size() - 1)]
