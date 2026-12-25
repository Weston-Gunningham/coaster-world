class_name PeopleView
extends Node3D
## Draws everybody who is on foot, and what they drop. The crowd tells it about each new step; the walking itself happens on the graphics chip.

const MOST := 720
const FOOD := ["", "burger", "soda", "ice cream", "popcorn", "fries", "coffee", "noodles"]
var folk := MultiMeshInstance3D.new()
var bits := MultiMeshInstance3D.new()
var spills := MultiMeshInstance3D.new()
var mat := ShaderMaterial.new()
var park: Park = null
var near: Bystanders = null               # while we sit on a ride
var _bit := {}
var _spill := {}

static func v3(a: Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for c: Color in a: o.append(Vector3(c.r, c.g, c.b))
	return o

func _init(solid: Material) -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/people.json")); var b := PackedVector4Array(); var h := PackedVector4Array(); var at := PackedVector3Array()
	for s in info.sizes: b.append(Vector4(s.w, s.h, s.foot, s.y)); h.append(Vector4(s.hw, s.hh, s.hf, s.hy))
	for q in info.head: at.append(Vector3(q[0], q[1], q[2]))
	mat.shader = Paints.of("people"); mat.render_priority = 126; mat.set_shader_parameter("sheet", load("res://art/people.png")); mat.set_shader_parameter("body", b); mat.set_shader_parameter("hats", h); mat.set_shader_parameter("head_at", at)
	mat.set_shader_parameter("skins", v3(Guest.SKINS)); mat.set_shader_parameter("hairs", v3(Guest.HAIRS)); mat.set_shader_parameter("shirts", v3(Guest.SHIRTS)); mat.set_shader_parameter("legs", v3(Guest.LEGS))
	mat.set_shader_parameter("items", v3([Color("#e8a33a"), Color("#b0573f"), Color("#5fa8e0"), Color("#ffbfd2"), Color("#fff1c9"), Color("#f2bc52"), Color("#80563f"), Color("#d9d47c")]))
	var q := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0)]); q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_make(folk, q, MOST, mat)
	var k := Kit.new(); var R := RandomNumberGenerator.new(); R.seed = 4
	for i in 5:
		var p := Vector3(R.randf_range(-0.3, 0.3), 0.045, R.randf_range(-0.3, 0.3)); k.paint(["#fff6e2", "#e2574f", "#f2bc52", "#86b8e8", "#fff6e2"][i]).push(Transform3D(Basis(Vector3.UP, R.randf() * TAU), p)).box(Vector3.ZERO, Vector3(0.10, 0.03, 0.07) if i % 2 else Vector3(0.06, 0.08, 0.06)).pop()
	_make(bits, k.mesh(), 400, solid); k = Kit.new(); k.paint("#b9c05a").ring(Vector3(0, 0.05, 0), 0.0, 0.20, 7).ring(Vector3(0.16, 0.05, 0.10), 0.0, 0.10, 6); k.paint("#e0a04c").box(Vector3(0.05, 0.05, 0), Vector3(0.05, 0.02, 0.05)).box(Vector3(-0.08, 0.05, 0.05), Vector3(0.04, 0.02, 0.04))
	_make(spills, k.mesh(), 80, solid)

func _make(m: MultiMeshInstance3D, mesh: Mesh, n: int, material: Material) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = n; m.multimesh = mm; m.material_override = material; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(700, 200, 700)); mm.custom_aabb = m.custom_aabb
	for i in n: mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -900, 0)))
	add_child(m)

func attach(p: Park) -> void:
	if park and park.crowd: park.crowd.view = null
	if near: near.forget()
	park = p; _bit.clear(); _spill.clear(); _crew.clear(); _spare = range(CREW, MOST); _crew_at = -1.0
	for m in [folk, bits, spills]:
		for i in m.multimesh.instance_count: m.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -900, 0)))
	for m in [bits, spills]: m.multimesh.visible_instance_count = 0; m.visible = false
	p.crowd.view = self
	for g in p.crowd.people:
		if g.mode != Guest.RIDE: leg(g)
	for c in p.crowd.dirty: litter(c)

