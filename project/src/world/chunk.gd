class_name Chunk
extends Node3D
## One 16 x 16 piece of the drawn world: ground, water, and everything that stands still on it, joined into as few meshes as possible.

const S := Land.PLOT
const STEP := Land.STEP
var cx := 0
var cy := 0
var ground := MeshInstance3D.new()
var pool := MeshInstance3D.new()
var decor := MeshInstance3D.new()
var dirty_ground := true
var dirty_decor := true
# from a seat, see Real
var rough := true                    # it has no finer shapes yet
var fine: MeshInstance3D = null
var plants := {}                     # which plant -> where all of them stand, see Green.note()
var holes := []                      # where tracks go into the ground, see carve()
var _whole: Mesh = null              # the ground without them

func setup(x: int, y: int, mats: Dictionary) -> void:
	cx = x; cy = y; position = Vector3(x * S, 0, y * S)
	ground.material_override = mats.ground; pool.material_override = mats.water; decor.material_override = mats.solid
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground); add_child(pool); add_child(decor)

func build_ground(L: Land) -> void:
	dirty_ground = false; holes = []; _whole = null
	var N := Land.N; var ox := cx * S; var oy := cy * S; var h := L.h; var kind := L.kind; var water := L.water
	var q: Array[Vector4i] = []; q.resize((S + 1) * (S + 1))
	for y in S + 1:
		for x in S + 1:
			if ox + x < N and oy + y < N: q[y * (S + 1) + x] = L.corners(ox + x, oy + y)
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array(); var w := PackedVector2Array()
	var top := S * S * 6; v.resize(top); n.resize(top); c.resize(top); u.resize(top); w.resize(top)
	var i := 0
	var wv := PackedVector3Array(); var wc := PackedColorArray(); var wu := PackedVector2Array()
	for y in S:
		for x in S:
			var tx := ox + x; var ty := oy + y; var a := q[y * (S + 1) + x]; var t := ty * N + tx; var k := kind[t]
			var mine := 1.0 if L.own[Land.plot_of(tx, ty)] == 1 else 0.0
			var p0 := Vector3(x, a.x * STEP, y); var p1 := Vector3(x + 1, a.y * STEP, y); var p2 := Vector3(x + 1, a.z * STEP, y + 1); var p3 := Vector3(x, a.w * STEP, y + 1)
			var pair := Vector2(k, k); var w0 := 0.0; var w1 := 0.0; var w2 := 0.0; var w3 := 0.0
			if k < Land.PAVE and tx > 0 and ty > 0 and tx < N - 1 and ty < N - 1: # a different soil next door creeps in from the shared corners
				var o := k; var a1 := kind[t - N]; var a2 := kind[t + 1]; var a3 := kind[t + N]; var a4 := kind[t - 1]; var b1 := kind[t - N - 1]; var b2 := kind[t - N + 1]; var b3 := kind[t + N + 1]; var b4 := kind[t + N - 1]
				for g in [a1, a2, a3, a4, b1, b2, b3, b4]: if g != k and g < Land.PAVE: o = g; break
				if o != k:
					pair.y = o; w0 = 0.25 * (int(a4 == o) + int(b1 == o) + int(a1 == o)); w1 = 0.25 * (int(a1 == o) + int(b2 == o) + int(a2 == o)); w2 = 0.25 * (int(a2 == o) + int(b3 == o) + int(a3 == o)); w3 = 0.25 * (int(a3 == o) + int(b4 == o) + int(a4 == o))
			var tone := Color(0, 0, 0, mine)
			if absi(a.x - a.z) > absi(a.y - a.w):
				var na := (p1 - p3).cross(p0 - p3).normalized(); var nb := (p2 - p3).cross(p1 - p3).normalized()
				v[i] = p3; v[i + 1] = p0; v[i + 2] = p1; v[i + 3] = p3; v[i + 4] = p1; v[i + 5] = p2
				w[i] = Vector2(0, w3); w[i + 1] = Vector2(0, w0); w[i + 2] = Vector2(0, w1); w[i + 3] = Vector2(0, w3); w[i + 4] = Vector2(0, w1); w[i + 5] = Vector2(0, w2)
				for j in 3: n[i + j] = na; n[i + 3 + j] = nb
			else:
				var na := (p2 - p0).cross(p1 - p0).normalized(); var nb := (p3 - p0).cross(p2 - p0).normalized()
				v[i] = p0; v[i + 1] = p1; v[i + 2] = p2; v[i + 3] = p0; v[i + 4] = p2; v[i + 5] = p3
				w[i] = Vector2(0, w0); w[i + 1] = Vector2(0, w1); w[i + 2] = Vector2(0, w2); w[i + 3] = Vector2(0, w0); w[i + 4] = Vector2(0, w2); w[i + 5] = Vector2(0, w3)
				for j in 3: n[i + j] = na; n[i + 3 + j] = nb
			for j in 6: c[i + j] = tone; u[i + j] = pair
			i += 6
			# cut sides towards +x and +z
			var e: Vector4i = q[y * (S + 1) + x + 1] if tx + 1 < N else Vector4i.ZERO
			if a.y != e.x or a.z != e.w: _side(wv, wc, wu, k, Vector2(x + 1, y + 1), Vector2(x + 1, y), a.z, a.y, e.w, e.x, mine, L, tx + 1, ty)
			e = q[(y + 1) * (S + 1) + x] if ty + 1 < N else Vector4i.ZERO
			if a.w != e.x or a.z != e.y: _side(wv, wc, wu, k, Vector2(x, y + 1), Vector2(x + 1, y + 1), a.w, a.z, e.x, e.y, mine, L, tx, ty + 1)
			if tx == 0: _side(wv, wc, wu, k, Vector2(x, y), Vector2(x, y + 1), a.x, a.w, 0, 0, mine, L, -1, ty)
			if ty == 0: _side(wv, wc, wu, k, Vector2(x + 1, y), Vector2(x, y), a.y, a.x, 0, 0, mine, L, tx, -1)
	if not wv.is_empty():
		v.append_array(wv); c.append_array(wc); u.append_array(wu)
		for j in range(0, wv.size(), 3):
			var nn := (wv[j + 2] - wv[j]).cross(wv[j + 1] - wv[j]).normalized()
			for m in 3: n.append(nn); w.append(Vector2(1, 0))
	ground.mesh = _mesh(v, n, c, u, w)
	var level := true # flat land throws no shadow
	for a in q: if a.x != q[0].x or a.y != a.x or a.z != a.x or a.w != a.x: level = false; break
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if level else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_build_pool(L, water, h)

