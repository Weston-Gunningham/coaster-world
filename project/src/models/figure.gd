class_name Figure
extends RefCounted
## People as they look from a seat: on rides, on paths, and we ourselves. Red says which part it is, and shaders/real/people.gdshaderinc dresses each copy.
## They stand on y = 0 and look along z. Somebody who sits has the seat at y = 0.

enum { SHIRT, SKIN, HAIR, LEG_L, LEG_R, SLEEVE_L, SLEEVE_R, HAND_L, HAND_R, SHOE_L, SHOE_R, LONG, CAP, BALLOON, STRING, FOOD, EYES, BROOM, HAMMER }
static var _cache := {}

static var _lift := 0.0 # how much higher heads and arms are than on somebody who sits. Below 0: and they walk
static func _part(k: Kit, id: int) -> void: k.paint(Color(id / 20.0, 0, 0), 0, 0.0, _lift)
## A soft limb through some points. size: half as wide and half as deep, at each of them.
static func limb(k: Kit, pts: Array, size: Array, sides := 8) -> void:
	var n := pts.size()
	var at: Array[PackedVector3Array] = []
	var nn: Array[PackedVector3Array] = []
	for i in n:
		var d: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var s := d.cross(Vector3.BACK if absf(d.z) < 0.85 else Vector3.DOWN).normalized()
		var u := s.cross(d)
		var r := _thick(size[i])
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, n - 1)
		var grow := (_thick(size[i1]) - _thick(size[i0])) / maxf((pts[i1] - pts[i0]).length(), 0.0005)
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for j in sides + 1:
			var t := TAU * j / sides
			a.append(pts[i] + s * cos(t) * r.x + u * sin(t) * r.y)
			var out := (s * cos(t) / maxf(r.x, 0.002) + u * sin(t) / maxf(r.y, 0.002)).normalized()
			b.append((out - d * clampf(grow.x * cos(t) * cos(t) + grow.y * sin(t) * sin(t), -3.0, 3.0)).normalized())
		at.append(a)
		nn.append(b)
	var far := 0.0
	var mean := 0.0
	for q in size: mean += (_thick(q).x + _thick(q).y) * 0.5 / n
	var arc := TAU * mean / sides
	for i in n - 1:
		var on: float = far + (pts[i + 1] as Vector3).distance_to(pts[i])
		for j in sides: k.quad_s(at[i][j + 1], at[i][j], at[i + 1][j], at[i + 1][j + 1], nn[i][j + 1], nn[i][j], nn[i + 1][j], nn[i + 1][j + 1], Vector2((j + 1) * arc, on), Vector2(j * arc, far))
		far = on
static func _thick(q: Variant) -> Vector2: return q if q is Vector2 else Vector2.ONE * float(q)
## The same limb with points in between on a soft curve, for those right before our eyes.
static func soft(k: Kit, pts: Array, size: Array, sides: int, fine: bool) -> void:
	if not fine:
		limb(k, pts, size, sides)
		return
	var p := []
	var s := []
	var n := pts.size()
	for i in n - 1:
		for q in 3:
			var t := q / 3.0
			p.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, n - 1)], t))
			var a := _thick(size[i])
			var b := _thick(size[i + 1])
			s.append(a.cubic_interpolate(b, _thick(size[maxi(i - 1, 0)]), _thick(size[mini(i + 2, n - 1)]), t).max(a.min(b) * 0.8))
	p.append(pts[n - 1])
	s.append(size[n - 1])
	limb(k, p, s, sides + 6)
static func _egg(k: Kit, p: Vector3, r: Vector3, rings := 4, sides := 6, to := 1.0, lean := 0.0) -> void:
	k.push(Transform3D(Basis(Vector3.RIGHT, lean) * Basis.from_scale(r), p)).ball(Vector3.ZERO, 1.0, rings, sides, 1.0, 0.0, to).pop()

