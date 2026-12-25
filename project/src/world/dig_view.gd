class_name DigView
extends Node3D
## A lake or a hill in the picture. While the crew is there: tape around the site, heaps of earth and diggers that drive about. Later: ducks on the water.
## The ground and the water themselves belong to the land. What grows there stands still and is drawn with the land, see banks().

const DRIVE := 1.1                     # tiles a second
const WATER := Land.GROUND * Land.STEP - 0.14
const YELLOW := Color("#f2b53c")

var d: Dig
var park: Park
var fence := MeshInstance3D.new()
var _rigs: Array[Rig] = []
var _flock: MultiMeshInstance3D = null
var _ducks: Array[Duck] = []
var _open := {}                        # tiles where a digger may drive, or a duck may swim
var _tiles: Array[Vector2i] = []
var _mat: Material
var _stage := -99
var _was := ""                         # what it was doing when it was drawn
var _t := -1.0
var _puff := 0.0
var _R := RandomNumberGenerator.new()

class Rig extends Node3D:
	var house := MeshInstance3D.new()
	var arm := MeshInstance3D.new()
	var to := Vector2.ZERO
	var due := 0.0
	var yaw := 0.0
	var lean := 0.0
	var beat := 0.0
	var full := false                  # earth in its bucket
class Duck:
	var at := Vector2.ZERO
	var to := Vector2.ZERO
	var yaw := 0.0
	var due := 0.0
	var dive := 0.0
	var after := -1                    # a small one follows the one in front
	var big := 1.0

func setup(dig: Dig, p: Park, solid: Material) -> DigView:
	d = dig
	park = p
	_mat = solid
	_R.seed = dig.id * 77 + 5
	fence.material_override = solid
	add_child(fence)
	refresh()
	return self
## After every change of what it is: ordered, finished, stopped.
func refresh() -> void:
	_stage = -99
	_open.clear()
	_tiles.clear()
	var work := d.job != ""
	for i: int in d.changes() if work else d.bed.keys():
		var k := Vector2i(i % Land.N, i / Land.N)
		if _clear(k, work): _open[k] = true
	_tiles.assign(_open.keys())
	for r in _rigs: r.queue_free()
	_rigs.clear()
	_ducks.clear()
	if _flock: _flock.queue_free()
	_flock = null
	fence.visible = work
	if _tiles.is_empty(): return
	if work:
		for i in clampi(1 + _tiles.size() / 130, 1, 3): _rig(i)
	elif d.kind == "lake": _ducklings()
func _clear(k: Vector2i, work: bool) -> bool: # room for a digger, or for a duck
	for e: Array in park.busy.get(k, []):
		if e[2] == Dig.SITE: continue
		if work or (e[0] < Land.GROUND * 2 + 2 and e[1] > Land.GROUND * 2 - 2): return false
	return true

func box() -> Rect2:
	var b := d.box()
	return Rect2(b.position, b.size)
## Straight on without leaving the site, and without falling off a cliff.
func _way_free(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.45)
	var h := park.land.ground(a.x, a.y)
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		if not _open.has(Vector2i(q)): return false
		var y := park.land.ground(q.x, q.y)
		if d.job != "" and absf(y - h) > 0.45: return false
		h = y
	return true
func _next_spot(a: Vector2) -> Vector2:
	for i in 9:
		var q := Vector2(_tiles[_R.randi() % _tiles.size()]) + Vector2(_R.randf_range(0.25, 0.75), _R.randf_range(0.25, 0.75))
		if q.distance_to(a) < 14.0 and _way_free(a, q): return q
	return a

func frame(clock: float, fx: Fx) -> void:
	if d.job != "" and d.stage != _stage: _dress(fx)
	var dt := clampf(clock - _t, 0.0, 0.2) if _t >= 0.0 else 0.0
	_t = clock
	if dt <= 0.0: return
	if d.job != "":
		if _pouring(): _spring(dt, fx)
		else: for r in _rigs: _drive(r, clock, dt, fx)
	elif _flock: _swim(clock, dt)
func _pouring() -> bool: return d.kind == "lake" and _stage > d._steps

# ================================================================ the building site
func _dress(fx: Fx) -> void:
	var before := _pouring()
	_stage = d.stage
	fence.mesh = _tape()
	for r in _rigs:
		if r.visible and _pouring() and not before: fx.dust(r.position, 0.4, 8) # off it goes, before its feet get wet
		r.visible = not _pouring()
