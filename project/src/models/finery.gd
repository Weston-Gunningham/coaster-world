class_name Finery
## What flat rides have besides when somebody rides along (while Kit.fine): horses with manes and saddles, chains, benches, a ceiling with bulbs over our heads.
## Flat makes the plain shapes, this adds to them or puts better ones in their place. The number of parts stays the same.

const METAL := 21
const PAD := 30
const WIRE := 2.0                     # as sway: a thin wire. The shader makes it of steel, and never thinner than a pixel
const GOLD := "#f2bc52"
const CREAM := "#fff6e2"
const POLE := 0.062                  # how far before the middle of a horse its pole stands
const RAIL := 0.185                  # how far from the middle of a pod its handrail is

static func dress(id: String, o: Dictionary, cols: Array[Color]) -> void:
	var parts: Array = o.parts
	var k0: Kit = o.base
	for i in k0.u.size(): if k0.w[i].x == 7.0 or k0.w[i].x == 22.0: k0.u[i] *= 3.2 # leaves and blades as small as they are
	match id:
		"carousel":
			_ceiling(parts[0].kit, cols[0], cols[1])
			parts[1].kit = horse()
		"cups": _cup(parts[1].kit)
		"paddle": parts[0].kit = _swan(cols[0], cols[1])
		"swings": parts[1].kit = _swing()
		"galleon": _benches(parts[0].kit, cols[1])
		"kraken": _pod(parts[2].kit)
		"tower": _cabin(parts[0].kit, cols[0], cols[1])
		"splashpad": parts[0].kit = _jet()
		"manor": _cut(o.base, Haunt.HOLES)
		"wavepool":
			var k := Kit.new()
			Coaches._torus(k, Vector3(0, 0.005, 0), 0.128, 0.044, Color("#ffffff"), Color("#ffedc4"), 8)
			parts[2].kit = k
			parts[1].kit = _wave()

# four corners that look the way they should
static func _face(k: Kit, a: Vector3, b: Vector3, d: Vector3, e: Vector3, look: Vector3) -> void:
	if (b - a).cross(d - a).dot(look) + (d - a).cross(e - a).dot(look) > 0.0: k.quad(a, b, d, e)
	else: k.quad(b, a, e, d)
static func _round(a: float, r: float, y: float) -> Vector3: return Vector3(cos(a) * r, y, sin(a) * r)
static func _ringed(k: Kit, p: Vector3, r: float, thick: float, col: Variant, pat := 0) -> void: Coaches._torus(k, p, r, thick, Color(col), Color(col), 1, Transform3D.IDENTITY, pat)

## Takes these places out of all that lies flat on the ground.
static func _cut(k: Kit, holes: Array) -> void:
	var o := Kit.new()
	for q in range(0, k.v.size(), 4):
		var box := AABB(k.v[q], Vector3.ZERO)
		for i in 4: box = box.expand(k.v[q + i])
		if k.n[q].y > 0.9 and box.size.y < 0.001 and box.position.y < 0.09 and box.size.x * box.size.z > 1.0:
			o.paint(Color(k.c[q], 1.0), int(k.w[q].x), 1.0 - k.c[q].a)
			_left(o, Rect2(box.position.x, box.position.z, box.size.x, box.size.z), box.position.y, holes, 0)
			continue
		if k.n[q].z > 0.9 and box.size.z < 0.001 and box.size.x > 2.0 and box.size.y > 1.0: # the front of the house is open where the hall begins behind the porch
			o.paint(Color(k.c[q], 1.0), int(k.w[q].x))
			var z := box.position.z
			for s: Rect2 in [Rect2(box.position.x, box.position.y, -0.57 - box.position.x, box.size.y), Rect2(0.27, box.position.y, box.end.x - 0.27, box.size.y), Rect2(-0.57, 1.45, 0.84, box.end.y - 1.45)]: o.quad(Vector3(s.position.x, s.position.y, z), Vector3(s.end.x, s.position.y, z), Vector3(s.end.x, s.end.y, z), Vector3(s.position.x, s.end.y, z))
			continue
		for i in range(q, q + 4):
			o.v.append(k.v[i])
			o.n.append(k.n[i])
			o.c.append(k.c[i])
			o.u.append(k.u[i])
			o.w.append(k.w[i])
	k.v = o.v
	k.n = o.n
	k.c = o.c
	k.u = o.u
	k.w = o.w