static func _head(k: Kit, y: float, fine: bool) -> void:
	_part(k, SKIN)
	limb(k, [Vector3(0, y - 0.075, -0.004), Vector3(0, y - 0.055, -0.002), Vector3(0, y - 0.030, 0.0)], [0.0195, 0.0170, 0.0185], 10 if fine else 6)
	_skull(k, Vector3(0, y, 0.004), 12 if fine else 7, 18 if fine else 10)
	if fine: # eyes and mouth are painted, see face() in people.gdshaderinc
		_egg(k, Vector3(0, y - 0.007, 0.0465), Vector3(0.0048, 0.0085, 0.0062), 3, 5, 1.0, -0.25)
		for s: float in [-1.0, 1.0]: _egg(k, Vector3(s * 0.0375, y - 0.003, 0.000), Vector3(0.0055, 0.0110, 0.0085), 3, 5)
	_part(k, HAIR)
	_egg(k, Vector3(0, y + 0.007, -0.003), Vector3(0.0425, 0.0490, 0.0485), 5 if fine else 2, 9 if fine else 4, 0.55, -0.44)
	if fine: # a fringe, one lock beside the other
		for i in 6: _egg(k, Vector3(sin((i - 2.4) * 0.40) * 0.0365, y + 0.0325 + 0.003 * (i % 2), 0.004 + cos((i - 2.4) * 0.40) * 0.0345), Vector3(0.0095, 0.0125, 0.0075), 3, 4, 1.0, -0.55)
	_part(k, LONG)
	if fine: # lock beside lock, down to the shoulders
		for i in 9:
			var a := (i - 4) * 0.36
			var out := Vector3(sin(a), 0, -cos(a))
			var side := 1.0 + 0.16 * absf(sin(a))
			limb(k, [Vector3(0, y + 0.030, 0) + out * 0.030, Vector3(0, y + 0.004, -0.002) + out * 0.0425 * side, Vector3(0, y - 0.034, -0.004) + out * 0.0430 * side, Vector3(0, y - 0.066 - 0.004 * (i % 2), -0.005) + out * 0.0400, Vector3(0, y - 0.092 - 0.006 * (i % 3), -0.004) + out * (0.0405 + 0.004 * (i % 2))],
				[Vector2(0.0110, 0.0060), Vector2(0.0125, 0.0085), Vector2(0.0125, 0.0085), Vector2(0.0110, 0.0070), Vector2(0.0030, 0.0020)], 7)
	else: limb(k, [Vector3(0, y + 0.02, -0.034), Vector3(0, y - 0.02, -0.040), Vector3(0, y - 0.075, -0.040), Vector3(0, y - 0.09, -0.036)], [Vector2(0.036, 0.016), Vector2(0.040, 0.020), Vector2(0.034, 0.013), Vector2(0.004, 0.003)], 5)

## A head without hair: narrower towards the chin, and that a little forward.
static func _skull(k: Kit, c: Vector3, rings: int, sides: int) -> void:
	var rows := []
	for j in rings + 1:
		var t := lerpf(0.05, PI - 0.05, float(j) / rings)
		var row := PackedVector3Array()
		for i in sides + 1:
			var a := TAU * i / sides
			var d := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
			var low := smoothstep(0.10, -0.95, d.y)
			var p := Vector3(d.x * 0.0388 * (1.0 - 0.24 * low), d.y * 0.0500, d.z * 0.0440 * (1.0 if d.z > 0.0 else 1.0 - 0.25 * low))
			if d.z > 0.0: p.z += (0.0035 * low - 0.0020 * smoothstep(0.2, 0.9, d.y)) * d.z
			row.append(c + p)
		rows.append(row)
	Coaches.skin(k, rows, -1.0, true)