# a wall between two tiles that do not meet. hi/lo: levels at both ends for this tile and for its neighbour
func _side(v: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array, kind: int, a: Vector2, b: Vector2, ha: int, hb: int, la: int, lb: int, mine: float, L: Land, nx: int, ny: int) -> void:
	if ha < la or hb < lb: # the neighbour is higher: turn it round
		var t := a; a = b; b = t
		var h0 := ha; var h1 := hb; ha = lb; hb = la; la = h1; lb = h0
		mine = 1.0 if L.owned(nx, ny) else 0.0; kind = L.kind[ny * Land.N + nx] if Land.inside(nx, ny) else 0
	var a1 := Vector3(a.x, ha * STEP, a.y); var b1 := Vector3(b.x, hb * STEP, b.y); var a0 := Vector3(a.x, la * STEP, a.y); var b0 := Vector3(b.x, lb * STEP, b.y)
	var da := (ha - la) * STEP / 40.0; var db := (hb - lb) * STEP / 40.0
	if hb > lb: v.append(a0); v.append(b1); v.append(b0); c.append(Color(da, 0, 0, mine)); c.append(Color(0, 0, 0, mine)); c.append(Color(db, 0, 0, mine))
	var stone := Vector2(1.0 if kind == Land.ROCK or kind == Land.SNOW else 0.0, 1.0 if kind == Land.SNOW else 0.0)
	if hb > lb: for j in 3: u.append(stone)
	if ha > la: for j in 3: u.append(stone)
	if ha > la: v.append(a0); v.append(a1); v.append(b1); c.append(Color(da, 0, 0, mine)); c.append(Color(0, 0, 0, mine)); c.append(Color(0, 0, 0, mine))

