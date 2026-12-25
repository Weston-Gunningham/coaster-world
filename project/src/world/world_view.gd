class_name WorldView
extends Node3D
## Everything you see of a park. Builds what is near the camera first, keeps it up to date, and finds what is under a finger.

var view: View
var real: Real = null                 # while somebody sits on a ride
var park: Park = null
var mats := {}
var chunks := {}                      # Vector2i -> Chunk
var rides := {}                       # ride number -> RideView
var digs := {}                        # number of a lake or a hill -> DigView
var folk: PeopleView
var fx: Fx
var gate := MeshInstance3D.new()
const PLAN := 124                    # when a plan is drawn: after the outlines and the marked tiles, before people
var marks := MeshInstance3D.new()    # coloured tiles, seen through everything but the plan that stands on them
var doors := MeshInstance3D.new()    # and those that show through the plan as well
var pools := MultiMeshInstance3D.new()
var holder := Node3D.new()            # ghosts and half-finished tracks
var nights := true                    # can be switched off by people who like it bright
var dark := 0.0
var budget := 5.0                     # milliseconds a frame for building scenery
var ready_ := 0.0                     # 0..1 how much of the first picture is there
var _want: Array[Vector2i] = []
var _seen := Vector4.ZERO
var _queue: Array[int] = []           # rides waiting for a model
var _gate_key := ""
var _pools_old := true
var _tick := 0
var _puff := 0.0
var _eye := Transform3D()             # from where the rides on screen were last picked out
var _wide := Vector2.ZERO
var _fresh := true                    # pick them out again, a ride came or changed
var _lit := -INF                      # when the light was last worked out, and with what
var _lit_by := Vector2.ZERO
var _glow := Vector3.ONE
var _all := 1

static func v3(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)
static func materials(biome: String) -> Dictionary:
	var m := {}; var B: Dictionary = Biome.ALL[biome]
	for q in ["solid", "ground", "water", "flow"]: m[q] = ShaderMaterial.new(); m[q].shader = Paints.of(q)
	var ly := PackedVector3Array(); for c in B.layers: ly.append(v3(Color(c)))
	var so := PackedVector3Array(); for q in Biome.ground_colors(biome): so.append(v3(q))
	m.ground.set_shader_parameter("layer", ly); m.ground.set_shader_parameter("soils", so); m.ground.set_shader_parameter("lip", v3(Color(B.grass).darkened(0.12)))
	m.water.set_shader_parameter("shallow", v3(Color(B.water))); m.water.set_shader_parameter("deep", v3(Color(B.deep))); m.flow.set_shader_parameter("shallow", v3(Color(B.water).lightened(0.12)))
	m.rider = Doll.material(); return m

func setup(v: View) -> WorldView:
	view = v; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var q := PlaneMesh.new(); q.size = Vector2(4.6, 4.6); mm.mesh = q; mm.instance_count = 260; mm.visible_instance_count = 0; pools.multimesh = mm; var pm := ShaderMaterial.new(); pm.shader = load("res://shaders/pools.gdshader"); pm.render_priority = 122; pools.material_override = pm; pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pools.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(700, 200, 700))
	for n: MeshInstance3D in [marks, doors]:
		var m2 := ShaderMaterial.new(); m2.shader = Paints.of("marks"); m2.render_priority = PLAN - 1 if n == marks else PLAN + 1
		n.material_override = m2; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(700, 200, 700))
	for n in [gate, marks, doors, pools, holder]: add_child(n)
	return self

