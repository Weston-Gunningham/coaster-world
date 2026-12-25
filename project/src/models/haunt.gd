class_name Haunt
extends Node3D
## What waits inside Creaky Manor, for those who ride along: through the hall, down into the cellar, past the crypt, the ballroom and the witch's kitchen, and up through the tower again.
## The rooms look inwards only and lie below the ground, so nobody sees them from outside. They bring their own light, baked into the colours.

# x, floor, z, half as wide, height, how round the ceiling is, how fast, which way one looks (degrees, left is more)
const WAY := [
	[-0.15, 0.060, 1.22, 0.20, 0.60, 0.0, 0.5, 0], [-0.15, 0.095, 0.95, 0.20, 0.60, 0.0, 0.6, 0], [-0.15, 0.150, 0.72, 0.18, 0.56, 0.0, 0.7, 0],
	[-0.15, 0.150, 0.545, 0.180, 0.555, 0.0, 0.8, 0], [-0.15, 0.150, 0.34, 0.42, 0.98, 0.1, 0.7, 14], [-0.15, 0.150, 0.08, 0.54, 1.12, 0.1, 0.6, -12], [-0.15, 0.125, -0.14, 0.44, 0.98, 0.1, 0.9, 0], # 6: the end of the hall
	[-0.15, -0.110, -0.46, 0.28, 0.62, 0.5, 1.9, 0], [-0.16, -0.470, -0.86, 0.27, 0.52, 0.8, 2.3, 0], [-0.30, -0.740, -1.13, 0.26, 0.50, 1.0, 1.6, 0], # 9: the cellar
	[-0.68, -0.810, -1.20, 0.25, 0.52, 1.0, 1.1, 0], [-1.12, -0.830, -1.18, 0.25, 0.54, 1.0, 1.0, 10], [-1.45, -0.840, -0.92, 0.30, 0.58, 1.0, 0.9, 0], [-1.50, -0.840, -0.45, 0.38, 0.64, 1.0, 0.7, 28], # 13: the crypt
	[-1.50, -0.840, 0.10, 0.40, 0.66, 1.0, 0.6, 34], [-1.44, -0.840, 0.58, 0.36, 0.62, 1.0, 0.9, 0], [-1.10, -0.870, 0.93, 0.42, 0.70, 0.4, 0.9, 0], [-0.55, -0.890, 0.98, 0.47, 0.74, 0.3, 0.7, 12], # 17: the ballroom
	[0.00, -0.890, 0.96, 0.46, 0.74, 0.3, 0.7, -10], [0.42, -0.860, 0.72, 0.33, 0.60, 0.8, 1.0, 0], [0.56, -0.840, 0.25, 0.32, 0.58, 1.0, 0.8, -26], [0.56, -0.840, -0.30, 0.32, 0.58, 1.0, 0.7, -30], # 21: the kitchen
	[0.60, -0.840, -0.82, 0.27, 0.52, 1.0, 1.1, 0], [0.78, -0.835, -1.12, 0.25, 0.50, 1.0, 1.1, 0], [1.05, -0.800, -1.16, 0.24, 0.50, 1.0, 1.1, 0], [1.25, -0.690, -0.90, 0.24, 0.50, 1.0, 1.1, 0], # 25: up through the tower
	[1.28, -0.350, -0.50, 0.23, 0.52, 0.8, 1.1, 0], [1.28, 0.000, -0.18, 0.20, 0.54, 0.5, 1.0, 0], [1.28, 0.075, -0.012, 0.165, 0.515, 0.0, 1.0, 0],
	[1.25, 0.065, 0.30, 0.20, 0.60, 0.0, 1.0, 0], [1.02, 0.060, 0.62, 0.20, 0.60, 0.0, 0.9, 0], [0.62, 0.060, 1.02, 0.20, 0.60, 0.0, 0.8, 0], [0.20, 0.060, 1.27, 0.20, 0.60, 0.0, 0.6, 0]]
const IN := 3                        # the door is at this point of the way,
const OUT := 28                      # and this one is the way out
const HOLES := [Rect2(-0.46, -1.02, 0.62, 0.84), Rect2(1.03, -0.93, 0.50, 0.86)] # where one goes down through the ground, and where one comes up again
const PARTS := 9                     # so many steps from one point to the next
const GAP := 1.02                    # from car to car
const INK := "#191622"
const GOLD := "#d9a648"
const METAL := 21
const PAD := 30

static var _at := PackedVector3Array()   # the way in small steps
static var _far := PackedFloat32Array()  # how far each of them is from the start
static var _when := PackedFloat32Array() # and when one is there, 0 to 1
static var _more: Array[PackedFloat32Array] = [] # the other five numbers of each step
static var _whole := 0.0                 # how long it is
var _lights := []                        # where, colour, how strong
var _flames: Array[Vector3] = []
var _fire: MultiMesh = null
var _cars: MultiMesh = null              # those outside,
var _dim: MultiMesh = null               # and those in the house
var _ghosts: Array[MeshInstance3D] = []
var _doors: Array[MeshInstance3D] = []
var _lid: MeshInstance3D = null
var _bones: MeshInstance3D = null
var _spider: MeshInstance3D = null
var _q := 0.0                            # where we are, in steps
var _todo: Array[Callable] = []          # what is still to be made, see grow()
var _until := 0
var _corner := 0                         # its light is worked out next
var _reach := {}                         # half a tile of the house -> the lamps that shine there

static func _plan() -> void:
	if not _at.is_empty(): return
	var n := WAY.size()
	var t := 0.0
	var far := 0.0
	for c in 5: _more.append(PackedFloat32Array())
	for i in n:
		for s in PARTS:
			var f := float(s) / PARTS
			var q := []
			for c in 8: q.append(cubic_interpolate(WAY[i][c], WAY[(i + 1) % n][c], WAY[(i + n - 1) % n][c], WAY[(i + 2) % n][c], f))
			var p := Vector3(q[0], q[1], q[2])
			if not _at.is_empty():
				far += p.distance_to(_at[-1])
				t += p.distance_to(_at[-1]) / q[6]
			_at.append(p)
			_far.append(far)
			_when.append(t)
			for c in 5: _more[c].append(q[3 + c])
	_whole = far + _at[0].distance_to(_at[-1])
	t += _at[0].distance_to(_at[-1]) / WAY[0][6]
	for i in _when.size(): _when[i] /= t
## The way at step q: y is up, z ahead, on the floor in the middle.
static func way(q: float, tilt := true) -> Transform3D:
	_plan()
	var n := _at.size()
	q = fposmod(q, n)
	var i := int(q)
	var p := _at[i].lerp(_at[(i + 1) % n], q - i)
	var a := q - 1.6
	var b := q + 1.6
	var d := _at[posmod(floori(b), n)].lerp(_at[posmod(floori(b) + 1, n)], b - floorf(b)) - _at[posmod(floori(a), n)].lerp(_at[posmod(floori(a) + 1, n)], a - floorf(a))
	if not tilt: d.y = 0.0
	d = d.normalized()
	var x := Vector3.UP.cross(d).normalized()
	return Transform3D(Basis(x, d.cross(x), d), p)
