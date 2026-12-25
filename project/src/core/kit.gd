class_name Kit
extends RefCounted
## Builds shapes from code. Flat faces, one paint colour each, all in one material.
## Corners go anticlockwise as seen from outside. Set col, pat, sway and glow, then add shapes.
## Every face takes four places in the lists, also one with three corners: its first corner comes twice. So one list says for all shapes which corners make the triangles, see order().

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var w := PackedVector2Array()
# Rails, pipes and slides drawn out along a line share their corners, so they bring their own list of triangles. Only for a finished mesh: add() leaves them out.
var sv := PackedVector3Array()
var sn := PackedVector3Array()
var sc := PackedColorArray()
var su := PackedVector2Array()
var sw := PackedVector2Array()
var si := PackedInt32Array()
var col := Color.WHITE
var pat := 0
var sway := 0.0
var glow := 0.0
var grain := 1.0
var xf := Transform3D.IDENTITY
## True while shapes are made for the picture from a seat: round things get more sides, thin poles become round, stones uneven.
static var fine := false
## For lists of finished shapes: the same thing has two of them.
static func tag() -> String: return "+" if fine else ""
var _stack: Array[Transform3D] = []

func paint(color: Variant, pattern := 0, lit := 0.0, wave := 0.0) -> Kit:
	col = color if color is Color else Color(str(color))
	pat = pattern; glow = lit; sway = wave
	return self

func push(t: Transform3D) -> Kit:
	_stack.append(xf); xf = xf * t; return self

func at(x: float, y: float, z: float, turn := 0.0) -> Kit:
	return push(Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z)))

func tilt(axis: Vector3, angle: float) -> Kit:
	return push(Transform3D(Basis(axis, angle), Vector3.ZERO))

func pop(times := 1) -> Kit:
	for i in times: xf = _stack.pop_back()
	return self

func _v(p: Vector3, nn: Vector3, uv: Vector2) -> void:
	v.append(p); n.append(nn); c.append(Color(col.r, col.g, col.b, 1.0 - glow)); u.append(uv * grain); w.append(Vector2(pat, sway))

func tri(a: Vector3, b: Vector3, d: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, ud := Vector2.ZERO) -> Kit:
	a = xf * a; b = xf * b; d = xf * d
	var nn := (b - a).cross(d - a).normalized()
	if ua == Vector2.ZERO and ub == Vector2.ZERO and ud == Vector2.ZERO: # without places in the picture it would be black from a seat
		var ax := (b - a).normalized(); var ay := nn.cross(ax)
		ub = Vector2((b - a).dot(ax), 0); ud = Vector2((d - a).dot(ax), (d - a).dot(ay))
	_v(a, nn, ua); _v(d, nn, ud); _v(b, nn, ub); _v(a, nn, ua)
	return self

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> Kit:
	a = xf * a; b = xf * b; d = xf * d; e = xf * e
	var nn := (d - a).cross(e - b).normalized()
	var wide := (b - a).length() * grain; var tall := (e - a).length() * grain; var q := Color(col.r, col.g, col.b, 1.0 - glow); var k := Vector2(pat, sway) # most of all faces come by here: no calls
	v.append(a); v.append(d); v.append(b); v.append(e); n.append(nn); n.append(nn); n.append(nn); n.append(nn); c.append(q); c.append(q); c.append(q); c.append(q)
	u.append(Vector2(0, tall)); u.append(Vector2(wide, 0)); u.append(Vector2(wide, tall)); u.append(Vector2.ZERO); w.append(k); w.append(k); w.append(k); w.append(k)
	return self

## Smooth quad: a normal for every corner.
func quad_s(a: Vector3, b: Vector3, d: Vector3, e: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ne: Vector3, uv0 := Vector2.ZERO, uv1 := Vector2.ONE) -> Kit:
	a = xf * a; b = xf * b; d = xf * d; e = xf * e
	var q := xf.basis; na = (q * na).normalized(); nb = (q * nb).normalized(); nd = (q * nd).normalized(); ne = (q * ne).normalized()
	var ua := Vector2(uv0.x, uv1.y); var ub := uv1; var ud := Vector2(uv1.x, uv0.y); var ue := uv0
	_v(a, na, ua); _v(d, nd, ud); _v(b, nb, ub); _v(e, ne, ue)
	return self