func _tape() -> ArrayMesh:
	var k := Kit.new()
	var L := park.land
	var posts := {}
	var heaps := 0
	for i: int in _all():
		var x := i % Land.N
		var y := i / Land.N
		for q in 4:
			var o := Vector2i(x + Land.DX[q], y + Land.DY[q])
			if _all().has(Dig.number(o.x, o.y)) or _in_use(o): continue
			var c := L.corners(o.x, o.y)
			var out := Vector3(Land.DX[q], 0, Land.DY[q])
			var a := Vector3(x + [1, 1, 0, 0][q], c[q] * Land.STEP, y + [0, 1, 1, 0][q]) + out * 0.08
			var b := Vector3(x + [1, 0, 0, 1][q], c[(q + 3) % 4] * Land.STEP, y + [1, 1, 0, 0][q]) + out * 0.08
			for e: Vector3 in [a, b]:
				var at := Vector2i(roundi(e.x * 4.0), roundi(e.z * 4.0))
				if posts.has(at): continue
				posts[at] = true
				k.paint("#e8783c").beam(e, e + Vector3(0, 0.42, 0), 0.03, 4)
				k.paint("#fff6e2").beam(e + Vector3(0, 0.42, 0), e + Vector3(0, 0.47, 0), 0.036, 4)
			for s in 4: # red and white, seen from both sides
				var p0 := a.lerp(b, s / 4.0) + Vector3(0, 0.32 - 0.05 * sin(s * PI / 4.0), 0)
				var p1 := a.lerp(b, (s + 1) / 4.0) + Vector3(0, 0.32 - 0.05 * sin((s + 1) * PI / 4.0), 0)
				var up := Vector3(0, 0.075, 0)
				k.paint("#e2574f" if s % 2 == 0 else "#fff6e2")
				k.quad(p0, p1, p1 + up, p0 + up)
				k.quad(p1, p0, p0 + up, p1 + up)
			var n := Dig.dice(x * 4 + q, y)
			if n % 11 == 0 and heaps < 14 and not park.busy.has(o): # what came out of the ground, or goes on top
				heaps += 1
				var m := a.lerp(b, 0.5) + out * 0.42
				m.y = L.ground(m.x, m.z) - 0.02
				k.paint("#8f6a48", 10).cyl(m, 0.40 + n % 3 * 0.05, 0.05, 0.30 + n % 5 * 0.03, 7, true, true, n)
				k.paint("#a37c55", 10).cyl(m + Vector3(0.26, 0, 0.14), 0.24, 0.03, 0.18, 6, true, true, n)
	return k.mesh()
var _whole := {}
func _all() -> Dictionary: # finished and planned together
	if _was != d.job or _whole.is_empty():
		_was = d.job
		_whole = d.bed.duplicate()
		_whole.merge(d.plan)
	return _whole
func _in_use(o: Vector2i) -> bool: # a path or a ride at this height: no tape across it
	if not Land.inside(o.x, o.y): return true
	var h := park.land.height(o.x, o.y) * 2
	for e: Array in park.busy.get(o, []): if e[2] != Dig.SITE and e[2] != -2 and e[0] <= h + 1 and e[1] > h: return true
	return false

