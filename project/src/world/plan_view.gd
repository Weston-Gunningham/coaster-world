class_name PlanView
extends Node3D
## What another player holds just now, see-through and in their colour: a ride that looks for its place, a coaster that grows piece by piece, a path, a lake.
## It is only a picture. What comes over the line is never trusted: whatever makes no sense is not drawn.

const BIT := TrackTool.BIT
const WORDS := 700             # more pieces than anybody draws
const BAD := Color("#e2574f")
var world: WorldView
var col := Color.WHITE
var _mat := Tool.plan_paint()
var _tiles := MeshInstance3D.new()
var _ride: RideView = null
var _ride_of := ""
var _thing := MeshInstance3D.new()  # scenery
var _thing_of := ""
var _line := Node3D.new()           # a track, in short lengths, so that only what is new has to be made
var _bits := {}                     # number -> [what it is, its shape]
var _line_of := ""
var _first: Track.Head = null       # where it was made. After that it is only moved about
var _list := PackedStringArray()
var _heads: Array = []
var _maker: TrackMesh = null
var _todo: Array[int] = []
var _house := MeshInstance3D.new()  # the platform and the roof of its station
var _house_of := ""
var _clock := 0.0

func setup(w: WorldView, c: Color) -> PlanView:
	world = w
	col = c
	var m := ShaderMaterial.new()
	m.shader = Paints.of("marks")
	m.render_priority = WorldView.PLAN - 1
	_tiles.material_override = m
	_thing.material_override = _mat
	_house.material_override = _mat
	for q: MeshInstance3D in [_tiles, _thing, _house]:
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if q != _house: add_child(q)
	add_child(_line)
	_line.add_child(_house)
	_thing.visible = false
	return self

static func _yes(v: Variant) -> bool: return not v is bool or v
## The colours of a ride. A bad one is white.
static func _paints(v: Variant, was: Array) -> Array[Color]:
	var o: Array[Color] = []
	for c in was: o.append(c if c is Color else Color(str(c)))
	if v is Array: for i in mini(o.size(), v.size()): o[i] = Color.from_string(str(v[i]).left(9), Color.WHITE)
	return o

func show_(d: Dictionary) -> void:
	var k := str(d.get("k", ""))
	if k != "ride": _no_ride()
	if k != "track": _no_line()
	_thing.visible = k == "decor"
	var ok := _yes(d.get("o"))
	_mat.set_shader_parameter("wash", Color(col, 0.42) if ok else Color(0.95, 0.25, 0.25, 0.5))
	var l := []
	if world.park:
		match k:
			"ride": l = _show_ride(d, ok)
			"track": l = _show_track(d, ok)
			"decor": l = _show_thing(d)
			"path", "queue": l = _way(d.get("c"), 3, col if ok else BAD)
			"area":
				var n := Others.whole(d.get("n"), 1, 16)
				for j in n: for i in n: l.append([Others.whole(d.get("x"), 0, Land.N - 1) + i, Others.whole(d.get("y"), 0, Land.N - 1) + j, -1, col])
			"plot":
				var p := Others.whole(d.get("p"), 0, Land.PN * Land.PN - 1)
				var x := p % Land.PN * Land.PLOT
				var y := p / Land.PN * Land.PLOT
				for j in Land.PLOT: for i in Land.PLOT: if i == 0 or j == 0 or i == Land.PLOT - 1 or j == Land.PLOT - 1 or (i + j) % 2: l.append([x + i, y + j, -1, col])
			"dig": l = _bed(d, ok)
	_tiles.mesh = world._tile_mesh(l)
## Tiles one after another. three: with their level.
func _way(v: Variant, by: int, c: Color, level := -1) -> Array:
	var o := []
	var l := Others.numbers(v, 1200, 0, Land.N - 1)
	for i in range(0, l.size() - by + 1, by): o.append([l[i], l[i + 1], l[i + 2] if by > 2 else level, c])
	return o