## Somebody on a ride, holding the bar. The paint lifts the arms. how: 0 on another ride, 1 with us, 2 with us on a device that can do more.
static func sitting(how := 0) -> ArrayMesh:
	var fine := how == 2
	var key := "sit%d" % how
	if _cache.has(key): return _cache[key]
	var was := Kit.fine
	Kit.fine = true
	var k := Kit.new()
	_part(k, SHIRT)
	soft(k, [Vector3(0, -0.012, 0), Vector3(0, 0.0, 0), Vector3(0, 0.05, -0.002), Vector3(0, 0.108, 0.002), Vector3(0, 0.145, -0.002), Vector3(0, 0.162, -0.003), Vector3(0, 0.170, -0.003)], [Vector2(0.03, 0.03), Vector2(0.054, 0.042), Vector2(0.047, 0.036), Vector2(0.058, 0.041), Vector2(0.060, 0.034), Vector2(0.034, 0.027), Vector2(0.019, 0.018)], 10, fine)
	for s: float in [-1.0, 1.0]:
		_part(k, LEG_L if s > 0.0 else LEG_R)
		soft(k, [Vector3(s * 0.027, 0.014, 0.0), Vector3(s * 0.030, 0.020, 0.06), Vector3(s * 0.033, 0.024, 0.125), Vector3(s * 0.033, 0.012, 0.142), Vector3(s * 0.033, -0.045, 0.142), Vector3(s * 0.033, -0.085, 0.138)], [0.029, 0.028, 0.023, 0.022, 0.019, 0.015], 7, fine)
		_part(k, SHOE_L if s > 0.0 else SHOE_R)
		_egg(k, Vector3(s * 0.033, -0.098, 0.155), Vector3(0.018, 0.014, 0.034), 2, 4)
		_part(k, SLEEVE_L if s > 0.0 else SLEEVE_R)
		soft(k, [Vector3(s * 0.050, 0.147, 0), Vector3(s * 0.063, 0.138, 0.002), Vector3(s * 0.074, 0.108, 0.013), Vector3(s * 0.077, 0.097, 0.018), Vector3(s * 0.0774, 0.0954, 0.0186)], [0.017, 0.0215, 0.0205, 0.0195, 0.0145], 7, fine)
		_part(k, HAND_L if s > 0.0 else HAND_R)
		soft(k, [Vector3(s * 0.075, 0.104, 0.014), Vector3(s * 0.079, 0.076, 0.034), Vector3(s * 0.060, 0.086, 0.090), Vector3(s * 0.046, 0.092, 0.122)], [0.015, 0.0155, 0.013, 0.010], 6, fine)
		if not fine: _egg(k, Vector3(s * 0.043, 0.093, 0.130), Vector3(0.012, 0.011, 0.016), 2, 4)
		else: # a fist round the bar
			limb(k, [Vector3(s * 0.047, 0.092, 0.120), Vector3(s * 0.044, 0.094, 0.130), Vector3(s * 0.042, 0.095, 0.140), Vector3(s * 0.042, 0.094, 0.144)], [Vector2(0.0125, 0.0085), Vector2(0.0145, 0.0090), Vector2(0.0140, 0.0075), Vector2(0.011, 0.004)], 10)
			for i in 4: limb(k, [Vector3(s * (0.031 + i * 0.0072), 0.095, 0.138), Vector3(s * (0.030 + i * 0.0072), 0.091, 0.148), Vector3(s * (0.030 + i * 0.0072), 0.082, 0.147), Vector3(s * (0.030 + i * 0.0072), 0.079, 0.141)], [0.0040, 0.0040, 0.0036, 0.0015], 6)
	_head(k, 0.225, how > 0)
	_cache[key] = k.mesh()
	Kit.fine = was
	return _cache[key]

## Somebody on foot, with everything they could wear or carry. The paint moves the limbs and hides what they do not have.
static func standing(fine: bool) -> ArrayMesh:
	var key := "walk%s" % fine
	if _cache.has(key): return _cache[key]
	var k := _body(fine)
	_cache[key] = k.mesh()
	return _cache[key]
## The same for rides where people are on their feet, without what they carry. drop: so far their feet are below y = 0.
static func on_foot(drop: float, walks: bool) -> ArrayMesh:
	var key := "foot%.3f%s" % [drop, walks]
	if _cache.has(key): return _cache[key]
	_lift = (0.316 - drop) * (-1.0 if walks else 1.0)
	var k := _body(true, false)
	_lift = 0.0
	for i in k.v.size(): k.v[i].y -= drop
	_cache[key] = k.mesh()
	return _cache[key]
