class_name TrackView
extends Node3D
## A tracked ride on the map: the finished line as one mesh, its running water, and the trains with everybody in them.

const AWAY := RideView.AWAY
var r: Ride = null
var mats := {}
var still: ArrayMesh = null          # everything that does not move
var tall := 4.0
var low := 0.0
var car := {}
var lead: MultiMesh = null
var rest: MultiMesh = null
var riders: MultiMesh = null
var nose := 1.0                      # how far ahead of the physics the train stands in the station
var span := 0.0
var fake := false
var where: Array[Transform3D] = []   # first car of every train, for the ride camera and the sounds
var speed: PackedFloat32Array = []
var splashes := PackedFloat32Array()
var fx: Fx = null
var _last := PackedFloat32Array()
var _bits: Array[MeshInstance3D] = []
var _made := 0

func setup(ride: Ride, m: Dictionary, pretend := false) -> void:
	r = ride; mats = m; fake = pretend; fx = m.get("fx"); var ln := r.line; var n: int = ln.pos.size()
	low = INF; tall = -INF
	for i in range(0, n, 6): low = minf(low, ln.pos[i].y); tall = maxf(tall, ln.pos[i].y)
	low -= 0.6; tall = tall - low + 1.0
	if r.job == "new": _lay_out(); return
	var k := Kit.new(); var w := Kit.new(); var tm := maker(); for i in r.list.size(): tm.piece(k, w, i)
	TrackMesh.platform(k, r); still = k.mesh(); if not w.empty(): _water(w)
	_trains()

func maker() -> TrackMesh: return TrackMesh.new().setup(r.def, r.cols, r.list, r.line, mats.get("land_at", func(_x: float, _z: float) -> float: return r.z * Land.STEP), _taken())
func _taken() -> Callable:
	if not mats.has("taken"): return func(_x: int, _y: int, _a: int, _b: int) -> bool: return false
	var f: Callable = mats.taken; var me := r.id
	return func(x: int, y: int, a: int, b: int) -> bool: return f.call(me, x, y, a, b)
func _water(w: Kit) -> MeshInstance3D: var mi := MeshInstance3D.new(); mi.mesh = w.mesh(); mi.material_override = mats.flow; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); return mi

# while a crew is laying it: small lengths that appear one after another
func _lay_out() -> void:
	still = ArrayMesh.new(); var tm := maker(); var n := r.list.size(); var each := maxi(1, ceili(n / 28.0)); var i := 0
	while i < n:
		var k := Kit.new(); var w := Kit.new()
		for j in range(i, mini(n, i + each)): tm.piece(k, w, j)
		if i == 0: TrackMesh.platform(k, r)
		var mi := MeshInstance3D.new(); mi.mesh = k.mesh(); mi.material_override = mats.solid; mi.visible = false; add_child(mi); _bits.append(mi); i += each
func build_to(q: float) -> void:
	var n := ceili(q * _bits.size())
	for i in _bits.size(): _bits[i].visible = i < n

func _trains() -> void:
	car = Cars.make(r.def.car, r.cols); var cars: int = r.def.cars; var n := r.trains; span = (cars - 1) * float(r.def.gap); nose = (r.stations() + span) * 0.5
	lead = _many(car.lead, n, mats.solid); if cars > 1: rest = _many(car.rest, n * (cars - 1), mats.solid)
	riders = _many(Doll.mesh(), n * cars * maxi(1, car.seats.size()), mats.rider, true); where.resize(n); speed.resize(n); speed.fill(0.0); _last.resize(n); _last.fill(0.0)
	for i in riders.instance_count: riders.set_instance_transform(i, AWAY)
	if r.def.has("wet"): # where a drop ends in water
		var tan: PackedVector3Array = r.line.tan; var down := false
		for i in tan.size():
			if tan[i].y < -0.35: down = true
			elif down and tan[i].y > -0.15: down = false; splashes.append(r.line.dist[i])
func _many(mesh: Mesh, n: int, mat: Material, custom := false) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = custom; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = n
	if custom:
		for i in n: mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; var p: Vector3 = r.line.pos[0]; mi.custom_aabb = AABB(p - Vector3(80, 20, 80), Vector3(160, 90, 160)); add_child(mi); return mm