static func _left(o: Kit, a: Rect2, y: float, holes: Array, i: int) -> void:
	if a.size.x < 0.001 or a.size.y < 0.001: return
	if i == holes.size():
		o.quad(Vector3(a.position.x, y, a.end.y), Vector3(a.end.x, y, a.end.y), Vector3(a.end.x, y, a.position.y), Vector3(a.position.x, y, a.position.y))
		return
	var h: Rect2 = a.intersection(holes[i])
	if h.size.x <= 0.0 or h.size.y <= 0.0:
		_left(o, a, y, holes, i + 1)
		return
	_left(o, Rect2(a.position.x, a.position.y, h.position.x - a.position.x, a.size.y), y, holes, i + 1)
	_left(o, Rect2(h.end.x, a.position.y, a.end.x - h.end.x, a.size.y), y, holes, i + 1)
	_left(o, Rect2(h.position.x, a.position.y, h.size.x, h.position.y - a.position.y), y, holes, i + 1)
	_left(o, Rect2(h.position.x, h.end.y, h.size.x, a.end.y - h.end.y), y, holes, i + 1)

# ---- the carousel
## Where horse i stands round the middle: its angle and how far out.
static func place(i: int) -> Vector2: return Vector2(TAU * i / 10.0, 1.06) if i < 10 else Vector2(TAU * (i - 10) / 6.0 + 0.3, 0.66)
static func _ceiling(k: Kit, a: Color, b: Color) -> void:
	for i in 32:
		var t := TAU * i / 32.0
		var u := TAU * (i + 1) / 32.0
		k.paint(b if (i / 2) % 2 == 0 else a.lightened(0.10))
		_face(k, _round(t, 0.30, 1.60), _round(u, 0.30, 1.60), _round(u, 1.395, 1.42), _round(t, 1.395, 1.42), Vector3.DOWN)
		_face(k, _round(t, 1.395, 1.37), _round(u, 1.395, 1.37), _round(u, 1.395, 1.56), _round(t, 1.395, 1.56), -_round(t, 1.0, 0.0)) # the rim from within
		if i % 2 == 0:
			k.paint(GOLD, METAL).beam(_round(t, 0.31, 1.592), _round(t, 1.39, 1.413), 0.010, 5)
			k.paint("#ffe9a8", 0, 1.0)
			for j in 6: k.ball(_round(t, 0.45 + j * 0.17, 1.558 - j * 0.0280), 0.015, 2, 4)
		k.paint(GOLD, METAL).ball(_round(t, 1.40, 1.375), 0.022, 2, 5)
	for i in 10: # mirrors round the middle
		var t := TAU * (i + 0.5) / 10.0
		k.push(Transform3D(Basis(Vector3.UP, PI * 0.5 - t), _round(t, 0.300, 0.0)))
		k.paint(GOLD, METAL).box(Vector3(0, 0.98, 0), Vector3(0.150, 0.50, 0.016), false)
		k.paint("#f4f6fa", METAL).box(Vector3(0, 1.00, 0.006), Vector3(0.122, 0.46, 0.012), false)
		k.paint("#ffe9a8", 0, 1.0).ball(Vector3(0, 1.515, 0.012), 0.014, 2, 4)
		k.pop()
	for i in 16:
		var q := place(i)
		var p := _round(q.x, q.y, 0.155) + Vector3(sin(q.x), 0, -cos(q.x)) * POLE
		var top := 1.60 - (q.y - 0.30) * 0.164
		k.paint(GOLD, METAL).cyl(p, 0.0078, 0.0078, top - 0.155, 5, true, false)
		k.ball(p + Vector3(0, 0.008, 0), 0.024, 2, 5, 0.6).ball(p + Vector3(0, top - 0.165, 0), 0.026, 2, 5, 0.6)