static func _body(fine: bool, things := true) -> Kit:
	var was := Kit.fine
	Kit.fine = true
	var k := Kit.new()
	var n := 9 if fine else 6
	_part(k, SHIRT)
	limb(k, [Vector3(0, 0.268, 0), Vector3(0, 0.29, 0), Vector3(0, 0.36, -0.002), Vector3(0, 0.42, 0.002), Vector3(0, 0.460, -0.002), Vector3(0, 0.480, -0.003), Vector3(0, 0.488, -0.003)], [Vector2(0.040, 0.032), Vector2(0.054, 0.041), Vector2(0.048, 0.035), Vector2(0.060, 0.040), Vector2(0.063, 0.034), Vector2(0.034, 0.027), Vector2(0.018, 0.018)], n)
	for s: float in [-1.0, 1.0]:
		_part(k, LEG_L if s > 0.0 else LEG_R)
		if fine: limb(k, [Vector3(s * 0.027, 0.300, 0), Vector3(s * 0.029, 0.23, 0.002), Vector3(s * 0.030, 0.165, 0.004), Vector3(s * 0.030, 0.13, 0.002), Vector3(s * 0.030, 0.03, -0.004)], [0.030, 0.029, 0.023, 0.022, 0.0155], 7)
		else: limb(k, [Vector3(s * 0.027, 0.300, 0), Vector3(s * 0.030, 0.15, 0.003), Vector3(s * 0.030, 0.02, -0.004)], [0.030, 0.023, 0.016], 5)
		_part(k, SHOE_L if s > 0.0 else SHOE_R)
		_egg(k, Vector3(s * 0.030, 0.015, 0.012), Vector3(0.018, 0.015, 0.035), 2, 4 if fine else 3)
		_part(k, SLEEVE_L if s > 0.0 else SLEEVE_R)
		limb(k, [Vector3(s * 0.056, 0.466, 0), Vector3(s * 0.069, 0.453, 0), Vector3(s * 0.080, 0.398, -0.002), Vector3(s * 0.080, 0.394, -0.002)], [0.012, 0.021, 0.019, 0.005], n - 2)
		_part(k, HAND_L if s > 0.0 else HAND_R)
		limb(k, [Vector3(s * 0.080, 0.405, -0.002), Vector3(s * 0.084, 0.365, -0.004), Vector3(s * 0.083, 0.290, 0.008)], [0.015, 0.015, 0.011], n - 3)
		_egg(k, Vector3(s * 0.083, 0.274, 0.010), Vector3(0.010, 0.018, 0.014), 2, 4 if fine else 3)
	_head(k, 0.545, fine)
	if not things:
		Kit.fine = was
		return k
	_part(k, CAP)
	_egg(k, Vector3(0, 0.560, -0.002), Vector3(0.0475, 0.050, 0.052), 3, 5 if fine else 3, 0.50)
	k.box(Vector3(0, 0.557, 0.055), Vector3(0.060, 0.006, 0.052))
	_part(k, BALLOON)
	_egg(k, Vector3(0.120, 0.96, 0.0), Vector3(0.078, 0.092, 0.078), 4 if fine else 3, 6 if fine else 4)
	_part(k, STRING)
	k.beam(Vector3(0.084, 0.28, 0.01), Vector3(0.120, 0.87, 0), 0.0016, 3)
	_part(k, FOOD)
	k.cyl(Vector3(-0.083, 0.262, 0.030), 0.013, 0.020, 0.040, 4)
	_part(k, BROOM)
	k.beam(Vector3(0.05, 0.42, 0.10), Vector3(-0.02, 0.03, 0.17), 0.006, 3)
	k.box(Vector3(-0.02, 0.0, 0.17), Vector3(0.09, 0.034, 0.024))
	_part(k, HAMMER)
	k.beam(Vector3(-0.083, 0.27, 0.0), Vector3(-0.083, 0.27, 0.11), 0.006, 3)
	k.box(Vector3(-0.083, 0.245, 0.11), Vector3(0.018, 0.050, 0.020))
	Kit.fine = was
	return k

