class_name Track
extends RefCounted
## Track is a list of pieces written as short words: "stn stn u01+ u11+ u10+ st r2~". A plus means a chain lift, a wave means banked.
## This file knows every piece, where a list of them goes, its smooth line, and what it would run into.
## In a piece's own space it starts at 0,0,0 heading +x, right is +z. Heights count in quarter units (HU), half a land level.

const HU := 0.25
const GRAD := [0.0, 0.5, 2.0]
const DS := 0.125          # distance between points on the smooth line
const LEAN := 0.80         # how far a banked curve tips, in radians
const STEPS := { "0>1": "u01", "1>2": "u12", "2>3": "u23", "3>2": "u32", "2>1": "u21", "1>0": "u10", "0>-1": "d01", "-1>-2": "d12", "-2>-3": "d23", "-3>-2": "d32", "-2>-1": "d21", "-1>0": "d10", "0>0": "st", "1>1": "u11", "2>2": "u22", "3>3": "u33", "-1>-1": "d11", "-2>-2": "d22", "-3>-3": "d33" } # from one slope to the next
static var P := {}         # word -> piece

# where a line ends: x2 and z2 in half tiles, y in HU, way 0..3 (+x, +z, -x, -z), slope -3..3
class Head:
	var x2 := 0; var z2 := 0; var y := 0; var way := 0; var slope := 0
	func _init(a := 0, b := 0, c := 0, d := 0, e := 0) -> void: x2 = a; z2 = b; y = c; way = d; slope = e
	static func on(t: Vector2i, level: int, facing: int) -> Head: return Head.new(t.x * 2 + [0, 1, 2, 1][facing], t.y * 2 + [1, 0, 1, 2][facing], level, facing) # about to enter a tile
	func spot() -> Vector3: return Vector3(x2 * 0.5, y * HU, z2 * 0.5)
	func turn() -> Basis: return Basis(Vector3.UP, -PI * 0.5 * way)
	func same(o: Head) -> bool: return x2 == o.x2 and z2 == o.z2 and y == o.y and way == o.way and slope == o.slope
	func tile() -> Vector2i: # the tile this end is about to enter
		return Vector2i(floori(x2 * 0.5 + 0.25 * [1, 0, -1, 0][way]), floori(z2 * 0.5 + 0.25 * [0, 1, 0, -1][way]))
	func after(w: String) -> Head:
		var p: Dictionary = Track.piece(w); var f: Vector3i = p.move
		var a := [f.x, -f.z, -f.x, f.z][way] as int; var b := [f.z, f.x, -f.z, -f.x][way] as int
		return Head.new(x2 + a, z2 + b, y + f.y, posmod(way + int(p.turn), 4), int(p.so))

static func piece(w: String) -> Dictionary:
	if P.is_empty(): _all()
	return P.get(w.rstrip("+~"), {})
static func chained(w: String) -> bool: return w.contains("+")
static func banked(w: String) -> bool: return w.contains("~")

static func _dir(s: int) -> Vector3:
	if absi(s) == 3: return Vector3(0, signi(s), 0)
	return Vector3(1, GRAD[absi(s)] * signi(s), 0).normalized()
static func _top(t: Vector3) -> Vector3: return Vector3(-t.y, t.x, 0)

static func _put(w: String, title: String, group: String, si: int, so: int, turn: int, move: Vector3i, knots: Array, extra := {}) -> void:
	var d := { word = w, name = title, group = group, si = si, so = so, turn = turn, move = move, knots = knots, cost = 1.0, inv = 0 }
	d.merge(extra, true); _trace(d); P[w] = d