## White, so that every horse can have its own colour. Its nose points along z.
static func horse() -> Kit:
	var k := Kit.new()
	k.paint("#ffffff", 0)
	Figure.limb(k, [Vector3(0, 0.300, -0.186), Vector3(0, 0.302, -0.172), Vector3(0, 0.308, -0.130), Vector3(0, 0.304, -0.060), Vector3(0, 0.296, 0.010), Vector3(0, 0.300, 0.075), Vector3(0, 0.308, 0.130), Vector3(0, 0.306, 0.162), Vector3(0, 0.304, 0.172)],
		[Vector2(0.012, 0.012), Vector2(0.050, 0.055), Vector2(0.080, 0.086), Vector2(0.083, 0.088), Vector2(0.077, 0.080), Vector2(0.080, 0.086), Vector2(0.066, 0.078), Vector2(0.036, 0.046), Vector2(0.010, 0.014)], 16)
	Figure.limb(k, [Vector3(0, 0.330, 0.095), Vector3(0, 0.375, 0.135), Vector3(0, 0.425, 0.163), Vector3(0, 0.475, 0.177), Vector3(0, 0.512, 0.180)], [Vector2(0.050, 0.082), Vector2(0.040, 0.066), Vector2(0.032, 0.052), Vector2(0.027, 0.042), Vector2(0.021, 0.030)], 14)
	Figure.limb(k, [Vector3(0, 0.512, 0.150), Vector3(0, 0.515, 0.160), Vector3(0, 0.512, 0.192), Vector3(0, 0.494, 0.232), Vector3(0, 0.473, 0.268), Vector3(0, 0.462, 0.288), Vector3(0, 0.458, 0.294)], [Vector2(0.010, 0.012), Vector2(0.024, 0.028), Vector2(0.031, 0.037), Vector2(0.026, 0.030), Vector2(0.021, 0.022), Vector2(0.018, 0.018), Vector2(0.006, 0.007)], 12)
	for s: float in [-1.0, 1.0]:
		Figure.limb(k, [Vector3(s * 0.017, 0.536, 0.168), Vector3(s * 0.021, 0.558, 0.170), Vector3(s * 0.022, 0.580, 0.176)], [Vector2(0.009, 0.006), Vector2(0.008, 0.005), Vector2(0.001, 0.001)], 6)
		# all four hooves off the ground, two ahead and two behind
		var f := 0.018 * s
		Figure.limb(k, [Vector3(s * 0.044, 0.275, 0.105), Vector3(s * 0.050, 0.225, 0.135 + f), Vector3(s * 0.050, 0.168, 0.172 + f), Vector3(s * 0.050, 0.120, 0.140 + f), Vector3(s * 0.050, 0.095, 0.118 + f)], [0.034, 0.026, 0.017, 0.0130, 0.0150], 9)
		Figure.limb(k, [Vector3(s * 0.046, 0.285, -0.120), Vector3(s * 0.054, 0.225, -0.135 + f), Vector3(s * 0.054, 0.170, -0.172 + f), Vector3(s * 0.054, 0.120, -0.196 + f), Vector3(s * 0.054, 0.090, -0.220 + f)], [0.042, 0.032, 0.018, 0.0135, 0.0150], 9)
		k.paint("#4a4048", 0)
		Figure.limb(k, [Vector3(s * 0.050, 0.098, 0.122 + f), Vector3(s * 0.050, 0.074, 0.100 + f)], [0.0165, 0.0200], 9)
		Figure.limb(k, [Vector3(s * 0.054, 0.093, -0.216 + f), Vector3(s * 0.054, 0.070, -0.240 + f)], [0.0165, 0.0200], 9)
		k.paint("#15131a", 0, 0.0).ball(Vector3(s * 0.0290, 0.520, 0.200), 0.0062, 3, 6).ball(Vector3(s * 0.0140, 0.472, 0.286), 0.0040, 2, 4)
		# bridle and reins
		k.paint("#6a3b30", PAD)
		k.beam(Vector3(s * 0.0225, 0.480, 0.262), Vector3(s * 0.0330, 0.516, 0.190), 0.0034, 4).beam(Vector3(s * 0.0330, 0.516, 0.190), Vector3(s * 0.020, 0.545, 0.172), 0.0034, 4)
		k.beam(Vector3(s * 0.0225, 0.478, 0.262), Vector3(s * 0.045, 0.440, 0.140), 0.0030, 4).beam(Vector3(s * 0.045, 0.440, 0.140), Vector3(s * 0.020, 0.425, 0.030), 0.0030, 4)
		k.paint(GOLD, METAL).ball(Vector3(s * 0.0240, 0.479, 0.262), 0.0062, 2, 5)
		k.paint("#ffffff", 0)
	k.paint("#6a3b30", PAD).beam(Vector3(-0.0240, 0.497, 0.249), Vector3(0.0240, 0.497, 0.249), 0.0034, 4)
	# mane and tail, lock by lock
	k.paint("#efe4d2", 9)
	k.grain = 6.0
	for i in 9:
		var t := i / 8.0
		var p := Vector3(0, 0.560, 0.178).lerp(Vector3(0, 0.400, 0.085), t) + Vector3(0, 0, -0.012 * sin(t * PI))
		var side := 1.0 if i % 3 != 1 else -1.0
		Figure.limb(k, [p + Vector3(0, 0.002, 0.016), p + Vector3(side * 0.014, 0.004, -0.004), p + Vector3(side * 0.036, -0.026, -0.012), p + Vector3(side * 0.044, -0.060, -0.008), p + Vector3(side * 0.046, -0.076, 0.0)], [Vector2(0.008, 0.012), Vector2(0.012, 0.018), Vector2(0.007, 0.018), Vector2(0.006, 0.013), 0.002], 7)
	Figure.limb(k, [Vector3(0, 0.556, 0.180), Vector3(0, 0.560, 0.196), Vector3(0.006, 0.540, 0.216), Vector3(0.010, 0.522, 0.222)], [0.010, Vector2(0.014, 0.008), Vector2(0.010, 0.006), 0.002], 7)
	for i in 5:
		var x := (i - 2) * 0.010
		Figure.limb(k, [Vector3(x * 0.3, 0.345, -0.165), Vector3(x * 0.6, 0.350, -0.200), Vector3(x, 0.300, -0.236 - absf(x)), Vector3(x * 1.6, 0.225, -0.240 + absf(x)), Vector3(x * 1.3, 0.160 + absf(x) * 2.0, -0.222)], [0.012, 0.014, 0.015, 0.012, 0.002], 7)
	k.grain = 1.0
	# blanket, saddle, girth
	k.paint("#fff2d0", 5)
	Figure.limb(k, [Vector3(0, 0.306, -0.142), Vector3(0, 0.306, -0.140), Vector3(0, 0.302, -0.075), Vector3(0, 0.298, -0.012), Vector3(0, 0.298, -0.010)], [Vector2(0.080, 0.086), Vector2(0.0865, 0.0925), Vector2(0.0875, 0.0935), Vector2(0.0835, 0.0880), Vector2(0.076, 0.080)], 16)
	k.paint("#8a4634", PAD)
	Figure.limb(k, [Vector3(0, 0.398, -0.140), Vector3(0, 0.396, -0.132), Vector3(0, 0.386, -0.100), Vector3(0, 0.383, -0.060), Vector3(0, 0.390, -0.030), Vector3(0, 0.398, -0.020)], [Vector2(0.020, 0.006), Vector2(0.050, 0.020), Vector2(0.062, 0.018), Vector2(0.056, 0.016), Vector2(0.036, 0.018), Vector2(0.012, 0.006)], 14)
	k.paint(GOLD, METAL).beam(Vector3(0, 0.398, -0.022), Vector3(0, 0.424, -0.014), 0.007, 6).ball(Vector3(0, 0.427, -0.013), 0.0110, 3, 6)
	return k

