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
	while i < b:
		var j := mini(i + 1, b)
		while j < b and j - i < most and tan[i].dot(tan[j + 1]) > 0.992 and up[i].dot(up[j + 1]) > 0.985: j += 1
		o.append(j); i = j
	return o

## Pulls a shape along the line. shape: points in z and y; each face looks to the left of the way the points go when you look ahead.
func _pull(k: Kit, st: PackedInt32Array, shape: PackedVector2Array, closed := false) -> void:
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
			k.v.append(a); k.v.append(d); k.v.append(b); k.v.append(a); k.v.append(e); k.v.append(d)
			for q in 6: k.n.append(nn); k.c.append(col); k.w.append(w)
			var ua := Vector2(u0, tall); var ub := Vector2(u1, tall); var ud := Vector2(u1, 0); var ue := Vector2(u0, 0)
			k.u.append(ua); k.u.append(ud); k.u.append(ub); k.u.append(ua); k.u.append(ue); k.u.append(ud)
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
	_portals(k, a, b)

func _sheet(w: Kit, x: float, y1: float, y0: float, h: float) -> void: # falling water, seen from both ends
	for s: float in [1.0, -1.0]:
		var n := w.v.size(); w.quad(Vector3(x * s, y0, h * s), Vector3(x * s, y0, -h * s), Vector3(x * s, y1, -h * s), Vector3(x * s, y1, h * s))
		for j in range(n, w.v.size()): var p := w.xf.affine_inverse() * w.v[j]; w.u[j] = Vector2(-p.y * 2.0, (p.z / h) * 0.5 + 0.5)

func _tube(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0]); _pull(k, st, _bar(0.16, 0, 0.030), true); _pull(k, st, _bar(-0.16, 0, 0.030), true); k.paint(cols[0].darkened(0.28)); _pull(k, st, _bar(0, -0.10, 0.042), true); k.paint(cols[1])
	for j in range(a + 1, b, 4): k.push(frame_at(j)); k.beam(Vector3(0, -0.08, 0), Vector3(0, -0.01, 0.16), 0.022, 4).beam(Vector3(0, -0.08, 0), Vector3(0, -0.01, -0.16), 0.022, 4); k.pop()
func _steel(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0]); _pull(k, st, _bar(0.17, 0, 0.032), true); _pull(k, st, _bar(-0.17, 0, 0.032), true); k.paint(cols[0].darkened(0.12)); _pull(k, st, _pipe(0, -0.19, 0.075), true); k.paint(cols[0].lightened(0.28))
	for j in range(a + 1, b, 4): k.push(frame_at(j)); k.beam(Vector3(0, -0.17, 0), Vector3(0, -0.01, 0.17), 0.024, 4).beam(Vector3(0, -0.17, 0), Vector3(0, -0.01, -0.17), 0.024, 4); k.pop()
func _spine(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0]); _pull(k, st, _bar(0.15, 0, 0.028), true); _pull(k, st, _bar(-0.15, 0, 0.028), true); k.paint(cols[0].darkened(0.10)); _pull(k, st, _pipe(0, 0.20, 0.082), true); k.paint(cols[0].lightened(0.28))
	for j in range(a + 1, b, 4): k.push(frame_at(j)); k.beam(Vector3(0, 0.17, 0), Vector3(0, 0.02, 0.15), 0.024, 4).beam(Vector3(0, 0.17, 0), Vector3(0, 0.02, -0.15), 0.024, 4); k.pop()
func _box(k: Kit, st: PackedInt32Array, a: int, b: int, hot: bool) -> void:
	k.paint(cols[0]); _pull(k, st, _bar(0.17, 0, 0.034), true); _pull(k, st, _bar(-0.17, 0, 0.034), true); _pull(k, st, _bar(0, -0.30, 0.040), true); k.paint(cols[2] if hot else cols[0].lightened(0.22), 0, 0.6 if hot else 0.0); var side := 1.0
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
	k.paint(cols[0]); _pull(k, st, _bar(0.16, 0, 0.026), true); _pull(k, st, _bar(-0.16, 0, 0.026), true); k.paint(cols[0].darkened(0.25)); _pull(k, st, _bar(0.16, -0.12, 0.030, 0.04), true); _pull(k, st, _bar(-0.16, -0.12, 0.030, 0.04), true)
	for j in range(a, b, 2): var x := frame_at(j); x.basis = x.basis * Basis(Vector3.UP, sin(j * 12.9) * 0.09); k.push(x); k.paint(WOOD if j % 6 else "#8f6540", 9).box(Vector3(0, -0.075, sin(j * 7.1) * 0.02), Vector3(0.085, 0.05, 0.54)); k.pop()