func _bed(d: Dictionary, ok: bool) -> Array: # the rim in their colour, and inside what it is going to be
	var o := []
	var all := {}
	for i in Dig.cells(Array(Others.numbers(d.get("r"), 1500))): all[i] = true
	var inside := Color("#6cc3e0") if str(d.get("d")) == "lake" else Color("#8fc86a")
	for i: int in all:
		var rim := not (all.has(i - 1) and all.has(i + 1) and all.has(i - Land.N) and all.has(i + Land.N))
		o.append([i % Land.N, i / Land.N, -1, (col if ok else BAD) if rim else inside])
	return o

# ---- a ride or a stall
func _show_ride(d: Dictionary, ok: bool) -> Array:
	var key := str(d.get("r", ""))
	if not Catalog.RIDES.has(key) and not Catalog.SHOPS.has(key):
		_no_ride()
		return []
	var r := Ride.new().setup(key)
	r.place(Others.whole(d.get("x"), 0, Land.N - 1), Others.whole(d.get("y"), 0, Land.N - 1), Others.whole(d.get("z"), 0, 99), Others.whole(d.get("q"), 0, 3))
	r.job = ""
	r.built = true
	if _ride and _ride_of == key: _ride.stand(r)
	else:
		_no_ride()
		_ride = RideView.new()
		_ride.land = world.park.land
		_ride.fake = true
		_ride_of = key
		add_child(_ride)
		_ride.setup(r, _plain())
	var o := []
	for j in r.d: for i in r.w: o.append([r.x + i, r.y + j, r.z, col if ok else BAD])
	return o + _way(d.get("e"), 2, col.lightened(0.45))
func _plain() -> Dictionary: # everything in the paint of a plan, and nobody in it
	var m := world.mats.duplicate()
	m.solid = _mat
	m.erase("fx")
	m.erase("rider")
	return m
func _no_ride() -> void:
	if _ride: _ride.queue_free()
	_ride = null

# ---- scenery
func _show_thing(d: Dictionary) -> Array:
	var key := str(d.get("r", ""))
	var def: Dictionary = Catalog.SCENERY.get(key, {})
	_thing.visible = not def.is_empty()
	if def.is_empty(): return []
	var tint := str(d.get("c", ""))
	if not Color.html_is_valid(tint): tint = str(def.cols[0]) if def.has("cols") else ""
	if _thing_of != key + tint:
		_thing_of = key + tint
		_thing.mesh = DecorTool.shape(key, tint)
	var at := { x = Others.whole(d.get("x"), 0, Land.N - 1), y = Others.whole(d.get("y"), 0, Land.N - 1), z = Others.whole(d.get("z"), 0, 99), q = Others.whole(d.get("q"), 0, 4), r = Others.whole(d.get("s"), 0, 3) }
	_thing.transform = DecorTool.stand(world.park, def, at)
	return [[at.x, at.y, at.z if def.on == "path" else -1, col]]