func attach(p: Park) -> void:
	if park: _unhook(park)
	for c in chunks.values(): c.queue_free()
	for r in rides.values(): r.queue_free()
	for q in digs.values(): q.queue_free()
	chunks.clear(); rides.clear(); digs.clear(); _queue.clear(); _want.clear(); _seen = Vector4.ZERO; _gate_key = ""; ready_ = 0.0; _pools_old = true; _fresh = true; _lit = -INF; park = p
	mats = materials(p.land.biome); mats.land_at = _land_at; mats.pool_at = _pool_at; mats.taken = _taken; gate.material_override = mats.solid; view.env.background_color = Color(Biome.ALL[p.land.biome].sky)
	if folk: folk.queue_free(); fx.queue_free()
	folk = PeopleView.new(mats.solid); fx = Fx.new(mats.solid); mats.fx = fx; add_child(folk); add_child(fx); folk.attach(p)
	p.tiles.connect(_tiles); p.ride_new.connect(_ride_new); p.ride_gone.connect(_ride_gone); p.ride_changed.connect(_ride_changed); p.news.connect(_news); p.footing.connect(_footing); p.dig_changed.connect(_dig_changed)
	for r in p.rides.values(): _queue.append(r.id)
	for q in p.digs.values(): _dig_changed(q)
	var g := p.land.gate; view.focus = Vector3(g.x + 0.5, p.land.ground(g.x + 0.5, g.y - 5.0), g.y - 5.0); _all = maxi(1, _queue.size() + 20)
func _unhook(p: Park) -> void:
	p.tiles.disconnect(_tiles); p.ride_new.disconnect(_ride_new); p.ride_gone.disconnect(_ride_gone); p.ride_changed.disconnect(_ride_changed); p.news.disconnect(_news); p.footing.disconnect(_footing); p.dig_changed.disconnect(_dig_changed); p.crowd.view = null

func _pool_at(x: float, z: float) -> float: # how high the water stands there
	var tx := floori(x); var ty := floori(z); return park.land.water[ty * Land.N + tx] * Land.STEP - 0.14 if park.land.wet(tx, ty) else -INF
func _land_at(x: float, z: float) -> float: return park.land.ground(clampf(x, 0.01, Land.N - 0.01), clampf(z, 0.01, Land.N - 0.01))
func _taken(me: int, x: int, y: int, a: int, b: int) -> bool: # would a support standing here go through something?
	for e in park.busy.get(Vector2i(x, y), []):
		if e[2] == -2 or e[2] == Dig.SITE or a >= e[1] or b <= e[0]: continue
		if e[2] == me and e[1] > b: continue
		return true
	return false

func _tiles(box: Rect2i) -> void:
	for cy in range(maxi(0, box.position.y / 16), mini(Land.PN - 1, (box.end.y - 1) / 16) + 1):
		for cx in range(maxi(0, box.position.x / 16), mini(Land.PN - 1, (box.end.x - 1) / 16) + 1):
			var c: Chunk = chunks.get(Vector2i(cx, cy))
			if c: c.dirty_ground = true; c.dirty_decor = true; c.rough = true
	_pools_old = true
	_legs(box, null)
func _ride_new(r: Ride) -> void: _queue.erase(r.id); _make(r); _beside(r); fx.dust(r.middle(), maxf(r.w, r.d) * 0.5, 24)
# Other tracks may have legs where this ride is now, or can have them again where it was.
func _beside(r: Ride) -> void:
	var box := Rect2i(r.x, r.y, r.w, r.d)
	if r.sort == "track": for h in r.line.heads: box = box.expand(h.tile())
	_legs(box.grow(3), r)
func _legs(box: Rect2i, but: Ride) -> void:
	for v: RideView in rides.values(): if v.r != but and v.cars and v.cars.unsettled(box): _footing(v.r)
func _make(r: Ride) -> void:
	var old: RideView = rides.get(r.id)
	var v := RideView.new(); v.land = park.land; add_child(v); v.setup(r, mats); rides[r.id] = v; _fresh = true
	if old: # it stood there until now
		if real and real.seat == old: real.change(v)
		old.queue_free()
func _footing(r: Ride) -> void: if rides.has(r.id) and not r.id in _queue: _queue.append(r.id) # its legs are longer or shorter now
func _dig_changed(d: Dig) -> void:
	var v: DigView = digs.get(d.id)
	if park.digs.has(d.id):
		if v: v.refresh()
		else: digs[d.id] = DigView.new().setup(d, park, mats.solid); add_child(digs[d.id])
	elif v: v.queue_free(); digs.erase(d.id)
	_fresh = true