## A box standing on y = 0 of p, centred in x and z.
func box(p: Vector3, s: Vector3, skip_bottom := true) -> Kit:
	var x0 := p.x - s.x * 0.5; var x1 := p.x + s.x * 0.5; var y0 := p.y; var y1 := p.y + s.y; var z0 := p.z - s.z * 0.5; var z1 := p.z + s.z * 0.5
	quad(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
	quad(Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0))
	quad(Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1))
	quad(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0))
	quad(Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0))
	if not skip_bottom: quad(Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1))
	return self

## A round thing from r0 at the bottom to r1 at the top.
func cyl(p: Vector3, r0: float, r1: float, h: float, sides := 10, smooth := true, cap := true, turn := 0.0) -> Kit:
	var lean := (r0 - r1) / maxf(h, 0.001)
	if fine and smooth: sides = clampi(sides * 2, 10, 28)
	for i in sides:
		var a := TAU * i / sides + turn; var b := TAU * (i + 1) / sides + turn
		var da := Vector3(cos(a), 0, sin(a)); var db := Vector3(cos(b), 0, sin(b))
		var a0 := p + da * r0; var b0 := p + db * r0; var a1 := p + da * r1 + Vector3(0, h, 0); var b1 := p + db * r1 + Vector3(0, h, 0)
		if smooth:
			var na := (da + Vector3(0, lean, 0)).normalized(); var nb := (db + Vector3(0, lean, 0)).normalized()
			var arc := TAU * maxf(r0, r1) / sides
			if r1 <= 0.001:
				if fine: _tri_s(b0, a0, a1, nb, na, (na + nb).normalized(), Vector2((i + 1) * arc, h), Vector2(i * arc, h), Vector2((i + 0.5) * arc, 0))
				else: tri(b0, a0, a1)
			elif r0 <= 0.001: tri(a1, b1, a0)
			elif fine: quad_s(b0, a0, a1, b1, nb, na, na, nb, Vector2((i + 1) * arc, 0), Vector2(i * arc, h)) # so that the picture goes on from side to side
			else: quad_s(b0, a0, a1, b1, nb, na, na, nb, Vector2(i * arc, 0), Vector2((i + 1) * arc, h))
		else:
			if r1 <= 0.001: tri(b0, a0, a1)
			else: quad(b0, a0, a1, b1)
		if cap and r1 > 0.001: tri(p + Vector3(0, h, 0), b1, a1)
	return self

func ball(p: Vector3, r: float, rings := 6, sides := 10, squash := 1.0, from := 0.0, to := 1.0) -> Kit:
	if fine:
		if pat == 10 and rings <= 4:
			_stone(p, r, squash)
			return self
		rings = clampi(rings * 2, 4, 12)
		sides = clampi(sides * 2, 8, 24)
	var k := Vector3(r, r * squash, r); var inv := Vector3(1, 1.0 / maxf(squash, 0.01), 1); var row: Array[PackedVector3Array] = []
	for j in rings + 1:
		var t := PI * lerpf(from, to, float(j) / rings); var a := PackedVector3Array()
		for i in sides + 1: var q := TAU * i / sides; a.append(Vector3(sin(t) * cos(q), cos(t), sin(t) * sin(q)))
		row.append(a)
	for j in rings:
		var top := j == 0 and from <= 0.0; var end := j == rings - 1 and to >= 1.0
		for i in sides:
			var p0 := row[j][i]; var p1 := row[j][i + 1]; var p2 := row[j + 1][i + 1]; var p3 := row[j + 1][i]
			var u0 := Vector2(i, j) * r * 0.9; var u1 := Vector2(i + 1, j + 1) * r * 0.9
			if top: _tri_s(p + p2 * k, p + p3 * k, p + p0 * k, p2 * inv, p3 * inv, p0 * inv, u1, Vector2(u0.x, u1.y), u0)
			elif end: _tri_s(p + p2 * k, p + p0 * k, p + p1 * k, p2 * inv, p0 * inv, p1 * inv, u1, u0, Vector2(u1.x, u0.y))
			else: quad_s(p + p2 * k, p + p3 * k, p + p0 * k, p + p1 * k, p2 * inv, p3 * inv, p0 * inv, p1 * inv, Vector2(u1.x, u0.y) if fine else u0, Vector2(u0.x, u1.y) if fine else u1)
	return self

func _tri_s(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ua: Vector2, ub: Vector2, ud: Vector2) -> void:
	var q := xf.basis
	a = xf * a; na = (q * na).normalized(); _v(a, na, ua); _v(xf * d, (q * nd).normalized(), ud); _v(xf * b, (q * nb).normalized(), ub); _v(a, na, ua)