static func _all() -> void:
	# straight ahead. rise in HU
	for q in [["st", "Straight"], ["stn", "Station"], ["brk", "Brakes"], ["blk", "Holding brakes"], ["bst", "Booster"], ["pho", "Camera"], ["fall", "Waterfall"], ["churn", "White water"]]:
		_put(q[0], q[1], "flat" if q[0] == "st" else "special", 0, 0, 0, Vector3i(2, 0, 0), [[Vector3.ZERO, Vector3.RIGHT, Vector3.UP], [Vector3(1, 0, 0), Vector3.RIGHT, Vector3.UP]], { cost = 1.0 if q[0] in ["st", "stn"] else 1.8 })
	for q in [["01", 0, 1, 1], ["11", 1, 1, 2], ["10", 1, 0, 1], ["12", 1, 2, 5], ["22", 2, 2, 8], ["21", 2, 1, 5]]:
		for g in [1, -1]:
			var a := _dir(q[1] * g); var b := _dir(q[2] * g)
			_put(("u" if g > 0 else "d") + q[0], ("Up" if g > 0 else "Down") + ("" if q[1] < 2 and q[2] < 2 else ", steep"), "slope", q[1] * g, q[2] * g, 0, Vector3i(2, q[3] * g, 0), [[Vector3.ZERO, a, _top(a)], [Vector3(1, q[3] * g * HU, 0), b, _top(b)]], { cost = 1.0 + 0.12 * q[3] })
	for g in [1, -1]:
		var s := "u" if g > 0 else "d"; var v := Vector3(0, g, 0); var st := _dir(2 * g)
		_put(s + "23", "Into the vertical", "slope", 2 * g, 3 * g, 0, Vector3i(2, 16 * g, 0), [[Vector3.ZERO, st, _top(st)], [Vector3(1, 4 * g, 0), v, _top(v)]], { cost = 3.2 })
		_put(s + "33", "Straight " + ("up" if g > 0 else "down"), "slope", 3 * g, 3 * g, 0, Vector3i(0, 4 * g, 0), [[Vector3.ZERO, v, _top(v)], [Vector3(0, g, 0), v, _top(v)]], { cost = 1.4 })
		_put(s + "32", "Out of the vertical", "slope", 3 * g, 2 * g, 0, Vector3i(2, 16 * g, 0), [[Vector3.ZERO, v, _top(v)], [Vector3(1, 4 * g, 0), st, _top(st)]], { cost = 3.2 })
		# from level to vertical in one big sweep, and back: a quarter of a circle four tiles wide, for trains that are too fast for the short way
		var sweep := [[], []]
		for i in 5:
			var a := PI * 0.125 * i
			var out := Vector3(cos(a), g * sin(a), 0)
			var back := Vector3(sin(a), g * cos(a), 0)
			sweep[0].append([Vector3(4.0 * sin(a), 4.0 * g * (1.0 - cos(a)), 0), out, _top(out)])
			sweep[1].append([Vector3(4.0 * (1.0 - cos(a)), 4.0 * g * sin(a), 0), back, _top(back)])
		_put(s + "03", "Big climb" if g > 0 else "Big dive", "slope", 0, 3 * g, 0, Vector3i(8, 16 * g, 0), sweep[0], { cost = 7.5 })
		_put(s + "30", "Over the top" if g > 0 else "Out of the dive", "slope", 3 * g, 0, 0, Vector3i(8, 16 * g, 0), sweep[1], { cost = 7.5 })
	# curves: a quarter turn, right is +1
	for size in [1, 2, 3]:
		var r: float = size + 0.5; var up: int = [0, 5, 8, 11][size]
		for t in [-1, 1]:
			var nm: String = ("Right" if t > 0 else "Left") + [", tight", ", medium", ", wide"][size - 1]; var c := "r" if t > 0 else "l"
			for g in [0, 1, -1]:
				var k := []; var m: int = 2 + size
				for i in m + 1:
					var a: float = PI * 0.5 * i / m; var grade: float = 0.5 * g if i == 0 or i == m else up * HU * g / (r * PI * 0.5)
					var tan := Vector3(cos(a), grade, sin(a) * t).normalized(); var side := Vector3(-sin(a) * t, 0, cos(a)) # to the right of the way we go
					k.append([Vector3(r * sin(a), up * HU * g * i / m, r * (1.0 - cos(a)) * t), tan, side.cross(tan).normalized()])
				_put(c + ["", "u", "d"][g] + str(size), nm + ["", ", climbing", ", dropping"][g], "curve", g, g, t, Vector3i(int(r * 2), up * g, int(r * 2) * t), k, { cost = r * 1.5 + absi(g) * 0.8, size = size })
	for t in [-1, 1]:
		var L := "l" if t < 0 else "r"; var side := "left" if t < 0 else "right"
		_put("s" + L, "Sidestep " + side, "curve", 0, 0, 0, Vector3i(6, 0, 2 * t), [[Vector3.ZERO, Vector3.RIGHT, Vector3.UP], [Vector3(3, 0, t), Vector3.RIGHT, Vector3.UP]], { cost = 3.3, size = 0 })
		for big in [false, true]: # teardrops: wide at the bottom, tight at the top, so nobody is squashed. They lean over so the way out misses the way in
			var T := _tear(3.0 if big else 2.6, 5.0 if big else 3.0, 5.5 if big else 4.0); var ps := PackedVector3Array(); var us := PackedVector3Array(); var n: int = T.x.size()
			for i in n: ps.append(Vector3(T.x[i], T.y[i], t * _glide(T.s[i]))); us.append(Vector3(-sin(T.a[i]), cos(T.a[i]), 0))
			_free(("bl" if big else "lp") + L, ("Big loop " if big else "Loop ") + side, 0, Vector3i(10 if big else 6, 0, 2 * t), ps, us, { cost = 19.0 if big else 13.0, inv = 1, need = 5.7 if big else 4.8 })
		if true: # corkscrew: a true helix round a line that slants off to the side
			var ax := Vector3(2, 0, 4 * t); var r := 1.4235; var out := Vector3(4, 0, -2 * t).normalized(); var ps := PackedVector3Array(); var us := PackedVector3Array()
			for i in 121: var q := TAU * i / 120.0; ps.append(ax * (i / 120.0) + out * r * sin(q) + Vector3.UP * r * (1.0 - cos(q))); us.append(Vector3.UP * cos(q) - out * sin(q))
			_free("ck" + L, "Corkscrew " + side, 0, Vector3i(4, 0, 8 * t), ps, us, { cost = 11.0, inv = 1, need = 4.3 })
		for z in [["br", "Barrel roll ", 4.0, 0.12, 6.5, 2.6], ["zg", "Floating roll ", 7.0, 0.70, 12.0, 3.6]]:
			var ps := PackedVector3Array(); var us := PackedVector3Array()
			for i in 121: var q := TAU * i / 120.0; var ro := TAU * _glide(i / 120.0); ps.append(Vector3(z[2] * i / 120.0, z[3] * (1.0 - cos(q)), 0)); us.append(Vector3(0, cos(ro), t * sin(ro)))
			_free(z[0] + L, z[1] + side, 0, Vector3i(int(z[2] * 2), 0, 0), ps, us, { cost = z[4], inv = 1, need = z[5] })
		var H := _tear(2.6, 3.0, 4.0); var half: int = H.x.size() / 2; var up_p := PackedVector3Array(); var up_u := PackedVector3Array(); var dn_p := PackedVector3Array(); var dn_u := PackedVector3Array(); var long := 6.4 + 2.5
		for i in half + 1: up_p.append(Vector3(H.x[i], H.y[i], t * _glide(H.s[i] * 12.8 / long))); up_u.append(Vector3(-sin(H.a[i]), cos(H.a[i]), 0))
		for i in range(1, 61): var q := i / 60.0; var ro := PI * _glide(q); up_p.append(Vector3(1.5 - 2.5 * q, 4.0, t * _glide((6.4 + 2.5 * q) / long))); up_u.append(Vector3(0, -cos(ro), -t * sin(ro)))
		_free("im" + L, "Half loop up, " + side, 2, Vector3i(-2, 16, 2 * t), up_p, up_u, { cost = 11.5, inv = 1, need = 5.0 })
		for i in 61: var q := i / 60.0; var ro := PI * _glide(q); dn_p.append(Vector3(2.5 * q, 0, t * _glide(2.5 * q / long))); dn_u.append(Vector3(0, cos(ro), t * sin(ro)))
		for i in range(half + 1, H.x.size()): dn_p.append(Vector3(2.5 - (H.x[i] - 1.5), H.y[i] - 4.0, t * _glide((2.5 + (H.s[i] - 0.5) * 12.8) / long))); dn_u.append(Vector3(sin(H.a[i]), cos(H.a[i]), 0))
		_free("dv" + L, "Half loop down, " + side, 2, Vector3i(2, -16, 2 * t), dn_p, dn_u, { cost = 11.5, inv = 1, need = 1.6 })