func _build_pool(L: Land, water: PackedByteArray, h: PackedByteArray) -> void:
	var N := Land.N; var ox := cx * S; var oy := cy * S; var v := PackedVector3Array(); var c := PackedColorArray()
	for y in S:
		for x in S:
			var t := (oy + y) * N + ox + x; var lv := water[t]
			if lv == 0: continue
			var cs := []
			for k in 4: # each corner: does dry land touch it, and how deep is it
				var px: int = ox + x + (1 if k == 1 or k == 2 else 0); var py: int = oy + y + (1 if k >= 2 else 0); var dry := 0.0; var deep := 0.0
				for j in 4:
					var qx := clampi(px - (j & 1), 0, N - 1); var qy := clampi(py - (j >> 1), 0, N - 1); var o := qy * N + qx
					if water[o] <= h[o]: dry = 1.0
					deep += maxf(0.0, lv - h[o])
				cs.append(Color(dry, clampf(deep / 22.0, 0, 1), 0))
			var yy := lv * STEP - 0.14; var p0 := Vector3(x, yy, y); var p1 := Vector3(x + 1, yy, y); var p2 := Vector3(x + 1, yy, y + 1); var p3 := Vector3(x, yy, y + 1)
			if absf(cs[0].r + cs[2].r - cs[1].r - cs[3].r) > 0.5 and cs[0].r + cs[2].r > cs[1].r + cs[3].r: v.append_array([p0, p1, p3, p1, p2, p3]); c.append_array([cs[0], cs[1], cs[3], cs[1], cs[2], cs[3]])
			else: v.append_array([p0, p1, p2, p0, p2, p3]); c.append_array([cs[0], cs[1], cs[2], cs[0], cs[2], cs[3]])
	if v.is_empty(): pool.mesh = null; return
	var n := PackedVector3Array(); n.resize(v.size()); n.fill(Vector3.UP)
	pool.mesh = _mesh(v, n, c, PackedVector2Array(), PackedVector2Array())

func _mesh(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, u: PackedVector2Array, w: PackedVector2Array) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c
	if u.size() == v.size(): a[Mesh.ARRAY_TEX_UV] = u
	if w.size() == v.size(): a[Mesh.ARRAY_TEX_UV2] = w
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## Wild trees and every still thing the park has put here.
func build_decor(L: Land, extra: Kit) -> void:
	dirty_decor = false
	var k := Kit.new()
	wild(L, func(id: int, variant: int, at: Transform3D) -> void: k.add(Nature.plant(id, variant), at))
	if extra: k.add(extra)
	decor.mesh = null if k.empty() else k.mesh()

## Tells about every wild plant here: which one, which of its shapes, and where.
func wild(L: Land, tell: Callable) -> void:
	var ox := cx * S; var oy := cy * S; var N := Land.N
	for y in S:
		for x in S:
			var t := (oy + y) * N + ox + x; var id := L.tree[t]
			if id == 0: continue
			var r := (tx_hash(ox + x, oy + y)); var px := x + 0.5 + ((r & 15) - 7.5) * 0.028; var pz := y + 0.5 + (((r >> 4) & 15) - 7.5) * 0.028; var s := 1.0 + ((r >> 8) & 15) * 0.026
			tell.call(id - 1, (r >> 12) & 3, Transform3D(Basis(Vector3.UP, (r >> 14) * 0.8).scaled(Vector3(s, s, s)), Vector3(px, L.ground(ox + px, oy + pz), pz)))

## The same things for somebody who sits right beside them: finer shapes, and the plants as a list for Green.
func detail(p: Park) -> void:
	rough = false
	plants = {}
	var note := func(id: int, variant: int, at: Transform3D) -> void: Green.note(plants, id, variant, Transform3D(at.basis, at.origin + position))
	Kit.fine = true
	var k := Kit.new()
	Paving.build(k, p, cx * S, cy * S, note)
	Paving.gardens(k, p, cx * S, cy * S, note)
	DigView.banks(k, p, cx * S, cy * S, note)
	Kit.fine = false
	wild(p.land, note)
	if fine == null:
		fine = MeshInstance3D.new()
		fine.material_override = decor.material_override
		add_child(fine)
	fine.mesh = null if k.empty() else k.mesh()
	decor.visible = false
