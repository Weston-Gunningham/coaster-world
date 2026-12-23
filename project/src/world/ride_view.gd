class_name RideView
extends Node3D
## One ride on the map: the part that stands still, the parts that move, whoever sits on it, and the scaffolding while a crew is at work.

const AWAY := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -900, 0))
var r: Ride = null
var mats := {}
var base := MeshInstance3D.new()
var parts: Array[MultiMesh] = []
var riders: MultiMesh = null
var tint: Array = []
var cars: TrackView = null
var site: MeshInstance3D = null
var rising: ShaderMaterial = null
var tall := 4.0
var _paint := ""
var _posed := -1.0
var guests: Array = []          # who sits where right now
var _box := AABB()
var seats_at := {}              # where each seat is now, for the ride camera
var fake := false               # a model for the gallery or a build ghost: fill every seat with somebody
var land: Land = null           # what it stands on; boats look here for their lake

func setup(ride: Ride, m: Dictionary) -> RideView:
	r = ride; mats = m; add_child(base); base.material_override = mats.solid; dress(); return self

func dress() -> void:
	_paint = _key(); _posed = -1.0
	for c in get_children():
		if c != base: c.queue_free(); remove_child(c)
	parts.clear(); riders = null; cars = null; site = null; rising = null
	position = r.middle(); basis = r.facing()
	if r.sort == "shop":
		base.mesh = Shops.make(r.key, r.cols, r.level if r.built else 1).mesh(); tall = 1.3
	elif r.sort == "track":
		position = Vector3.ZERO; basis = Basis.IDENTITY; cars = TrackView.new(); add_child(cars); cars.setup(r, mats, fake); base.mesh = cars.still; tall = cars.tall
	else:
		var o := Flat.build(r.key, r.cols); base.mesh = o.base.mesh(); tint = o.tint; tall = float(r.def.h) * Land.STEP
		for p in o.parts: parts.append(_many(p.kit.mesh(), p.n, mats.solid, not tint.is_empty()))
		for i in parts.size():
			if not tint.is_empty():
				for j in parts[i].instance_count: parts[i].set_instance_color(j, Color.WHITE)
		if not tint.is_empty() and not parts.is_empty(): # the last kind of part comes in different colours
			for j in parts[-1].instance_count: parts[-1].set_instance_color(j, Color(str(tint[j % tint.size()])))
		if r.def.has("lake"): _ring.clear()
		if o.seats > 0:
			riders = _many(Doll.mesh(), o.seats, mats.rider, false, true)
			for i in o.seats: riders.set_instance_transform(i, AWAY)
	if r.job != "": _scaffold()

func _many(mesh: Mesh, n: int, mat: Material, coloured := false, custom := false) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = coloured or custom; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = n
	if custom: # this renderer reads black for a copy without a colour of its own
		for i in n: mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.custom_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 24, 12)); add_child(mi); return mm

func _key() -> String: return "%s %s %d %s" % [r.key, str(r.cols), r.level if r.sort == "shop" else 1, r.job]
## Colours, level or building work changed.
func refresh() -> void: if _key() != _paint: dress()

# ---- what Flat.pose talks to
func put(part: int, i: int, t: Transform3D) -> void: parts[part].set_instance_transform(i, t)
func seat(i: int, t: Transform3D, up: bool) -> void:
	if riders == null or i >= riders.instance_count: return
	seats_at[i] = t
	if i < guests.size(): riders.set_instance_transform(i, t); riders.set_instance_custom_data(i, Doll.dress(guests[i], 1.0 if up else 0.0))
	else: riders.set_instance_transform(i, AWAY)

func frame(clock: float, now: float) -> void:
	if r.job != "": _grow(now); if r.job == "new": return
	if r.sort == "shop": return
	if cars: cars.frame(clock); return
	if parts.is_empty() and riders == null: return
	guests.clear()
	if fake:
		for i in 99: guests.append(i * 7919)
	else:
		for g: Guest in r.aboard:
			if g.mode == Guest.RIDE: guests.append(g.look)
	var go := fake or (r.phase == Ride.GO and not r.broken); var u := clampf((clock - r.t) * r.fast() / float(r.def.run), 0.0, 1.0)
	if fake: u = fmod(clock / float(r.def.run), 1.0)
	if r.broken: # stands still where it stopped
		u = clampf((clock - r.halt - r.t) * r.fast() / float(r.def.run), 0.0, 1.0); go = r.phase == Ride.GO; clock -= r.halt
	if r.def.has("lake"): _swim(u, go, clock)
	else: Flat.pose(self, r.key, u, go, clock)