func _trough(k: Kit, st: PackedInt32Array, h: float, floor_y: float, rim: float, inside: Variant, outside: Variant, pin: int, pout: int, th := 0.05) -> void:
	k.paint(inside, pin); _pull(k, st, PackedVector2Array([Vector2(h, rim), Vector2(h, floor_y), Vector2(-h, floor_y), Vector2(-h, rim)])); k.paint(outside, pout); _pull(k, st, PackedVector2Array([Vector2(-h, rim), Vector2(-h - th, rim), Vector2(-h - th, floor_y - th), Vector2(h + th, floor_y - th), Vector2(h + th, rim), Vector2(h, rim)]))
func _water(w: Kit, st: PackedInt32Array, h: float, y: float, rough: float) -> void:
	if w == null: return
	var pos: PackedVector3Array = ln.pos; var tan: PackedVector3Array = ln.tan; var up: PackedVector3Array = ln.up; var dist: PackedFloat32Array = ln.dist
	for s in st.size() - 1:
		var i := st[s]; var j := st[s + 1]; var r0 := tan[i].cross(up[i]); var r1 := tan[j].cross(up[j]); var fall := clampf(-tan[i].y * 1.3, 0.0, 1.0); w.col = Color(clampf(rough + fall, 0, 1), clampf(0.25 + fall, 0, 1), 0); var a := pos[i] + r0 * h + up[i] * y; var b := pos[j] + r1 * h + up[j] * y; var d := pos[j] - r1 * h + up[j] * y; var e := pos[i] - r0 * h + up[i] * y; var nn := (d - a).cross(e - b).normalized()
		w._v(a, nn, Vector2(dist[i], 1)); w._v(d, nn, Vector2(dist[j], 0)); w._v(b, nn, Vector2(dist[j], 1)); w._v(a, nn, Vector2(dist[i], 1)); w._v(e, nn, Vector2(dist[i], 0)); w._v(d, nn, Vector2(dist[j], 0))
func _flume(k: Kit, w: Kit, st: PackedInt32Array, a: int, b: int, word: String) -> void:
	_trough(k, st, wide, -0.12, 0.13, cols[0].darkened(0.15), cols[0], 2, 2); _water(w, st, wide - 0.004, -0.02, 0.9 if word == "churn" else 0.1); k.paint(cols[0].darkened(0.3), 9)
	for j in range(a, b, 8): k.push(frame_at(j)); k.box(Vector3(0, -0.20, wide + 0.055), Vector3(0.07, 0.36, 0.05)).box(Vector3(0, -0.20, -wide - 0.055), Vector3(0.07, 0.36, 0.05)); k.pop()
func _slide(k: Kit, w: Kit, st: PackedInt32Array, a: int, b: int, i: int) -> void:
	var c := cols[0] if (i / 2) % 2 == 0 else cols[1]; var inner := PackedVector2Array(); var outer := PackedVector2Array(); var r := 0.31; var y := 0.25
	for q in 7: var t := -1.45 + 2.9 * q / 6.0; inner.append(Vector2(-sin(t) * r, y - cos(t) * r)); outer.append(Vector2(sin(t) * (r + 0.035), y - cos(t) * (r + 0.035)))
	k.paint(c.lightened(0.12)); _pull(k, st, inner); k.paint(c.darkened(0.12)); _pull(k, st, outer); k.paint(CREAM); _pull(k, st, _bar(inner[0].x + 0.015, inner[0].y + 0.01, 0.028), true); _pull(k, st, _bar(inner[6].x - 0.015, inner[6].y + 0.01, 0.028), true); _water(w, st, 0.13, -0.035, 0.35)
	k.push(frame_at(a)); k.paint(CREAM); for q in 6: k.beam(Vector3(0, outer[q].y - 0.01, outer[q].x * 1.03), Vector3(0, outer[q + 1].y - 0.01, outer[q + 1].x * 1.03), 0.026, 3)
	k.pop()