# ---- the others
static func _cup(k: Kit) -> void:
	_ringed(k, Vector3(0, 0.078, 0), 0.185, 0.036, "#e6dcea", PAD)
	_ringed(k, Vector3(0, 0.236, 0), 0.046, 0.0072, "#5c5664", METAL)
	k.paint("#5c5664", METAL)
	for i in 3: k.beam(Vector3(0, 0.228, 0), _round(TAU * i / 3.0, 0.044, 0.236), 0.0045, 5)
	_ringed(k, Vector3(0, 0.272, 0), 0.298, 0.030, "#ffffff")

## A boat like a swan: two seats side by side, pedals, a lever to steer with, wings at both sides.
static func _swan(a: Color, b: Color) -> Kit:
	var k := Kit.new()
	k.push(Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)).scaled(Vector3.ONE / RideView.BIG), Vector3.ZERO)) # x is ahead, as cars have it, and RideView makes boats larger
	Coaches._tub(k, [[-0.30, 0.335, -0.10, 0.305], [-0.15, 0.350, -0.10, 0.275], [0.04, 0.350, -0.10, 0.262], [0.20, 0.325, -0.10, 0.275], [0.30, 0.290, -0.095, 0.300]], a, b, 0.5, 0, Color("#d8cbb4"), 0, 0.145)
	for q in k.w.size(): if k.w[q].y < -0.1: k.w[q].y = -0.15 - 0.30 * clampf((0.27 - k.v[q].y * RideView.BIG) / 0.20, 0.0, 1.0)
	Coaches._nose(k, [[0.30, 0.290, -0.095, 0.302], [0.38, 0.262, -0.090, 0.318], [0.48, 0.205, -0.070, 0.300], [0.57, 0.120, -0.030, 0.245], [0.62, 0.040, 0.030, 0.170]], a, 0.62, 0, null, 0.0, Color("#fff0d6"))
	Coaches._nose(k, [[-0.68, 0.040, 0.120, 0.290], [-0.61, 0.130, 0.000, 0.345], [-0.48, 0.260, -0.080, 0.345], [-0.304, 0.335, -0.100, 0.306]], a, 0.62, 0, null, 0.0, a)
	# the neck, and a head that looks where we are going
	k.paint(a)
	Figure.limb(k, [Vector3(0.375, 0.22, 0), Vector3(0.480, 0.34, 0), Vector3(0.515, 0.48, 0), Vector3(0.470, 0.62, 0), Vector3(0.430, 0.75, 0), Vector3(0.455, 0.86, 0), Vector3(0.520, 0.905, 0)], [0.098, 0.072, 0.054, 0.046, 0.044, 0.050, 0.050], 14)
	Figure._egg(k, Vector3(0.540, 0.905, 0), Vector3(0.068, 0.053, 0.050), 5, 9)
	k.paint("#ef8f3c")
	Figure.limb(k, [Vector3(0.580, 0.900, 0), Vector3(0.625, 0.884, 0), Vector3(0.680, 0.864, 0), Vector3(0.706, 0.856, 0)], [Vector2(0.034, 0.030), Vector2(0.030, 0.018), Vector2(0.020, 0.009), Vector2(0.006, 0.004)], 10)
	k.paint("#26262e").ball(Vector3(0.592, 0.920, 0), 0.020, 3, 7)
	for s: float in [-1.0, 1.0]:
		k.paint("#26262e").ball(Vector3(0.566, 0.922, s * 0.043), 0.0115, 3, 6)
		k.paint("#ffffff", 0, 0.5).ball(Vector3(0.573, 0.927, s * 0.0515), 0.0035, 2, 4)
	k.paint(GOLD, METAL).cyl(Vector3(0.525, 0.945, 0), 0.026, 0.031, 0.020, 8, true, false)
	for i in 6: k.cyl(Vector3(0.525, 0.962, 0) + _round(TAU * i / 6.0, 0.029, 0.0), 0.0075, 0.001, 0.026, 4)
	# wings: feather over feather, the longest at the bottom
	for s: float in [-1.0, 1.0]:
		for row in 3:
			for i in 5:
				var t := i / 4.0
				var long: float = [0.265, 0.190, 0.120][row]
				k.paint(a.darkened(0.10 - row * 0.05) if i % 2 == 0 else a.darkened(0.06 - row * 0.03))
				k.push(Transform3D(Basis(Vector3.BACK, -0.05 - 0.42 * t) * Basis(Vector3.UP, s * 0.10), Vector3([-0.300, -0.185, -0.070][row] - 0.05 * t, 0.135 + (0.265 - row * 0.030) * t, s * (0.356 + row * 0.011 + 0.018 * sin(t * PI)))))
				Figure._egg(k, Vector3.ZERO, Vector3(long, 0.052, 0.017), 3, 7)
				k.pop()
	for i in 5: # the tail
		k.paint(a.darkened(0.08 if i % 2 == 0 else 0.02)).push(Transform3D(Basis(Vector3.RIGHT, (i - 2) * 0.24) * Basis(Vector3.BACK, -0.85), Vector3(-0.660, 0.350 - absf(i - 2.0) * 0.014, (i - 2) * 0.030)))
		Figure._egg(k, Vector3.ZERO, Vector3(0.135, 0.018, 0.040), 3, 6)
		k.pop()
	# what one sits on, and the pedals
	k.paint("#d8cbb4").box(Vector3(-0.165, 0.040, 0), Vector3(0.230, 0.118, 0.52))
	k.paint(b, PAD)
	for s: float in [-1.0, 1.0]:
		Coaches.cushion(k, Vector3(-0.115, 0.178, s * 0.130), Vector3(0.090, 0.023, 0.108))
		k.push(Transform3D(Basis(Vector3.BACK, 0.16), Vector3(-0.222, 0.290, s * 0.130)))
		Coaches.cushion(k, Vector3.ZERO, Vector3(0.024, 0.110, 0.104))
		k.pop()
	k.paint("#d8cbb4")
	Coaches.cushion(k, Vector3(0.212, 0.224, 0), Vector3(0.098, 0.026, 0.284))
	k.paint("#c9ccd6", METAL).beam(Vector3(0.105, 0.074, -0.255), Vector3(0.105, 0.074, 0.255), 0.0075)
	k.paint("#2b2b34", PAD)
	for s: float in [-1.0, 1.0]: for q: float in [-0.040, 0.040]: k.box(Vector3(0.098, 0.048, s * 0.130 + q), Vector3(0.092, 0.012, 0.044), false)
	k.paint("#c9ccd6", METAL).beam(Vector3(0.050, 0.050, 0), Vector3(0.015, 0.300, 0), 0.0085)
	k.paint(b).ball(Vector3(0.013, 0.312, 0), 0.022, 4, 8)
	k.pop()
	return k

