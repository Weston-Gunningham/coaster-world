class_name Green
extends Node3D
## Trees with leaves, ferns, reeds and grass round a seat. Near us every plant has leaves of its own, further away the simple shapes of the toy do.
## Each piece of land has its list of plants (Chunk.plants), and gather() joins the lists of those around us into as few drawing calls as possible.

const CELL := Vector2(0.25, 1.0 / 3.0) # one of the twelve pictures in art/leaves.pic
enum { LOBED, STARS, OVALS, BLOSSOM, TWIG, NEEDLES, PALM, FROND, BLADES, FLOWERS, REEDS, SMALL }
const HARD := 16                       # from here on UV2.x is a pattern of Kit instead
const TALL := [Biome.OAK, Biome.BIRCH, Biome.PINE, Biome.SPRUCE, Biome.PALM, Biome.MAPLE, Biome.JACARANDA, Biome.SNOWPINE, Biome.DEAD]
static var _grown := {}
## Flower beds, hedges and pots grow like plants from a seat. Their numbers follow those of Biome: what it is, and its colour.
const BED := 100
const BEDS := ["tulips", "rosebush", "hedge", "topiary", "bamboo", "planter"]
static var _beds := []
static func bed(what: String, tint: String) -> int:
	for i in _beds.size(): if _beds[i][0] == what and _beds[i][1] == tint: return BED + i
	_beds.append([what, tint])
	return BED + _beds.size() - 1

var edge := 22.0                       # so far leaves go
var near := ShaderMaterial.new()
var far := ShaderMaterial.new()
var lawn := ShaderMaterial.new()
var _many := {}                        # what it is -> MultiMeshInstance3D
var _grass: MultiMeshInstance3D = null

func setup(real: Real) -> Green:
	for m: ShaderMaterial in [near, far]:
		m.shader = Paints.of("real/leaf")
		m.set_shader_parameter("leaves", Real.sheets().leaves)
		m.set_shader_parameter("side", 1.0 if m == near else -1.0)
	lawn.shader = Paints.of("real/grass")
	lawn.set_shader_parameter("leaves", Real.sheets().leaves)
	var so := PackedVector3Array()
	for c in Biome.ground_colors(real.world.park.land.biome): so.append(Vector3(c.r, c.g, c.b))
	lawn.set_shader_parameter("grass", so[Land.GRASS])
	lawn.set_shader_parameter("lush", so[Land.LUSH])
	_grass = _new(_tuft(), lawn, false)
	return self
## What this device can do, see Real.LEVELS.
func able(way: Dictionary) -> void:
	edge = way.leaves
	for m: ShaderMaterial in [near, far]: m.set_shader_parameter("edge", edge)
	_grass.visible = way.grass > 0.0
	if not _grass.visible: return
	var gap := 0.125 if edge > 20.0 else 0.16
	var wide := int(way.grass * 2.0 / gap)
	lawn.set_shader_parameter("gap", gap)
	lawn.set_shader_parameter("wide", wide)
	lawn.set_shader_parameter("edge", way.grass)
	_grass.multimesh.instance_count = wide * wide

func _new(mesh: Mesh, mat: Material, shade: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(700, 300, 700))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = mm.custom_aabb
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func eye(p: Vector3) -> void: for m: ShaderMaterial in [near, far, lawn]: m.set_shader_parameter("eye", p)

var _lists := {}                       # what gather() has joined and plant() has not yet put in place
## Joins the plants of these pieces of land. from: the camera.
func gather(chunks: Array, from: Vector3) -> void:
	var lists := {}
	for c: Chunk in chunks:
		var x := maxf(maxf(c.position.x - from.x, from.x - c.position.x - Land.PLOT), 0.0)
		var z := maxf(maxf(c.position.z - from.z, from.z - c.position.z - Land.PLOT), 0.0)
		var close := Vector2(x, z).length()
		var end := Vector2(maxf(absf(c.position.x - from.x), absf(c.position.x + Land.PLOT - from.x)), maxf(absf(c.position.z - from.z), absf(c.position.z + Land.PLOT - from.z))).length()
		for k: int in c.plants:
			if close < edge:
				if not lists.has(k): lists[k] = PackedFloat32Array()
				lists[k].append_array(c.plants[k])
			if end > edge - 5.0:
				if not lists.has(k + 1000): lists[k + 1000] = PackedFloat32Array()
				lists[k + 1000].append_array(c.plants[k])
	for k: int in _many: if not lists.has(k): _many[k].visible = false
	_lists = lists