static func _of(c: int, q: float) -> float:
	var n := _at.size()
	var i := posmod(floori(q), n)
	return lerpf(_more[c][i], _more[c][(i + 1) % n], q - floorf(q))
static func _find(list: PackedFloat32Array, x: float) -> float:
	var i := clampi(list.bsearch(x) - 1, 0, list.size() - 2)
	return i + clampf((x - list[i]) / maxf(list[i + 1] - list[i], 0.00001), 0.0, 1.0)

func setup(cols: Array[Color], mat: Material) -> Haunt:
	_plan()
	var k := Kit.new()
	_todo.append(_shine)
	for i in range(IN, OUT, 5): _todo.append(_rooms.bind(k, cols, i * PARTS, mini(i + 5, OUT) * PARTS))
	_todo.append_array([_hall.bind(k), _crypt.bind(k), _ballroom.bind(k, cols), _kitchen.bind(k), _bake.bind(k), func() -> void: _add(k, mat), _doors_and_ghosts.bind(mat), _bones_and_cars.bind(cols, mat)])
	return self
## Makes some of it, until that time. True when the house is ready: a hundred thousand corners with the light of all lamps are too much for one picture.
func grow(until: int) -> bool:
	_until = until
	while not _todo.is_empty():
		var more: Variant = _todo[0].call()
		if not (more is bool and more): _todo.pop_front()
		if Time.get_ticks_usec() > until: break
	return _todo.is_empty()
func _doors_and_ghosts(mat: Material) -> void:
	var d := Kit.new() # the two leaves of a door, seen from both sides
	d.paint("#6b3b2c", 9).box(Vector3(0.0885, 0, 0), Vector3(0.175, 0.55, 0.016), false)
	d.paint(GOLD, METAL).ball(Vector3(0.155, 0.27, 0.014), 0.010, 3, 6).ball(Vector3(0.155, 0.27, -0.014), 0.010, 3, 6)
	for y: float in [0.09, 0.45]: d.box(Vector3(0.055, y, 0), Vector3(0.11, 0.014, 0.022), false)
	for i in 4: _doors.append(_add(d, mat))
	var g := _ghost()
	for i in 6: _ghosts.append(_add(g, mat))
func _bones_and_cars(cols: Array[Color], mat: Material) -> void:
	var l := Kit.new()
	_box_of_wood(l, 0.0, 0.035)
	_until = Time.get_ticks_usec() + 1000000
	_bake(l, Transform3D(Basis.IDENTITY, _wall(14.0 * PARTS, 1.0, 0.17).origin))
	_lid = _add(l, mat)
	var b := Kit.new()
	_skeleton(b)
	_bake(b, Transform3D(Basis.IDENTITY, _wall(14.0 * PARTS, 1.0, 0.20).origin))
	_bones = _add(b, mat)
	var s := Kit.new()
	s.paint("#2b2433", PAD, 0.0, -1.0).ball(Vector3.ZERO, 0.026, 4, 8).ball(Vector3(0, -0.012, 0.028), 0.014, 3, 6)
	for i in 8:
		var a := (i % 4 - 1.5) * 0.45 + (0.0 if i < 4 else PI)
		var o := Vector3(cos(a), 0, sin(a))
		Figure.limb(s, [o * 0.018, o * 0.055 + Vector3(0, 0.030, 0), o * 0.085 + Vector3(0, -0.030, 0)], [0.0042, 0.0034, 0.0016], 5)
	s.paint("#c9c4d8", 0, 0.5, -1.0).beam(Vector3.ZERO, Vector3(0, 0.6, 0), 0.0012, 3)
	s.paint("#ff5a3a", 0, 1.0, -1.0).ball(Vector3(-0.006, -0.010, 0.041), 0.0036, 2, 5).ball(Vector3(0.006, -0.010, 0.041), 0.0036, 2, 5)
	_spider = _add(s, mat)
	var f := Kit.new()
	f.paint("#ffd27a", 0, 1.0, -1.0)
	Figure.limb(f, [Vector3.ZERO, Vector3(0, 0.006, 0), Vector3(0, 0.014, 0), Vector3(0, 0.026, 0), Vector3(0, 0.040, 0)], [0.002, 0.0062, 0.0070, 0.0042, 0.0004], 7)
	_fire = _many(f, _flames.size(), mat)
	_cars = _many(_car(cols, 0.0), 6, mat)
	_dim = _many(_car(cols, 1.0), 6, mat)
func _add(k: Kit, mat: Material) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = k.mesh()
	o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	return o
func _many(k: Kit, n: int, mat: Material) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = k.mesh()
	m.instance_count = n
	for i in n: m.set_instance_transform(i, RideView.AWAY)
	var o := MultiMeshInstance3D.new()
	o.multimesh = m
	o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 6, 6))
	add_child(o)
	return m

# ---- light
func _lamp(p: Vector3, c: String, strong: float) -> void: _lights.append([p, Vector3(Color(c).r, Color(c).g, Color(c).b) * Vector3(Color(c).r, Color(c).g, Color(c).b), strong])
func _candle(t: Transform3D, strong := 0.8) -> void: # t: where it stands
	_flames.append(t.origin + Vector3(0, 0.062, 0))
	_lamp(t.origin + Vector3(0, 0.09, 0) + t.basis.z * 0.03, "#ffcf94", strong)
func _shine() -> void:
	_lamp(Vector3(-0.15, 0.95, 0.10), "#ffd6a0", 1.7)
	_lamp(Vector3(-0.15, 0.20, -0.62), "#5a78e0", 0.55)
	_lamp(_wall(14.0 * PARTS, 1.0, 0.26).origin, "#7dffb0", 1.1)
	_lamp(_mid(17.0, 0.56), "#ffdcae", 1.6)
	_lamp(_mid(18.3, 0.40), "#8fb4ff", 0.9)
	_lamp(_wall(20.6 * PARTS, -1.0, 0.26).origin, "#8dff5a", 1.5)
	_lamp(_mid(26.2, 0.40), "#ffd6a0", 0.8)
