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
var _pos: PackedVector3Array; var _tan: PackedVector3Array; var _up: PackedVector3Array; var _dist: PackedFloat32Array; var _table: PackedFloat32Array; var _total := 0.0; var _time := 0.0; var _ok := false # see _look_up()
var _cars := 1; var _gap := 0.0; var _seats: Array[Transform3D] = []; var _spare := 0; var _spin := 0.0; var _wet := false; var _under := false
var _clock := -INF
var _worn := PackedInt64Array()      # what each seat shows: 0 nobody, otherwise who it is and what the arms do
var _with := {}                      # seats of other players who ride along -> what they look like, see Others
var _places := {}                    # who of them -> their seat
var _with_n := 0                     # one more whenever that changes
var _stood := PackedInt64Array()     # who sat in a train when it was last put in its place standing still. 0 it moves, -1 it is not there
var _bits: Array[MeshInstance3D] = []
var _made := 0
var _stream: MeshInstance3D = null   # its running water
var _feet := {}                      # where its legs stand or would like to, see TrackMesh.feet
var _room := Rect2i()                # the box round them
var _soil := {}                      # how high the ground was where they and the station stand

func setup(ride: Ride, m: Dictionary, pretend := false) -> void:
	r = ride; mats = m; fake = pretend; fx = m.get("fx"); var ln := r.line; var n: int = ln.pos.size()
	low = INF; tall = -INF
	for i in range(0, n, 6): low = minf(low, ln.pos[i].y); tall = maxf(tall, ln.pos[i].y)
	low -= 0.6; tall = tall - low + 1.0
	if r.job == "new": _lay_out(); return
	var k := Kit.new(); var w := Kit.new(); var tm := maker(); for i in r.list.size(): tm.piece(k, w, i)
	TrackMesh.platform(k, r); still = k.mesh(); if not w.empty(): _stream = _water(w)
	_settle(tm)
	_trains()

func _settle(tm: TrackMesh) -> void:
	_feet = tm.feet
	_room = Rect2i()
	for q: Vector4i in _feet:
		var t := Rect2i(q.x, q.y, 1, 1)
		_room = t if _room.size.x == 0 else _room.merge(t)
	_soil.clear()
	for q: Vector4i in _feet: _soil[Vector2i(q.x, q.y)] = _ground(Vector2i(q.x, q.y))
	for i in r.stations():
		var t: Vector2i = r.line.heads[i].tile()
		_soil[t] = _ground(t)
		_room = Rect2i(t, Vector2i.ONE) if _room.size.x == 0 else _room.merge(Rect2i(t, Vector2i.ONE))
## Something has changed in this box: would a leg have to go now, or could one stand again, or is the ground below them another?
func unsettled(box: Rect2i) -> bool:
	if not box.intersects(_room): return false
	var full := _taken()
	for q: Vector4i in _feet: if box.has_point(Vector2i(q.x, q.y)) and full.call(q.x, q.y, q.z, q.w) == _feet[q]: return true
	for t: Vector2i in _soil: if box.has_point(t) and not is_equal_approx(_ground(t), _soil[t]): return true
	return false
func _ground(t: Vector2i) -> float: return mats.land_at.call(t.x + 0.5, t.y + 0.5) if mats.has("land_at") else 0.0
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
	riders = _many(Doll.mesh(), n * cars * maxi(1, car.seats.size()), mats.get("rider"), true); where.resize(n); speed.resize(n); speed.fill(0.0); _last.resize(n); _last.fill(0.0)
	riders.visible_instance_count = 0; _look_up()
	if r.def.has("wet"): # where a drop ends in water
		var tan: PackedVector3Array = r.line.tan; var down := false
		for i in tan.size():
			if tan[i].y < -0.35: down = true
			elif down and tan[i].y > -0.15: down = false; splashes.append(r.line.dist[i])
	elif mats.has("pool_at"): # a train that goes through a lake throws up water on its way in and on its way out
		var pos: PackedVector3Array = r.line.pos
		var deep := false
		for i in range(0, pos.size(), 2):
			var now: bool = pos[i].y + 0.10 < mats.pool_at.call(pos[i].x, pos[i].z)
			if now != deep and i > 0: splashes.append(r.line.dist[i])
			deep = now