static func _swing() -> Kit:
	var k := Kit.new()
	for s: float in [-1.0, 1.0]:
		k.paint("#ffffff", METAL, 0.0, WIRE + 0.0032)
		k.beam(Vector3(s * 0.086, -1.000, 0.080), Vector3(s * 0.062, 0.0, 0.035), 0.0032, 4).beam(Vector3(s * 0.086, -0.930, -0.082), Vector3(s * 0.062, 0.0, -0.035), 0.0032, 4)
		k.paint("#ffffff", METAL, 0.0, WIRE + 0.0060)
		k.beam(Vector3(s * 0.086, -1.000, 0.080), Vector3(s * 0.086, -0.930, -0.082), 0.0060, 5)
		k.beam(Vector3(s * 0.062, 0.0, 0.035), Vector3(s * 0.062, 0.0, -0.035), 0.0060, 5)
	k.beam(Vector3(-0.062, 0, 0), Vector3(0.062, 0, 0), 0.0075, 5)
	k.paint("#ffffff", METAL).ball(Vector3.ZERO, 0.018, 3, 6)
	k.paint("#ffffff", 0)
	var line := [Vector2(0.094, -1.036), Vector2(0.070, -1.024), Vector2(0.010, -1.030), Vector2(-0.050, -1.028), Vector2(-0.074, -1.000), Vector2(-0.084, -0.940), Vector2(-0.092, -0.868)] # a seat like a shell: z and y
	var rows := []
	for i in line.size():
		var q: Vector2 = line[i]
		var before: Vector2 = line[maxi(i - 1, 0)]
		var after: Vector2 = line[mini(i + 1, line.size() - 1)]
		var n := Vector2((after - before).y, -(after - before).x).normalized() * 0.008 # away from who sits in it
		var wide := 0.082 if i > 0 and i < line.size() - 1 else 0.066
		var row := PackedVector3Array()
		for e: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1), Vector2(0, -1), Vector2(-1, -1)]: row.append(Vector3(e.x * wide, q.y + n.y * e.y + (0.010 if absf(e.x) > 0.5 and i > 0 and i < 4 else 0.0), q.x + n.x * e.y))
		rows.append(row)
	Coaches.skin(k, rows, 1.0, true)
	Coaches._lid(k, rows[0], true)
	Coaches._lid(k, rows[-1], false)
	return k