static func _glide(q: float) -> float: q = clampf(q, 0, 1); return q - sin(TAU * q) / TAU

# a loop whose bend grows by rho from bottom to top, fitted to a width and a height
static func _tear(rho: float, width: float, tall: float) -> Dictionary:
	var n := 240; var x := PackedFloat32Array([0.0]); var y := PackedFloat32Array([0.0]); var a := PackedFloat32Array([0.0]); var s := PackedFloat32Array([0.0]); var top := 0.0
	for i in n * 4:
		var th := TAU * (i + 0.5) / (n * 4); var d := TAU / (n * 4) / (1.0 + (rho - 1.0) * pow(sin(th * 0.5), 2)); var m := x.size() - 1
		if i % 4 == 0: x.append(x[m]); y.append(y[m]); a.append(TAU * (i / 4 + 1) / n); s.append(s[m]); m += 1
		x[m] += cos(th) * d; y[m] += sin(th) * d; s[m] += d; top = maxf(top, y[m])
	var kx := width / x[n]; var ky := tall / top; var ks := 1.0 / s[n]
	for i in n + 1: x[i] *= kx; y[i] *= ky; s[i] *= ks
	return { x = x, y = y, a = a, s = s }

# a piece given as many close points: measured, then spread out evenly
static func _free(w: String, title: String, turn: int, move: Vector3i, pts: PackedVector3Array, ups: PackedVector3Array, extra: Dictionary) -> void:
	var cum := PackedFloat32Array([0.0]); var total := 0.0
	for i in range(1, pts.size()): total += pts[i].distance_to(pts[i - 1]); cum.append(total)
	var n := ceili(total / DS); var pos := PackedVector3Array(); var tan := PackedVector3Array(); var up := PackedVector3Array(); var j := 0
	for i in n + 1:
		var d := total * i / n
		while j < cum.size() - 2 and cum[j + 1] < d: j += 1
		var f := clampf((d - cum[j]) / maxf(cum[j + 1] - cum[j], 0.00001), 0, 1); pos.append(pts[j].lerp(pts[j + 1], f)); up.append(ups[j].lerp(ups[j + 1], f).normalized())
	for i in n + 1: tan.append((pos[mini(i + 1, n)] - pos[maxi(i - 1, 0)]).normalized())
	tan[0] = Vector3.RIGHT; tan[n] = Vector3.LEFT if turn == 2 else Vector3.RIGHT
	for i in n + 1: up[i] = (up[i] - tan[i] * up[i].dot(tan[i])).normalized()
	var d := { word = w, name = title, group = "wild", si = 0, so = 0, turn = turn, move = move, knots = [], cost = 1.0, inv = 0, pos = pos, tan = tan, up = up, len = total }
	d.merge(extra, true); P[w] = d