static var _shapes := {}
static func _shape(what: String) -> ArrayMesh: # all three parts look along x
	if _shapes.has(what): return _shapes[what]
	var k := Kit.new()
	var dark := Color("#3a3550")
	match what:
		"body":
			for z: float in [-0.21, 0.21]:
				k.paint(dark, 2).box(Vector3(0, 0.02, z), Vector3(0.60, 0.17, 0.15))
				k.box(Vector3(0, 0.05, z), Vector3(0.74, 0.11, 0.15))
				k.paint("#8d8a9c")
				for x: float in [-0.22, 0.0, 0.22]: k.box(Vector3(x, 0.07, z + (0.078 if z > 0 else -0.078)), Vector3(0.09, 0.07, 0.01))
			k.paint(YELLOW.darkened(0.22)).box(Vector3(0, 0.14, 0), Vector3(0.40, 0.08, 0.34))
		"house":
			k.paint(YELLOW).box(Vector3(-0.03, 0, 0), Vector3(0.60, 0.10, 0.46))
			k.paint(YELLOW.darkened(0.08)).box(Vector3(-0.17, 0.10, 0), Vector3(0.24, 0.17, 0.44))
			k.paint(dark, 2).box(Vector3(-0.30, 0.03, 0), Vector3(0.08, 0.20, 0.42))
			k.paint("#9fd8f2").box(Vector3(0.09, 0.10, 0.11), Vector3(0.24, 0.29, 0.20))
			k.paint(YELLOW)
			for q: Vector2 in [Vector2(-0.02, 0.02), Vector2(0.20, 0.02), Vector2(-0.02, 0.20), Vector2(0.20, 0.20)]: k.box(Vector3(q.x, 0.10, q.y), Vector3(0.03, 0.29, 0.03))
			k.box(Vector3(0.09, 0.39, 0.11), Vector3(0.28, 0.04, 0.24))
			k.paint("#e8783c", 0, 0.8).box(Vector3(0.02, 0.43, 0.11), Vector3(0.05, 0.05, 0.05))
			k.paint(dark).beam(Vector3(-0.20, 0.27, -0.12), Vector3(-0.20, 0.41, -0.12), 0.022, 5)
		"arm":
			k.paint(YELLOW).beam(Vector3.ZERO, Vector3(0.36, 0.40, 0), 0.050, 4)
			k.beam(Vector3(0.34, 0.41, 0), Vector3(0.70, 0.06, 0), 0.040, 4)
			k.paint("#c9ccd8").beam(Vector3(0.10, 0.02, 0), Vector3(0.33, 0.30, 0), 0.016, 4)
			k.paint(dark).beam(Vector3(0.36, 0.40, -0.05), Vector3(0.36, 0.40, 0.05), 0.045, 6)
			k.box(Vector3(0.70, -0.10, 0), Vector3(0.18, 0.15, 0.20))
			k.paint("#8d8a9c")
			for z: float in [-0.06, 0.0, 0.06]: k.box(Vector3(0.80, -0.13, z), Vector3(0.05, 0.05, 0.025))
		"duck":
			k.paint(Color.WHITE).push(Transform3D(Basis.from_scale(Vector3(1.45, 0.80, 1.0)), Vector3(0, 0.065, 0))).ball(Vector3.ZERO, 0.105, 4, 7).pop()
			k.tri(Vector3(-0.12, 0.09, 0.05), Vector3(-0.12, 0.09, -0.05), Vector3(-0.22, 0.17, 0))
			k.tri(Vector3(-0.12, 0.09, -0.05), Vector3(-0.12, 0.09, 0.05), Vector3(-0.22, 0.17, 0))
			k.beam(Vector3(0.09, 0.09, 0), Vector3(0.125, 0.20, 0), 0.036, 5)
			k.ball(Vector3(0.135, 0.215, 0), 0.062, 3, 6)
			k.paint("#f29b4a").box(Vector3(0.215, 0.192, 0), Vector3(0.075, 0.024, 0.055))
			k.paint(dark)
			for z: float in [-0.045, 0.045]: k.box(Vector3(0.165, 0.220, z), Vector3(0.018, 0.022, 0.018))
	_shapes[what] = k.mesh()
	return _shapes[what]
func _rig(i: int) -> void:
	var r := Rig.new()
	var body := MeshInstance3D.new()
	body.mesh = _shape("body")
	r.house.mesh = _shape("house")
	r.arm.mesh = _shape("arm")
	for m: MeshInstance3D in [body, r.house, r.arm]: m.material_override = _mat
	r.add_child(body)
	r.add_child(r.house)
	r.house.add_child(r.arm)
	r.house.position.y = 0.21
	r.arm.position = Vector3(0.20, 0.12, -0.10)
	add_child(r)
	var at := Vector2(_tiles[(_tiles.size() * (i * 2 + 1)) / (clampi(1 + _tiles.size() / 130, 1, 3) * 2)]) + Vector2(0.5, 0.5)
	r.to = at
	r.yaw = _R.randf() * TAU
	r.beat = _R.randf() * 5.0
	r.position = Vector3(at.x, park.land.ground(at.x, at.y), at.y)
	r.basis = Basis(Vector3.UP, r.yaw)
	_rigs.append(r)
