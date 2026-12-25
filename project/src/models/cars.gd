class_name Cars
extends RefCounted
## Trains, logs, rings, rafts, boats and karts. x is ahead, y = 0 is the top of the rail, z is to the right.
## make() gives the first car, the others, where people sit (with the way they face), and how high it hangs or floats.

const INK := "#2b2b44"; const CREAM := "#fff6e2"; const GOLD := "#f2bc52"; const DARK := "#4a4c66"; const WOOD := "#a87a50"
static var _cache := {}

static func make(car: String, c: Array[Color]) -> Dictionary:
	var key := car + str(c) + Kit.tag()
	if _cache.has(key): return _cache[key]
	var a := Kit.new(); var b := Kit.new(); var o := { lead = a, rest = b, seats = [], spin = false, size = 0.5 }; var m := c[2]
	match car:
		"bug":
			for k: Kit in [a, b]: _wheels(k, 0.14); k.paint(m).push(Transform3D(Basis.from_scale(Vector3(1.25, 1.0, 0.95)), Vector3(0, 0.06, 0))).ball(Vector3(0, 0, 0), 0.19, 5, 9, 0.75, 0.0, 0.5).pop(); k.paint(INK).box(Vector3(0, 0.03, 0), Vector3(0.44, 0.05, 0.34)).box(Vector3(0.0, 0.06, 0), Vector3(0.22, 0.10, 0.26)); for s: float in [-1.0, 1.0]: k.ball(Vector3(-0.15, 0.13, s * 0.09), 0.035, 2, 5).ball(Vector3(0.10, 0.11, s * 0.155), 0.032, 2, 5).ball(Vector3(-0.05, 0.10, s * 0.17), 0.03, 2, 5)
			a.paint(INK).ball(Vector3(0.27, 0.13, 0), 0.12, 4, 8); a.paint(CREAM).ball(Vector3(0.35, 0.18, 0.06), 0.045, 3, 6).ball(Vector3(0.35, 0.18, -0.06), 0.045, 3, 6); a.paint(INK).ball(Vector3(0.39, 0.18, 0.06), 0.02, 2, 5).ball(Vector3(0.39, 0.18, -0.06), 0.02, 2, 5).beam(Vector3(0.28, 0.22, 0.05), Vector3(0.33, 0.36, 0.09), 0.011, 3).beam(Vector3(0.28, 0.22, -0.05), Vector3(0.33, 0.36, -0.09), 0.011, 3); a.paint(GOLD).ball(Vector3(0.33, 0.37, 0.09), 0.026, 2, 5).ball(Vector3(0.33, 0.37, -0.09), 0.026, 2, 5)
			o.seats = [_s(-0.02, 0.10, 0.075), _s(-0.02, 0.10, -0.075)]
		"wagon":
			for k: Kit in [a, b]: _wheels(k, 0.17); k.paint(m, 3).box(Vector3(0, 0.03, 0), Vector3(0.58, 0.05, 0.38)); k.box(Vector3(0, 0.07, 0.175), Vector3(0.58, 0.13, 0.035)).box(Vector3(0, 0.07, -0.175), Vector3(0.58, 0.13, 0.035)).box(Vector3(-0.27, 0.07, 0), Vector3(0.04, 0.24, 0.35)).box(Vector3(0.0, 0.07, 0), Vector3(0.04, 0.22, 0.35)); k.paint(GOLD).box(Vector3(0, 0.20, 0.178), Vector3(0.58, 0.02, 0.04)).box(Vector3(0, 0.20, -0.178), Vector3(0.58, 0.02, 0.04)); k.paint("#5a3a30").box(Vector3(-0.16, 0.08, 0), Vector3(0.17, 0.05, 0.31)).box(Vector3(0.12, 0.08, 0), Vector3(0.17, 0.05, 0.31))
			a.paint(m).push(Transform3D(Basis(Vector3.BACK, -0.35), Vector3(0.30, 0.03, 0))).box(Vector3.ZERO, Vector3(0.10, 0.24, 0.38)).pop(); a.paint(GOLD).ball(Vector3(0.36, 0.14, 0), 0.075, 3, 7); a.paint(INK).tri(Vector3(0.30, 0.24, 0.13), Vector3(0.38, 0.22, 0.10), Vector3(0.30, 0.36, 0.16)).tri(Vector3(0.38, 0.22, -0.10), Vector3(0.30, 0.24, -0.13), Vector3(0.30, 0.36, -0.16))
			o.seats = [_s(0.12, 0.12, 0.08), _s(0.12, 0.12, -0.08), _s(-0.15, 0.12, 0.08), _s(-0.15, 0.12, -0.08)]
		"ore":
			_wheels(b, 0.15); b.paint(m.darkened(0.15), 15); _tub(b, 0.40, 0.52, 0.27, 0.36, 0.05, 0.26); b.paint(INK).box(Vector3(0, 0.05, 0), Vector3(0.38, 0.07, 0.24)); b.paint(m.lightened(0.15)); _rim(b, 0.52, 0.36, 0.26)
			_wheels(a, 0.17); a.paint("#4a4a5c").box(Vector3(0, 0.05, 0), Vector3(0.56, 0.07, 0.34)); a.push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.04, 0.22, 0))); a.paint(c[2].darkened(0.1), 14).cyl(Vector3.ZERO, 0.115, 0.115, 0.32, 9); a.pop(); a.paint(GOLD).ball(Vector3(0.29, 0.22, 0), 0.05, 2, 6); a.paint(INK).cyl(Vector3(0.18, 0.31, 0), 0.03, 0.05, 0.14, 7); a.paint(c[2], 3).box(Vector3(-0.20, 0.10, 0), Vector3(0.16, 0.30, 0.32)); a.paint(INK).box(Vector3(-0.19, 0.40, 0), Vector3(0.24, 0.035, 0.38)); a.paint("#ffe9a8", 0, 1.0).ball(Vector3(0.27, 0.34, 0), 0.04, 2, 5)
			o.seats = [_s(0.12, 0.09, 0.075), _s(0.12, 0.09, -0.075), _s(-0.11, 0.09, 0.075), _s(-0.11, 0.09, -0.075)]; o.empty_lead = true
		"mouse":
			_wheels(a, 0.12); a.paint(INK).cyl(Vector3(0, 0.05, 0), 0.20, 0.20, 0.04, 10); a.paint(m).cyl(Vector3(0, 0.09, 0), 0.24, 0.27, 0.12, 11, true, false); a.paint(INK).ring(Vector3(0, 0.10, 0), 0.0, 0.22, 10); a.paint(CREAM).ring(Vector3(0, 0.19, 0), 0.215, 0.285, 11, 0.025); a.paint(m).ball(Vector3(0.28, 0.17, 0), 0.10, 4, 7); a.paint("#ffbfd2").ball(Vector3(0.375, 0.16, 0), 0.03, 2, 5); a.paint(m.lightened(0.2)).ball(Vector3(0.24, 0.28, 0.10), 0.07, 3, 7).ball(Vector3(0.24, 0.28, -0.10), 0.07, 3, 7); a.paint(INK).ball(Vector3(0.34, 0.22, 0.045), 0.02, 2, 4).ball(Vector3(0.34, 0.22, -0.045), 0.02, 2, 4)
			b.add(a); o.spin = true; for i in 4: var t := TAU * (i + 0.5) / 4.0; o.seats.append(Transform3D(Basis(Vector3.UP, PI * 0.5 - t), Vector3(cos(t) * 0.12, 0.12, sin(t) * 0.12)))
		"hound":
			for k: Kit in [a, b]: _wheels(k, 0.17); k.paint(m).box(Vector3(0, 0.035, 0), Vector3(0.54, 0.09, 0.36)); k.paint(m.darkened(0.2)); k.box(Vector3(-0.25, 0.10, 0), Vector3(0.05, 0.20, 0.32)).box(Vector3(0.02, 0.10, 0), Vector3(0.05, 0.20, 0.32)); k.paint(CREAM).box(Vector3(0, 0.065, 0.183), Vector3(0.54, 0.025, 0.01)).box(Vector3(0, 0.065, -0.183), Vector3(0.54, 0.025, 0.01)); k.paint(INK).box(Vector3(0.13, 0.10, 0), Vector3(0.16, 0.05, 0.30)).box(Vector3(-0.13, 0.10, 0), Vector3(0.16, 0.05, 0.30))
			a.paint(m).push(Transform3D(Basis.from_scale(Vector3(1.5, 1, 1.05)), Vector3(0.27, 0.10, 0))).ball(Vector3.ZERO, 0.155, 5, 9, 0.75).pop(); a.paint(INK).ball(Vector3(0.50, 0.12, 0), 0.05, 3, 6); a.paint(CREAM).ball(Vector3(0.36, 0.19, 0.085), 0.045, 3, 6).ball(Vector3(0.36, 0.19, -0.085), 0.045, 3, 6); a.paint(INK).ball(Vector3(0.395, 0.195, 0.09), 0.02, 2, 4).ball(Vector3(0.395, 0.195, -0.09), 0.02, 2, 4); a.paint(m.darkened(0.25)); for s: float in [-1.0, 1.0]: a.beam(Vector3(0.22, 0.20, s * 0.12), Vector3(0.08, 0.34, s * 0.19), 0.05, 4, 0.012)
			o.seats = [_s(0.13, 0.13, 0.08), _s(0.13, 0.13, -0.08), _s(-0.13, 0.13, 0.08), _s(-0.13, 0.13, -0.08)]
		"hook":
			for k: Kit in [a, b]: k.paint(INK).box(Vector3(0, -0.07, 0), Vector3(0.46, 0.05, 0.36)); k.paint(m).box(Vector3(0, -0.14, 0), Vector3(0.50, 0.08, 0.20)); for x: float in [-0.13, 0.13]: k.paint(m).beam(Vector3(x, -0.14, 0), Vector3(x, -0.34, 0), 0.035, 4); k.box(Vector3(x - 0.07, -0.62, 0), Vector3(0.05, 0.32, 0.34)); k.paint(INK).box(Vector3(x, -0.62, 0), Vector3(0.15, 0.05, 0.32)); k.paint(GOLD).beam(Vector3(x - 0.05, -0.36, 0.085), Vector3(x + 0.06, -0.50, 0.085), 0.018, 3).beam(Vector3(x - 0.05, -0.36, -0.085), Vector3(x + 0.06, -0.50, -0.085), 0.018, 3)
			a.paint(m).push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.22, -0.10, 0))).cyl(Vector3.ZERO, 0.11, 0.0, 0.26, 7).pop(); a.paint(GOLD, 0, 0.8).ball(Vector3(0.30, -0.10, 0.09), 0.03, 2, 5).ball(Vector3(0.30, -0.10, -0.09), 0.03, 2, 5)
			o.seats = [_s(0.13, -0.57, 0.08), _s(0.13, -0.57, -0.08), _s(-0.13, -0.57, 0.08), _s(-0.13, -0.57, -0.08)]
		"comet":
			for k: Kit in [a, b]: _wheels(k, 0.18); k.paint(m.darkened(0.45)).box(Vector3(0, 0.035, 0), Vector3(0.58, 0.07, 0.34)); k.paint(c[0]).push(Transform3D(Basis.from_scale(Vector3(1.55, 0.7, 0.98)), Vector3(0, 0.09, 0))).ball(Vector3.ZERO, 0.185, 5, 9, 1.0, 0.28, 0.62).pop(); k.paint(INK).box(Vector3(0, 0.10, 0), Vector3(0.44, 0.05, 0.27)); k.paint(c[0]).box(Vector3(-0.24, 0.10, 0), Vector3(0.05, 0.22, 0.27)).box(Vector3(0.02, 0.10, 0), Vector3(0.05, 0.22, 0.27)); k.paint(m, 0, 1.0).box(Vector3(0, 0.05, 0.176), Vector3(0.56, 0.03, 0.01)).box(Vector3(0, 0.05, -0.176), Vector3(0.56, 0.03, 0.01))
			a.paint(c[0]).push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.24, 0.115, 0))).cyl(Vector3.ZERO, 0.145, 0.03, 0.40, 9).pop(); a.paint(m, 0, 1.0).ball(Vector3(0.65, 0.115, 0), 0.05, 3, 6); a.paint(m); for s: float in [-1.0, 1.0]: a.tri(Vector3(0.20, 0.10, s * 0.14), Vector3(0.44, 0.10, s * 0.09), Vector3(0.16, 0.12, s * 0.30)); a.tri(Vector3(0.44, 0.10, s * 0.09), Vector3(0.20, 0.10, s * 0.14), Vector3(0.16, 0.12, s * 0.30))
			o.seats = [_s(0.13, 0.13, 0.075), _s(0.13, 0.13, -0.075), _s(-0.13, 0.13, 0.075), _s(-0.13, 0.13, -0.075)]
		"log":
			a.push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.42, 0.07, 0))); a.paint(m, 9).cyl(Vector3.ZERO, 0.165, 0.165, 0.84, 9, true, false); a.paint("#e8c48f", 13).ring(Vector3(0, 0.84, 0), 0.0, 0.165, 9); a.pop(); a.paint("#e8c48f").push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.42, 0.07, 0))).ring(Vector3.ZERO, 0.0, 0.165, 9).pop(); a.paint("#5a3a2a").box(Vector3(-0.02, 0.17, 0), Vector3(0.62, 0.072, 0.20)); a.paint(m.darkened(0.15), 9).beam(Vector3(0.22, 0.16, 0.12), Vector3(0.30, 0.34, 0.20), 0.045, 5); a.paint(LEAF, 7).ball(Vector3(0.31, 0.37, 0.21), 0.07, 2, 6)
			b.add(a); o.size = 0.84; for i in 4: o.seats.append(_s(0.20 - i * 0.15, 0.18, 0.0))
		"ring":
			for x: float in [-0.13, 0.13]:
				for i in 10: var t := TAU * i / 10.0; var u := TAU * (i + 1) / 10.0; a.paint(m if i % 2 == 0 else Color(CREAM)).beam(Vector3(x + cos(t) * 0.125, 0.045, sin(t) * 0.125), Vector3(x + cos(u) * 0.125, 0.045, sin(u) * 0.125), 0.055, 5)
			b.add(a); o.seats = [_s(0.12, 0.05, 0), _s(-0.14, 0.05, 0)]
		"raft":
			a.paint(m).cyl(Vector3(0, -0.02, 0), 0.33, 0.33, 0.08, 14); for i in 14: var t := TAU * i / 14.0; var u := TAU * (i + 1) / 14.0; a.paint(m if i % 2 == 0 else c[1]).beam(Vector3(cos(t) * 0.34, 0.05, sin(t) * 0.34), Vector3(cos(u) * 0.34, 0.05, sin(u) * 0.34), 0.075, 6)
			a.paint(CREAM).cyl(Vector3(0, 0.06, 0), 0.055, 0.045, 0.22, 7).ring(Vector3(0, 0.20, 0), 0.09, 0.12, 9, 0.02); b.add(a); o.spin = true; o.size = 0.8; for i in 8: var t := TAU * i / 8.0; o.seats.append(Transform3D(Basis(Vector3.UP, -PI * 0.5 - t), Vector3(cos(t) * 0.215, 0.06, sin(t) * 0.215)))
		"barge":
			var hull := PackedVector2Array([Vector2(-0.60, 0.20), Vector2(-0.55, -0.05), Vector2(0.45, -0.05), Vector2(0.72, 0.24)]); a.paint(m).slab(hull, -0.36, 0.36); a.paint(CREAM).box(Vector3(0.05, 0.19, 0.365), Vector3(1.30, 0.04, 0.03)).box(Vector3(0.05, 0.19, -0.365), Vector3(1.30, 0.04, 0.03)); a.paint("#5a3a2a").box(Vector3(-0.02, 0.17, 0), Vector3(1.04, 0.055, 0.62)); a.paint(c[0]); for i in 4: a.box(Vector3(0.33 - i * 0.25, 0.20, 0), Vector3(0.05, 0.13, 0.62))
			a.paint(CREAM).slab(PackedVector2Array([Vector2(0.62, 0.22), Vector2(0.76, 0.22), Vector2(0.66, 0.42)]), -0.30, 0.30); b.add(a); o.size = 1.3; for i in 16: o.seats.append(_s(0.41 - (i / 4) * 0.25, 0.22, -0.225 + (i % 4) * 0.15))
		"puffer":
			_wheels(a, 0.22); a.paint(INK).box(Vector3(0, 0.05, 0), Vector3(0.68, 0.06, 0.34)); a.push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.08, 0.245, 0))); a.paint(m).cyl(Vector3.ZERO, 0.13, 0.13, 0.40, 10); a.paint(GOLD).cyl(Vector3(0, 0.10, 0), 0.135, 0.135, 0.025, 10, true, false).cyl(Vector3(0, 0.28, 0), 0.135, 0.135, 0.025, 10, true, false); a.paint(INK).cyl(Vector3(0, 0.40, 0), 0.115, 0.10, 0.03, 9); a.pop(); a.paint(INK).cyl(Vector3(0.24, 0.35, 0), 0.032, 0.06, 0.17, 7); a.paint(GOLD).ball(Vector3(0.08, 0.38, 0), 0.055, 3, 7); a.paint(m).box(Vector3(-0.22, 0.11, 0), Vector3(0.24, 0.34, 0.34)); a.paint("#ffdf9a", 0, 0.5).box(Vector3(-0.21, 0.28, 0.172), Vector3(0.13, 0.12, 0.01)).box(Vector3(-0.21, 0.28, -0.172), Vector3(0.13, 0.12, 0.01)); a.paint(INK).box(Vector3(-0.22, 0.45, 0), Vector3(0.32, 0.04, 0.42)); a.paint("#e2574f").box(Vector3(0.36, 0.05, 0), Vector3(0.06, 0.10, 0.34)); a.paint("#ffe9a8", 0, 1.0).ball(Vector3(0.37, 0.25, 0), 0.035, 2, 5)
			for i in 5: a.paint(INK).beam(Vector3(0.36, 0.0, -0.12 + i * 0.06), Vector3(0.45, -0.02, -0.16 + i * 0.08), 0.014, 3)
			_wheels(b, 0.22); b.paint(m).box(Vector3(0, 0.05, 0), Vector3(0.66, 0.05, 0.38)); b.paint(CREAM).box(Vector3(0, 0.10, 0.18), Vector3(0.66, 0.10, 0.025)).box(Vector3(0, 0.10, -0.18), Vector3(0.66, 0.10, 0.025)); b.paint(WOOD, 2); for x: float in [-0.30, -0.09, 0.12]: b.box(Vector3(x, 0.10, 0), Vector3(0.04, 0.16, 0.34))
			b.paint(CREAM); for x: float in [-0.31, 0.31]: b.beam(Vector3(x, 0.1, 0.17), Vector3(x, 0.52, 0.17), 0.014, 3).beam(Vector3(x, 0.1, -0.17), Vector3(x, 0.52, -0.17), 0.014, 3)
			b.paint(m.lightened(0.12), 6).box(Vector3(0, 0.52, 0), Vector3(0.72, 0.035, 0.46)); o.size = 0.72; o.empty_lead = true; for i in 6: o.seats.append(_s(0.20 - (i / 2) * 0.21, 0.10, 0.085 if i % 2 == 0 else -0.085))
		"kart":
			a.paint(m).box(Vector3(0, 0.02, 0), Vector3(0.44, 0.06, 0.16)).box(Vector3(0.20, 0.02, 0), Vector3(0.10, 0.07, 0.28)).box(Vector3(-0.16, 0.05, 0), Vector3(0.05, 0.15, 0.17)); a.paint(CREAM).box(Vector3(0.10, 0.08, 0), Vector3(0.10, 0.02, 0.12)); a.paint(INK); for q in [[0.15, 0.15], [0.15, -0.15], [-0.15, 0.16], [-0.15, -0.16]]: a.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(q[0], 0.035, q[1] - 0.03))); a.cyl(Vector3.ZERO, 0.06, 0.06, 0.06, 7); a.push(Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)); a.ring(Vector3.ZERO, 0.0, 0.06, 7); a.pop(2)
			a.paint(INK).beam(Vector3(0.08, 0.10, 0), Vector3(0.03, 0.17, 0), 0.012, 3).box(Vector3(-0.22, 0.05, 0), Vector3(0.08, 0.09, 0.12)); b.add(a); o.size = 0.5; o.seats = [_s(-0.06, 0.07, 0.0)]
	if Kit.fine: # somebody sits in it
		var x := Kit.new(); var y := Kit.new()
		if Coaches.build(car, c, x, y): a = x; b = y
	o.lead = a.mesh(); o.rest = b.mesh(); _cache[key] = o; return o