func _river(k: Kit, w: Kit, st: PackedInt32Array, a: int, b: int, word: String) -> void:
	_trough(k, st, 0.44, -0.18, 0.10, "#8fb7c4", "#b7a99c", 12, 10, 0.055); _water(w, st, 0.436, -0.03, 1.0 if word == "churn" else 0.42)
	for j in range(a, b, 5):
		k.push(frame_at(j)); var s := 1.0 if (j * 7) % 3 else -1.0; k.paint(["#9d95a6", "#8a8396", "#b3a9b4"][j % 3], 10).ball(Vector3(0, 0.05, s * (0.455 + (j % 2) * 0.02)), 0.085 + (j * 5 % 4) * 0.018, 2, 5, 0.85); k.pop()
func _rail(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint("#a3968c", 10); _pull(k, st, PackedVector2Array([Vector2(0.44, -0.24), Vector2(0.32, -0.08), Vector2(-0.32, -0.08), Vector2(-0.44, -0.24)])); k.paint(cols[1]); _pull(k, st, _bar(0.15, -0.012, 0.020, 0.026), true); _pull(k, st, _bar(-0.15, -0.012, 0.020, 0.026), true)
	for j in range(a, b, 2): k.push(frame_at(j)); k.paint(cols[0] if j % 4 else cols[0].darkened(0.12), 9).box(Vector3(0, -0.085, 0), Vector3(0.10, 0.045, 0.52)); k.pop()
func _road(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	k.paint(cols[0].darkened(0.25), 10); _flat(k, st, -0.42, 0.42, -0.03); k.paint(cols[0].darkened(0.4)); _pull(k, st, PackedVector2Array([Vector2(-0.48, 0.0), Vector2(-0.48, -0.14)])); _pull(k, st, PackedVector2Array([Vector2(0.48, -0.14), Vector2(0.48, 0.0)]))
	for j in range(a, b, 2):
		var e := PackedInt32Array([j, mini(j + 2, b)]); k.paint(cols[1] if (j / 2) % 2 else cols[2]); _pull(k, e, PackedVector2Array([Vector2(0.48, -0.0), Vector2(0.41, -0.012)])); _pull(k, e, PackedVector2Array([Vector2(-0.41, -0.012), Vector2(-0.48, 0.0)]))
		if (j / 2) % 3 == 0: k.paint(CREAM); _flat(k, e, -0.018, 0.018, -0.02)
func _stairs(k: Kit, st: PackedInt32Array, a: int, b: int) -> void:
	if look != "wood": k.paint("#8f94ac", 14); _flat(k, st, 0.27, 0.42, -0.05); _pull(k, st, PackedVector2Array([Vector2(0.27, -0.055), Vector2(0.42, -0.055)])); k.paint(cols[1]); _pull(k, st, _bar(0.42, 0.18, 0.013), true); for j in range(a, b, 4): k.push(frame_at(j)); k.beam(Vector3(0, -0.05, 0.42), Vector3(0, 0.18, 0.42), 0.012, 3); k.pop()

# ---- what holds it up
func _station(k: Kit, a: int, b: int) -> void:
	var p: Vector3 = ln.pos[(a + b) / 2]; var t: Vector3 = ln.tan[a]; var g: float = ground.call(p.x, p.z); var top := p.y - (0.17 if not under else 1.42); if look in ["flume", "slide", "river"]: top = p.y - 0.17
	var long := Vector3(1.0 if absf(t.x) > 0.5 else 0.98, 0, 1.0 if absf(t.z) > 0.5 else 0.98); k.paint("#b7b0c0", 11).box(Vector3(p.x, g - 0.05, p.z), Vector3(long.x, maxf(0.06, top - g + 0.05), long.z))
	if under: # a frame over the platform carries the rail
		var r := t.cross(Vector3.UP); k.paint(cols[1]); for s: float in [-1.0, 1.0]: k.beam(Vector3(p.x, g, p.z) + r * s * 0.46, Vector3(p.x, p.y + 0.42, p.z) + r * s * 0.46, 0.045, 5)
		k.beam(Vector3(p.x, p.y + 0.42, p.z) - r * 0.46, Vector3(p.x, p.y + 0.42, p.z) + r * 0.46, 0.05, 5); k.beam(Vector3(p.x, p.y + 0.42, p.z), Vector3(p.x, p.y + 0.25, p.z), 0.05, 5)

func _clear(p: Vector3, g: float, top: float) -> bool: return not taken.call(floori(p.x), floori(p.z), floori(g / Track.HU), floori(top / Track.HU) - 3)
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
func _bent(k: Kit, j: int, p: Vector3, side: Vector3, g: float, h: float, e: int) -> void: # a timber frame, tied to the next one
	var top := p.y - 0.17; var c := cols[0] if look == "wood" else Color(WOOD); var bat := 0.075; var up: Vector3 = ln.up[j]; var w0 := 0.40 if look == "wood" else 0.24
	if not _clear(p, g, top - 0.4): # stand on whatever is below with a cross beam only
		k.paint(c.darkened(0.15), 9).beam(p - side * w0 + Vector3(0, -0.2, 0), p + side * w0 + Vector3(0, -0.2, 0), 0.03, 4); return
	var tilt := up.dot(side) * w0; var yl := top + tilt; var yr := top - tilt; var A := p - side * w0; var B := p + side * w0; var wide_ := bat * h
	var fa := Vector3(A.x, ground.call(A.x, A.z) - 0.05, A.z) - side * wide_; var fb := Vector3(B.x, ground.call(B.x, B.z) - 0.05, B.z) + side * wide_; A.y = yl; B.y = yr; k.paint(c, 9).beam(fa, A, 0.032, 4).beam(fb, B, 0.032, 4)
	var n := int((top - g) / 0.95); var q: Vector3 = ln.pos[e]; var qt: Vector3 = ln.tan[e]; var qs := Vector3(qt.x, 0, qt.z); var g2: float = ground.call(q.x, q.z); var tie := qs.length() > 0.2 and (ln.up[e] as Vector3).y > 0.3 and q.y - g2 > 0.5; qs = qs.normalized().cross(Vector3.UP); var last_l := fa; var last_r := fb
	for m in range(1, n + 2):
		var y := g + m * 0.95
		if y > top - 0.12: y = top - 0.1
		var f := clampf((y - g) / maxf(top - g, 0.1), 0, 1); var l := fa.lerp(A, f); var r := fb.lerp(B, f); k.paint(c.darkened(0.12), 9).beam(l, r, 0.022, 4)
		if absf(y - last_l.y) > 0.3:
			k.paint(c.darkened(0.2))
			if m % 2 == 1: k.beam(last_l, r, 0.016, 3)
			else: k.beam(last_r, l, 0.016, 3)
		if tie and y < q.y - 0.25 and y > g2 + 0.2:
			var h2 := q.y - 0.17 - g2; var spread := w0 + bat * maxf(0.0, h2) * clampf(1.0 - (y - g2) / maxf(h2, 0.1), 0, 1); k.paint(c.darkened(0.06), 9).beam(l, Vector3(q.x, y, q.z) - qs * spread, 0.018, 3).beam(r, Vector3(q.x, y, q.z) + qs * spread, 0.018, 3)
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
			var w := wide * 0.8; var a := p - side * w - Vector3(0, 0.17, 0); var b := p + side * w - Vector3(0, 0.17, 0); var fa := a - side * h * 0.05; var fb := b + side * h * 0.05; fa.y = g - 0.05; fb.y = g - 0.05; k.paint(c.lerp(Color(WOOD), 0.65), 9).beam(fa, a, 0.036, 4).beam(fb, b, 0.036, 4).beam(a, b, 0.03, 4); var n := int(h / 1.2)
			for m in n: var f0 := float(m) / n; var f1 := float(m + 1) / n; k.paint(c.lerp(Color(WOOD), 0.65).darkened(0.15)).beam(fa.lerp(a, f0), fb.lerp(b, f1), 0.018, 3).beam(fb.lerp(b, f0), fa.lerp(a, f1), 0.018, 3).beam(fa.lerp(a, f1), fb.lerp(b, f1), 0.02, 4)
			return
	if look in ["rail", "road", "river"]: return
	if not _clear(p, g, p.y - 0.4): return
	var neck := p - up * (0.24 if look == "steel" else (0.32 if look == "box" else 0.10)); var r0 := 0.040 if look == "tube" else (0.05 if look == "slide" else 0.062)
	if h > 4.0 and look in ["steel", "box"]: # two legs, tied together
		var out := minf(1.3, h * 0.10); var a := foot - side * out; var b := foot + side * out; a.y = ground.call(a.x, a.z) - 0.05; b.y = ground.call(b.x, b.z) - 0.05
		if _clear(a, g, p.y) and _clear(b, g, p.y):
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