## The same for the many further away: a fifth of the corners.
static func simple() -> ArrayMesh:
	if _cache.has("far"): return _cache.far
	var was := Kit.fine
	Kit.fine = false
	var k := Kit.new()
	_part(k, SHIRT)
	limb(k, [Vector3(0, 0.272, 0), Vector3(0, 0.37, 0), Vector3(0, 0.462, 0), Vector3(0, 0.488, 0)], [Vector2(0.052, 0.040), Vector2(0.050, 0.036), Vector2(0.060, 0.035), Vector2(0.010, 0.010)], 5)
	for s: float in [-1.0, 1.0]:
		_part(k, LEG_L if s > 0.0 else LEG_R)
		limb(k, [Vector3(s * 0.027, 0.295, 0), Vector3(s * 0.030, 0.0, 0.004)], [0.030, 0.018], 4)
		_part(k, SLEEVE_L if s > 0.0 else SLEEVE_R)
		limb(k, [Vector3(s * 0.060, 0.460, 0), Vector3(s * 0.080, 0.395, 0)], [0.020, 0.019], 3)
		_part(k, HAND_L if s > 0.0 else HAND_R)
		limb(k, [Vector3(s * 0.080, 0.395, 0), Vector3(s * 0.083, 0.265, 0.008)], [0.016, 0.012], 3)
	_part(k, SKIN)
	k.ball(Vector3(0, 0.545, 0.004), 0.042, 3, 5, 1.15)
	_part(k, HAIR)
	k.push(Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3(0, 0.552, -0.003))).ball(Vector3.ZERO, 0.047, 2, 5, 1.05, 0.0, 0.55).pop()
	_part(k, CAP)
	k.ball(Vector3(0, 0.560, -0.002), 0.050, 2, 5, 1.0, 0.0, 0.5)
	k.quad(Vector3(-0.03, 0.561, 0.085), Vector3(0.03, 0.561, 0.085), Vector3(0.03, 0.563, 0.03), Vector3(-0.03, 0.563, 0.03))
	_part(k, BALLOON)
	k.ball(Vector3(0.120, 0.96, 0.0), 0.080, 3, 6, 1.15)
	_cache.far = k.mesh()
	Kit.fine = was
	return _cache.far

# ---- we ourselves, seen from our own eyes
const SKINNY := 31                  # the pattern numbers of skin and cloth, see solid.gdshader
const CLOTH := 30
## One arm. It turns round its shoulder, which is at 0, 0, 0. s: 1 left, -1 right.
static func arm(s: float, skin: Color, shirt: Color, grip: bool) -> ArrayMesh:
	var k := Kit.new()
	k.grain = 9.0
	k.paint(shirt, CLOTH)
	limb(k, [Vector3(0, 0.004, 0), Vector3(s * 0.012, -0.012, 0.010), Vector3(s * 0.018, -0.040, 0.030), Vector3(s * 0.017, -0.048, 0.038)], [0.017, 0.021, 0.020, 0.019], 12)
	k.paint(skin, SKINNY)
	limb(k, [Vector3(s * 0.017, -0.042, 0.032), Vector3(s * 0.017, -0.052, 0.050), Vector3(s * 0.006, -0.040, 0.085), Vector3(s * -0.008, -0.022, 0.122), Vector3(s * -0.012, -0.017, 0.134)], [0.0150, 0.0165, 0.0150, 0.0112, 0.0108], 12)
	# the back of the hand, four fingers round the bar, a thumb
	limb(k, [Vector3(s * -0.012, -0.016, 0.130), Vector3(s * -0.014, -0.011, 0.146), Vector3(s * -0.015, -0.007, 0.166), Vector3(s * -0.015, -0.007, 0.172)], [Vector2(0.0115, 0.0085), Vector2(0.0175, 0.0088), Vector2(0.0195, 0.0070), Vector2(0.018, 0.0050)], 12)
	for i in 4:
		var x := s * (-0.0300 + i * 0.0100)
		var l: float = [0.92, 1.05, 1.0, 0.82][i]
		if grip: limb(k, [Vector3(x, -0.006, 0.166), Vector3(x, -0.004, 0.180), Vector3(x, -0.012, 0.180 + 0.012 * l), Vector3(x, -0.022, 0.180 + 0.010 * l), Vector3(x, -0.027, 0.180 + 0.002 * l), Vector3(x, -0.028, 0.180)], [0.0052, 0.0051, 0.0048, 0.0046, 0.0042, 0.001], 8)
		else: limb(k, [Vector3(x, -0.007, 0.166), Vector3(x * 1.08, -0.005, 0.166 + 0.018 * l), Vector3(x * 1.14, -0.006, 0.166 + 0.034 * l), Vector3(x * 1.16, -0.008, 0.166 + 0.044 * l), Vector3(x * 1.16, -0.009, 0.166 + 0.047 * l)], [0.0052, 0.0050, 0.0046, 0.0040, 0.001], 8)
	if grip: limb(k, [Vector3(s * -0.024, -0.012, 0.142), Vector3(s * -0.036, -0.014, 0.156), Vector3(s * -0.037, -0.021, 0.170), Vector3(s * -0.034, -0.026, 0.176)], [0.0062, 0.0060, 0.0050, 0.001], 8)
	else: limb(k, [Vector3(s * -0.022, -0.012, 0.142), Vector3(s * -0.038, -0.013, 0.152), Vector3(s * -0.048, -0.013, 0.164), Vector3(s * -0.051, -0.013, 0.170)], [0.0062, 0.0058, 0.0048, 0.001], 8)
	return k.mesh()