const LEAF := "#6cac4c"
static func _s(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, y, z))
static func _wheels(k: Kit, x: float) -> void: k.paint(INK).box(Vector3(x, -0.03, 0.15), Vector3(0.10, 0.075, 0.06)).box(Vector3(-x, -0.03, 0.15), Vector3(0.10, 0.075, 0.06)).box(Vector3(x, -0.03, -0.15), Vector3(0.10, 0.075, 0.06)).box(Vector3(-x, -0.03, -0.15), Vector3(0.10, 0.075, 0.06))
static func _tub(k: Kit, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var a := [Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]
	for i in 4:
		var p: Vector3 = a[i]; var q: Vector3 = a[(i + 1) % 4]; var A := Vector3(p.x * x0 * 0.5, y0, p.z * z0 * 0.5); var B := Vector3(q.x * x0 * 0.5, y0, q.z * z0 * 0.5); var C := Vector3(q.x * x1 * 0.5, y1, q.z * z1 * 0.5); var D := Vector3(p.x * x1 * 0.5, y1, p.z * z1 * 0.5); k.quad(A, B, C, D); k.quad(B, A, D, C)
static func _rim(k: Kit, x: float, z: float, y: float) -> void: k.box(Vector3(0, y - 0.015, z * 0.5), Vector3(x + 0.03, 0.03, 0.03)).box(Vector3(0, y - 0.015, -z * 0.5), Vector3(x + 0.03, 0.03, 0.03)).box(Vector3(x * 0.5, y - 0.015, 0), Vector3(0.03, 0.03, z)).box(Vector3(-x * 0.5, y - 0.015, 0), Vector3(0.03, 0.03, z))