func _mid(point: float, h: float) -> Vector3: return way(point * PARTS, false).origin + Vector3(0, h, 0)
func glow(at: Vector3, n := Vector3.ZERO) -> Vector3:
	var l := Vector3(0.020, 0.020, 0.032)
	var c := Vector3i((at * 2.0).floor())
	if not _reach.has(c):
		var mid := (Vector3(c) + Vector3.ONE * 0.5) * 0.5
		_reach[c] = _lights.filter(func(q: Array) -> bool: return mid.distance_to(q[0]) < 1.74)
	for q: Array in _reach[c]:
		var to: Vector3 = q[0] - at
		var d := to.length_squared()
		if d > 1.7: continue
		var k: float = q[2] / (1.0 + d * 11.0) * (1.0 - d / 1.7)
		if n != Vector3.ZERO: k *= clampf(0.42 + 0.58 * n.dot(to / sqrt(maxf(d, 0.0001))), 0.05, 1.0)
		l += q[1] * k
	return l
## Gives every corner the light that falls on it. What shines already stays as it is. True when some have to wait for the next picture.
func _bake(k: Kit, here := Transform3D.IDENTITY) -> bool:
	var done := 0
	for q: Array in [["v", "n", "c", "w"], ["sv", "sn", "sc", "sw"]]:
		var v: PackedVector3Array = k.get(q[0])
		var n: PackedVector3Array = k.get(q[1])
		var c: PackedColorArray = k.get(q[2])
		var w: PackedVector2Array = k.get(q[3])
		var late := false
		for i in range(maxi(0, _corner - done), v.size()):
			if i % 256 == 0 and Time.get_ticks_usec() > _until:
				_corner = done + i
				late = true
				break
			if c[i].a < 0.5:
				w[i].y = -1.0
				continue
			var own := 1.0 - c[i].a
			var l := glow(here * v[i], here.basis * n[i]) + Vector3.ONE * own * 0.6
			c[i] = Color(c[i].r * minf(pow(l.x, 0.49), 1.15), c[i].g * minf(pow(l.y, 0.49), 1.15), c[i].b * minf(pow(l.z, 0.49), 1.15), 0.0)
			w[i].y = -1.0
		k.set(q[2], c)
		k.set(q[3], w)
		if late: return true
		done += v.size()
	_corner = 0
	return false

# ---- the rooms
## A place on the wall. side: 1 left, -1 right. z looks into the room.
func _wall(q: float, side: float, h: float, off := 0.0) -> Transform3D:
	var t := way(q, false)
	var z := t.basis.x * -side
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), t.origin + t.basis.x * side * (_of(0, q) - off) + Vector3(0, h, 0))
func _rows(q: int) -> PackedVector3Array: # the wall from the floor on the right over the ceiling to the floor on the left
	var t := way(q, false)
	var w := _of(0, q)
	var h := _of(1, q)
	var e := lerpf(0.30, 1.0, clampf(_of(2, q), 0.0, 1.0))
	var up := h * 0.62
	var o := PackedVector3Array([Vector3(-w, 0, 0), Vector3(-w, up * 0.40, 0), Vector3(-w, up * 0.42, 0), Vector3(-w, up, 0)])
	for i in range(1, 8):
		var a := PI * i / 8.0
		o.append(Vector3(-signf(cos(a)) * pow(absf(cos(a)), e) * w, up + pow(sin(a), e) * (h - up), 0))
	o.append_array([Vector3(w, up, 0), Vector3(w, up * 0.42, 0), Vector3(w, up * 0.40, 0), Vector3(w, 0, 0)])
	for i in o.size(): o[i] = t * o[i]
	return o
func _rooms(k: Kit, cols: Array[Color], from: int, to_: int) -> void:
	var a := cols[0]
	for q in range(from, to_):
		var one := _rows(q)
		var two := _rows(q + 1)
		var p := float(q) / PARTS
		var low: Array = ["#6b4030", 9, 1.5]    # below, above, ceiling, floor. The third is how much smaller the picture is
		var high: Array = [a.lerp(Color("#8a3a5a"), 0.35), 25, 6.0]
		var top: Array = [a.darkened(0.45), 0]
		var floor_: Array = ["#c9b8a8", 13]
		if p >= 6.4 and p < 12.4 or p >= 21.7:
			low = ["#9a94a8", 11, 2.2]
			high = ["#948ea4", 11, 2.2]
			top = ["#8a849a", 11, 2.2]
			floor_ = ["#8d8494", 12, 2.0]
		elif p >= 12.4 and p < 15.6:
			low = ["#8f88a0", 11, 1.6]
			high = ["#a29bb2", 11, 1.6]
			top = ["#8f88a0", 11, 1.6]
			floor_ = ["#a69cae", 12, 1.6]
		elif p >= 15.6 and p < 18.7:
			low = ["#7a4a34", 9, 1.5]
			high = ["#4c6296", 17, 7.0]
			top = ["#58648c", 14]
			floor_ = ["#d2c4d8", 13]
		elif p >= 18.7:
			low = ["#a87a66", 1, 1.8]
			high = ["#a07464", 1, 1.8]
			top = ["#94695c", 1, 1.8]
			floor_ = ["#9a8478", 12, 1.8]
		var x0 := _far[q]
		var x1 := _far[q + 1]
		var y := 0.0 # so far up the wall, here and one step on
		var z := 0.0
		for j in one.size() - 1:
			var m := low if j == 0 or j == one.size() - 2 else (high if j < 3 or j > one.size() - 5 else top)
			if (j == 1 or j == one.size() - 3): m = [low[0], 0]
			k.paint(m[0], m[1])
			var g: float = m[2] if m.size() > 2 else 1.0
			var to := y + one[j].distance_to(one[j + 1]) * g
			var tz := z + two[j].distance_to(two[j + 1]) * g
			var n0 := (one[j + 1] - one[j]).cross(two[j] - one[j]).normalized()
			k.quad_s(one[j], one[j + 1], two[j + 1], two[j], n0, n0, n0, n0)
			_places(k, [Vector2(x0 * g, y), Vector2(x0 * g, to), Vector2(x1 * g, tz), Vector2(x1 * g, z)])
			y = to
			z = tz
		var t := way(q, false)
		var u := way(q + 1, false)
		var w := _of(0, q)
		var e := _of(0, q + 1)
		for j in 6:
			var f0 := j / 3.0 - 1.0
			var f1 := (j + 1) / 3.0 - 1.0
			var g: float = floor_[2] if floor_.size() > 2 else 1.0
			var runner := (j == 2 or j == 3) and (p < 6.4 or p >= 15.6 and p < 18.7)
			if runner:
				k.paint("#a8323e", PAD)
			else: k.paint(floor_[0], floor_[1])
			var c := [t * Vector3(w * f0, 0, 0), u * Vector3(e * f0, 0, 0), u * Vector3(e * f1, 0, 0), t * Vector3(w * f1, 0, 0)]
			k.quad_s(c[0], c[1], c[2], c[3], Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP)
			_places(k, [Vector2(x0, w * f0) * g, Vector2(x1, e * f0) * g, Vector2(x1, e * f1) * g, Vector2(x0, w * f1) * g])