## Puts them in place, one kind after another until that time. True when all are.
func plant(until: int) -> bool:
	for k: int in _lists.keys():
		if not _many.has(k): _many[k] = _new(leafy(k / 2, k % 2) if k < 1000 else simple((k - 1000) / 2, k % 2), near if k < 1000 else far, k < 1000)
		var mm: MultiMesh = _many[k].multimesh
		var l: PackedFloat32Array = _lists[k]
		var n := l.size() / 12
		if mm.instance_count < n: mm.instance_count = nearest_po2(maxi(16, n))
		l.resize(mm.instance_count * 12)
		mm.buffer = l
		mm.visible_instance_count = n
		_many[k].visible = true
		_lists.erase(k)
		if Time.get_ticks_usec() > until: break
	return _lists.is_empty()

## One plant for a list: which one, and its place in the twelve numbers a MultiMesh wants.
static func note(list: Dictionary, id: int, variant: int, t: Transform3D) -> void:
	if id in TALL: t = t * Transform3D(Basis.from_scale(Vector3(1.10, 1.32, 1.10)), Vector3.ZERO)
	var k := id * 2 + (variant & 1)
	if not list.has(k): list[k] = PackedFloat32Array()
	var b := t.basis
	var o := t.origin
	list[k].append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])

# ---- how they grow
static func _hard(k: Kit) -> Kit: # patterns of Kit follow the pictures of leaves
	for i in k.w.size(): k.w[i].x += HARD
	return k
static func simple(id: int, v: int) -> ArrayMesh:
	var key := "f%d.%d" % [id, v]
	if not _grown.has(key):
		var was := Kit.fine
		Kit.fine = false
		_grown[key] = _hard(Kit.new().add(Nature.plant(id, v) if id < BED else _toy(id - BED))).mesh()
		Kit.fine = was
	return _grown[key]

static func _toy(i: int) -> Kit: return Props.furniture(PathNet.PLANTER, false) if _beds[i][0] == "planter" else Props.make(_beds[i][0], _beds[i][1])

## A leafy twig: a small picture that looks away from the middle of its crown, so that light falls round the whole crown.
static func _card(k: Kit, p: Vector3, way: Vector3, size: Vector2, cell: int, turn: float, heart: Vector3) -> void:
	var s := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized().rotated(way, turn) * size.x * 0.5
	var u := way.cross(s).normalized() * -size.y * 0.5
	var at := Vector2(cell % 4, cell / 4) * CELL
	var a := p - s - u
	var b := p + s - u
	var d := p + s + u
	var e := p - s + u
	k.quad_s(a, b, d, e, a - heart, b - heart, d - heart, e - heart, at + Vector2(0.004, 0.004), at + CELL - Vector2(0.004, 0.004))
## A long leaf from a to b that bends down: picture from left to right along it.
static func _blade(k: Kit, a: Vector3, m: Vector3, b: Vector3, wide: float, cell: int, up: Vector3) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * wide * 0.5
	var at := Vector2(cell % 4, cell / 4) * CELL + Vector2(0.003, 0.003)
	var size := CELL - Vector2(0.006, 0.006)
	k.quad_s(a + side, m + side, m - side, a - side, up, up, up, up, at, at + Vector2(size.x * 0.5, size.y))
	k.quad_s(m + side, b + side, b - side, m - side, up, up, up, up, at + Vector2(size.x * 0.5, 0), at + size)
static func _crown(k: Kit, R: RandomNumberGenerator, c: Vector3, r: float, sq: float, n: int, size: float, cell: int, col: Color, col2: Color) -> void:
	for i in n: # evenly round the crown, none right below
		var y := 1.0 - (i + 0.5) / n * 1.72
		var q := sqrt(maxf(0.0, 1.0 - y * y))
		var a := i * 2.39996 + R.randf() * 0.5
		var out := Vector3(cos(a) * q, y, sin(a) * q)
		var tone := smoothstep(-0.9, 0.9, y) * 0.55 + 0.45
		var p := c + out * Vector3(r, r * sq, r) * R.randf_range(0.80, 1.02)
		var way := (out + Vector3(R.randf() - 0.5, R.randf() - 0.3, R.randf() - 0.5) * 0.8).normalized()
		k.paint(col.lerp(col2, clampf(y * 0.5 + 0.5 + (R.randf() - 0.5) * 0.6, 0.0, 1.0)), cell, 1.0 - tone, 0.35 + 0.4 * (y + 1.0) * 0.5)
		_card(k, p, way, Vector2.ONE * size * R.randf_range(0.86, 1.18), cell, R.randf() * TAU, c - Vector3(0, r * 0.25, 0))