func _many(mesh: Mesh, n: int, mat: Material, custom := false) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = custom; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = n
	if custom:
		for i in n: mm.set_instance_color(i, Color.WHITE)
	for i in n: mm.set_instance_transform(i, AWAY)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; var p: Vector3 = r.line.pos[0]; mi.custom_aabb = AABB(p - Vector3(80, 20, 80), Vector3(160, 90, 160)); mm.custom_aabb = mi.custom_aabb; add_child(mi); return mm

func place(s: float) -> Transform3D:
	s = fposmod(s, _total); var i := clampi(_dist.bsearch(s) - 1, 0, _dist.size() - 2); var f := clampf((s - _dist[i]) / maxf(_dist[i + 1] - _dist[i], 0.0001), 0.0, 1.0)
	var t := _tan[i].lerp(_tan[i + 1], f).normalized(); var u := _up[i].lerp(_up[i + 1], f); u = (u - t * u.dot(t)).normalized(); return Transform3D(Basis(t, u, t.cross(u)), _pos[i].lerp(_pos[i + 1], f))
## The train stands in the middle of the station, but the sums start and end at its edge. Slide from one to the other out on the line.
func shown(s: float) -> float: var slide := minf(12.0, _total * 0.33); return s + nose * maxf(1.0 - smoothstep(0.0, slide, s), smoothstep(_total - slide, _total, s))
func along(t: float) -> float: var q := clampf(t / Physics.TICK, 0.0, _table.size() - 1.001); var i := int(q); return lerpf(_table[i], _table[i + 1], q - i)

## Everything frame() needs, looked up once: it runs for every train on screen in every frame.
func _look_up() -> void:
	var ln := r.line; _pos = ln.pos; _tan = ln.tan; _up = ln.up; _dist = ln.dist; _total = ln.length; _ok = r.result.get("ok", false); if _ok: _table = r.result.table; _time = r.result.time
	_cars = r.def.cars; _gap = r.def.gap; _seats.assign(car.seats); _spare = _cars if not mats.has("rider") else 1 if car.get("empty_lead", false) else 0; _spin = (0.9 if r.def.car == "mouse" else 0.35) if car.spin else 0.0; _wet = r.def.has("wet"); _under = r.def.has("under")
	_worn.resize(riders.instance_count); _worn.fill(0); _stood.resize(where.size()); _stood.fill(0)

## Look again in the next frame, even if the game stands still.
func again() -> void: _clock -= 0.0001
func frame(clock: float) -> void:
	if lead == null or not _ok or clock == _clock: return
	var dt := clock - _clock; _clock = clock; var per := _seats.size(); var moved := false # somebody sat down or got out
	for i in where.size():
		var q: Dictionary = r.cars[i] if i < r.cars.size() else {}; var s := 0.0; var on: Array = []; var here := true
		if fake: s = along(fmod(clock + i * _time / where.size(), _time))
		elif q.is_empty(): here = i == 0                 # closed or broken: one train rests at the platform
		elif q.s == "shed": here = false
		else:
			on = q.on
			if q.s == "go": s = along(q.t)
		var v := s - _last[i]; _last[i] = s; var fast := false
		if v >= 0.0 and v < 3.0 + dt * 15.0 and dt > 0.0: speed[i] = lerpf(speed[i], v / dt, 1.0 - exp(-dt * 13.0)); fast = v / dt > 2.7
		if not here:
			if _stood[i] == -1: continue
			_stood[i] = -1; lead.set_instance_transform(i, AWAY)
			for c in _cars - 1: rest.set_instance_transform(i * (_cars - 1) + c, AWAY)
			for n in range(i * _cars * per, (i + 1) * _cars * per): _worn[n] = 0; riders.set_instance_transform(n, AWAY)
			moved = true
			continue
		if v == 0.0 and not _wet and not fake: # it stands. Nothing to do as long as the same people sit in it
			var mark := 7 + _with_n
			for g: Guest in on: mark = mark * 31 + (g.look + 2 if g.mode == Guest.RIDE else 1)
			if mark == _stood[i]: continue
			_stood[i] = mark
		else: _stood[i] = 0
		var top := shown(s)
		for c in _cars:
			var x := place(top - c * _gap)
			if _spin > 0.0: x.basis = x.basis * Basis(Vector3.UP, s * _spin + i)
			if _wet and c == 0: x.origin.y += sin(clock * 2.3 + i) * 0.012
			if c == 0: lead.set_instance_transform(i, x); where[i] = x
			else: rest.set_instance_transform(i * (_cars - 1) + c - 1, x)
			var up := 1 if fast and x.basis.x.y < -0.12 and not _under else 0; var n := (i * _cars + c) * per - 1; var g := (c - _spare) * per - 1
			for j in per:
				n += 1; g += 1; var who := -1
				if fake: who = n * 7919 + 13 if c >= _spare else -1
				elif g >= 0 and g < on.size(): var p: Guest = on[g]; if p.mode == Guest.RIDE: who = p.look
				if _with.has(n): who = _with[n]
				if n == me: who = -1
				if who < 0:
					if _worn[n] != 0: _worn[n] = 0; riders.set_instance_transform(n, AWAY); moved = true
					continue
				riders.set_instance_transform(n, x * _seats[j]); var k := who * 2 + up + 1
				if _worn[n] != k: moved = moved or _worn[n] == 0; _worn[n] = k; riders.set_instance_custom_data(n, Doll.dress(who, up))
		if fx and v > 0.0:
			for p in splashes:
				if s - v < p and s >= p: fx.splash(place(top).origin, 0.6 + minf(v / dt / 60.0, 0.4) * 6.0, bool(r.def.car == "barge"))
	if moved: # nothing is drawn for the empty seats behind the last taken one
		var top := _worn.size()
		while top > 0 and _worn[top - 1] == 0: top -= 1
		riders.visible_instance_count = top