# the four corners made last get these places in the picture
func _places(k: Kit, uv: Array) -> void:
	var n := k.u.size()
	for i in 4: k.u[n - 4 + i] = uv[[0, 2, 1, 3][i]]

# ---- what stands about
func _hall(k: Kit) -> void:
	for q: Array in [[4.0, 1.0, 0], [4.0, -1.0, 1], [5.15, 1.0, 2], [5.15, -1.0, 3]]: _portrait(k, _wall(q[0] * PARTS, q[1], 0.52, 0.012), q[2])
	for q: Array in [[4.55, 1.0], [4.55, -1.0], [5.9, 1.0], [5.9, -1.0]]: _bracket(k, _wall(q[0] * PARTS, q[1], 0.44))
	_chandelier(k, Vector3(-0.15, 0.88, 0.10), 0.15, 8, 1.24)
	_clock(k, _wall(6.0 * PARTS, 1.0, 0.0, 0.06))
	# down, and the first bend: eyes in the dark
	for q: Array in [[7.3, 1.0, 0.34, 0], [7.9, -1.0, 0.36, 1], [8.7, 1.0, 0.30, 2], [9.7, -1.0, 0.28, 3], [22.6, 1.0, 0.30, 4], [23.6, -1.0, 0.31, 5]]:
		Kit.fine = false
		k.push(_wall(q[0] * PARTS, q[1], q[2], 0.012))
		k.paint(["#ffe95a", "#ff7a4a", "#9dff6a"][int(q[3]) % 3], 0, 1.0)
		for s: float in [-1.0, 1.0]: k.push(Transform3D(Basis(Vector3.BACK, s * 0.35), Vector3(s * 0.026, 0, 0))).ball(Vector3.ZERO, 0.0125, 4, 18, 0.62).pop()
		k.paint(INK, 0, 1.0)
		for s: float in [-1.0, 1.0]: k.ball(Vector3(s * 0.026, 0, 0.009), 0.0050, 3, 12)
		k.pop()
		Kit.fine = true
	for q: Array in [[10.3, -1.0], [11.4, -1.0], [24.4, 1.0]]: _bracket(k, _wall(q[0] * PARTS, q[1], 0.30))
	for q: Array in [[10.0, 1.0], [10.9, 1.0]]: # barred holes in the wall, and who was left there
		k.push(_wall(q[0] * PARTS, q[1], 0.0, 0.004))
		k.paint("#0d0b13").box(Vector3(0, 0.10, 0), Vector3(0.24, 0.26, 0.006), false)
		k.paint("#77728a", 11).box(Vector3(0, 0.355, 0.006), Vector3(0.30, 0.035, 0.035), false).box(Vector3(0, 0.07, 0.010), Vector3(0.30, 0.035, 0.050), false)
		k.paint("#50505e", METAL)
		for i in 5: k.beam(Vector3(-0.09 + i * 0.045, 0.10, 0.020), Vector3(-0.09 + i * 0.045, 0.36, 0.020), 0.0055, 6)
		_skull(k, Transform3D(Basis(Vector3.BACK, 0.2), Vector3(0.022, 0.135, 0.004)), 0.034)
		k.pop()
func _crypt(k: Kit) -> void:
	for q: Array in [[13.1, 1.0], [13.1, -1.0], [14.0, -1.0], [14.75, 1.0], [14.75, -1.0]]:
		k.push(_wall(q[0] * PARTS, q[1], 0.0, 0.10))
		k.paint("#8d879c", 11).box(Vector3(0, 0, 0), Vector3(0.42, 0.10, 0.17), false)
		k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.10, 0)))
		_box_of_wood(k, 0.0, 0.085)
		_box_of_wood(k, 0.088, 0.020)
		k.pop().pop()
	k.push(_wall(14.0 * PARTS, 1.0, 0.0, 0.10)) # and the one that is open
	k.paint("#8d879c", 11).box(Vector3(0, 0, 0), Vector3(0.42, 0.10, 0.17), false)
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0.10, 0)))
	_box_of_wood(k, 0.0, 0.085)
	k.paint("#b8ffd0", 0, 1.0).ring(Vector3(0, 0.0865, 0), 0.0, 0.052, 10)
	k.pop().pop()
	for q: Array in [[12.8, 1.0], [12.8, -1.0], [13.55, 1.0], [13.55, -1.0], [14.4, -1.0], [15.2, 1.0]]: _stick(k, _wall(q[0] * PARTS, q[1], 0.0, 0.055), 0.03 + fmod(q[0] * 7.3, 0.05))
	for q: Array in [[12.6, 1.0, 0.36], [13.6, -1.0, 0.36], [15.3, -1.0, 0.36]]: # skulls on a shelf
		k.push(_wall(q[0] * PARTS, q[1], q[2], 0.035))
		k.paint("#77728a", 11).box(Vector3(0, -0.022, 0), Vector3(0.24, 0.022, 0.075), false)
		for i in 3: _skull(k, Transform3D(Basis(Vector3.UP, (i - 1) * 0.35), Vector3(-0.075 + i * 0.075, 0.030, 0.004)), 0.029)
		k.pop()
	for q: Array in [[12.2, 1.0], [15.6, 1.0], [19.3, -1.0], [22.2, 1.0], [6.6, -1.0]]: _web(k, _wall(q[0] * PARTS, q[1], _of(1, q[0] * PARTS) * 0.60, 0.02))
func _ballroom(k: Kit, cols: Array[Color]) -> void:
	for i in 5:
		for s: float in [-1.0, 1.0]:
			var t := _wall((16.05 + i * 0.62) * PARTS, s, 0.0, 0.025)
			var h := _of(1, (16.05 + i * 0.62) * PARTS) * 0.60
			k.push(t)
			k.paint("#d8cfe2", 14).cyl(Vector3(0, 0.05, 0), 0.026, 0.022, h - 0.09, 12, true, false)
			k.paint(GOLD, METAL).cyl(Vector3.ZERO, 0.042, 0.032, 0.05, 12).cyl(Vector3(0, h - 0.045, 0), 0.026, 0.045, 0.045, 12)
			k.pop()
	_chandelier(k, _mid(17.0, 0.52), 0.13, 7, _mid(17.0, 0.74).y)
	_organ(k, _wall(18.1 * PARTS, 1.0, 0.0, 0.055), cols)
	for q: Array in [[16.35, -1.0], [17.6, -1.0], [18.5, -1.0]]: _bracket(k, _wall(q[0] * PARTS, q[1], 0.36))