static func _benches(k: Kit, b: Color) -> void:
	for row in 8:
		var x := -1.05 + row * 0.30
		var s := 1.0 if row < 4 else -1.0 # which way they look
		k.paint("#a87443", 9)
		k.grain = 1.6
		k.box(Vector3(x + s * 0.020, -1.965, 0), Vector3(0.145, 0.022, 0.72), false)
		for j in 3: k.push(Transform3D(Basis(Vector3.BACK, s * 0.14), Vector3(x - s * (0.066 + j * 0.006), -1.920 + j * 0.052, 0))).box(Vector3.ZERO, Vector3(0.014, 0.042, 0.72), false).pop()
		k.grain = 1.0
		k.paint(b, METAL)
		for z: float in [-0.33, 0.0, 0.33]: k.beam(Vector3(x - s * 0.076, -2.02, z), Vector3(x - s * 0.090, -1.770, z), 0.010, 6)
	for s: float in [-1.0, 1.0]: # a low wall along both sides, and a rope
		k.paint("#8f5b36", 9)
		k.box(Vector3(0, -2.03, s * 0.385), Vector3(2.36, 0.12, 0.028), false)
		k.paint(GOLD, METAL).beam(Vector3(-1.18, -1.905, s * 0.385), Vector3(1.18, -1.905, s * 0.385), 0.013, 6)