static func _heart(k: Kit, c: Vector3, r: float, sq: float, col: Color) -> void: # something dark inside, so that the sky does not shine through everywhere
	k.paint(col.darkened(0.22), HARD + 7, 0.38, 0.3).ball(c, r, 2, 4, sq)
static func _stem(k: Kit, pts: Array, size: Array, col: Variant, pat := 9) -> void:
	k.paint(col, HARD + pat)
	var from := k.u.size()
	Figure.limb(k, pts, size, 7)
	for i in range(from, k.u.size()): k.u[i] = k.u[i] * Vector2(4.0, 1.0)

static func leafy(id: int, v: int) -> ArrayMesh:
	var key := "n%d.%d" % [id, v]
	if _grown.has(key): return _grown[key]
	var was := Kit.fine
	Kit.fine = true
	var k := Kit.new()
	var R := RandomNumberGenerator.new()
	R.seed = id * 77 + v * 5 + 3
	var j: float = [0.0, 0.07][v]
	match id:
		Biome.OAK, Biome.MAPLE, Biome.JACARANDA:
			var col := Color(["#4c9148", "#5a9e4a"][v]); var hi := Color(["#74b150", "#86bd58"][v]); var cell := LOBED; var bark := "#6f4c36"
			if id == Biome.MAPLE: col = Color(["#c9532f", "#db8a30"][v]); hi = Color(["#ea8a45", "#f2c14e"][v]); cell = STARS; bark = "#5f4034"
			elif id == Biome.JACARANDA: col = Color("#8a62b6"); hi = Color("#bb9ae0"); cell = BLOSSOM; bark = "#6e5144"
			_stem(k, [Vector3(0, -0.06, 0), Vector3(0.0, 0.05, 0.0), Vector3(0.012, 0.28, 0.01), Vector3(-0.01, 0.52, 0.0), Vector3(0.03, 0.86, -0.02)], [0.105, 0.070, 0.054, 0.045, 0.016], bark)
			for i in 4: var a := TAU * i / 4.0 + v; _stem(k, [Vector3(0, 0.40 + i * 0.03, 0), Vector3(cos(a) * 0.12, 0.56, sin(a) * 0.12), Vector3(cos(a) * 0.26, 0.70 + (i % 2) * 0.08, sin(a) * 0.26)], [0.026, 0.020, 0.008], bark)
			_heart(k, Vector3(0, 0.78, 0), 0.29 + j, 0.80, col); _heart(k, Vector3(0.07, 1.02 + j, -0.04), 0.20, 0.9, col)
			_crown(k, R, Vector3(0, 0.78, 0), 0.37 + j, 0.84, 40, 0.35, cell, col, hi)
			_crown(k, R, Vector3(0.09, 1.04 + j, -0.05), 0.25, 0.92, 22, 0.31, cell, col.lerp(hi, 0.35), hi.lightened(0.10))
		Biome.BIRCH:
			_stem(k, [Vector3(0, -0.05, 0), Vector3(0, 0.10, 0), Vector3(0.015, 0.45, 0.0), Vector3(0.0, 0.85, 0.01), Vector3(0.02, 1.25, 0)], [0.060, 0.044, 0.036, 0.026, 0.008], "#ece7dd")
			_heart(k, Vector3(0, 0.95 + j, 0), 0.17, 1.6, Color("#7fae4e"))
			_crown(k, R, Vector3(0, 0.95 + j, 0), 0.25, 1.55, 46, 0.27, OVALS, Color(["#7fb04e", "#8dbb55"][v]), Color(["#abca64", "#bcd36c"][v]))
		Biome.PINE, Biome.SPRUCE, Biome.SNOWPINE:
			var pine := id == Biome.PINE
			_stem(k, [Vector3(0, -0.05, 0), Vector3(0, 0.10, 0), Vector3(0.0, 0.7, 0), Vector3(0, 1.45, 0)], [0.070, 0.050, 0.034, 0.006], "#6a4634")
			var rows := 10 if pine else 13
			for i in rows:
				var f := float(i) / (rows - 1)
				var y := lerpf(0.26, 1.40, f)
				var far := lerpf(0.44 + j * 0.5, 0.09, pow(f, 0.85)) if pine else lerpf(0.38 + j * 0.4, 0.06, f)
				var m := 9 if f < 0.5 else 7
				for q in m:
					var a := TAU * (q + (i % 2) * 0.5) / m + R.randf() * 0.3
					var d := Vector3(cos(a), 0, sin(a))
					var l := far * R.randf_range(0.88, 1.10)
					var tone := lerpf(0.68, 1.0, f) * R.randf_range(0.88, 1.05)
					var green := Color("#4f9864").lerp(Color("#7cbb78"), f) if pine else Color("#458f6d").lerp(Color("#6cb288"), f)
					if id == Biome.SNOWPINE: green = green.lerp(Color("#f1f6fb"), 0.80 if q % 3 else 0.35)
					k.paint(green, TWIG if pine else NEEDLES, 1.0 - clampf(tone, 0.0, 1.0), 0.25 + f * 0.4)
					_blade(k, Vector3(0, y, 0), Vector3(0, y - l * 0.05, 0) + d * l * 0.55, Vector3(0, y - l * (0.34 if pine else 0.52), 0) + d * l, l * 0.95, TWIG if pine else NEEDLES, (d * 0.8 + Vector3.UP * 0.8).normalized())
			k.paint((Color("#4f9864") if pine else Color("#458f6d")).darkened(0.12) if id != Biome.SNOWPINE else Color("#9fbfb4"), HARD + 7, 0.28, 0.3) # what lies further in: needles too
			k.cyl(Vector3(0, 0.20, 0), 0.25 if pine else 0.21, 0.012, 1.16, 7, true, false)
			k.push(Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.20, 0))).cyl(Vector3.ZERO, 0.25 if pine else 0.21, 0.05, 0.02, 7).pop()
		Biome.PALM:
			var p := Vector3.ZERO; var pts := [Vector3(0, -0.05, 0)]; var bend := 0.10 + j
			for i in 5: p = Vector3(bend * i * i * 0.12, 0.30 * i, 0); pts.append(p)
			_stem(k, pts, [0.085, 0.072, 0.056, 0.048, 0.044, 0.040], "#a08059", 24)
			for i in 13:
				var a := TAU * i / 13.0 * 1.0 + v + (i % 2) * 0.2
				var d := Vector3(cos(a), 0, sin(a))
				var low := i % 3 == 0
				var l := R.randf_range(0.62, 0.78)
				k.paint(Color("#4f9a4c").lerp(Color("#84bd5c"), R.randf()), PALM, 0.10 if not low else 0.35, 0.9)
				_blade(k, p, p + d * l * 0.52 + Vector3(0, 0.02 if low else 0.17, 0), p + d * l + Vector3(0, -0.34 if low else -0.10, 0), 0.36, PALM, (d * 0.5 + Vector3.UP).normalized())
			for i in 3: k.paint("#7a5236", HARD + 9).ball(p + Vector3(cos(i * 2.1) * 0.06, -0.06, sin(i * 2.1) * 0.06), 0.045, 2, 4)
		Biome.SHRUB:
			_heart(k, Vector3(0, 0.12, 0), 0.17, 0.75, Color("#4c8a4c"))
			_crown(k, R, Vector3(0, 0.13, 0), 0.21 + j * 0.5, 0.82, 22, 0.24, SMALL, Color(["#4f9348", "#5f9e4c"][v]), Color(["#82b85a", "#93c265"][v]))
			_crown(k, R, Vector3(0.18, 0.09, 0.10), 0.12, 0.8, 9, 0.18, SMALL, Color("#64a350"), Color("#96c46a"))
		Biome.FERN:
			for i in 11:
				var a := TAU * i / 11.0 + v * 0.5; var d := Vector3(cos(a), 0, sin(a)); var l := R.randf_range(0.36, 0.48); var h := R.randf_range(0.16, 0.30)
				k.paint(Color("#478f49").lerp(Color("#76bb60"), R.randf()), FROND, 0.12, 0.5)
				_blade(k, Vector3(0, 0.01, 0), d * l * 0.5 + Vector3(0, h, 0), d * l + Vector3(0, h * 0.45, 0), 0.22, FROND, (d * 0.4 + Vector3.UP).normalized())
		Biome.REED:
			for i in 4:
				var a := i * 0.8 + v
				k.paint(Color("#86a04e").lerp(Color("#a9b862"), i / 4.0), REEDS, 0.05, 0.8)
				_card(k, Vector3(cos(i * 2.2) * 0.07, 0.27, sin(i * 2.2) * 0.07), Vector3(sin(a), 0, cos(a)), Vector2(0.42, 0.56), REEDS, 0.0, Vector3(0, -0.6, 0))
		_:
			if id >= BED: _plot(k, R, _beds[id - BED][0], _beds[id - BED][1])
			else: k = _hard(Kit.new().add(Nature.plant(id, v)))
	Kit.fine = was
	_grown[key] = k.mesh()
	return _grown[key]