# ---- building work
func _scaffold() -> void:
	rising = ShaderMaterial.new(); rising.shader = load("res://shaders/rising.gdshader"); base.material_override = rising
	for c in get_children(): if c is MultiMeshInstance3D: (c as MultiMeshInstance3D).material_override = rising; if r.job == "new": c.visible = false
	if r.sort == "track": return
	var k := Kit.new(); var w := float(r.def.get("w", 1)); var d := float(r.def.get("d", 1)); var h := minf(tall + 0.4, 9.0); var x := w * 0.5 - 0.05; var z := d * 0.5 - 0.05; var floors := maxi(1, ceili(h / 1.1))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.paint("#b98a5e").beam(Vector3(sx * x, 0, sz * z), Vector3(sx * x, h, sz * z), 0.035, 4)
	for i in range(1, floors + 1):
		var y := h * i / floors
		k.paint("#9a6b45").beam(Vector3(-x, y, z), Vector3(x, y, z), 0.022, 4).beam(Vector3(-x, y, -z), Vector3(x, y, -z), 0.022, 4).beam(Vector3(-x, y, -z), Vector3(-x, y, z), 0.022, 4).beam(Vector3(x, y, -z), Vector3(x, y, z), 0.022, 4)
		var y0 := h * (i - 1) / floors; k.paint("#c98a4a")
		if i % 2: k.beam(Vector3(-x, y0, z), Vector3(x, y, z), 0.016, 3).beam(Vector3(x, y0, -z), Vector3(x, y, z), 0.016, 3)
		else: k.beam(Vector3(x, y0, z), Vector3(-x, y, z), 0.016, 3).beam(Vector3(x, y0, z), Vector3(x, y, -z), 0.016, 3)
	if w > 1.5: # a small crane and a pile of planks
		k.paint("#f2bc52", 16).beam(Vector3(-x - 0.02, h - 0.4, -z), Vector3(-x - 0.02, h + 1.1, -z), 0.05, 4).beam(Vector3(-x - 0.02, h + 1.0, -z), Vector3(x * 0.6, h + 1.0, -z + 0.2), 0.04, 4)
		k.paint("#3a3550").beam(Vector3(x * 0.55, h + 1.0, -z + 0.2), Vector3(x * 0.55, h + 0.35, -z + 0.2), 0.008, 3); k.paint("#e2574f").box(Vector3(x * 0.55, h + 0.2, -z + 0.2), Vector3(0.22, 0.16, 0.16))
	k.paint("#b98a5e", 2).box(Vector3(x * 0.5, 0.03, z + 0.02), Vector3(0.5, 0.10, 0.2)); k.paint("#e8843a", 26).box(Vector3(-x * 0.5, 0.03, z + 0.05), Vector3(0.42, 0.24, 0.04))
	site = MeshInstance3D.new(); site.mesh = k.mesh(); site.material_override = mats.solid; add_child(site)

func _grow(now: float) -> void:
	var q := r.progress(now)
	if rising: rising.set_shader_parameter("cut", (position.y if r.sort != "track" else cars.low) + 0.06 + (tall + 0.3) * q if r.job == "new" else 1000.0)
	if cars: cars.build_to(q)

func seat_view(i: int) -> Transform3D:
	if cars: return cars.seat_view(i)
	if seats_at.is_empty(): return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1, 0))
	var t: Transform3D = seats_at.values()[i % seats_at.size()]
	if r.key == "wheel": # look out over the park, not into the next gondola
		var side := 1.0 if i % 2 == 0 else -1.0
		return Transform3D(global_transform.basis.orthonormalized() * Basis(Vector3.UP, PI if side > 0 else 0.0), global_transform * (t.origin + Vector3(0, 0.22, 0.46 * side)))
	var b := (global_transform.basis * t.basis).orthonormalized()
	return Transform3D(b * Basis(Vector3.UP, -PI * 0.5), global_transform * t.origin + b.y * 0.42 + b.x * 0.16)

# ---- swans: once round the lake, and home again
const GAP := 0.98
const BIG := 1.65
var _ring := PackedVector3Array() # a closed line on the water, seen from the ride, evenly spaced
var _step := 0.1                  # how far apart its points are
var _home := 0.0                  # where along it the jetty is
var _seen := 0                    # the shape of the water when the line was drawn
var _again := 0.0
func _swim(u: float, go: bool, clock: float) -> void:
	if _ring.is_empty() or absf(clock - _again) > 2.0:
		_again = clock
		_draw_ring()
	var lap := _ring.size() * _step
	var gone := lap * (u - sin(TAU * u) / TAU) if go else 0.0
	var n := parts[0].instance_count
	var gap := minf(GAP, lap / (n + 1.0))
	if go: gap = lerpf(gap, minf(2.4, lap / (n + 0.6)), smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.7, 1.0, u))) # they drift apart and close up again
	for i in n:
		var s := _home + gone - (i - 2.5) * gap
		var a := _on_ring(s)
		var d := _on_ring(s + 0.2) - a
		var way := atan2(d.x, d.z) + sin(clock * 0.7 + i * 1.9) * 0.10
		a += Vector3(d.z, 0, -d.x).normalized() * sin(clock * 0.45 + i * 2.4) * 0.10
		a.y += sin(clock * 1.8 + i * 1.3) * 0.014
		var t := Transform3D(Basis(Vector3.UP, way), a)
		put(0, i, t.scaled_local(Vector3.ONE * BIG))
		for j in 2: seat(i * 2 + j, t * Transform3D(Basis.IDENTITY, Vector3(0.13 - j * 0.26, 0.20, -0.10)), false)