# the smooth line of one piece, once
static func _trace(d: Dictionary) -> void:
	var pos := PackedVector3Array(); var tan := PackedVector3Array(); var up := PackedVector3Array(); var k: Array = d.knots; var total := 0.0
	for i in k.size() - 1:
		var a: Vector3 = k[i][0]; var b: Vector3 = k[i + 1][0]; var ta: Vector3 = k[i][1]; var tb: Vector3 = k[i + 1][1]; var c := a.distance_to(b); var th := ta.angle_to(tb)
		var h := c / 3.0 if th < 0.02 else 4.0 / 3.0 * tan(th / 4.0) * c / (2.0 * sin(th / 2.0)); var m0 := ta * h * 3.0; var m1 := tb * h * 3.0
		var n := maxi(2, ceili(c * (1.0 + th * th / 24.0) / DS))
		for j in range(0 if i == 0 else 1, n + 1):
			var t := float(j) / n; var t2 := t * t; var t3 := t2 * t
			var p := a * (2 * t3 - 3 * t2 + 1) + m0 * (t3 - 2 * t2 + t) + b * (-2 * t3 + 3 * t2) + m1 * (t3 - t2)
			var q := (a * (6 * t2 - 6 * t) + m0 * (3 * t2 - 4 * t + 1) + b * (-6 * t2 + 6 * t) + m1 * (3 * t2 - 2 * t)).normalized()
			if q == Vector3.ZERO: q = ta.lerp(tb, t).normalized()
			var ua: Vector3 = k[i][2]; var ub: Vector3 = k[i + 1][2]; var u := ua.slerp(ub, t) if ua.dot(ub) < 0.9999 else ub
			u = (u - q * u.dot(q)).normalized()
			if not pos.is_empty(): total += pos[pos.size() - 1].distance_to(p)
			pos.append(p); tan.append(q); up.append(u)
	d.pos = pos; d.tan = tan; d.up = up; d.len = total