func place(s: float) -> Transform3D:
	var ln := r.line; var d: PackedFloat32Array = ln.dist; var total: float = ln.length; s = fposmod(s, total); var i := clampi(d.bsearch(s) - 1, 0, d.size() - 2); var f := clampf((s - d[i]) / maxf(d[i + 1] - d[i], 0.0001), 0, 1)
	var t: Vector3 = (ln.tan[i] as Vector3).lerp(ln.tan[i + 1], f).normalized(); var u: Vector3 = (ln.up[i] as Vector3).lerp(ln.up[i + 1], f); u = (u - t * u.dot(t)).normalized(); return Transform3D(Basis(t, u, t.cross(u)), (ln.pos[i] as Vector3).lerp(ln.pos[i + 1], f))
## The train stands in the middle of the station, but the sums start and end at its edge. Slide from one to the other out on the line.
func shown(s: float) -> float:
	var total: float = r.line.length; var ease_ := minf(12.0, total * 0.33); return s + nose * maxf(1.0 - smoothstep(0.0, ease_, s), smoothstep(total - ease_, total, s))
func along(t: float) -> float: var tb: PackedFloat32Array = r.result.table; var q := clampf(t / Physics.TICK, 0.0, tb.size() - 1.001); var i := int(q); return lerpf(tb[i], tb[i + 1], q - i)

func frame(clock: float) -> void:
	if lead == null or not r.result.get("ok", false): return
	var cars: int = r.def.cars; var gap: float = r.def.gap; var seats: Array = car.seats; var per := seats.size(); var spare: int = 1 if car.get("empty_lead", false) else 0
	for i in r.trains:
		var q: Dictionary = r.cars[i] if i < r.cars.size() else {}; var s := 0.0; var on: Array = []; var here := true
		if fake: s = along(fmod(clock + i * float(r.result.time) / r.trains, r.result.time))
		elif q.is_empty(): here = i == 0                 # closed or broken: one train rests at the platform
		elif q.s == "shed": here = false
		elif q.s == "go": s = along(q.t); on = q.on
		else: on = q.on
		var v := s - _last[i]; _last[i] = s; if v >= 0.0 and v < 3.0: speed[i] = lerpf(speed[i], v * 60.0, 0.2)
		if not here:
			lead.set_instance_transform(i, AWAY)
			for c in cars - 1: rest.set_instance_transform(i * (cars - 1) + c, AWAY)
			for j in cars * per: riders.set_instance_transform(i * cars * per + j, AWAY)
			continue
		var top := shown(s); var fast := v > 0.045
		for c in cars:
			var x := place(top - c * gap)
			if car.spin: x.basis = x.basis * Basis(Vector3.UP, s * (0.9 if r.def.car == "mouse" else 0.35) + i)
			if r.def.has("wet") and c == 0: x.origin.y += sin(clock * 2.3 + i) * 0.012
			if c == 0: lead.set_instance_transform(i, x); where[i] = x
			else: rest.set_instance_transform(i * (cars - 1) + c - 1, x)
			for j in per:
				var n := i * cars * per + c * per + j; var g := (c - spare) * per + j
				if (c < spare) or (not fake and (g >= on.size() or (on[g] as Guest).mode != Guest.RIDE)): riders.set_instance_transform(n, AWAY); continue
				riders.set_instance_transform(n, x * (seats[j] as Transform3D)); riders.set_instance_custom_data(n, Doll.dress((n * 7919 + 13) if fake else (on[g] as Guest).look, 1.0 if fast and x.basis.x.y < -0.12 and not r.def.has("under") else 0.0))
		if fx and v > 0.0:
			for p in splashes:
				if s - v < p and s >= p: fx.splash(place(top).origin, 0.6 + v * 6.0, bool(r.def.car == "barge"))

func seat_view(i: int) -> Transform3D: # a little above the front seat, looking along the line
	if where.is_empty(): return global_transform
	var x := where[clampi(i, 0, where.size() - 1)]; var y := 0.42 if not r.def.has("under") else -0.34; var ahead := place(shown(_last[clampi(i, 0, _last.size() - 1)]) + 1.1); var at := x.origin + x.basis.y * y - x.basis.x * 0.12; var to := ahead.origin + ahead.basis.y * (y - 0.10)
	return Transform3D(Basis.looking_at(to - at, x.basis.y), at)