func _drive(r: Rig, clock: float, dt: float, fx: Fx) -> void:
	var at := Vector2(r.position.x, r.position.z)
	var off := r.to - at
	if off.length() > 0.04:
		var turn := wrapf(atan2(-off.y, off.x) - r.yaw, -PI, PI)
		r.yaw += clampf(turn, -dt * 1.9, dt * 1.9)
		if absf(turn) < 0.1: at += off.normalized() * minf(off.length(), DRIVE * dt)
		r.due = clock + _R.randf_range(7.0, 16.0)
		r.house.rotation.y = lerp_angle(r.house.rotation.y, 0.0, dt * 3.0)
		r.arm.rotation.z = lerpf(r.arm.rotation.z, 0.25, dt * 3.0)
	else:
		if clock > r.due: r.to = _next_spot(at)
		# down, scoop, round, drop it, and back
		var u := fmod(clock * 0.24 + r.beat, 1.0)
		var low := smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.30, 0.46, u))
		var side := smoothstep(0.42, 0.60, u) * (1.0 - smoothstep(0.78, 0.97, u))
		r.arm.rotation.z = lerpf(0.22, -0.42, low) + 0.16 * smoothstep(0.60, 0.70, u) * (1.0 - smoothstep(0.74, 0.84, u))
		r.house.rotation.y = side * 1.75
		var now_full := u > 0.26 and u < 0.68
		if now_full != r.full:
			r.full = now_full
			var p := r.arm.global_transform * Vector3(0.76, -0.12, 0)
			for i in 7: fx.bit(p + Vector3(_R.randf_range(-0.12, 0.12), 0.0, _R.randf_range(-0.12, 0.12)), Vector3(_R.randf_range(-0.5, 0.5), _R.randf_range(0.2, 1.1) if now_full else 0.0, _R.randf_range(-0.5, 0.5)), 0.55, _R.randf_range(0.05, 0.11), [Color("#8f6a48"), Color("#a37c55"), Color("#6f5138")][i % 3], 5.0)
	var f := Vector2(cos(r.yaw), -sin(r.yaw)) * 0.33
	var h1 := park.land.ground(at.x + f.x, at.y + f.y)
	var h0 := park.land.ground(at.x - f.x, at.y - f.y)
	r.lean = lerpf(r.lean, clampf((h1 - h0) / 0.66, -0.8, 0.8), minf(1.0, dt * 6.0))
	r.transform = Transform3D(Basis(Vector3.UP, r.yaw) * Basis(Vector3.BACK, atan(r.lean)), Vector3(at.x, lerpf(r.position.y, maxf((h0 + h1) * 0.5, park.land.ground(at.x, at.y)), minf(1.0, dt * 8.0)), at.y))
## The water comes from below, in the middle.
func _spring(dt: float, fx: Fx) -> void:
	_puff += dt
	if _puff < 0.05: return
	_puff = 0.0
	var m := d.heart()
	if not _open.has(Vector2i(m % Land.N, m / Land.N)): m = Dig.number(_tiles[0].x, _tiles[0].y)
	var y := maxf(park.land.height(m % Land.N, m / Land.N) * Land.STEP, park.land.water[m] * Land.STEP - 0.14)
	var a := _R.randf() * TAU
	fx.bit(Vector3(m % Land.N + 0.5, y, m / Land.N + 0.5), Vector3(cos(a) * 0.7, _R.randf_range(1.6, 2.7), sin(a) * 0.7), 0.9, _R.randf_range(0.06, 0.13), [Color("#eefcff"), Color("#bfeaf5"), Color("#8fd4ea")][_R.randi() % 3], 5.0)

# ================================================================ ducks
func _ducklings() -> void:
	var n := clampi(_tiles.size() / 16, 1, 9)
	var at := Vector2.ZERO
	for i in n:
		var q := Duck.new()
		if i > 0 and i % 5 in [1, 2, 3] and n > 3: # three small ones behind their mother
			q.after = i - 1
			q.big = 0.6
			q.at = at
		else:
			at = Vector2(_tiles[_R.randi() % _tiles.size()]) + Vector2(0.5, 0.5)
			q.at = at
		q.to = q.at
		q.yaw = _R.randf() * TAU
		_ducks.append(q)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _shape("duck")
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, _duck_at(_ducks[i], 0.0, i))
		mm.set_instance_color(i, Color("#ffdf6e") if _ducks[i].big < 1.0 else ([Color("#fffaf0"), Color("#b98f6a"), Color("#d9c0a0")][i / 4 % 3]))
	_flock = MultiMeshInstance3D.new()
	_flock.multimesh = mm
	_flock.material_override = _mat
	_flock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flock.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(700, 200, 700))
	add_child(_flock)
func _duck_at(q: Duck, clock: float, i: int, shy := 1.0) -> Transform3D:
	var b := Basis(Vector3.UP, q.yaw) * Basis(Vector3.BACK, -1.25 * sin(clampf(q.dive, 0.0, 1.0) * PI) + 0.05 * sin(clock * 2.0 + i * 1.7))
	return Transform3D(b.scaled(Vector3.ONE * maxf(q.big * 1.45 * shy, 0.001)), Vector3(q.at.x, WATER - 0.02 + 0.012 * sin(clock * 1.6 + i * 2.3), q.at.y))