static func words(s: String) -> PackedStringArray: return s.split(" ", false)

## The whole line. Returns heads (one more than pieces), pos, tan, up, dist (length so far), who (which piece), closed.
static func line(start: Head, list: PackedStringArray) -> Dictionary:
	var heads: Array[Head] = [start]; var pos := PackedVector3Array(); var tan := PackedVector3Array(); var up := PackedVector3Array(); var who := PackedInt32Array(); var lean := PackedFloat32Array()
	for i in list.size():
		var h := heads[i]; var p := piece(list[i])
		if p.is_empty(): break
		var b := h.turn(); var from := 0 if i == 0 else 1; var n: int = p.pos.size() - from
		pos.append_array(Transform3D(b, h.spot()) * (p.pos as PackedVector3Array).slice(from)); tan.append_array(Transform3D(b, Vector3.ZERO) * (p.tan as PackedVector3Array).slice(from)); up.append_array(Transform3D(b, Vector3.ZERO) * (p.up as PackedVector3Array).slice(from))
		var l := 0.0 if not banked(list[i]) else LEAN * signf(p.turn) * (1.0 if int(p.get("size", 1)) > 1 else 0.8)
		var w := PackedInt32Array(); w.resize(n); w.fill(i); who.append_array(w); var q := PackedFloat32Array(); q.resize(n); q.fill(l); lean.append_array(q)
		heads.append(h.after(list[i]))
	var closed := heads.size() > 3 and heads[heads.size() - 1].same(start)
	var m := pos.size(); var dist := PackedFloat32Array(); dist.resize(m)
	for i in range(1, m): dist[i] = dist[i - 1] + pos[i].distance_to(pos[i - 1])
	# ease in and out of the banking
	var any := false
	for v in lean: if v != 0.0: any = true; break
	if any:
		var sum := PackedFloat32Array(); sum.resize(m + 1)
		for i in m: sum[i + 1] = sum[i] + lean[i]
		for i in m:
			if (piece(list[who[i]]).inv as int) > 0: continue
			var a := i - 9; var b := i + 10; var s := 0.0
			if closed: s = (sum[mini(b, m)] - sum[maxi(a, 0)]) + (sum[m] - sum[m + a] if a < 0 else 0.0) + (sum[b - m] if b > m else 0.0); s /= 19.0
			else: a = maxi(a, 0); b = mini(b, m); s = (sum[b] - sum[a]) / (b - a)
			if absf(s) > 0.001: up[i] = up[i].rotated(tan[i], s)
	return { heads = heads, pos = pos, tan = tan, up = up, dist = dist, who = who, closed = closed, length = dist[m - 1] if m else 0.0 }