func seat_view(i: int) -> Transform3D: # a little above the front seat, looking along the line
	if where.is_empty(): return global_transform
	var x := where[clampi(i, 0, where.size() - 1)]; var y := 0.42 if not r.def.has("under") else -0.34; var ahead := place(shown(_last[clampi(i, 0, _last.size() - 1)]) + 1.1); var at := x.origin + x.basis.y * y - x.basis.x * 0.12; var to := ahead.origin + ahead.basis.y * (y - 0.10)
	return Transform3D(Basis.looking_at(to - at, x.basis.y), at)

# ---- from a seat, see Real
var me := -1                         # the seat we sit in ourselves: nobody else is drawn there
var _fine: Array[MeshInstance3D] = [] # the line in finer shapes, in pieces, so that those behind us are left out
var _maker: TrackMesh = null
var _next := 0
func finer(base: MeshInstance3D, until: int, swap: Callable) -> bool:
	if lead == null: return true
	if _maker == null:
		_maker = maker(); _next = 0
		var c := Cars.make(r.def.car, r.cols)
		swap.call(lead, c.lead)
		if rest: swap.call(rest, c.rest)
		swap.call(riders, Doll.mesh())
	while _next < r.list.size():
		if Time.get_ticks_usec() > until: return false
		var k := Kit.new(); var w := Kit.new(); var some := 0
		while _next < r.list.size() and some < 6: _maker.piece(k, w, _next); _next += 1; some += 1
		if _next >= r.list.size(): TrackMesh.platform(k, r)
		for q: Array in [[k, mats.solid], [w, mats.flow]]:
			if q[0].empty(): continue
			var mi := MeshInstance3D.new(); mi.mesh = q[0].mesh(); mi.material_override = q[1]; mi.visible = false; add_child(mi); _fine.append(mi)
			if q[0] == w: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in _fine: mi.visible = true
	base.visible = false
	if _stream: _stream.visible = false
	return true
func plainer(base: MeshInstance3D) -> void:
	for mi in _fine: mi.queue_free()
	_fine.clear(); _maker = null; me = -1; _wish = -1; base.visible = true
	if _stream: _stream.visible = true
## Other players ride along: [who, the seat they have chosen, what they look like]. Whoever rides with us sits beside us.
func take_along(l: Array) -> void:
	var o := {}
	var places := {}
	if lead and not where.is_empty() and not _seats.is_empty():
		for q: Array in l:
			var n := _seat_for(q[1], o)
			if n < 0: continue
			o[n] = q[2]
			places[q[0]] = n
	_places = places
	if o == _with: return
	_with = o
	_with_n += 1
	again()
func _seat_for(no: int, taken: Dictionary) -> int:
	var per := _seats.size()
	var first := _spare if _spare < _cars else 0
	var t := 0
	var c := 0
	if me >= 0:
		t = me / (_cars * per)
		c = me / per % _cars
		if per > 1 and not taken.has(me ^ 1) and (me ^ 1) % per < per and (me ^ 1) / per == me / per: return me ^ 1
	else:
		var rows := maxi(1, chairs() / where.size())
		t = no / rows % where.size()
		for i in where.size():
			if _stood[t] != -1: break
			t = (t + 1) % where.size()
		c = [first, _cars - 1, (first + _cars) / 2][no % rows]
	for i in _cars: # the nearest car that has a seat
		for k: int in [c + i, c - i]:
			if k < first or k >= _cars: continue
			for j in per:
				var n := (t * _cars + k) * per + j
				if n != me and not taken.has(n): return n
	return -1