func leg(g: Guest) -> void:
	if g.i >= MOST: return
	var d := g.to - g.from; var food := FOOD.find(g.hold) if g.hold != "" else 0
	_step(g.i, Transform3D(Basis(d, Vector3(fmod(g.t0, 4096.0), g.dur, g.pose + g.face * 16 + g.turn * 64), Vector3(g.look, g.has + maxi(food, 0) * 32, g.off.x + 0.5)), g.from))
func gone(i: int) -> void:
	if i < MOST: _step(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -900, 0)))
func _step(i: int, t: Transform3D) -> void:
	if near == null or not near.step(i, t): folk.multimesh.set_instance_transform(i, t)

func litter(c: int) -> void:
	var net := park.net; _put(bits, _bit, c, net.litter[c] > 0, 0.7 + net.litter[c] * 0.16); _put(spills, _spill, c, net.puddle[c] > 0, 1.0)
func _put(m: MultiMeshInstance3D, used: Dictionary, c: int, on: bool, s: float) -> void:
	if on:
		if not used.has(c):
			if used.size() >= m.multimesh.instance_count: return
			var taken := {}
			for q in used: taken[used[q]] = 1
			var i := 0
			while taken.has(i): i += 1
			used[c] = i; if i >= m.multimesh.visible_instance_count: m.multimesh.visible_instance_count = i + 1; m.visible = true
		m.multimesh.set_instance_transform(used[c], Transform3D(Basis(Vector3.UP, c * 1.7).scaled(Vector3(s, 1, s)), park.net.spot(c)))
	elif used.has(c):
		var i: int = used[c]; m.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -900, 0))); used.erase(c)
		if i == m.multimesh.visible_instance_count - 1: # only as many as are in use get drawn
			var most := -1; for q in used: most = maxi(most, used[q])
			m.multimesh.visible_instance_count = most + 1; m.visible = most >= 0

# ---- building crews: only for the eye, they walk round a site and hammer
const CREW := 680                 # their places in the drawing list, after the crowd
var _crew := {}                   # ride number -> the people at work on it
var _spare: Array = []
var _crew_at := -1.0
var _R := RandomNumberGenerator.new()
func _crews() -> void:
	var t := park.clock
	if t >= _crew_at - 0.2 and t < _crew_at: return
	_crew_at = t + 0.2
	for id: int in _crew.keys():
		var r: Variant = _site(id)
		if r != null and r.job != "": continue
		for g: Guest in _crew[id]:
			gone(g.i)
			_spare.append(g.i)
		_crew.erase(id)
		_rims.erase(id)
	for r: Variant in park.rides.values() + park.digs.values(): # rides, lakes and hills
		if r.job == "": continue
		if not _crew.has(r.id):
			var all := []
			if r is Dig: _rims[r.id] = _stands(r)
			for i in (3 if r is Dig else (2 if r.sort == "shop" else (4 if r.sort == "track" else 3))):
				if _spare.is_empty(): break
				var g := Guest.new()
				g.i = _spare.pop_back()
				g.look = Guest.dress(_R, "mechanic") & ~(31 << 6) | ([8, 2, 0, 3][i] << 6)
				g.off.x = _R.randf() - 0.5
				g.qd = _round(r) * _R.randf() if r is Ride else 0.0 # how far round the site they are
				g.joined = g.qd
				g.from = _site_spot(r, g)
				g.to = g.from
				g.t0 = t
				g.mode = Guest.WORK
				all.append(g)
			_crew[r.id] = all
		for g: Guest in _crew[r.id]: if t >= g.due or g.due > t + 60.0: _crew_step(r, g, t)
func _site(id: int) -> Variant: return park.rides.get(id, park.digs.get(id))
var _rims := {}                   # number of a lake or a hill -> where the crew can stand beside it
func _stands(d: Dig) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p in d.rim(): if Land.inside(int(p.x), int(p.y)) and not park.busy.has(Vector2i(p)): o.append(p)
	return o