## Tiles one piece passes through when its start is at h: [x, z, lowest, highest] with heights in HU, headroom included. Worked out once for each way it can face.
static var _cells := {}
static func reach(w: String, h: Head, under := false) -> Array:
	var p := piece(w); var key := p.word + str(h.way) + ("u" if under else "") as String
	var home := Head.new(0, 1, 0, h.way) if h.way % 2 == 0 else Head.new(1, 0, 0, h.way)
	if not _cells.has(key):
		var seen := {}; var pos: PackedVector3Array = Transform3D(home.turn(), home.spot()) * (p.pos as PackedVector3Array); var tan: PackedVector3Array = Transform3D(home.turn(), Vector3.ZERO) * (p.tan as PackedVector3Array); var m := pos.size()
		for i in m:
			var q := pos[i]
			if i == 0 or i == m - 1: # stand just inside the piece, not on the line between two tiles
				var t := tan[i]; t.y = 0; if t.length() < 0.1: t = home.turn() * Vector3.RIGHT
				q += t.normalized() * (0.03 if i == 0 else -0.03)
			var k := Vector2i(floori(q.x), floori(q.z)); var y := q.y / HU
			if seen.has(k): seen[k] = Vector2(minf(seen[k].x, y), maxf(seen[k].y, y))
			else: seen[k] = Vector2(y, y)
		var made := []; var lo := -2 if not under else -5; var hi := 4 if not under else 1
		for k in seen: made.append([k.x, k.y, floori(seen[k].x + 0.01) + lo, ceili(seen[k].y - 0.01) + hi])
		_cells[key] = made
	var dx := (h.x2 - home.x2) / 2; var dz := (h.z2 - home.z2) / 2; var out := []
	for c in _cells[key]: out.append([c[0] + dx, c[1] + dz, c[2] + h.y, c[3] + h.y])
	return out

## The same for a whole line, with the number of the piece at the end of each.
static func cells(ln: Dictionary, list: PackedStringArray, under := false) -> Array:
	var out := []
	for i in list.size():
		for c in reach(list[i], ln.heads[i], under): c.append(i); out.append(c)
	return out

## Where a track runs into itself: the numbers of the two pieces, or [] when it does not. Straight-up pieces share a tile with their neighbours.
static func knot(list: PackedStringArray, cs: Array) -> Array:
	var turn_ := PackedInt32Array(); var n := 0; var was := false; var taken := {}
	for w in list:
		var p := piece(w); var v: bool = absi(p.si) == 3 and absi(p.so) == 3
		if not (v and was): n += 1
		turn_.append(n); was = v
	for c in cs:
		var q := Vector2i(c[0], c[1])
		for e in taken.get(q, []):
			var gap := absi(turn_[e[4]] - turn_[c[4]])
			if gap > 1 and gap < n - 1 and c[2] < e[3] and c[3] > e[2]: return [e[4], c[4]]
		if not taken.has(q): taken[q] = []
		taken[q].append(c)
	return []
static func allowed(type: Dictionary, w: String) -> bool:
	var p := piece(w); var word: String = p.word
	if word == "bst": return bool(type.get("boost", false)) or type.steep >= 2 or type.has("wet")
	if word in ["fall", "churn"]: return type.has("wet")
	if word == "blk": return not type.has("wet") and not type.has("power") and type.kind == "coaster" and type.steep >= 1
	if word == "brk": return type.kind == "coaster"
	if word == "pho": return type.kind != "gentle"
	if word in ["u03", "u30", "d03", "d30"]: return type.steep >= 3
	if maxi(absi(p.si), absi(p.so)) - 1 > type.steep: return false
	if p.inv > 0: return type.loops
	if p.group == "curve" and p.size == 1: return type.tight
	if p.group == "curve" and p.size == 3: return type.wide
	return true