# ---- a track
func _show_track(d: Dictionary, ok: bool) -> Array:
	var key := str(d.get("r", ""))
	var h := Others.numbers(d.get("h"), 4, -200, 2000)
	if not Catalog.TRACKS.has(key) or h.size() < 4:
		_no_line()
		return []
	var def: Dictionary = Catalog.TRACKS[key]
	var list := PackedStringArray()
	for w in str(d.get("w", "")).split(" ", false).slice(0, WORDS):
		if Track.piece(w).is_empty() or not Track.allowed(def, w): break
		list.append(w)
	if list.is_empty():
		_no_line()
		return []
	var head := Track.Head.new(h[0], h[1], h[2], posmod(h[3], 4))
	var cols := _paints(d.get("c"), def.cols)
	var of := "%s %s" % [key, str(cols)]
	if of != _line_of or _first == null or absi(_first.y - head.y) > 8:
		_no_line()
		_line_of = of
	if list != _list:
		if _first == null or not head.same(_first): # it was carried about before: the legs have to reach the ground here
			_no_bits()
			_first = head
		_list = list
		var ln := Track.line(_first, list)
		_heads = ln.heads
		var full := Track.cells(ln, list, def.has("under"))
		_maker = TrackMesh.new().setup(def, cols, list, ln, world._land_at, func(x: int, y: int, a: int, b: int) -> bool:
			if world._taken(-99, x, y, a, b): return true
			for c in full: if c[0] == x and c[1] == y and a < c[3] and b > c[2] and b > c[3]: return true
			return false)
		var n := ceili(list.size() / float(BIT))
		for i: int in _bits.keys(): if i >= n: _drop(i)
		_todo.clear()
		for i in n: if not _bits.has(i) or _bits[i][0] != _name_of(i): _todo.append(i)
	_roof(key, cols, d.get("l") is bool and d.l)
	_line.transform = Transform3D(head.turn(), head.spot()) * Transform3D(_first.turn(), _first.spot()).affine_inverse()
	var o := []
	var lv := (head.y - (7 if def.has("under") else 2)) / 2
	var side := (head.way + (3 if _yes(d.get("l")) and d.get("l") is bool else 1)) % 4
	for i in list.size():
		if list[i] != "stn": break
		var t := head.tile() + Vector2i(Land.DX[head.way], Land.DY[head.way]) * i
		for p: Vector2i in [t, t + Vector2i(Land.DX[side], Land.DY[side])]: if Land.inside(p.x, p.y): o.append([p.x, p.y, maxi(0, lv), col if ok else BAD])
	return o + _way(d.get("e"), 2, col.lightened(0.45))
func _roof(key: String, cols: Array[Color], flip: bool) -> void:
	var n := 0
	while n < _list.size() and _list[n] == "stn": n += 1
	var of := "%d %s %d %d %d %d" % [n, flip, _first.x2, _first.z2, _first.y, _first.way]
	if of == _house_of: return
	_house_of = of
	var r := Ride.new().setup(key)
	r.start = _first
	r.list = _list.slice(0, n)
	r.flip = flip
	r.cols = cols
	r.z = (_first.y - r.deck()) / 2
	var k := Kit.new()
	TrackMesh.platform(k, r)
	_house.mesh = k.mesh() if n > 0 else null
func _name_of(i: int) -> String:
	var h: Track.Head = _heads[i * BIT]
	return "%d %d %d %d %s" % [h.x2, h.z2, h.y, h.way, " ".join(_list.slice(i * BIT, (i + 1) * BIT))]
func _drop(i: int) -> void:
	_bits[i][1].queue_free()
	_bits.erase(i)
func _no_bits() -> void:
	for i: int in _bits.keys(): _drop(i)
	_todo.clear()
func _no_line() -> void:
	_no_bits()
	_list = PackedStringArray()
	_line_of = ""
	_first = null
	_maker = null
	_house.mesh = null
	_house_of = ""

## Makes the lengths that are still missing, a little in every picture.
func frame(dt: float) -> void:
	_clock += dt
	if _ride: _ride.frame(_clock, _clock)
	var until := Time.get_ticks_usec() + 5000
	while not _todo.is_empty() and Time.get_ticks_usec() < until:
		var i: int = _todo.pop_front()
		if _bits.has(i): _drop(i)
		var k := Kit.new()
		for j in range(i * BIT, mini(_list.size(), (i + 1) * BIT)): _maker.piece(k, k, j)
		var q := MeshInstance3D.new()
		q.mesh = k.mesh()
		q.material_override = _mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_line.add_child(q)
		_bits[i] = [_name_of(i), q]
## What is there to see, for the tests.
func what() -> String: return "%s%s%s%s" % ["ride " if _ride else "", "track %d%s " % [_bits.size() + _todo.size(), " with a station" if _house.mesh else ""] if _first else "", "thing " if _thing.visible else "", "tiles" if _tiles.mesh else ""]