# ---- what gardeners grow
## A hedge cut to a box that stands on p.
static func _clip(k: Kit, R: RandomNumberGenerator, p: Vector3, s: Vector3, size: float, col: Color, hi: Color) -> void:
	k.paint(col.darkened(0.5), HARD + 7, 0.5, 0.0).box(p, s - Vector3(0.05, 0.02, 0.05))
	var gap := size * 0.47
	for q in [[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP], [Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP], [Vector3.UP, Vector3.RIGHT, Vector3.BACK]]:
		var out: Vector3 = q[0]
		var a: Vector3 = q[1] * absf((q[1] as Vector3).dot(s))
		var b: Vector3 = q[2] * absf((q[2] as Vector3).dot(s))
		var na := maxi(1, roundi(a.length() / gap))
		var nb := maxi(1, roundi(b.length() / gap))
		var mid := p + Vector3(0, s.y * 0.5, 0) + out * (absf(out.dot(s)) * 0.5 - size * 0.10)
		for i in na:
			for j in nb:
				var at := mid + a * ((i + R.randf_range(0.3, 0.7)) / na - 0.5) + b * ((j + R.randf_range(0.3, 0.7)) / nb - 0.5)
				var high := (at.y - p.y) / s.y
				k.paint(col.lerp(hi, clampf(high * 0.55 + R.randf() * 0.5 - 0.1, 0.0, 1.0)), SMALL, 1.0 - lerpf(0.55, 1.0, high), 0.10)
				_card(k, at, (out + a * (R.randf() - 0.5) * 0.8 / a.length() + b * (R.randf() - 0.3) * 0.7 / b.length()).normalized(), Vector2.ONE * size * R.randf_range(0.88, 1.15), SMALL, R.randf() * TAU, at - out * 0.5 - Vector3(0, 0.12, 0))