static func cost(type: Dictionary, list: PackedStringArray) -> int:
	var c: float = type.base
	for w in list: c += piece(w).cost * type.piece * (1.25 if chained(w) else 1.0)
	return roundi(c / 10.0) * 10
static func time(type: Dictionary, list: PackedStringArray) -> float:
	var c := 6.0
	for w in list: c += piece(w).cost * type.tick
	return c

## Finds pieces from where the track ends back to its start. blocked.call(cells) says whether something is in the way. Empty when it gives up.
static func finish(type: Dictionary, from: Head, to: Head, blocked: Callable, budget := 6000) -> PackedStringArray:
	var h := Homing.new(type, from, to, blocked, budget)
	h.go(1 << 40)
	return h.out
## Can anything arrive at this end at all? Looks a few pieces back.
static func _open(type: Dictionary, to: Head, blocked: Callable, deep: int) -> bool:
	if deep == 0: return true
	var under := type.has("under")
	for w in ["st", "l2", "r2", "d10", "u10", "l1", "r1", "sl", "sr", "l3", "r3", "d11", "u11", "d21", "d22"]:
		var p := piece(w)
		if int(p.so) != to.slope or not allowed(type, w): continue
		var way := posmod(to.way - int(p.turn), 4)
		var f: Vector3i = p.move
		var h := Head.new(to.x2 - [f.x, -f.z, -f.x, f.z][way], to.z2 - [f.z, f.x, -f.z, -f.x][way], to.y - f.y, way, int(p.si))
		if not blocked.call(reach(w, h, under)) and _open(type, h, blocked, deep - 1): return true
	return false