func _kitchen(k: Kit) -> void:
	k.push(_wall(20.6 * PARTS, -1.0, 0.0, 0.125))
	k.paint("#33323e", METAL)
	Figure.limb(k, [Vector3(0, 0.045, 0), Vector3(0, 0.05, 0), Vector3(0, 0.09, 0), Vector3(0, 0.15, 0), Vector3(0, 0.195, 0), Vector3(0, 0.205, 0)], [0.02, 0.060, 0.098, 0.104, 0.084, 0.094], 18)
	k.paint("#a8ff6a", 0, 1.0).ring(Vector3(0, 0.200, 0), 0.0, 0.086, 12)
	for i in 7: k.ball(Vector3(cos(i * 2.4) * (0.02 + i * 0.008), 0.200, sin(i * 2.4) * (0.02 + i * 0.008)), 0.010 + (i % 3) * 0.004, 3, 7)
	k.paint("#7a4a2c", 8)
	for i in 5: k.beam(Vector3(cos(i * 1.26) * 0.11, 0.012, sin(i * 1.26) * 0.11), Vector3(cos(i * 1.26 + 2.6) * 0.03, 0.045, sin(i * 1.26 + 2.6) * 0.03), 0.013, 6)
	k.paint("#ff9a3a", 0, 1.0)
	for i in 6: Figure.limb(k, [Vector3(cos(i * 1.05) * 0.05, 0.02, sin(i * 1.05) * 0.05), Vector3(cos(i * 1.05) * 0.055, 0.045, sin(i * 1.05) * 0.055), Vector3(cos(i * 1.05) * 0.065, 0.085 + (i % 2) * 0.02, sin(i * 1.05) * 0.065)], [0.010, 0.013, 0.001], 6)
	k.pop()
	for q: Array in [[20.0, -1.0, 0.25], [21.3, -1.0, 0.25], [20.2, 1.0, 0.24], [21.1, 1.0, 0.27]]: # shelves with bottles
		k.push(_wall(q[0] * PARTS, q[1], q[2], 0.035))
		k.paint("#7a5236", 9).box(Vector3(0, -0.016, 0), Vector3(0.30, 0.016, 0.075), false)
		for i in 6:
			var x := -0.115 + i * 0.046
			var h := 0.030 + fmod(i * 0.37 + q[0], 0.03)
			k.paint(["#8dff5a", "#ff6ad0", "#5ad0ff", "#ffd24a", "#b07aff"][(i * 3 + int(q[0] * 10)) % 5], 0, 0.62)
			Figure.limb(k, [Vector3(x, 0, 0), Vector3(x, 0.003, 0), Vector3(x, h * 0.7, 0), Vector3(x, h, 0)], [0.004, 0.0165, 0.0165, 0.006], 9)
			Kit.fine = false
			k.paint("#c9d4d8", 14).cyl(Vector3(x, h, 0), 0.0058, 0.0058, 0.020, 7)
			k.paint("#b98a5e", 8).cyl(Vector3(x, h + 0.020, 0), 0.0070, 0.0062, 0.010, 7)
			Kit.fine = true
		k.pop()
	k.paint("#8f6a48", 9) # herbs hang from the ceiling
	for i in 5:
		var p := _mid(19.9 + i * 0.38, _of(1, (19.9 + i * 0.38) * PARTS) - 0.01) + Vector3((i % 2 - 0.5) * 0.24, 0, 0)
		k.paint("#c9b48a").beam(p, p - Vector3(0, 0.05, 0), 0.002, 3)
		for j in 6: k.paint("#6f8a4a" if i % 2 else "#a86a7a", 7).beam(p - Vector3(0, 0.045, 0), p - Vector3(cos(j * 1.05) * 0.018, 0.115, sin(j * 1.05) * 0.018), 0.0052, 4, 0.0015)
	# a door frame where one comes out of the tower
	k.push(way(OUT * PARTS, false))
	k.paint("#8d87a2", 11)
	for s: float in [-1.0, 1.0]: k.box(Vector3(s * 0.204, -0.02, -0.035), Vector3(0.050, 0.58, 0.15), false)
	k.box(Vector3(0, 0.555, -0.030), Vector3(0.50, 0.06, 0.17), false)
	k.paint(INK).quad(Vector3(-0.18, -0.02, 0.004), Vector3(0.18, -0.02, 0.004), Vector3(0.18, 0.555, 0.004), Vector3(-0.18, 0.555, 0.004)) # the dark behind it, for those who look from outside
	k.pop()

func _portrait(k: Kit, t: Transform3D, who: int) -> void:
	k.push(t)
	k.paint(GOLD, METAL)
	for s: float in [-1.0, 1.0]: k.beam(Vector3(s * 0.088, -0.115, 0.004), Vector3(s * 0.088, 0.115, 0.004), 0.012, 8).beam(Vector3(-0.088, s * 0.115, 0.004), Vector3(0.088, s * 0.115, 0.004), 0.012, 8)
	Kit.fine = false # small things have enough sides
	k.paint(["#33283c", "#26343a", "#3a2a26", "#2a2c44"][who]).box(Vector3(0, -0.11, 0), Vector3(0.17, 0.22, 0.006), false)
	k.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.22)), Vector3.ZERO))
	k.paint(["#5a3f7a", "#7a3a3a", "#2f5a4c", "#8a7a3a"][who], PAD).ball(Vector3(0, -0.125, 0.002), 0.074, 5, 20, 0.9, 0.0, 0.5)
	k.paint(["#d8c8b0", "#b8c8b8", "#c9a888", "#cfc6da"][who], 31).ball(Vector3(0, 0.005, 0.004), 0.040, 9, 20, 1.25)
	k.paint(["#e9e4ea", "#3a2a24", "#8a8490", "#1c1822"][who], 9).ball(Vector3(0, 0.020, 0.001), 0.046, 7, 20, 1.15, 0.0, 0.62)
	k.paint(["#ffe27a", "#ff8a5a", "#a8ffd0", "#ffe27a"][who], 0, 1.0)
	for s: float in [-1.0, 1.0]: k.ball(Vector3(s * 0.015, 0.008, 0.042), 0.0052, 3, 6)
	k.paint("#3a2028").box(Vector3(0, -0.022, 0.040), Vector3(0.020, 0.0035, 0.012), false)
	k.pop().pop()
	Kit.fine = true
func _bracket(k: Kit, t: Transform3D) -> void:
	Kit.fine = false
	k.push(t)
	k.paint(GOLD, METAL).ball(Vector3(0, 0, 0.004), 0.018, 4, 10, 1.4)
	Figure.limb(k, [Vector3(0, 0, 0.006), Vector3(0, -0.018, 0.030), Vector3(0, -0.006, 0.052), Vector3(0, 0.010, 0.054)], [0.005, 0.005, 0.005, 0.005], 8)
	k.cyl(Vector3(0, 0.010, 0.054), 0.010, 0.018, 0.008, 9)
	k.paint("#f4ecd8", 0, 0.35).cyl(Vector3(0, 0.018, 0.054), 0.0085, 0.0080, 0.042, 9)
	k.pop()
	Kit.fine = true
	_candle(t * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.054)))