func _on_ring(s: float) -> Vector3:
	var q := fposmod(s / _step, float(_ring.size()))
	return _ring[int(q)].lerp(_ring[(int(q) + 1) % _ring.size()], q - floorf(q))
## Finds the open water next to the ride and draws a round trip on it that stays clear of the banks.
func _draw_ring() -> void:
	var c := r.middle()
	var deep := {}
	var now := 1
	if land:
		var x0 := int(c.x) - 11
		var y0 := int(c.z) - 11
		for y in range(y0, y0 + 23):
			for x in range(x0, x0 + 23):
				if land.wet(x, y): now = (now * 31 + x * 7 + y * 3 + land.water[y * Land.N + x]) & 0x3fffffff
		if now == _seen and not _ring.is_empty(): return
		var start := Vector2i(-1, -1)
		var near := 1e9
		for y in range(y0, y0 + 23):
			for x in range(x0, x0 + 23):
				var all := true
				for d in 9: if not land.wet(x - 1 + d % 3, y - 1 + d / 3): all = false
				if not all: continue
				deep[Vector2i(x, y)] = 1
				var far := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(c.x, c.z))
				if far < near:
					near = far
					start = Vector2i(x, y)
		var todo: Array[Vector2i] = [start]
		var part := {}
		while not todo.is_empty() and start.x >= 0:
			var p: Vector2i = todo.pop_back()
			if part.has(p) or not deep.has(p): continue
			part[p] = 1
			for d in 4: todo.append(p + Vector2i(Land.DX[d], Land.DY[d]))
		deep = part
	_seen = now
	var pts := PackedVector3Array()
	if deep.size() < 5: # nowhere to go: round the boathouse
		for i in 24: pts.append(Vector3(sin(TAU * i / 24.0) * 1.62, 0.0, cos(TAU * i / 24.0) * 1.62))
	else:
		var m := Vector2.ZERO
		for p: Vector2i in deep: m += Vector2(p.x + 0.5, p.y + 0.5)
		m /= deep.size()
		if not deep.has(Vector2i(m)): # a lake with a bend in it: take the tile nearest to its middle
			var best := Vector2.INF
			for p: Vector2i in deep: if Vector2(p.x + 0.5, p.y + 0.5).distance_to(m) < best.distance_to(m): best = Vector2(p.x + 0.5, p.y + 0.5)
			m = best
		var far := PackedFloat32Array()
		for i in 24:
			var way := Vector2.from_angle(TAU * i / 24.0)
			var q := 0.2
			while q < 12.0 and deep.has(Vector2i(m + way * q)): q += 0.2
			far.append(maxf(0.35, q - 0.1))
		for k in 3: # no sharp points
			for i in 24: far[i] = minf(far[i], (far[posmod(i - 1, 24)] + far[(i + 1) % 24]) * 0.5 + 0.12)
		var h := land.water[int(m.y) * Land.N + int(m.x)] * Land.STEP - 0.14
		var back := (Transform3D(r.facing(), c)).affine_inverse()
		for i in 24:
			var p := m + Vector2.from_angle(TAU * i / 24.0) * far[i]
			pts.append(back * Vector3(p.x, h, p.y))
	# the same line with even steps
	var whole := 0.0
	for i in pts.size(): whole += pts[i].distance_to(pts[(i + 1) % pts.size()])
	var n := maxi(12, int(whole / 0.25))
	_step = whole / n
	_ring.clear()
	var at := 0.0
	var i := 0
	for k in n:
		while true:
			var len_ := pts[i].distance_to(pts[(i + 1) % pts.size()])
			if at <= len_ or i == pts.size() - 1:
				_ring.append(pts[i].lerp(pts[(i + 1) % pts.size()], clampf(at / maxf(len_, 0.001), 0.0, 1.0)))
				break
			at -= len_
			i += 1
		at += _step
	var close := 1e9
	for k in n:
		var q := Vector2(_ring[k].x, _ring[k].z).length()
		if q < close:
			close = q
			_home = k * _step
	for m in get_children(): if m is MultiMeshInstance3D: (m as MultiMeshInstance3D).custom_aabb = AABB(Vector3(-14, -4, -14), Vector3(28, 12, 28))

## The space it fills, for finding out whether it is on screen.
func box() -> AABB:
	if _box.size == Vector3.ZERO:
		var pos: PackedVector3Array = r.line.pos; _box = AABB(pos[0], Vector3(0.1, 0.1, 0.1))
		for i in range(0, pos.size(), 5): _box = _box.expand(pos[i])
	return _box
func smoke() -> Vector3: # where it smokes when it is broken
	if cars and not cars.where.is_empty(): return cars.where[0].origin + Vector3(0, 0.4, 0)
	return position + Vector3(0, minf(tall * 0.6, 1.6), 0)