func plain() -> void:
	if fine: fine.queue_free()
	fine = null
	carve([])
	rough = true
	plants = {}
	decor.visible = true

## Cuts the way of tracks out of the ground. boxes: [where, half its size]. See TrackMesh.room().
func carve(boxes: Array) -> void:
	if boxes == holes: return
	holes = boxes
	if _whole == null: _whole = ground.mesh
	ground.mesh = _whole
	if boxes.is_empty() or _whole == null:
		_whole = null
		return
	var near := {}
	var cut := []
	for q: Array in boxes:
		var t: Transform3D = q[0]
		t.origin -= position
		cut.append([t.affine_inverse(), q[1]])
		var far: Vector3 = t.basis.x.abs() * q[1].x + t.basis.y.abs() * q[1].y + t.basis.z.abs() * q[1].z
		for y in range(maxi(0, floori(t.origin.z - far.z)), mini(S - 1, floori(t.origin.z + far.z)) + 1):
			for x in range(maxi(0, floori(t.origin.x - far.x)), mini(S - 1, floori(t.origin.x + far.x)) + 1): near[y * S + x] = 1
	var a := _whole.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var w: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var o := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array()]
	for i in range(0, v.size(), 3):
		if i >= S * S * 6 or near.has(i / 6): _split(o, cut, n[i], u[i], [v[i], v[i + 1], v[i + 2]], [c[i], c[i + 1], c[i + 2]], [w[i], w[i + 1], w[i + 2]], 0)
		else:
			for j in range(i, i + 3):
				o[0].append(v[j])
				o[1].append(n[j])
				o[2].append(c[j])
				o[3].append(u[j])
				o[4].append(w[j])
	ground.mesh = _mesh(o[0], o[1], o[2], o[3], o[4])
# keeps what lies outside of all boxes, in ever smaller pieces along their edges
func _split(o: Array, boxes: Array, n: Vector3, u: Vector2, p: Array, c: Array, w: Array, deep: int) -> void:
	var mid: Vector3 = (p[0] + p[1] + p[2]) / 3.0
	var r := maxf(mid.distance_to(p[0]), maxf(mid.distance_to(p[1]), mid.distance_to(p[2])))
	var some := []
	for q: Array in boxes:
		var x: Transform3D = q[0]
		var s: Vector3 = q[1]
		var m := (x * mid).abs()
		if m.x > s.x + r or m.y > s.y + r or m.z > s.z + r: continue
		var all := true
		for i in 3:
			var e: Vector3 = (x * p[i]).abs()
			if e.x > s.x or e.y > s.y or e.z > s.z:
				all = false
				break
		if all: return
		some.append(q)
	if some.is_empty() or deep >= 14 or r < 0.075:
		for q: Array in some:
			var m: Vector3 = (q[0] * mid).abs()
			if m.x <= q[1].x and m.y <= q[1].y and m.z <= q[1].z: return
		for i in 3:
			o[0].append(p[i])
			o[1].append(n)
			o[2].append(c[i])
			o[3].append(u)
			o[4].append(w[i])
		return
	var i := 0 # halve the longest side
	var l := 0.0
	for j in 3:
		var d: float = p[j].distance_squared_to(p[(j + 1) % 3])
		if d > l:
			l = d
			i = j
	var j := (i + 1) % 3
	var k := (i + 2) % 3
	var pm: Vector3 = (p[i] + p[j]) * 0.5
	var cm: Color = c[i].lerp(c[j], 0.5)
	var wm: Vector2 = (w[i] + w[j]) * 0.5
	_split(o, some, n, u, [p[i], pm, p[k]], [c[i], cm, c[k]], [w[i], wm, w[k]], deep + 1)
	_split(o, some, n, u, [pm, p[j], p[k]], [cm, c[j], c[k]], [wm, w[j], w[k]], deep + 1)

static func tx_hash(x: int, y: int) -> int:
	var q := (x * 73856093) ^ (y * 19349663); q = (q ^ (q >> 13)) * 1274126177; return (q ^ (q >> 16)) & 0x1ffff