func _stick(k: Kit, t: Transform3D, h: float) -> void: # a candle on the floor
	k.push(t)
	k.paint("#f4ecd8", 0, 0.30)
	Figure.limb(k, [Vector3.ZERO, Vector3(0, 0.003, 0), Vector3(0, 0.010, 0), Vector3(0, h, 0)], [0.024, 0.019, 0.012, 0.0105], 10)
	k.pop()
	_candle(t * Transform3D(Basis.IDENTITY, Vector3(0, h - 0.060, 0)), 0.45)
func _chandelier(k: Kit, p: Vector3, r: float, n: int, top: float) -> void:
	k.paint(GOLD, METAL).beam(p, Vector3(p.x, top, p.z), 0.004, 6).ball(p, 0.022, 5, 9, 1.3).ball(p - Vector3(0, 0.036, 0), 0.010, 3, 7)
	Kit.fine = false
	for i in n:
		var a := TAU * i / n
		var o := Vector3(cos(a), 0, sin(a))
		Figure.limb(k, [p + o * 0.01, p + o * r * 0.5 - Vector3(0, 0.030, 0), p + o * r * 0.92 - Vector3(0, 0.012, 0), p + o * r + Vector3(0, 0.012, 0)], [0.0042, 0.0042, 0.0042, 0.0050], 7)
		k.cyl(p + o * r + Vector3(0, 0.010, 0), 0.008, 0.015, 0.008, 8)
		k.paint("#f4ecd8", 0, 0.4).cyl(p + o * r + Vector3(0, 0.018, 0), 0.0070, 0.0066, 0.034, 8)
		_flames.append(p + o * r + Vector3(0, 0.054, 0))
		k.paint("#dfe9ff", 0, 0.55).ball(p + o * r * 0.5 - Vector3(0, 0.050, 0), 0.0060, 3, 6, 1.6)
		k.paint(GOLD, METAL)
	Kit.fine = true
func _clock(k: Kit, t: Transform3D) -> void:
	k.push(t)
	k.paint("#5c3626", 9).box(Vector3.ZERO, Vector3(0.15, 0.10, 0.10), false).box(Vector3(0, 0.10, 0), Vector3(0.11, 0.30, 0.080), false).box(Vector3(0, 0.40, 0), Vector3(0.15, 0.16, 0.10), false)
	k.paint(GOLD, METAL).box(Vector3(0, 0.555, 0), Vector3(0.17, 0.018, 0.115), false).ball(Vector3(0, 0.585, 0), 0.014, 4, 8)
	k.paint("#15111c").box(Vector3(0, 0.13, 0.036), Vector3(0.070, 0.24, 0.010), false)
	k.paint(GOLD, METAL).beam(Vector3(0.010, 0.36, 0.044), Vector3(0.018, 0.20, 0.044), 0.003, 6).ball(Vector3(0.018, 0.19, 0.044), 0.020, 4, 12)
	k.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.48, 0.051)))
	k.paint("#fff4d8", 0, 0.35).ring(Vector3.ZERO, 0.0, 0.055, 14, 0.003)
	k.pop()
	k.paint(INK, 0, 1.0).beam(Vector3(0, 0.48, 0.057), Vector3(0, 0.520, 0.057), 0.0030, 4).beam(Vector3(0, 0.48, 0.057), Vector3(0.012, 0.505, 0.057), 0.0036, 4)
	k.pop()
func _box_of_wood(k: Kit, y: float, h: float) -> void: # the shape of a coffin, lying along x
	var p := PackedVector2Array([Vector2(-0.185, -0.040), Vector2(0.105, -0.066), Vector2(0.185, -0.040), Vector2(0.185, 0.040), Vector2(0.105, 0.066), Vector2(-0.185, 0.040)])
	k.push(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, y, 0)))
	k.paint("#7a4c34", 9).slab(p, 0.0, h)
	k.pop()
	k.paint(GOLD, METAL)
	if h < 0.04: k.box(Vector3(0.05, y + h, 0), Vector3(0.012, 0.004, 0.075), false).box(Vector3(0.02, y + h, 0), Vector3(0.15, 0.004, 0.012), false)
	else: for s: float in [-0.10, 0.06]: k.beam(Vector3(s - 0.022, y + h * 0.55, 0.066), Vector3(s + 0.022, y + h * 0.55, 0.068), 0.005, 6)
func _skull(k: Kit, t: Transform3D, r: float) -> void:
	k.push(t)
	Kit.fine = false
	k.paint("#ece4d0", 14).ball(Vector3(0, r * 0.15, 0), r, 8, 16, 0.95)
	k.box(Vector3(0, -r * 1.05, r * 0.30), Vector3(r * 1.0, r * 0.70, r * 1.05), false)
	k.paint(INK, 0, 1.0)
	for s: float in [-1.0, 1.0]: k.ball(Vector3(s * r * 0.40, r * 0.05, r * 0.72), r * 0.30, 4, 8)
	k.ball(Vector3(0, -r * 0.35, r * 0.88), r * 0.12, 3, 5)
	for i in 4: k.box(Vector3((i - 1.5) * r * 0.24, -r * 0.90, r * 0.83), Vector3(r * 0.035, r * 0.34, r * 0.03), false)
	k.pop()
	Kit.fine = true
func _web(k: Kit, t: Transform3D) -> void:
	k.push(t)
	k.paint("#e6e2f2", 0, 0.45)
	var p := []
	for i in 6:
		var a := PI * (0.02 + i * 0.096) * 1.02
		p.append(Vector3(cos(a) * 0.20, sin(a) * 0.17 - 0.02, 0.012 + sin(i * 1.7) * 0.01))
		k.beam(Vector3(-0.01, -0.02, 0.0), p[-1], 0.0011, 3)
	for j in 5:
		for i in 5:
			var f := 0.24 + j * 0.17
			var one := Vector3(-0.01, -0.02, 0).lerp(p[i], f)
			var two := Vector3(-0.01, -0.02, 0).lerp(p[i + 1], f)
			var mid := (one + two) * 0.5
			mid = mid.lerp(Vector3(-0.01, -0.02, 0), 0.10)
			k.beam(one, mid, 0.0008, 3).beam(mid, two, 0.0008, 3)
	k.pop()
func _organ(k: Kit, t: Transform3D, cols: Array[Color]) -> void:
	k.push(t)
	k.paint("#5a3424", 9).box(Vector3.ZERO, Vector3(0.44, 0.20, 0.10), false).box(Vector3(0, 0.13, 0.07), Vector3(0.30, 0.030, 0.07), false)
	k.paint(cols[1], 0, 0.2).box(Vector3(0, 0.20, 0), Vector3(0.46, 0.012, 0.11), false)
	for i in 14: k.paint("#fff6e2" if i % 3 != 1 else INK, 0).box(Vector3(-0.130 + i * 0.020, 0.160, 0.075), Vector3(0.017, 0.006, 0.050), false)
	for i in 9:
		var h := 0.16 + 0.20 * cos((i - 4) * 0.36)
		k.paint("#c9cede", METAL).cyl(Vector3(-0.184 + i * 0.046, 0.21, 0.0), 0.0175, 0.0175, h, 11, true, false)
		k.paint(INK).box(Vector3(-0.184 + i * 0.046, 0.245, 0.0165), Vector3(0.018, 0.012, 0.005), false)
		k.paint(GOLD, METAL).cyl(Vector3(-0.184 + i * 0.046, 0.21 + h, 0.0), 0.0175, 0.0230, 0.016, 11)
	k.pop()