## A ring of n petals, r0 wide at height y0 and r1 at y1. Every second corner stands higher by tip.
static func _petals(k: Kit, n: int, r0: float, y0: float, r1: float, y1: float, tip := 0.0, turn := 0.0) -> void:
	var up := Vector3(0, (r0 - r1) / maxf(y1 - y0, 0.001) * 0.6, 0)
	for i in n:
		var a := TAU * i / n + turn
		var b := TAU * (i + 1) / n + turn
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		k.quad_s(db * r0 + Vector3(0, y0, 0), da * r0 + Vector3(0, y0, 0), da * r1 + Vector3(0, y1 + tip * (i % 2), 0), db * r1 + Vector3(0, y1 + tip * ((i + 1) % 2), 0), db + up, da + up, da + up, db + up)
static func _rose(k: Kit, p: Vector3, way: Vector3, r: float, col: Color) -> void:
	var s := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	k.push(Transform3D(Basis(s, way, s.cross(way)), p))
	k.paint(col.lightened(0.10), HARD + 30, 0.0, 0.12); _petals(k, 6, r * 0.30, 0.0, r, r * 0.55, r * 0.12)
	k.paint(col, HARD + 30, 0.05, 0.12); _petals(k, 6, r * 0.25, r * 0.1, r * 0.66, r * 0.80, r * 0.08, 0.5)
	k.paint(col.darkened(0.15), HARD + 30, 0.15, 0.12); _petals(k, 5, r * 0.36, r * 0.3, r * 0.22, r * 0.92, 0.0, 0.2)
	k.pop()