## How long it is round the site.
func _round(r: Ride) -> float: return 1000.0 if r.sort == "track" else 2.0 * (r.def.get("w", 1) + r.def.get("d", 1) + 1.1)
func _site_spot(r: Variant, g: Guest) -> Vector3:
	var p := Vector3.ZERO
	if r is Dig: # a few steps along the tape
		var l: PackedVector2Array = _rims[r.id]
		if l.is_empty(): return r.middle()
		var q := l[_R.randi() % l.size()]
		for i in 12:
			if g.from == Vector3.ZERO or (Vector2(g.from.x, g.from.z).distance_to(q) < 2.6 and Vector2(g.from.x, g.from.z).distance_to(q) > 0.3): break
			q = l[_R.randi() % l.size()]
			if i == 11: q = Vector2(g.from.x, g.from.z)
		p = Vector3(q.x, 0, q.y)
	elif r.sort == "track": # near where the line is growing
		var pos: PackedVector3Array = r.line.pos
		var head: float = r.progress(park.now()) if r.job == "new" else _R.randf()
		p = pos[clampi(int(pos.size() * head) + _R.randi_range(-14, 5), 0, pos.size() - 1)] + Vector3(_R.randf_range(-0.7, 0.7), 0, _R.randf_range(-0.7, 0.7))
	else:
		var w := float(r.def.get("w", 1)) + 0.55
		var d := float(r.def.get("d", 1)) + 0.55
		var u := fposmod(g.qd, 2.0 * (w + d))
		if u < w: p = Vector3(u - w * 0.5, 0, d * 0.5)
		elif u < w + d: p = Vector3(w * 0.5, 0, d * 0.5 - (u - w))
		elif u < w * 2.0 + d: p = Vector3(w * 0.5 - (u - w - d), 0, -d * 0.5)
		else: p = Vector3(-w * 0.5, 0, u - w * 2.0 - d - d * 0.5)
		p = Transform3D(r.facing(), r.middle()) * p
	p.y = park.land.ground(p.x, p.z)
	return p
static func _way(d: Vector3) -> int: return (0 if d.x > 0.0 else 2) if absf(d.x) > absf(d.z) else (1 if d.z > 0.0 else 3)
func _crew_step(r: Variant, g: Guest, t: float) -> void:
	g.from = g.to
	g.t0 = t
	if absf(g.joined - g.qd) < 0.01 and g.pose == Guest.P_WALK: # there: to work
		g.pose = Guest.P_FIX if _R.randf() < 0.8 else Guest.P_STAND
		g.dur = 0.01
		g.due = t + _R.randf_range(2.5, 7.0)
		g.turn = _way(r.middle() - g.to) if r is Dig or r.sort != "track" else _R.randi() % 4
		g.face = g.turn
	else: # on to another spot, one side of the site at a time
		if absf(g.joined - g.qd) < 0.01: g.joined = g.qd + _R.randf_range(0.8, 2.6) * (1.0 if _R.randf() < 0.5 else -1.0)
		var to := g.joined
		if r is Ride and r.sort != "track":
			var w := float(r.def.get("w", 1)) + 0.55
			var d := float(r.def.get("d", 1)) + 0.55
			var lap := 2.0 * (w + d)
			for k in [-2, -1, 0, 1, 2]:
				for c: float in [0.0, w, w + d, w * 2.0 + d]:
					var corner: float = c + k * lap
					if (g.joined > g.qd and corner > g.qd + 0.01 and corner < to) or (g.joined < g.qd and corner < g.qd - 0.01 and corner > to): to = corner
		g.qd = to
		g.to = _site_spot(r, g)
		var far := g.from.distance_to(g.to)
		g.pose = Guest.P_WALK
		g.dur = maxf(0.05, far / 0.95)
		g.due = t + g.dur
		g.face = _way(g.to - g.from)
		g.turn = g.face
	leg(g)

var _told := []                   # what the paint already knows
func frame(view: View, light: Vector3) -> void:
	_crews()
	mat.set_shader_parameter("now", fmod(park.clock, 4096.0))
	var ride := view.real != null; var q := [view.vp.size, view.tile, light, park.rain, ride]
	if q == _told: return
	_told = q; mat.set_shader_parameter("screen_px", Vector2(view.vp.size)); mat.set_shader_parameter("sunlight", light); mat.set_shader_parameter("rain", park.rain)
	var row := 6
	if not ride: for i in View.ZOOMS.size(): if View.ZOOMS[i] <= view.tile + 0.6: row = i
	mat.set_shader_parameter("row", row); mat.set_shader_parameter("ppu", (View.ZOOMS[row]) / sqrt(2.0))