func _ghost() -> Kit: # a sheet in folds, brighter where it looks up
	var k := Kit.new()
	k.paint("#ffffff", 0, 1.0, -1.0)
	var rows := []
	for q: Array in [[0.374, 0.002, 0.0], [0.370, 0.020, 0.0], [0.356, 0.042, 0.0], [0.330, 0.056, 0.0], [0.298, 0.060, 0.0], [0.262, 0.056, 0.0], [0.235, 0.066, 0.05], [0.195, 0.076, 0.10], [0.140, 0.080, 0.17], [0.080, 0.086, 0.24], [0.020, 0.094, 0.32], [-0.012, 0.096, 0.36]]:
		var row := PackedVector3Array()
		for j in 41:
			var a := TAU * j / 40.0
			var r: float = q[1] * (1.0 + q[2] * sin(a * 6.0 + q[0] * 9.0))
			row.append(Vector3(cos(a) * r, q[0] + (0.030 * sin(a * 3.0 + 1.0) if q[2] > 0.3 else 0.0), sin(a) * r - 0.9 * pow(maxf(0.26 - q[0], 0.0), 2.0)))
		rows.append(row)
	Coaches.skin(k, rows, 1.0, true)
	for s: float in [-1.0, 1.0]: Figure.limb(k, [Vector3(s * 0.050, 0.235, 0.005), Vector3(s * 0.100, 0.232, 0.045), Vector3(s * 0.118, 0.262, 0.090), Vector3(s * 0.120, 0.270, 0.104)], [0.026, 0.024, 0.018, 0.004], 12)
	for i in k.v.size():
		var l := pow(0.5 + 0.5 * k.n[i].dot(Vector3(0.35, 0.72, 0.60)), 1.4)
		var c := Color("#3d56a8").lerp(Color("#eef5ff"), l).darkened(0.45 * smoothstep(0.16, -0.02, k.v[i].y))
		k.c[i] = Color(c, 0.0)
	k.paint("#141833", 0, 0.9, -1.0)
	for s: float in [-1.0, 1.0]: k.push(Transform3D(Basis(Vector3.BACK, s * 0.25), Vector3(s * 0.021, 0.312, 0.054))).ball(Vector3.ZERO, 0.0115, 4, 9, 1.6).pop()
	k.ball(Vector3(0, 0.270, 0.055), 0.0125, 4, 9, 1.5)
	return k
func _skeleton(k: Kit) -> void: # from the hips up, arms reaching out
	_skull(k, Transform3D(Basis.IDENTITY, Vector3(0, 0.210, 0.008)), 0.036)
	k.paint("#ece4d0", 14).beam(Vector3(0, 0.0, 0), Vector3(0, 0.180, 0), 0.0085, 8)
	for i in 5:
		var y := 0.150 - i * 0.021
		var w := 0.046 - absf(i - 1.5) * 0.004
		Figure.limb(k, [Vector3(0, y, -0.004), Vector3(-w * 0.8, y + 0.002, 0.006), Vector3(-w, y - 0.004, 0.022), Vector3(-w * 0.35, y - 0.010, 0.040)], [0.0045, 0.0045, 0.0045, 0.0045], 6)
		Figure.limb(k, [Vector3(0, y, -0.004), Vector3(w * 0.8, y + 0.002, 0.006), Vector3(w, y - 0.004, 0.022), Vector3(w * 0.35, y - 0.010, 0.040)], [0.0045, 0.0045, 0.0045, 0.0045], 6)
	for s: float in [-1.0, 1.0]:
		k.beam(Vector3(0, 0.163, 0), Vector3(s * 0.060, 0.160, 0), 0.0060, 7).beam(Vector3(s * 0.060, 0.160, 0), Vector3(s * 0.095, 0.110, 0.045), 0.0062, 7).beam(Vector3(s * 0.095, 0.110, 0.045), Vector3(s * 0.062, 0.150, 0.125), 0.0052, 7)
		for i in 4: k.beam(Vector3(s * 0.062, 0.150, 0.125), Vector3(s * (0.036 + i * 0.013), 0.150 - absf(i - 1.5) * 0.004, 0.166), 0.0032, 5)
## A little car with a high round back. Our own is the same. dim: 1 inside the house, where it brings its own light.
func _car(cols: Array[Color], dim: float) -> Kit:
	var k := Kit.new()
	var body := cols[0].darkened(0.30)
	k.paint(body, 14, 0.30 * dim, -dim)
	var rows := []
	for i in 15:
		var a := PI * (-0.12 + 1.24 * i / 14.0)
		var o := Vector3(cos(a) * 0.130, 0, -sin(a) * 0.092)
		var top := lerpf(0.150, 0.345, smoothstep(0.10, 0.85, sin(a)))
		var row := PackedVector3Array()
		for q: Vector2 in [Vector2(0.94, 0.020), Vector2(1.0, 0.045), Vector2(1.0, top * 0.55), Vector2(0.99, top - 0.012), Vector2(0.95, top), Vector2(0.90, top - 0.012), Vector2(0.88, top * 0.55), Vector2(0.86, 0.09)]: row.append(o * q.x + Vector3(0, q.y, 0))
		rows.append(row)
	Coaches.skin(k, rows, 1.0, false)
	for s: float in [-1.0, 1.0]: k.box(Vector3(s * 0.120, 0.022, 0.090), Vector3(0.016, 0.120, 0.150), false)
	k.box(Vector3(0, 0.020, 0.045), Vector3(0.236, 0.040, 0.26), false)
	Figure.limb(k, [Vector3(-0.122, 0.082, 0.150), Vector3(-0.112, 0.083, 0.185), Vector3(-0.060, 0.085, 0.214), Vector3(0, 0.086, 0.222), Vector3(0.060, 0.085, 0.214), Vector3(0.112, 0.083, 0.185), Vector3(0.122, 0.082, 0.150)], [Vector2(0.012, 0.062), Vector2(0.015, 0.062), Vector2(0.017, 0.064), Vector2(0.018, 0.065), Vector2(0.017, 0.064), Vector2(0.015, 0.062), Vector2(0.012, 0.062)], 12)
	k.paint(GOLD, METAL, 0.35 * dim, -dim)
	Figure.limb(k, [Vector3(-0.120, 0.146, 0.060), Vector3(-0.121, 0.147, 0.150), Vector3(-0.112, 0.148, 0.185), Vector3(-0.060, 0.151, 0.214), Vector3(0, 0.153, 0.222), Vector3(0.060, 0.151, 0.214), Vector3(0.112, 0.148, 0.185), Vector3(0.121, 0.147, 0.150), Vector3(0.120, 0.146, 0.060)], [0.006, 0.006, 0.006, 0.006, 0.006, 0.006, 0.006, 0.006, 0.006], 8)
	k.paint("#a8323e", PAD, 0.32 * dim, -dim).box(Vector3(0, 0.070, 0.0), Vector3(0.215, 0.045, 0.14), false)
	k.paint("#ffd27a", 0, 1.0, -dim).ball(Vector3(0.092, 0.182, 0.196), 0.013, 5, 10)
	k.paint(GOLD, METAL, 0.35 * dim, -dim).cyl(Vector3(0.092, 0.150, 0.196), 0.007, 0.013, 0.020, 9).cyl(Vector3(0.092, 0.194, 0.196), 0.014, 0.003, 0.012, 9)
	return k