func _swim(clock: float, dt: float) -> void:
	var eye := get_viewport().get_camera_3d().global_position if Real.on else Vector3(0, 900, 0)
	for i in _ducks.size():
		var q := _ducks[i]
		var fast := 0.42
		if q.after >= 0:
			var m := _ducks[q.after]
			var gap := 0.44 if m.big >= 1.0 else 0.30
			q.to = m.at - Vector2(cos(m.yaw), -sin(m.yaw)) * gap
			fast = 0.62 if q.at.distance_to(m.at) > gap * 1.5 else 0.40
			if q.at.distance_to(m.at) < gap: fast = 0.0
		var off := q.to - q.at
		if q.dive > 0.0: q.dive -= dt * 0.6
		elif off.length() > 0.08:
			var turn := wrapf(atan2(-off.y, off.x) - q.yaw, -PI, PI)
			q.yaw += clampf(turn, -dt * 2.2, dt * 2.2)
			q.at += Vector2(cos(q.yaw), -sin(q.yaw)) * minf(off.length(), fast * dt) * maxf(0.0, cos(turn))
			q.due = clock + _R.randf_range(1.5, 7.0)
		elif q.after < 0 and clock > q.due:
			if _R.randf() < 0.3:
				q.dive = 1.0 # tail up, head under
				q.due = clock + 2.5
			else: q.to = _next_spot(q.at)
		if not _open.has(Vector2i(q.at)): # never on land
			q.at = q.at.lerp(q.to if q.after < 0 else _ducks[q.after].at, minf(1.0, dt * 2.0))
		var shy := smoothstep(0.7, 1.5, eye.distance_to(Vector3(q.at.x, WATER, q.at.y))) # out of the way of a train that comes through
		_flock.multimesh.set_instance_transform(i, _duck_at(q, clock, i, shy))

# ================================================================ what grows by itself
## Reeds, stones and lily pads in one 16 x 16 piece of the land.
static func banks(k: Kit, p: Park, ox: int, oy: int, plant := Callable()) -> void: # plant: takes every plant instead of k
	if p.dug.is_empty(): return
	if not plant.is_valid(): plant = func(id: int, variant: int, at: Transform3D) -> void: k.add(Nature.plant(id, variant), at)
	for j in Land.PLOT:
		for i in Land.PLOT:
			var x := ox + i
			var y := oy + j
			var t := Dig.number(x, y)
			if not p.dug.has(t) or p.busy.has(Vector2i(x, y)) or not p.land.wet(x, y): continue
			var d: Dig = p.digs.get(p.dug[t])
			if d == null or d.kind != "lake" or d.job == "new": continue
			var q := Dig.dice(x, y)
			var n := q % 100
			var deep := Land.GROUND - p.land.h[t]
			var at := Vector3(i + 0.3 + (q >> 7) % 5 * 0.1, 0, j + 0.3 + (q >> 9) % 5 * 0.1)
			if deep == 1:
				if n < 24: # reeds stand together
					for c in 1 + n % 3:
						var o := at + Vector3([0.0, 0.26, -0.2][c], 0, [0.0, -0.18, 0.24][c])
						o.y = p.land.ground(ox + o.x, oy + o.z)
						plant.call(Biome.REED, c, Transform3D(Basis(Vector3.UP, q + c).scaled(Vector3(1.3, 1.75, 1.3)), o))
				elif n < 33:
					at.y = p.land.ground(ox + at.x, oy + at.z) + 0.08
					plant.call(Biome.BOULDER, n % 4, Transform3D(Basis(Vector3.UP, q).scaled(Vector3.ONE * (0.75 + n % 4 * 0.12)), at))
			elif deep <= 3 and n < 15:
				for c in 2 + n % 3:
					var a := q * 0.7 + c * 2.2
					var o := Vector3(i + 0.5, WATER + 0.012 + c * 0.002, j + 0.5) + Vector3(cos(a), 0, sin(a)) * (0.10 + 0.10 * c)
					k.paint(["#5fae57", "#4f9d52", "#74bb5c"][c % 3]).ring(o, 0.0, 0.15 - c * 0.015, 7)
					if (n + c) % 4 == 0:
						k.paint(["#ffbfd2", "#fff6e2", "#e8679a"][n % 3]).cyl(o, 0.03, 0.07, 0.06, 6)
						k.paint("#f2bc52").cyl(o + Vector3(0, 0.05, 0), 0.025, 0.02, 0.03, 5)