func _ride_gone(id: int) -> void:
	_queue.erase(id)
	if rides.has(id): var v: RideView = rides[id]; fx.dust(v.r.middle(), maxf(v.r.w, v.r.d) * 0.5, 40); v.queue_free(); rides.erase(id); _beside(v.r)
func _ride_changed(r: Ride) -> void: if rides.has(r.id): rides[r.id].refresh(); _fresh = true
func _news(_text: String, kind: String, where: Vector3) -> void: if kind == "built": fx.party(where, 1.5)

# ---- which pieces of land show, nearest first
func _look() -> void:
	if real:
		real.look()
		_seen = Vector4.ZERO
		return
	var b := view.basis_now(); var ppu := view.tile / sqrt(2.0); var hw := view.vp.size.x / ppu * 0.5 + 12.0; var hh := view.vp.size.y / ppu * 0.5 + 15.0; var f := view.focus
	var key := Vector4(floorf(f.x / 4.0), floorf(f.z / 4.0), hw + hh * 1000.0, view.yaw)
	if key == _seen: return
	_seen = key; var o := []; var reach := int((hw + hh * 2.0) / 16.0) + 2; var fx_ := int(f.x / 16.0); var fz := int(f.z / 16.0)
	for y in range(maxi(0, fz - reach), mini(Land.PN - 1, fz + reach) + 1):
		for x in range(maxi(0, fx_ - reach), mini(Land.PN - 1, fx_ + reach) + 1):
			var d := Vector3(x * 16 + 8, f.y, y * 16 + 8) - f; var sx := absf(d.dot(b.x)); var sy := absf(d.dot(b.y))
			if sx < hw and sy < hh: o.append([sx * sx + sy * sy * 3.0, Vector2i(x, y)])
	o.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0]); _want.clear(); for q in o: _want.append(q[1])
	var on := {}; for q in _want: on[q] = 1
	for k in chunks: chunks[k].visible = on.has(k)
	if chunks.size() > _want.size() + 60: # forget what is far away
		var far := []
		for k: Vector2i in chunks: if not on.has(k): far.append([Vector2(k - Vector2i(fx_, fz)).length_squared(), k])
		far.sort_custom(func(a: Array, c: Array) -> bool: return a[0] > c[0])
		for q in far.slice(0, chunks.size() - _want.size() - 40): chunks[q[1]].queue_free(); chunks.erase(q[1])

func _build(k: Vector2i) -> void:
	var c: Chunk = chunks.get(k)
	if c == null: c = Chunk.new(); c.setup(k.x, k.y, mats); add_child(c); chunks[k] = c
	if c.dirty_ground: c.build_ground(park.land); return
	if c.dirty_decor: var x := Kit.new(); Paving.build(x, park, k.x * 16, k.y * 16); Paving.gardens(x, park, k.x * 16, k.y * 16); DigView.banks(x, park, k.x * 16, k.y * 16); c.build_decor(park.land, x)
func _work(ms: float) -> void:
	if real:
		if real.work(40.0 if not real.ready_ else (4.0 if real.seat.sharp else 12.0)): real.ready_ = true
		return
	var t0 := Time.get_ticks_usec(); var left := 0; var first := true
	for k in _want: # changes first, they are what somebody is looking at
		var c: Chunk = chunks.get(k)
		if c and (c.dirty_ground or c.dirty_decor) and c.ground.mesh:
			if c.dirty_ground: _build(k)
			_build(k); first = false
			if Time.get_ticks_usec() - t0 > ms * 2000.0: return
	for k in _want:
		var c: Chunk = chunks.get(k)
		if c and not c.dirty_ground and not c.dirty_decor: continue
		if not first and Time.get_ticks_usec() - t0 > ms * 1000.0: left += 1; continue
		_build(k); first = false
		if chunks[k].dirty_decor: left += 1
	while not _queue.is_empty() and (first or Time.get_ticks_usec() - t0 < ms * 1000.0):
		var r: Ride = park.rides.get(_queue.pop_front()); first = false
		if r: _make(r)
	left += _queue.size(); ready_ = 1.0 if left == 0 else maxf(ready_, clampf(1.0 - float(left) / maxf(_all, _want.size() + 1), 0.0, 0.99))