static func _plot(k: Kit, R: RandomNumberGenerator, what: String, tint: String) -> void:
	var c := Color(tint) if tint != "" else Color(str(Catalog.SCENERY[what].cols[0])) if what != "planter" and Catalog.SCENERY[what].has("cols") else Color.WHITE
	var leaf := Color("#4f9348")
	var pale := Color("#86b95c")
	match what:
		"tulips":
			k.paint("#6b4630", HARD + 34).box(Vector3.ZERO, Vector3(0.90, 0.05, 0.90))
			k.paint("#a98660", HARD + 9)
			for s: float in [-1.0, 1.0]: k.box(Vector3(0, 0, s * 0.462), Vector3(0.96, 0.075, 0.036)).box(Vector3(s * 0.462, 0, 0), Vector3(0.036, 0.075, 0.888))
			var white := c.lerp(Color("#fff6e2"), 0.70)
			for i in 49:
				var p := Vector3((i % 7 - 3) * 0.122 + R.randf_range(-0.022, 0.022), 0.05, (i / 7 - 3) * 0.122 + R.randf_range(-0.022, 0.022))
				var h := R.randf_range(0.125, 0.165)
				var a := R.randf() * TAU
				k.paint(leaf.lerp(pale, R.randf() * 0.6), BLADES, 0.25, 0.10)
				_card(k, p + Vector3(0, 0.055, 0), Vector3(sin(a), 0, cos(a)), Vector2(0.17, 0.125), BLADES, 0.0, Vector3(p.x, -0.5, p.z))
				_card(k, p + Vector3(0, 0.050, 0), Vector3(cos(a), 0, -sin(a)), Vector2(0.15, 0.11), BLADES, 0.0, Vector3(p.x, -0.5, p.z))
				k.paint(pale, HARD + 30, 0.1, 0.22).beam(p, p + Vector3(0, h, 0), 0.0035, 3)
				k.push(Transform3D(Basis(Vector3(cos(a), 0, sin(a)), R.randf_range(-0.16, 0.16)) * Basis(Vector3.UP, a), p + Vector3(0, h, 0)))
				var col := (c if (i % 7 + i / 7) % 3 else white).lightened(R.randf() * 0.10)
				k.paint(col.darkened(0.12), HARD + 30, 0.12, 0.26); _petals(k, 6, 0.006, 0.0, 0.0225, 0.014)
				k.paint(col, HARD + 30, 0.0, 0.26); _petals(k, 6, 0.0225, 0.014, 0.0245, 0.034); _petals(k, 6, 0.0245, 0.034, 0.0165, 0.052, 0.010)
				k.paint(col.darkened(0.35), HARD + 30, 0.45, 0.26); _petals(k, 6, 0.0165, 0.045, 0.002, 0.030)
				k.pop()
		"rosebush":
			_clip(k, R, Vector3.ZERO, Vector3(1.0, 0.30, 0.17), 0.14, Color("#3f7c43"), Color("#6aa552"))
			for i in 26:
				var s := 1.0 if i % 2 else -1.0
				var top := i % 5 < 2
				var x := -0.47 + i * 0.0375
				var p := Vector3(x, 0.315, R.randf_range(-0.055, 0.055)) if top else Vector3(x, R.randf_range(0.07, 0.25), s * 0.093)
				_rose(k, p, (Vector3(R.randf_range(-0.4, 0.4), 1.0, 0) if top else Vector3(R.randf_range(-0.4, 0.4), 0.45, s)).normalized(), R.randf_range(0.026, 0.038), c if i % 3 else c.lightened(0.35))
		"hedge": _clip(k, R, Vector3.ZERO, Vector3(1.0, 0.365, 0.18), 0.135, Color("#47894a"), Color("#7cb65a"))
		"topiary":
			k.paint("#d8c3a8", HARD + 12).box(Vector3.ZERO, Vector3(0.9, 0.05, 0.9))
			var ball := func(p: Vector3, r: float, n: int, sq := 1.0) -> void:
				_heart(k, p, r * 0.80, sq, leaf)
				_crown(k, R, p, r * 0.93, sq, n, 0.15, SMALL, Color("#4b8f49"), Color("#80b95c"))
			ball.call(Vector3(-0.10, 0.40, 0), 0.30, 90)
			ball.call(Vector3(-0.10, 0.42, 0.20), 0.15, 26)
			ball.call(Vector3(-0.10, 0.42, -0.20), 0.15, 26)
			ball.call(Vector3(0.34, 0.28, 0), 0.13, 24)
			_clip(k, R, Vector3(0.02, 0.05, 0), Vector3(0.78, 0.14, 0.22), 0.13, Color("#47894a"), Color("#7cb65a"))
			k.paint("#69a852", HARD + 7).beam(Vector3(0.38, 0.36, 0.06), Vector3(0.44, 0.56, 0.09), 0.02).beam(Vector3(0.38, 0.36, -0.06), Vector3(0.44, 0.56, -0.09), 0.02)
			k.paint("#fff6e2", HARD + 30).ball(Vector3(0.44, 0.58, 0.09), 0.04, 3, 6).ball(Vector3(0.44, 0.58, -0.09), 0.04, 3, 6)
		"bamboo":
			for i in 9:
				var a := i * 2.4
				var r := 0.04 + i * 0.017
				var p := Vector3(cos(a) * r, 0, sin(a) * r)
				var h := 0.85 + (i * 5 % 4) * 0.13
				var lean_ := Vector3(cos(a), 0, sin(a)) * 0.05
				_stem(k, [p, p + lean_ * 0.3 + Vector3(0, h * 0.5, 0), p + lean_ + Vector3(0, h, 0)], [0.017, 0.015, 0.008], "#a3bd5a" if i % 2 else "#8fae4e", 14)
				for q in 11:
					var y := lerpf(0.34, 1.0, q / 10.0)
					var b := q * 2.4 + i
					k.paint(Color("#6fae50").lerp(Color("#a5c866"), R.randf()), BLADES, 1.0 - lerpf(0.65, 1.0, y), 0.7)
					_card(k, p + lean_ * y + Vector3(cos(b) * 0.06, h * y - 0.03, sin(b) * 0.06), Vector3(cos(b), 0.25, sin(b)).normalized(), Vector2(0.115, 0.145), BLADES, PI + R.randf_range(-0.7, 0.7), p + Vector3(0, h * y - 0.25, 0))
		"planter":
			k.paint("#d8c3a8", HARD + 12).box(Vector3(0, 0.0, 0), Vector3(0.40, 0.115, 0.18)).box(Vector3(0, 0.10, 0), Vector3(0.43, 0.030, 0.21)).box(Vector3(0, 0.0, 0), Vector3(0.43, 0.022, 0.21))
			k.paint("#5a3d2c", HARD + 34).box(Vector3(0, 0.128, 0), Vector3(0.38, 0.006, 0.16))
			for i in 14:
				var p := Vector3(R.randf_range(-0.16, 0.16), 0.145 + R.randf() * 0.02, R.randf_range(-0.055, 0.055))
				k.paint(leaf.lerp(pale, R.randf()), SMALL, 0.25, 0.10)
				_card(k, p, Vector3(p.x * 2.0, 0.7, p.z * 6.0 + R.randf_range(-0.2, 0.2)).normalized(), Vector2.ONE * 0.115, SMALL, R.randf() * TAU, Vector3(p.x, 0.0, 0))
			for i in 13:
				var p := Vector3(-0.165 + i * 0.0275, 0.180 + (i % 3) * 0.008, (i % 2 - 0.5) * 0.075 + R.randf_range(-0.015, 0.015))
				k.paint([Color("#e2574f"), Color("#ffe58a"), Color("#e8679a"), Color("#fff6e2")][i % 4], BLOSSOM, 0.0, 0.14)
				_card(k, p, Vector3(p.x * 1.5, 1.0, p.z * 9.0).normalized(), Vector2.ONE * R.randf_range(0.075, 0.10), BLOSSOM, R.randf() * TAU, p - Vector3(0, 0.4, 0))

static func _tuft() -> ArrayMesh:
	var k := Kit.new()
	for i in 3:
		var a := PI * i / 3.0 + 0.2
		k.paint(Color.WHITE, BLADES)
		_card(k, Vector3(0, 0.5, 0), Vector3(sin(a), 0.0, cos(a)), Vector2(1.5, 1.0), BLADES, 0.0, Vector3(0, -3, 0))
	return k.mesh()