## Where another player sits, a little above their head.
func friend_at(id: int) -> Vector3:
	if where.is_empty(): return global_position
	var n: int = _places.get(id, 0)
	var t := clampi(n / maxi(1, _cars * _seats.size()), 0, where.size() - 1)
	var x := place(shown(_last[t]) - (n / maxi(1, _seats.size()) % _cars) * _gap)
	return x.origin + x.basis.y * (0.55 if not _under else -0.2)
func chairs() -> int: return where.size() * mini(3, _cars - (_spare if _spare < _cars else 0))
func chair(i: int) -> Transform3D:
	if where.is_empty() or _seats.is_empty(): return global_transform
	var rows := chairs() / where.size(); var first := _spare if _spare < _cars else 0
	var t := _train(i); var c: int = [first, _cars - 1, (first + _cars) / 2][i % rows]
	var j := 0 if c < _cars - 1 or _cars == 1 else _seats.size() - 1
	me = (t * _cars + c) * _seats.size() + j
	var x := lead.get_instance_transform(t) if c == 0 else rest.get_instance_transform(t * (_cars - 1) + c - 1)
	return (x if x.basis.x.length_squared() > 0.1 else place(shown(_last[t]) - c * _gap)) * _seats[j] # not put in its place yet: there is where it will be
var _wish := -1; var _ours := 0      # the train that goes with this seat, and the one we sit in: when ours goes to the shed we change into the next that is out
func _train(i: int) -> int:
	var t := i / (chairs() / where.size()) % where.size()
	if t != _wish: _wish = t; _ours = t
	for q in where.size():
		if _stood[_ours] != -1: break
		_ours = (_ours + 1) % where.size()
	return _ours
## The seat to begin with: at the front of the train that stands at the platform, or else of the one that comes home first.
func first_chair() -> int:
	var best := 0
	var soon := INF
	for i in mini(where.size(), r.cars.size()):
		var q: Dictionary = r.cars[i]
		var left := 0.0 if q.s == "in" else (float(r.result.time) - float(q.t) if q.s == "go" else INF)
		if left < soon: soon = left; best = i
	return best * (chairs() / maxi(1, where.size()))
## The light of the nearest lamp in a tunnel, where that seat is.
func gleam(i: int) -> Color:
	if _maker == null: return Color.BLACK
	var s := fposmod(shown(pace(i).x), _total)
	var q := clampi(_dist.bsearch(s), 0, _dist.size() - 1)
	var j := q / TrackMesh.LAMPS * TrackMesh.LAMPS + TrackMesh.LAMPS / 2
	if j >= _dist.size() or _maker.bore(j) < 2: return Color(0.04, 0.045, 0.06)
	var c := _maker._tint(j)
	return Color(c.r, c.g * lerpf(c.g, 1.0, 0.5), c.b * lerpf(c.b, 1.0, 0.5)) * (0.62 / (1.0 + pow((s - _dist[j]) / 0.36, 2.0))) + Color(0.04, 0.045, 0.06)
## How far along the line that seat is, and how fast its train goes.
func pace(i: int) -> Vector2: var t := _train(i); return Vector2(_last[t], speed[t])
var _jobs := PackedByteArray()       # what each piece does to a train
## What the track does just now to the train of this seat: 1 a chain pulls it, 2 brakes, 3 a booster, 4 a station, 5 holding brakes, 6 white water, 0 it rolls. The same sum as in Physics.run().
func job(i: int) -> int:
	if not _ok: return 0
	if _jobs.size() != r.list.size():
		_jobs.resize(r.list.size())
		for q in r.list.size(): _jobs[q] = { stn = 4, brk = 2, bst = 3, blk = 5, churn = 6 }.get(Track.piece(r.list[q]).word, 1 if Track.chained(r.list[q]) else 0)
	var o := 0
	var s := _last[_train(i)]
	for c in _cars:
		var j := _jobs[r.line.who[clampi(_dist.bsearch(fposmod(s - c * _gap, _total)) - 1, 0, _dist.size() - 1)]]
		if j == 1 or j == 2 or j == 3 or j == 5 or c == 0: o = j
	return o