# ---- light
func _light() -> void:
	var by := Vector2(park.rain, 1.0 if nights else 0.0)
	if absf(park.clock - _lit) < 0.1 and by.distance_squared_to(_lit_by) < 0.01: folk.frame(view, _glow); return # it changes too slowly to do this in every frame
	_lit = park.clock; _lit_by = by
	var B: Dictionary = Biome.ALL[park.land.biome]; var u := fmod(park.clock, Park.DAY) / Park.DAY; var n := smoothstep(0.70, 0.80, u) * (1.0 - smoothstep(0.93, 1.0, u)) if nights else 0.0
	var dusk := (smoothstep(0.62, 0.71, u) * (1.0 - smoothstep(0.71, 0.82, u)) + smoothstep(0.92, 0.985, u) * (1.0 - smoothstep(0.985, 1.0, u)) * 0.6) if nights else 0.0
	dark = n; var wet := clampf(park.rain / 12.0, 0.0, 1.0); var sun := Color(B.sun).lerp(Color("#ffab66"), dusk * 0.6).lerp(Color("#7f95e8"), n); var e := lerpf(1.0, 0.34, n) * lerpf(1.0, 0.62, wet)
	if real:
		real.light()
		_glow = v3(sun) * e * 0.9
		folk.frame(view, _glow)
		return
	view.sun.light_color = sun; view.sun.light_energy = e; var sky := v3(Color(B.amb)) * 0.62; var low := v3(Color(B.amb2)) * 0.42; sky = sky.lerp(Vector3(0.15, 0.17, 0.36), n * 0.9).lerp(Vector3(0.36, 0.38, 0.48), wet * 0.5 * (1.0 - n)); low = low.lerp(Vector3(0.10, 0.08, 0.22), n * 0.9)
	RenderingServer.global_shader_parameter_set("night", n); RenderingServer.global_shader_parameter_set("sky_tint", sky); RenderingServer.global_shader_parameter_set("ground_tint", low); view.env.background_color = Color(B.sky).lerp(Color("#1b1c3a"), n)
	_glow = v3(sun) * e * 0.9; folk.frame(view, _glow)
func _lamps() -> void: # discs of light under the nearest lamps
	_pools_old = false; var mm := pools.multimesh; var n := 0; var net := park.net; var f := view.focus; var o := []
	for i in net.size():
		if net.extra[i] & PathNet.LAMP: var p := net.spot(i); o.append([Vector2(p.x - f.x, p.z - f.z).length_squared(), p])
	if o.size() > mm.instance_count: o.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q in o:
		if n >= mm.instance_count: break
		mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, q[1] + Vector3(0, 0.09, 0))); n += 1
	mm.visible_instance_count = n