## A roof with a ridge along x. Overhang is included in s.
func gable(p: Vector3, s: Vector3, wall: Variant = null) -> Kit:
	var x0 := p.x - s.x * 0.5; var x1 := p.x + s.x * 0.5; var y1 := p.y + s.y; var z0 := p.z - s.z * 0.5; var z1 := p.z + s.z * 0.5
	quad(Vector3(x0, p.y, z1), Vector3(x1, p.y, z1), Vector3(x1, y1, p.z), Vector3(x0, y1, p.z))
	quad(Vector3(x1, p.y, z0), Vector3(x0, p.y, z0), Vector3(x0, y1, p.z), Vector3(x1, y1, p.z))
	var keep := col; var kp := pat
	if wall != null: paint(wall, pat)
	tri(Vector3(x1, p.y, z1), Vector3(x1, p.y, z0), Vector3(x1, y1, p.z)); tri(Vector3(x0, p.y, z0), Vector3(x0, p.y, z1), Vector3(x0, y1, p.z))
	col = keep; pat = kp
	return self

## A roof with four slopes. top: how much of the footprint is left flat at the top, 0 = a point.
func hip(p: Vector3, s: Vector3, top := 0.0) -> Kit:
	var a := [Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]
	var h := Vector3(s.x * 0.5, 0, s.z * 0.5); var up := Vector3(0, s.y, 0)
	for i in 4:
		var q: Vector3 = p + a[i] * h; var r: Vector3 = p + a[(i + 1) % 4] * h
		if top <= 0.0: tri(q, r, p + up)
		else: quad(q, r, p + up + a[(i + 1) % 4] * h * top, p + up + a[i] * h * top)
	if top > 0.0: quad(p + up + a[0] * h * top, p + up + a[1] * h * top, p + up + a[2] * h * top, p + up + a[3] * h * top)
	return self

## A pole or beam between two points.
func beam(a: Vector3, b: Vector3, r: float, sides := 4, r1 := -1.0) -> Kit:
	var d := b - a; var l := d.length()
	if l < 0.0001: return self
	d /= l
	var side := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized(); var up := side.cross(d)
	if r1 < 0.0: r1 = r
	if fine and not (sides <= 4 and pat in SAWN):
		sides = 6 if r < 0.02 else (8 if r < 0.05 else 12)
		var round_ := maxf(r, r1) * TAU / sides
		for i in sides:
			var t := TAU * i / sides; var t2 := TAU * (i + 1) / sides; var o0 := side * cos(t) + up * sin(t); var o1 := side * cos(t2) + up * sin(t2)
			quad_s(a + o1 * r, a + o0 * r, b + o0 * r1, b + o1 * r1, o1, o0, o0, o1, Vector2((i + 1) * round_, 0), Vector2(i * round_, l))
		return self
	for i in sides:
		var t := TAU * i / sides + PI / sides; var t2 := TAU * (i + 1) / sides + PI / sides
		var o0 := side * cos(t) + up * sin(t); var o1 := side * cos(t2) + up * sin(t2)
		if sides <= 4: quad(a + o1 * r, a + o0 * r, b + o0 * r1, b + o1 * r1)
		else: quad_s(a + o1 * r, a + o0 * r, b + o0 * r1, b + o1 * r1, o1, o0, o0, o1)
	return self