static func _pod(k: Kit) -> void:
	k.paint("#5c5664", METAL).cyl(Vector3(0, 0.02, 0), 0.020, 0.020, 0.20, 6)
	_ringed(k, Vector3(0, 0.166, 0), RAIL, 0.0080, "#5c5664", METAL)
	for i in 3: k.paint("#5c5664", METAL).beam(Vector3(0, 0.150, 0), _round(TAU * (i + 0.5) / 3.0, RAIL, 0.166), 0.0060, 5).beam(_round(TAU * (i + 0.5) / 3.0, RAIL, 0.166), _round(TAU * (i + 0.5) / 3.0, 0.225, 0.03), 0.0060, 5)
	_ringed(k, Vector3(0, 0.030, 0), 0.055, 0.036, "#8a8294", PAD)
	_ringed(k, Vector3(0, 0.132, 0), 0.284, 0.030, "#ffffff")

## A wave from one side of the pool to the other, with foam on its back.
static func _wave() -> Kit:
	var k := Kit.new()
	k.paint(Flat.WATER, 24)
	var rows := []
	for i in 13:
		var z := (i - 6) * 0.055
		var row := PackedVector3Array()
		for j in 13: row.append(Vector3(-2.77 + 5.54 * j / 12.0, 0.088 * exp(-pow(z / 0.13, 2.0)) - 0.006, z))
		rows.append(row)
	Coaches.skin(k, rows, 1.0, false)
	for i in k.v.size(): # white where it breaks, and a trail behind
		var z: float = k.v[i].z
		k.c[i] = Color(Flat.WATER).lerp(Color("#f6fdfc"), smoothstep(-0.30, 0.02, z) * smoothstep(0.17, 0.05, z))
	return k