func frame(dt: float) -> void:
	if park == null: return
	Prof.lap("other"); _tick += 1; _look(); Prof.lap("look"); _work(budget if ready_ >= 1.0 else 24.0); Prof.lap("build"); _light(); Prof.lap("light")
	var key := "%d %s %s" % [0 if park.co.rank < 2 else (1 if park.co.rank < 5 else 2), park.title, park.id]
	if key != _gate_key: _gate_key = key; var k := Kit.new(); Gate.build(k, park.co.rank, park.title); gate.mesh = k.mesh(); var g := park.land.gate; gate.position = Vector3(g.x + 0.5, park.street * Land.STEP, g.y + 0.5)
	if _pools_old or _tick % 90 == 0: _lamps()
	pools.visible = dark > 0.01 and real == null; var now := park.now(); var b := view.basis_now(); var ppu := view.tile / sqrt(2.0); var hw := view.vp.size.x / ppu * 0.5; var hh := view.vp.size.y / ppu * 0.5; _puff += dt; var smoke := _puff > 0.22
	if smoke: _puff = 0.0
	var riding := real != null; var eye := Transform3D(b, view.focus); var wide := Vector2(hw, hh if not riding else -1.0)
	if _fresh or eye != _eye or wide != _wide: # only when we look somewhere else
		_fresh = false; _eye = eye; _wide = wide
		for v: RideView in rides.values(): v.visible = riding or _on_screen(v, b, hw, hh)
		for v: DigView in digs.values(): var q := v.box(); var m := Vector3(q.get_center().x, Land.GROUND * Land.STEP, q.get_center().y) - view.focus; v.visible = riding or (absf(m.dot(b.x)) < hw + (q.size.x + q.size.y) * 0.36 + 2.0 and absf(m.dot(b.y)) < hh + (q.size.x + q.size.y) * 0.18 + 5.0)
	for v: RideView in rides.values():
		if not v.visible: continue
		var r := v.r
		if r.sort == "shop" and r.job == "": continue
		if view.tile < 14.0 and (_tick + r.id) % 2: continue
		v.frame(park.clock, now)
		if smoke and r.broken: fx.puff(v.smoke(), Color("#4a4c66") if randf() < 0.6 else Color("#8a8396"), 0.2)
		if r.job != "" and randf() < dt * 1.2: fx.dust(r.middle(), maxf(r.w, r.d) * 0.45, 3)
	for v: DigView in digs.values(): if v.visible and view.tile >= 14.0: v.frame(park.clock, fx)
	Prof.lap("rides"); fx.frame(dt); Prof.lap("fx")

func _on_screen(v: RideView, b: Basis, hw: float, hh: float) -> bool:
	if v.r.sort == "track": var c := v.box(); var m := c.get_center() - view.focus; var q := c.size; return absf(m.dot(b.x)) < hw + (q.x + q.z) * 0.36 and absf(m.dot(b.y)) < hh + (q.x + q.z) * 0.18 + q.y * 0.44
	var m := v.position + Vector3(0, v.tall * 0.5, 0) - view.focus; var far := 12.0 if v.r.def.has("lake") else 0.0
	return absf(m.dot(b.x)) < hw + 5.0 + far and absf(m.dot(b.y)) < hh + 3.0 + far * 0.6 + v.tall * 0.5

# ---- what is under a finger
func ground_at(p: Vector2) -> Vector3: # where a ray meets the land, or INF
	var r := view.ray(p); var o: Vector3 = r[0]; var d: Vector3 = r[1]
	if d.y > -0.01: return Vector3.INF
	var top := Land.TOP * Land.STEP + 0.5; if o.y > top: o += d * ((o.y - top) / -d.y)
	var L := park.land; var step := 0.35; var last := o
	for i in 420:
		if o.y < -0.5: break
		if o.x >= 0.0 and o.z >= 0.0 and o.x < Land.N and o.z < Land.N:
			if o.y <= _roof(L, o.x, o.z):
				for j in 6:
					var m := (last + o) * 0.5
					if m.y <= _roof(L, m.x, m.z): o = m
					else: last = m
				return o
		last = o; o += d * step
	return Vector3.INF
func _roof(L: Land, x: float, z: float) -> float: return maxf(L.ground(clampf(x, 0.0, Land.N - 0.01), clampf(z, 0.0, Land.N - 0.01)), L.water[clampi(int(z), 0, Land.N - 1) * Land.N + clampi(int(x), 0, Land.N - 1)] * Land.STEP - 0.14)
func plane_at(p: Vector2, y: float) -> Vector3: var r := view.ray(p); var d: Vector3 = r[1]; return (r[0] as Vector3) + d * (((r[0] as Vector3).y - y) / -d.y)