## Our own chest and shoulders, for when we look down.
static func trunk(shirt: Color) -> ArrayMesh:
	var k := Kit.new()
	k.grain = 9.0
	k.paint(shirt, CLOTH)
	limb(k, [Vector3(0, -0.012, -0.016), Vector3(0, -0.006, -0.014), Vector3(0, 0.040, -0.012), Vector3(0, 0.090, -0.012), Vector3(0, 0.128, -0.014), Vector3(0, 0.152, -0.016), Vector3(0, 0.166, -0.018), Vector3(0, 0.174, -0.018)],
		[Vector2(0.030, 0.020), Vector2(0.052, 0.036), Vector2(0.050, 0.037), Vector2(0.056, 0.038), Vector2(0.061, 0.035), Vector2(0.056, 0.028), Vector2(0.034, 0.020), Vector2(0.006, 0.006)], 20)
	for s: float in [-1.0, 1.0]: k.ball(Vector3(s * 0.059, 0.144, -0.001), 0.0215, 4, 8)
	return k.mesh()
## Our knees, and feet that dangle when there is no floor. They hang from 0, 0, 0 at the hip.
static func lap(trousers: Color, dangling: bool, astride := false) -> ArrayMesh:
	var k := Kit.new()
	k.grain = 9.0
	k.paint(trousers, CLOTH)
	for s: float in [-1.0, 1.0]:
		if astride: # on a horse
			limb(k, [Vector3(s * 0.026, 0.014, -0.010), Vector3(s * 0.050, 0.016, 0.028), Vector3(s * 0.082, -0.002, 0.066), Vector3(s * 0.101, -0.036, 0.082), Vector3(s * 0.108, -0.090, 0.066), Vector3(s * 0.108, -0.150, 0.048)], [0.028, 0.029, 0.026, 0.024, 0.021, 0.018], 12)
			k.paint("#f4f1ea", CLOTH)
			limb(k, [Vector3(s * 0.108, -0.146, 0.034), Vector3(s * 0.108, -0.164, 0.046), Vector3(s * 0.109, -0.160, 0.086), Vector3(s * 0.110, -0.158, 0.098)], [Vector2(0.016, 0.018), Vector2(0.018, 0.016), Vector2(0.018, 0.012), Vector2(0.006, 0.005)], 12)
			k.paint(trousers, CLOTH)
		elif dangling:
			limb(k, [Vector3(s * 0.028, 0.012, 0.0), Vector3(s * 0.032, 0.018, 0.06), Vector3(s * 0.038, 0.018, 0.125), Vector3(s * 0.040, 0.004, 0.146), Vector3(s * 0.040, -0.055, 0.165), Vector3(s * 0.040, -0.110, 0.182)], [0.029, 0.029, 0.024, 0.023, 0.020, 0.016], 12)
			k.paint("#f4f1ea", CLOTH)
			limb(k, [Vector3(s * 0.040, -0.106, 0.168), Vector3(s * 0.040, -0.124, 0.180), Vector3(s * 0.041, -0.120, 0.222), Vector3(s * 0.042, -0.118, 0.236)], [Vector2(0.016, 0.018), Vector2(0.018, 0.016), Vector2(0.018, 0.012), Vector2(0.006, 0.005)], 12)
			k.paint("#d8473f", CLOTH).box(Vector3(s * 0.040, -0.140, 0.198), Vector3(0.034, 0.010, 0.082))
			k.paint(trousers, CLOTH)
		else: limb(k, [Vector3(s * 0.028, 0.012, 0.0), Vector3(s * 0.032, 0.020, 0.06), Vector3(s * 0.037, 0.024, 0.125), Vector3(s * 0.038, 0.008, 0.146), Vector3(s * 0.038, -0.05, 0.146)], [0.029, 0.029, 0.024, 0.023, 0.020], 12)
	return k.mesh()