# ---- while it runs
func _leaf(i: int, q: float, open: float) -> void:
	var t := way(q, false)
	var s := 1.0 if i % 2 == 0 else -1.0
	var way_ := -1.0 if i < 2 else 1.0 # they open to the outside
	_doors[i].transform = Transform3D(t.basis * Basis(Vector3.UP, (0.0 if s < 0.0 else PI) + way_ * s * open * 1.75), t.origin + t.basis.x * s * 0.178 + t.basis.z * way_ * 0.038 + Vector3(0, 0.004, 0))
## u: how far the ride is, 0 to 1. t: the clock of the park.
func step(u: float, go: bool, t: float) -> void:
	_q = _find(_when, u) if go else 0.0
	var here := lerpf(_far[int(_q)], _far[mini(int(_q) + 1, _far.size() - 1)], _q - floorf(_q))
	for i in _cars.instance_count: # ours is the first, two run ahead and three behind
		var at: float = here + [0.0, GAP, GAP * 2.0, -GAP, -GAP * 2.0, -GAP * 3.0][i]
		var q := _find(_far, at)
		var x := way(q)
		x.basis = x.basis * Basis(Vector3.UP, deg_to_rad(_of(4, q)))
		var there := at >= 0.0 and at < _whole - 0.4
		var dark := q > IN * PARTS and q < OUT * PARTS
		_cars.set_instance_transform(i, x if there and not dark else RideView.AWAY)
		_dim.set_instance_transform(i, x if there and dark else RideView.AWAY)
	for i in _flames.size():
		var f := sin(t * 11.0 + i * 1.7) * 0.10 + sin(t * 17.0 + i * 2.9) * 0.08
		_fire.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.0 - f * 0.5, 1.0 + f * 1.6, 1.0 - f * 0.5)), _flames[i]))
	for i in 2: _leaf(i, IN * PARTS, smoothstep(1.35, 2.35, _q / PARTS) * (1.0 - smoothstep(4.0, 4.8, _q / PARTS)))
	for i in 2: _leaf(i + 2, OUT * PARTS, smoothstep(26.2, 27.2, _q / PARTS) * (1.0 - smoothstep(29.2, 30.0, _q / PARTS)))
	var eye := way(_q).origin
	for i in 4: # they dance
		var a := t * 0.9 + i * TAU / 4.0
		var c := _mid(17.55, 0.0)
		var p := c + Vector3(cos(a) * 0.62, 0.17 + sin(t * 1.7 + i * 2.0) * 0.03, sin(a) * 0.22 + 0.13)
		var off := (p - eye) * Vector3(1, 0, 1)
		if off.length() < 0.36: p += off.normalized() * (0.36 - off.length()) # but not through us
		_ghosts[i].transform = Transform3D(Basis(Vector3.UP, -a * 2.0 + sin(t * 2.0 + i) * 0.4).scaled_local(Vector3.ONE * 0.86), p)
	var w := _wall(18.1 * PARTS, 1.0, 0.03, 0.20) # one plays the organ
	_ghosts[4].transform = Transform3D(w.basis * Basis(Vector3.UP, PI + sin(t * 3.1) * 0.12), w.origin + Vector3(0, sin(t * 6.2) * 0.012, 0))
	var z := way(8.8 * PARTS, false) # and one comes towards us
	var near := smoothstep(6.7, 8.2, _q / PARTS)
	_ghosts[5].transform = Transform3D(z.basis * Basis(Vector3.UP, PI), z.origin + Vector3(0, 0.12 + near * 0.45, 0) + Vector3(sin(t * 2.0) * 0.03, 0, 0)) if near < 0.98 else RideView.AWAY
	var up := smoothstep(13.15, 13.75, _q / PARTS) * (1.0 - smoothstep(14.8, 15.3, _q / PARTS))
	var o := _wall(14.0 * PARTS, 1.0, 0.0, 0.10)
	_lid.transform = o * Transform3D(Basis(Vector3.RIGHT, -up * 1.25), Vector3(0, 0.188, -0.066)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.066))
	_bones.transform = o * Transform3D(Basis(Vector3.UP, sin(t * 2.6) * 0.25 * up) * Basis(Vector3.RIGHT, (1.0 - up) * -1.5), Vector3(-0.02, 0.105 + up * 0.02, -0.01 - (1.0 - up) * 0.02)) if up > 0.02 else RideView.AWAY
	var g := smoothstep(11.0, 11.6, _q / PARTS) * (1.0 - smoothstep(12.2, 12.8, _q / PARTS))
	_spider.position = _mid(12.15, 0.56 - g * 0.16 + sin(t * 1.6) * 0.012)
	_spider.rotation.y = sin(t * 0.8) * 0.8 + 2.2
## Where we sit, and which way we look.
func seat() -> Transform3D:
	var x := way(_q)
	x.basis = x.basis * Basis(Vector3.UP, deg_to_rad(_of(4, _q)))
	return x.translated_local(Vector3(0, 0.118, -0.020))
## What has to go from the ground for our way through it: boxes as TrackMesh.room() makes them.
func room(boxes: Array, x: Transform3D) -> void:
	for h: Rect2 in HOLES: boxes.append([x * Transform3D(Basis.IDENTITY, Vector3(h.get_center().x, 0.0, h.get_center().y)), Vector3(h.size.x * 0.5, 0.4, h.size.y * 0.5)])
func within() -> bool: return _q > IN * PARTS - 1.5 and _q < OUT * PARTS + 1.5
func gleam() -> Color:
	var l := glow(way(_q).origin + Vector3(0, 0.25, 0))
	return Color(l.x, l.y, l.z)