func pick(p: Vector2) -> Dictionary: # { guest } or { ride } or { path } or { tile }
	var best: Guest = null; var near := maxf(12.0, view.tile * view.px * 0.17); var up := Vector3(0, 0.3, 0)
	for g in park.crowd.people:
		if g.mode == Guest.RIDE: continue
		var s := view.to_screen(place_of(g) + up); var q := Vector2(s.x - p.x, (s.y - p.y) * 0.7).length()
		if q < near: near = q; best = g
	if best: return { guest = best }
	var r := view.ray(p); var o: Vector3 = r[0]; var d: Vector3 = r[1]; var top := Land.TOP * Land.STEP + 6.0; if o.y > top: o += d * ((o.y - top) / -d.y)
	var L := park.land; var path := -1; var hit := Vector3.INF
	for i in 1200:
		if o.y < -0.5: break
		if o.x >= 0.0 and o.z >= 0.0 and o.x < Land.N and o.z < Land.N:
			var x := int(o.x); var z := int(o.z); var hu := o.y / Track.HU
			for e in park.busy.get(Vector2i(x, z), []):
				if hu < e[0] - 0.2 or hu > e[1]: continue
				if e[2] > 0:
					var q: Ride = park.rides.get(e[2])
					if q == null: continue
					if q.sort != "track": # tall things are slimmer than the ground they stand on
						var tall := (o.y - q.z * Land.STEP) / maxf(0.1, float(q.def.get("h", 3)) * Land.STEP); var slim := 0.10 if tall < 0.25 else (0.28 if q.def.get("h", 3) > 6 else 0.16)
						if q.sort == "shop": slim = 0.10; if tall > 0.55: continue
						if o.x < q.x + q.w * slim or o.x > q.x + q.w * (1.0 - slim) or o.z < q.y + q.d * slim or o.z > q.y + q.d * (1.0 - slim): continue
					return { ride = q, at = o }
				if e[2] <= -1000 and path < 0 and hu < e[0] + 0.8: path = park.net.at.get(Vector3i(x, z, -1000 - e[2]), -1); hit = o
			if path >= 0: return { path = path, at = hit, tile = Vector2i(int(hit.x), int(hit.z)) }
			if o.y <= _roof(L, o.x, o.z): return { tile = Vector2i(x, z), at = o }
		o += d * 0.12
	return {}
func place_of(g: Guest) -> Vector3: return g.from.lerp(g.to, clampf((park.clock - g.t0) / maxf(g.dur, 0.001), 0.0, 1.0))

# ---- coloured tiles. each: [x, y, level or -1 to lie on the land, colour]
func mark(list: Array, above := []) -> void: marks.mesh = _tile_mesh(list); doors.mesh = _tile_mesh(above)
func _tile_mesh(list: Array) -> ArrayMesh:
	if list.is_empty(): return null
	var v := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array(); var L := park.land
	for q in list:
		var x: int = q[0]; var y: int = q[1]; var col: Color = q[3]; var h := Vector4.ONE * float(q[2]) * Land.STEP
		if q[2] < 0:
			if not Land.inside(x, y): continue
			var k := L.corners(x, y); h = Vector4(k.x, k.y, k.z, k.w) * Land.STEP; var wl := L.water[y * Land.N + x] * Land.STEP - 0.14
			if wl > 0.0 and L.wet(x, y): h = Vector4.ONE * wl
		h += Vector4.ONE * 0.05; var a := Vector3(x, h.x, y); var b := Vector3(x + 1, h.y, y); var d := Vector3(x + 1, h.z, y + 1); var e := Vector3(x, h.w, y + 1)
		v.append_array([a, b, d, a, d, e]); u.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]); for i in 6: c.append(col)
	var a2 := []; a2.resize(Mesh.ARRAY_MAX); a2[Mesh.ARRAY_VERTEX] = v; a2[Mesh.ARRAY_COLOR] = c; a2[Mesh.ARRAY_TEX_UV] = u; var m := ArrayMesh.new()
	if not v.is_empty(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	return m if not v.is_empty() else null