const SAWN := [2, 3, 9, 10, 11]       # timber and stone stay square
## A stone, no two sides the same.
func _stone(p: Vector3, r: float, squash: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var odd := p.x * 7.3 + p.z * 11.7 + r * 31.0
	for j in 7:
		var t := PI * j / 6.0
		var a := PackedVector3Array()
		for i in 11:
			var q := TAU * (i % 10) / 10.0
			var d := Vector3(sin(t) * cos(q), cos(t), sin(t) * sin(q))
			var far := 1.0 + 0.16 * sin(d.x * 3.1 + odd) * cos(d.z * 3.7 - odd * 1.3) + 0.10 * sin(d.y * 5.3 + d.x * 6.1 + odd * 2.1) + 0.06 * cos(d.z * 9.0 + odd)
			a.append(p + d * Vector3(r, r * squash, r) * far)
		rows.append(a)
	var n_of := func(j: int, i: int) -> Vector3:
		var along := rows[j][(i + 1) % 10] - rows[j][(i + 9) % 10]
		var down := rows[mini(j + 1, 6)][i % 10] - rows[maxi(j - 1, 0)][i % 10]
		var o := along.cross(down)
		return o.normalized() if o.length() > 0.00001 and j > 0 and j < 6 else (Vector3.UP if j < 3 else Vector3.DOWN)
	for j in 6:
		for i in 10:
			var u0 := Vector2(i * r * 0.62, j * r * 0.52); var u1 := Vector2((i + 1) * r * 0.62, (j + 1) * r * 0.52)
			quad_s(rows[j + 1][i + 1], rows[j + 1][i], rows[j][i], rows[j][i + 1], n_of.call(j + 1, i + 1), n_of.call(j + 1, i), n_of.call(j, i), n_of.call(j, i + 1), Vector2(u1.x, u0.y), Vector2(u0.x, u1.y))

## A flat ring lying down, for rims, decks and pools.
func ring(p: Vector3, r0: float, r1: float, sides := 16, h := 0.0) -> Kit:
	if fine: sides = clampi(sides * 2, 12, 40)
	for i in sides:
		var a := TAU * i / sides; var b := TAU * (i + 1) / sides
		var da := Vector3(cos(a), 0, sin(a)); var db := Vector3(cos(b), 0, sin(b)); var up := Vector3(0, h, 0)
		if r0 <= 0.001: tri(p + up, p + db * r1 + up, p + da * r1 + up)
		else: quad(p + db * r1 + up, p + da * r1 + up, p + da * r0 + up, p + db * r0 + up)
		if h > 0.0:
			quad(p + db * r1, p + da * r1, p + da * r1 + up, p + db * r1 + up)
			if r0 > 0.001: quad(p + da * r0, p + db * r0, p + db * r0 + up, p + da * r0 + up)
	return self

## A shape in x and y pushed out along z, both sides closed. Points go anticlockwise.
func slab(pts: PackedVector2Array, z0: float, z1: float) -> Kit:
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		var a := pts[idx[i]]; var b := pts[idx[i + 1]]; var d := pts[idx[i + 2]]
		if (b - a).cross(d - a) < 0: var t := b; b = d; d = t
		tri(Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(d.x, d.y, z1)); tri(Vector3(b.x, b.y, z0), Vector3(a.x, a.y, z0), Vector3(d.x, d.y, z0))
	for i in pts.size():
		var a := pts[i]; var b := pts[(i + 1) % pts.size()]
		quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1))
	return self

## Everything from another kit, moved.
func add(o: Kit, t := Transform3D.IDENTITY) -> Kit:
	var m := xf * t
	v.append_array(m * o.v); n.append_array(Transform3D(m.basis.orthonormalized(), Vector3.ZERO) * o.n)
	c.append_array(o.c); u.append_array(o.u); w.append_array(o.w)
	return self

func empty() -> bool: return v.is_empty() and sv.is_empty()

## Which corners make the two triangles of every face, for so many faces. Always the same, so the list only ever grows.
static var _order := PackedInt32Array()
static func order(faces: int, from := 0) -> PackedInt32Array:
	var have := _order.size() / 6
	if have < faces:
		var to := maxi(faces, maxi(4096, have * 2)); _order.resize(to * 6); var k := have * 6
		for q in range(have * 4, to * 4, 4): _order[k] = q; _order[k + 1] = q + 1; _order[k + 2] = q + 2; _order[k + 3] = q; _order[k + 4] = q + 3; _order[k + 5] = q + 1; k += 6
	return _order.slice(from * 6, faces * 6)

func mesh(into: ArrayMesh = null) -> ArrayMesh:
	var m := into if into else ArrayMesh.new()
	if empty(): return m
	var a := []; a.resize(Mesh.ARRAY_MAX)
	if not sv.is_empty(): # the long shapes come first, and end at a whole number of faces
		while sv.size() % 4: sv.append(sv[-1]); sn.append(sn[-1]); sc.append(sc[-1]); su.append(su[-1]); sw.append(sw[-1])
		var from := sv.size() / 4
		a[Mesh.ARRAY_VERTEX] = sv + v; a[Mesh.ARRAY_NORMAL] = sn + n; a[Mesh.ARRAY_COLOR] = sc + c; a[Mesh.ARRAY_TEX_UV] = su + u; a[Mesh.ARRAY_TEX_UV2] = sw + w; a[Mesh.ARRAY_INDEX] = si + order(from + v.size() / 4, from)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = w; a[Mesh.ARRAY_INDEX] = order(v.size() / 4)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