## Threads of water that part at the top and fall back, one tile high.
static func _jet() -> Kit:
	var k := Kit.new()
	k.paint("#e8fbff", 0, 0.22)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var o := Vector3(cos(a), 0, sin(a))
		var top := 0.88 + 0.12 * sin(i * 2.4)
		var wide := 0.8 + 0.3 * sin(i * 4.1)
		Figure.limb(k, [o * 0.004, o * 0.011 + Vector3(0, top * 0.6, 0), o * 0.022 * wide + Vector3(0, top * 0.93, 0), o * 0.045 * wide + Vector3(0, top, 0), o * 0.070 * wide + Vector3(0, top * 0.93, 0), o * 0.088 * wide + Vector3(0, top * 0.74, 0)], [0.0085, 0.0078, 0.0075, 0.0066, 0.0050, 0.0010], 6)
	for i in 26:
		var a := i * 2.4
		var r := 0.03 + 0.10 * fmod(i * 0.618, 1.0)
		k.ball(Vector3(cos(a) * r, 0.98 - r * 2.2 - 0.45 * fmod(i * 0.377, 1.0) * r * 8.0, sin(a) * r), 0.0045 + 0.004 * fmod(i * 0.77, 1.0), 2, 4)
	for i in 10: k.ball(Vector3(cos(i * 2.4) * 0.05, 0.01, sin(i * 2.4) * 0.05), 0.018, 2, 4, 0.7)
	return k

## The glass is only there from outside: from within one looks out between the frames.
static func _cabin(k: Kit, a: Color, b: Color) -> void:
	for i in 14:
		var t := TAU * i / 14.0
		k.paint(CREAM, 14).beam(_round(t, 0.752, 0.135), _round(t, 0.690, 0.450), 0.0085, 6)
		if i % 2 == 0: k.paint("#c9ccd6", METAL).beam(_round(t, 0.690, 0.125), _round(t, 0.664, 0.225), 0.0055, 5)
		k.paint(a if i % 2 == 0 else b)
		var u := TAU * (i + 1) / 14.0
		_face(k, _round(t, 0.13, 0.452), _round(u, 0.13, 0.452), _round(u, 0.720, 0.440), _round(t, 0.720, 0.440), Vector3.DOWN)
		k.paint("#ffe9a8", 0, 1.0).ball(_round((t + u) * 0.5, 0.42, 0.446), 0.016, 2, 5)
	_ringed(k, Vector3(0, 0.228, 0), 0.662, 0.0085, "#d9dbe2", METAL)
	_ringed(k, Vector3(0, 0.140, 0), 0.748, 0.0120, CREAM, 14)
	k.paint(b.darkened(0.35), PAD).ring(Vector3(0, 0.122, 0), 0.13, 0.75, 14)
	k.paint(CREAM, 14).cyl(Vector3(0, 0.12, 0), 0.128, 0.128, 0.34, 10, true, false)