## The same search a little at a time, so that the game can go on meanwhile: go() until it says true.
## speed: how fast the train is where the track ends, in tiles a second. Below 0: do not think about speed.
class Homing:
	var out := PackedStringArray()      # the pieces, empty when there is no way
	var seen := 0                       # places looked at so far
	var _done := false
	var _to: Head
	var _top := 0                       # never higher than this
	var _blocked: Callable
	var _budget := 0
	var _slows := false                 # the train has to make it on what speed it has
	var _heap := []
	var _came := {}
	var _shut := {}
	var _tries := {}
	var _by_slope := {}
	var _goal := 0
	var _under := false
	var _leans := false                 # its bends will be banked
	var _fwd := Vector3.RIGHT
	var _ax := 0.0                      # a spot behind the station, where a train should come from
	var _az := 0.0
	func _init(type: Dictionary, from: Head, to: Head, blocked: Callable, budget: int, speed := -1.0) -> void:
		if not Track._open(type, to, blocked, 3):
			_done = true
			return
		var pick := ["st", "u01", "u11", "u10", "d01", "d11", "d10", "l2", "r2", "ld2", "rd2", "sl", "sr"]
		if type.steep >= 1: pick.append_array(["d12", "d22", "d21"])
		if type.tight: pick.append_array(["l1", "r1", "ld1", "rd1"])
		if type.wide: pick.append_array(["l3", "r3"])
		for w: String in pick: _by_slope[Track.piece(w).si] = _by_slope.get(Track.piece(w).si, []) + [w]
		_to = to
		_top = maxi(from.y, to.y) + 10
		_blocked = blocked
		_budget = budget
		_slows = speed >= 0.0 and not type.has("power") and not type.has("wet")
		_under = type.has("under")
		_leans = type.bank
		_goal = Track._key(to)
		_fwd = to.turn() * Vector3.RIGHT
		_ax = to.x2 - _fwd.x * 6.0
		_az = to.z2 - _fwd.z * 6.0
		# guess, where, its key, the piece that led here, from which key and place, cost so far, speed squared
		Track._push(_heap, [0.0, from, Track._key(from), "", 0, null, 0.0, speed * speed])
	func go(usec: int) -> bool:
		var stop := Time.get_ticks_usec() + usec
		while not _done:
			if _heap.is_empty() or seen >= _budget: _done = true
			else:
				_look()
				if Time.get_ticks_usec() > stop: break
		return _done
	func _look() -> void:
		var top: Array = Track._pull(_heap)
		var hk: int = top[2]
		if _shut.has(hk): return
		if top[3] != "" and _blocked.call(Track.reach(top[3], top[5], _under)): return # looked at only when it matters: most guesses never get this far
		var h: Head = top[1]
		_shut[hk] = true
		seen += 1
		if top[3] != "":
			_came[hk] = [top[4], top[3]]
			if hk == _goal:
				var c := hk
				while _came.has(c):
					out.append(_came[c][1])
					c = _came[c][0]
				out.reverse()
				_done = true
				return
		for w: String in _by_slope.get(h.slope, []):
			var e := h.after(w)
			if e.y < _to.y or e.y > _top or (e.y == _to.y and e.slope < 0): continue
			var ek := Track._key(e)
			if _shut.has(ek) or _tries.get(ek, 0) > 3: continue
			var p: Dictionary = Track.P[w]
			var v2: float = top[7]
			if _slows: # height and distance cost speed, as in physics.gd
				v2 += -2.0 * Physics.G * HU * (e.y - h.y) - (0.064 + 0.0064 * v2) * p.len
				if v2 < 0.45: continue
			_tries[ek] = _tries.get(ek, 0) + 1
			var g: float = top[6] + p.len + ((1.8 if p.size == 1 else 0.6) if p.group == "curve" else 0.0) + (2.0 if p.so > 0 or p.si > 0 else 0.0)
			if _slows and p.group == "curve": # tight and fast throws people sideways: rather go another way round
				var side := 0.253 * v2 / maxf(1.5, p.size + 0.5)
				if _leans and p.turn != 0: side = absf(side * 0.72 - 0.69)
				g += maxf(0.0, side - 2.2) * 5.0
			# far from home: head for a spot behind the station. close: line up with it
			var dx := e.x2 - _to.x2
			var dz := e.z2 - _to.z2
			var ahead := (dx * _fwd.x + dz * _fwd.z) * 0.5
			var face: float = 1.0 - (e.turn() * Vector3.RIGHT).dot(_fwd)
			var far := (absf(e.x2 - _ax) + absf(e.z2 - _az)) * 0.5 + 3.0 if ahead > -3.0 or face > 0.5 else (absf(dx) + absf(dz)) * 0.5
			Track._push(_heap, [g + (far + face * 2.2 + (e.y - _to.y) * 0.55 + absi(e.slope) * 0.6) * 1.5, e, ek, w, hk, h, g, v2])

static func _key(h: Head) -> int: return ((((h.x2 + 2048) * 4096 + h.z2 + 2048) * 1024 + h.y + 256) * 4 + h.way) * 8 + h.slope + 3

static func _push(a: Array, v: Array) -> void:
	a.append(v); var i := a.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if a[p][0] <= a[i][0]: break
		var t: Array = a[p]; a[p] = a[i]; a[i] = t; i = p
static func _pull(a: Array) -> Array:
	var top: Array = a[0]; var last: Array = a.pop_back()
	if a.is_empty(): return top
	a[0] = last; var i := 0; var n := a.size()
	while true:
		var l := i * 2 + 1; var s := i
		if l < n and a[l][0] < a[s][0]: s = l
		if l + 1 < n and a[l + 1][0] < a[s][0]: s = l + 1
		if s == i: break
		var t: Array = a[s]; a[s] = a[i]; a[i] = t; i = s
	return top
