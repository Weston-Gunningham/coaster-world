class_name Flat
extends RefCounted
## Flat rides: a still base, and parts that move. build() makes the shapes, pose() puts every part and every seat where it belongs at one moment.
## u is how far through the ride we are (0 to 1), go is false while people get on, t is the park clock.

const CREAM := "#fff6e2"; const INK := "#3a3550"; const WOOD := "#9a6b45"; const STEEL := "#c4c8d6"; const DARK := "#6f7690"; const GOLD := "#f2bc52"; const PAVE := "#dcc9ae"; const WATER := "#4cc0cc"

static func _arc(k: Kit, c: Vector3, r: float, a0: float, a1: float, n: int, th: float, plane := 0) -> void: # a bent bar. plane 0 = standing in x y, 1 = lying down
	for i in n:
		var a := lerpf(a0, a1, float(i) / n); var b := lerpf(a0, a1, float(i + 1) / n)
		k.beam(c + (Vector3(cos(a), sin(a), 0) if plane == 0 else Vector3(cos(a), 0, sin(a))) * r, c + (Vector3(cos(b), sin(b), 0) if plane == 0 else Vector3(cos(b), 0, sin(b))) * r, th, 4)

## Paving, a low fence, and the way in (green) and out (red) at the front.
static func _yard(k: Kit, w: float, d: float, col: Color, pave := PAVE, pat := 12) -> void:
	k.paint(pave, pat).box(Vector3.ZERO, Vector3(w - 0.04, 0.05, d - 0.04)); var hx := w * 0.5 - 0.07; var hz := d * 0.5 - 0.07; var g := (w - 1.0) * 0.5
	k.paint(col.lerp(Color(CREAM), 0.35))
	for s in [-1, 1]: k.box(Vector3(s * hx, 0.10, 0), Vector3(0.03, 0.03, hz * 2)).box(Vector3(s * hx, 0.20, 0), Vector3(0.03, 0.03, hz * 2)); for i in int(d * 2) + 1: k.box(Vector3(s * hx, 0.05, -hz + hz * 2 * i / int(d * 2)), Vector3(0.045, 0.20, 0.045))
	k.box(Vector3(0, 0.10, -hz), Vector3(hx * 2, 0.03, 0.03)).box(Vector3(0, 0.20, -hz), Vector3(hx * 2, 0.03, 0.03)); for i in int(w * 2) + 1: k.box(Vector3(-hx + hx * 2 * i / int(w * 2), 0.05, -hz), Vector3(0.045, 0.20, 0.045))
	var mid := g * 2.0 - 0.62; if mid > 0.1: k.box(Vector3(0, 0.10, hz), Vector3(mid, 0.03, 0.03)).box(Vector3(0, 0.20, hz), Vector3(mid, 0.03, 0.03)); for i in 3: k.box(Vector3(-mid * 0.5 + mid * i * 0.5, 0.05, hz), Vector3(0.045, 0.20, 0.045))
	for s: int in [-1, 1]:
		var x: float = s * g; k.paint(CREAM).box(Vector3(x - 0.31, 0.05, hz), Vector3(0.05, 0.62, 0.05)).box(Vector3(x + 0.31, 0.05, hz), Vector3(0.05, 0.62, 0.05)); k.paint("#4fae6a" if s < 0 else "#e2574f").box(Vector3(x, 0.60, hz), Vector3(0.74, 0.17, 0.07)); k.paint(CREAM)
		var y := 0.685; var z := hz + 0.037 # an arrow in or out
		if s < 0: k.box(Vector3(x, y - 0.005, z), Vector3(0.05, 0.06, 0.008)); k.tri(Vector3(x - 0.07, y, z + 0.005), Vector3(x, y - 0.065, z + 0.005), Vector3(x + 0.07, y, z + 0.005))
		else: k.box(Vector3(x, y - 0.06, z), Vector3(0.05, 0.06, 0.008)); k.tri(Vector3(x - 0.07, y, z + 0.005), Vector3(x + 0.07, y, z + 0.005), Vector3(x, y + 0.065, z + 0.005))

static func build(id: String, cols: Array[Color]) -> Dictionary:
	var k := Kit.new(); var a := cols[0]; var b := cols[1]; var parts := []; var o := { base = k, parts = parts, seats = 0, tint = [] }; var D: Dictionary = Catalog.RIDES[id]
	_yard(k, D.w, D.d, b if id in ["lookout", "castle"] else a)
	match id:
		"castle":
			k.paint(a).box(Vector3(0, 0.05, -0.12), Vector3(1.66, 0.22, 1.36)); k.paint(b); for i in 5: k.beam(Vector3(-0.72 + i * 0.36, 0.27, -0.74), Vector3(-0.72 + i * 0.36, 0.27, 0.50), 0.10, 6)
			k.paint(a.lightened(0.12)).box(Vector3(0, 0.27, -0.74), Vector3(1.5, 0.52, 0.16)).box(Vector3(-0.77, 0.27, -0.12), Vector3(0.15, 0.36, 1.2)).box(Vector3(0.77, 0.27, -0.12), Vector3(0.15, 0.36, 1.2)); k.paint(b).beam(Vector3(-0.7, 0.80, -0.74), Vector3(0.7, 0.80, -0.74), 0.09, 6).beam(Vector3(-0.77, 0.64, -0.7), Vector3(-0.77, 0.64, 0.5), 0.085, 6).beam(Vector3(0.77, 0.64, -0.7), Vector3(0.77, 0.64, 0.5), 0.085, 6)
			for q in [[-0.76, -0.74, 1.15], [0.76, -0.74, 1.15], [-0.76, 0.50, 0.85], [0.76, 0.50, 0.85]]: k.paint(a if q[1] < 0 else b).cyl(Vector3(q[0], 0.05, q[1]), 0.18, 0.165, q[2], 8, true, false); k.paint(b if q[1] < 0 else a, 0, 0.0, 0.15).cyl(Vector3(q[0], q[2] + 0.02, q[1]), 0.22, 0.0, 0.36, 8)
			o.seats = 8
		"carousel":
			k.paint(a).cyl(Vector3(0, 0.05, 0), 1.33, 1.33, 0.10, 18); k.paint(GOLD).ring(Vector3(0, 0.06, 0), 1.33, 1.36, 18, 0.05)
			var m := Kit.new(); m.paint(b, 2).ring(Vector3(0, 0.155, 0), 0.0, 1.27, 18); m.paint(b).cyl(Vector3(0, 0.15, 0), 0.30, 0.30, 1.45, 10); m.paint(a, 25).ring(Vector3(0, 0.5, 0), 0.295, 0.315, 10, 0.5)
			for i in 16: var t := TAU * i / 16.0; var u := TAU * (i + 1) / 16.0; m.paint(a if i % 2 == 0 else b); m.tri(Vector3(0, 2.10, 0), Vector3(cos(u) * 1.40, 1.55, sin(u) * 1.40), Vector3(cos(t) * 1.40, 1.55, sin(t) * 1.40)); m.paint(b if i % 2 == 0 else a).quad(Vector3(cos(u) * 1.40, 1.38, sin(u) * 1.40), Vector3(cos(t) * 1.40, 1.38, sin(t) * 1.40), Vector3(cos(t) * 1.40, 1.55, sin(t) * 1.40), Vector3(cos(u) * 1.40, 1.55, sin(u) * 1.40)); m.paint("#ffe9a8", 0, 1.0).box(Vector3(cos(t) * 1.415, 1.52, sin(t) * 1.415), Vector3(0.05, 0.05, 0.05))
			m.paint(GOLD).ball(Vector3(0, 2.15, 0), 0.08, 3, 7); m.paint(a, 0, 0.0, 0.2).tri(Vector3(0, 2.2, 0), Vector3(0.22, 2.34, 0), Vector3(0, 2.42, 0)).tri(Vector3(0.22, 2.34, 0), Vector3(0, 2.2, 0), Vector3(0, 2.42, 0)); parts.append({ kit = m, n = 1 })
			var h := Kit.new(); h.paint("#ffffff").ball(Vector3(0, 0.30, 0), 0.115, 4, 7, 0.85); h.push(Transform3D(Basis.from_scale(Vector3(1, 1, 1.5)), Vector3.ZERO)); h.ball(Vector3(0, 0.30, 0), 0.105, 4, 7, 0.95); h.pop(); h.beam(Vector3(0, 0.33, 0.12), Vector3(0, 0.47, 0.19), 0.05, 5).ball(Vector3(0, 0.49, 0.22), 0.07, 3, 6); h.paint("#c9b8a8"); for q in [[-0.06, 0.10], [0.06, 0.13], [-0.06, -0.12], [0.06, -0.09]]: h.beam(Vector3(q[0], 0.25, q[1]), Vector3(q[0], 0.08, q[1] + 0.03), 0.026, 4)
			h.paint("#e8dcc8").beam(Vector3(0, 0.36, -0.15), Vector3(0, 0.22, -0.24), 0.03, 4, 0.01); h.paint(GOLD).beam(Vector3(0, 0.0, 0.02), Vector3(0, 1.35, 0.02), 0.013, 4); parts.append({ kit = h, n = 16 }); o.tint = ["#c98a5e", "#fff6e2", "#8fb4d8", "#e8b0c0", "#a9c97a", "#d9c070"]; o.seats = 16
		"lookout":
			for i in 7: k.paint(a if i % 2 == 0 else b).cyl(Vector3(0, 0.05 + i * 0.42, 0), 0.46 - i * 0.022, 0.46 - (i + 1) * 0.022, 0.42, 11, true, false)
			k.paint(CREAM).cyl(Vector3(0, 2.99, 0), 0.44, 0.44, 0.06, 11); k.paint(INK); for i in 9: var t := TAU * i / 9.0; k.beam(Vector3(cos(t) * 0.41, 3.05, sin(t) * 0.41), Vector3(cos(t) * 0.41, 3.24, sin(t) * 0.41), 0.012, 3)
			k.paint(INK).ring(Vector3(0, 3.23, 0), 0.40, 0.43, 11, 0.02); k.paint("#ffe9a8", 0, 1.0).cyl(Vector3(0, 3.05, 0), 0.20, 0.20, 0.34, 8); k.paint(a).cyl(Vector3(0, 3.38, 0), 0.29, 0.0, 0.30, 10); k.paint(GOLD).ball(Vector3(0, 3.70, 0), 0.05, 2, 6); k.paint(INK).box(Vector3(0, 0.05, 0.44), Vector3(0.24, 0.40, 0.06))
			var n := 44; for i in n: # the slide winds round the outside
				var p := _helix(float(i) / n); var q := _helix(float(i + 1) / n); var u0 := Vector3(p.x, 0, p.z).normalized(); var u1 := Vector3(q.x, 0, q.z).normalized(); var w := 0.12; k.paint(GOLD if i % 2 == 0 else "#ffd98a")
				k.quad(q - u1 * w, p - u0 * w, p + u0 * w, q + u1 * w) if false else k.quad(p + u0 * w, p - u0 * w, q - u1 * w, q + u1 * w); k.paint("#e2953a"); var up := Vector3(0, 0.12, 0); k.quad(q + u1 * w - up * 0.6, p + u0 * w - up * 0.6, p + u0 * w + up, q + u1 * w + up); k.quad(p + u0 * w, q + u1 * w, q + u1 * w + up, p + u0 * w + up)
				if i % 6 == 3: k.paint(DARK).beam(p - Vector3(0, 0.03, 0), Vector3(p.x * 0.60, p.y - 0.10, p.z * 0.60), 0.02, 4)
			o.seats = 6
		"cups":
			k.paint(a.darkened(0.2)).cyl(Vector3(0, 0.05, 0), 1.36, 1.36, 0.08, 18); var m := Kit.new(); m.paint(b, 13).ring(Vector3(0, 0.14, 0), 0.0, 1.30, 18, 0.02); m.paint(a).cyl(Vector3(0, 0.15, 0), 0.20, 0.27, 0.16, 10).ball(Vector3(0, 0.44, 0), 0.26, 5, 10, 0.85); m.paint(b).cyl(Vector3(0, 0.62, 0), 0.17, 0.10, 0.07, 9); m.paint(GOLD).ball(Vector3(0, 0.72, 0), 0.05, 3, 6); m.paint(a).beam(Vector3(0.22, 0.40, 0), Vector3(0.44, 0.60, 0), 0.055, 6, 0.035); _arc(m, Vector3(-0.27, 0.45, 0), 0.13, PI * 0.5, PI * 1.5, 5, 0.03)
			parts.append({ kit = m, n = 1 }); var c := Kit.new(); c.paint("#ffffff").cyl(Vector3.ZERO, 0.14, 0.31, 0.26, 10, true, false); c.paint("#d8d0e0").ring(Vector3(0, 0.245, 0), 0.265, 0.33, 10, 0.03); c.paint("#6b5a7a").ring(Vector3(0, 0.10, 0), 0.0, 0.25, 9); c.paint("#ffffff").ring(Vector3.ZERO, 0.0, 0.36, 10, 0.025); c.paint(GOLD).cyl(Vector3(0, 0.1, 0), 0.03, 0.03, 0.12, 5).cyl(Vector3(0, 0.21, 0), 0.10 if not Kit.fine else 0.026, 0.10 if not Kit.fine else 0.018, 0.02, 8); _arc(c, Vector3(0.32, 0.15, 0), 0.085, -PI * 0.5, PI * 0.5, 5, 0.026)
			parts.append({ kit = c, n = 6 }); o.tint = ["#e8786f", "#8fc4e8", "#f2cf7a", "#9fd3a0", "#d9a8e0", "#f4b8c8"]; o.seats = 18
		"wheel":
			for z in [-0.52, 0.52]: for s in [-1, 1]: k.paint(CREAM).beam(Vector3(s * 1.35, 0.05, z * 1.25), Vector3(0, 2.75, z * 0.72), 0.07, 5); k.paint(DARK, 11).box(Vector3(s * 1.35, 0.05, z * 1.25), Vector3(0.28, 0.12, 0.24))
			k.paint(CREAM).beam(Vector3(-0.68, 1.42, -0.52), Vector3(0.68, 1.42, -0.52), 0.035, 4).beam(Vector3(-0.68, 1.42, 0.52), Vector3(0.68, 1.42, 0.52), 0.035, 4); k.paint(DARK).beam(Vector3(0, 2.75, -0.45), Vector3(0, 2.75, 0.45), 0.10, 7); k.paint(WOOD, 2).box(Vector3(0, 0.05, 0), Vector3(1.5, 0.20, 1.1)); k.paint(b, 6).box(Vector3(-0.95, 0.05, -0.35), Vector3(0.36, 0.62, 0.36)); k.paint(a).hip(Vector3(-0.95, 0.67, -0.35), Vector3(0.48, 0.16, 0.48))
			var m := Kit.new(); for z in [-0.30, 0.30]:
				m.paint(a); _arc(m, Vector3(0, 0, z), 2.20, 0, TAU, 24, 0.045); m.paint(a.lightened(0.25)); _arc(m, Vector3(0, 0, z), 1.45, 0, TAU, 18, 0.022)
				for i in 12: var t := TAU * i / 12.0; m.paint(CREAM).beam(Vector3(0, 0, z), Vector3(cos(t) * 2.2, sin(t) * 2.2, z), 0.022, 4); m.paint("#ffe9a8", 0, 1.0).box(Vector3(cos(t + 0.13) * 2.2, sin(t + 0.13) * 2.2 - 0.04, z * 1.15), Vector3(0.08, 0.08, 0.05)).box(Vector3(cos(t - 0.13) * 2.2, sin(t - 0.13) * 2.2 - 0.04, z * 1.15), Vector3(0.08, 0.08, 0.05))
			for i in 12: var t := TAU * i / 12.0; m.paint(DARK).beam(Vector3(cos(t) * 2.2, sin(t) * 2.2, -0.30), Vector3(cos(t) * 2.2, sin(t) * 2.2, 0.30), 0.02, 4)
			m.paint(b); m.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.30))); m.cyl(Vector3.ZERO, 0.32, 0.20, 0.10, 10); m.pop(); parts.append({ kit = m, n = 1 })
			var g := Kit.new(); g.paint("#ffffff").cyl(Vector3(0, -0.52, 0), 0.17, 0.24, 0.22, 8, true, false); g.paint("#6b5a7a").ring(Vector3(0, -0.40, 0), 0.0, 0.21, 8); g.paint(CREAM).beam(Vector3(-0.19, -0.3, 0), Vector3(-0.19, 0.0, 0), 0.014, 3).beam(Vector3(0.19, -0.3, 0), Vector3(0.19, 0.0, 0), 0.014, 3); g.paint("#ffffff").cyl(Vector3(0, -0.02, 0), 0.28, 0.0, 0.17, 8); parts.append({ kit = g, n = 12 }); o.tint = ["#e2574f", "#f2bc52", "#6cac4c", "#5fa8e0", "#d1568e", "#a58ad0"]; o.seats = 24
		"maze":
			var g := _maze(); k.paint("#e6d3b3", 10).box(Vector3(0, 0.05, 0), Vector3(3.76, 0.012, 3.76)); for q in g.walls: k.paint(a if (int(q[0] * 7 + q[1] * 5)) % 3 else a.lightened(0.10), 7).box(Vector3(q[0], 0.06, q[1]), Vector3(q[2], 0.44, q[3]))
			k.paint(CREAM).cyl(Vector3(0, 0.05, 0), 0.19, 0.19, 0.10, 8); k.paint(WATER, 24, 0.1).ring(Vector3(0, 0.155, 0), 0.0, 0.16, 8); k.paint("#d6f3f0", 0, 0.2, 0.2).cyl(Vector3(0, 0.15, 0), 0.04, 0.02, 0.34, 5)
			for q in [[-1.8, -1.8], [1.8, -1.8], [-1.8, 1.8], [1.8, 1.8]]: k.paint(CREAM).cyl(Vector3(q[0], 0.05, q[1]), 0.07, 0.06, 0.62, 6); k.paint(b, 0, 0.0, 0.3).tri(Vector3(q[0], 0.66, q[1]), Vector3(q[0] + 0.24, 0.76, q[1]), Vector3(q[0], 0.88, q[1])).tri(Vector3(q[0] + 0.24, 0.76, q[1]), Vector3(q[0], 0.66, q[1]), Vector3(q[0], 0.88, q[1]))
			o.seats = 14
		"golf":
			for q in [[-1.3, -0.75, 0.85, 0.75], [-0.25, -0.75, 0.75, 0.75], [1.05, -0.75, 1.25, 0.65], [-1.35, 0.45, 0.75, 0.95], [-0.1, 0.40, 1.05, 0.8], [1.25, 0.45, 0.85, 1.0]]:
				k.paint("#e8dcc8", 11).box(Vector3(q[0], 0.05, q[1]), Vector3(q[2] + 0.10, 0.06, q[3] + 0.10)); k.paint(a, 22).box(Vector3(q[0], 0.10, q[1]), Vector3(q[2], 0.025, q[3])); k.paint(INK).ring(Vector3(q[0] + q[2] * 0.28, 0.13, q[1] - q[3] * 0.25), 0.0, 0.05, 7); k.paint(CREAM).beam(Vector3(q[0] + q[2] * 0.28, 0.12, q[1] - q[3] * 0.25), Vector3(q[0] + q[2] * 0.28, 0.56, q[1] - q[3] * 0.25), 0.012, 3); k.paint(b).tri(Vector3(q[0] + q[2] * 0.28, 0.42, q[1] - q[3] * 0.25), Vector3(q[0] + q[2] * 0.28 + 0.16, 0.49, q[1] - q[3] * 0.25), Vector3(q[0] + q[2] * 0.28, 0.56, q[1] - q[3] * 0.25)).tri(Vector3(q[0] + q[2] * 0.28 + 0.16, 0.49, q[1] - q[3] * 0.25), Vector3(q[0] + q[2] * 0.28, 0.42, q[1] - q[3] * 0.25), Vector3(q[0] + q[2] * 0.28, 0.56, q[1] - q[3] * 0.25))
			k.paint(CREAM, 1).cyl(Vector3(0.15, 0.1, -0.85), 0.27, 0.17, 0.92, 8, true, false); k.paint(b, 4).cyl(Vector3(0.15, 1.02, -0.85), 0.24, 0.0, 0.32, 8); k.paint(INK).box(Vector3(0.15, 0.1, -0.60), Vector3(0.14, 0.20, 0.04)); k.paint("#b98a5e", 2); _arc(k, Vector3(1.05, 0.10, -0.75), 0.28, 0, PI, 6, 0.06); k.paint("#8f8a9c", 10).ball(Vector3(-1.4, 0.10, 0.30), 0.16, 3, 6, 0.8)
			var m := Kit.new(); m.paint(INK).ball(Vector3.ZERO, 0.06, 3, 6); for i in 4: m.push(Transform3D(Basis(Vector3.BACK, TAU * i / 4.0), Vector3.ZERO)); m.paint(WOOD).box(Vector3(0, 0.0, 0.0), Vector3(0.035, 0.62, 0.025)); m.paint(CREAM).box(Vector3(0.075, 0.14, 0.0), Vector3(0.12, 0.46, 0.018)); m.pop()
			parts.append({ kit = m, n = 1 }); o.seats = 12
		"tower":
			k.paint(CREAM, 19).cyl(Vector3(0, 0.05, 0), 0.72, 0.72, 0.48, 12); k.paint(a).cyl(Vector3(0, 0.53, 0), 0.82, 0.78, 0.09, 12); k.paint(b, 0, 0.3).ring(Vector3(0, 0.20, 0), 0.725, 0.74, 12, 0.20); for i in 13: k.paint(CREAM if i % 2 == 0 else a.lightened(0.3)).cyl(Vector3(0, 0.6 + i * 0.86, 0), 0.115, 0.115, 0.86, 7, true, false)
			k.paint(a).cyl(Vector3(0, 11.78, 0), 0.18, 0.12, 0.16, 8); k.paint("#e2574f", 0, 1.0).ball(Vector3(0, 12.05, 0), 0.08, 3, 6); k.paint(STEEL).beam(Vector3(0, 11.9, 0), Vector3(0, 12.6, 0), 0.02, 4)
			var m := Kit.new(); m.paint(a).cyl(Vector3.ZERO, 0.50, 0.76, 0.14, 14, true, false).ring(Vector3(0, 0.12, 0), 0.13, 0.76, 14, 0.02); m.paint("#a5eedb", 14, 0.35).cyl(Vector3(0, 0.14, 0), 0.76, 0.70, 0.30, 14, true, false); m.paint(CREAM).cyl(Vector3(0, 0.44, 0), 0.80, 0.55, 0.12, 14, true, false).ring(Vector3(0, 0.55, 0), 0.13, 0.55, 14, 0.02); m.paint(b, 0, 0.8).ring(Vector3(0, 0.43, 0), 0.74, 0.81, 14, 0.03); parts.append({ kit = m, n = 1 }); o.seats = 0
		"manor":
			k.paint("#6d7a58", 22).box(Vector3(0, 0.05, 0), Vector3(3.9, 0.015, 2.9)); k.paint(a.lerp(Color("#8a86a0"), 0.45), 3).box(Vector3(-0.15, 0.05, -0.35), Vector3(2.3, 1.55, 1.35)); k.paint(a.darkened(0.35), 4).gable(Vector3(-0.15, 1.60, -0.35), Vector3(2.55, 0.80, 1.65), a.lerp(Color("#8a86a0"), 0.45)); k.push(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.15, 0, 0.15))); k.paint(a.darkened(0.30), 4).gable(Vector3(0, 1.45, 0), Vector3(1.0, 0.75, 1.05), a.lerp(Color("#9a96b0"), 0.5)); k.pop()
			k.paint(a.lerp(Color("#9a96b0"), 0.5), 3).box(Vector3(-0.15, 0.05, 0.42), Vector3(0.85, 1.42, 0.28)); k.push(Transform3D(Basis(Vector3.BACK, -0.06), Vector3(1.28, 0, -0.45))); k.paint(a.lerp(Color("#7a7690"), 0.5), 11).cyl(Vector3(0, 0.0, 0), 0.44, 0.40, 2.35, 8, false, false); k.paint(a.darkened(0.4), 4).cyl(Vector3(0, 2.32, 0), 0.58, 0.0, 1.05, 8, false); k.paint(GOLD).ball(Vector3(0, 3.38, 0), 0.05, 2, 5); k.paint(b, 0, 0.9).box(Vector3(0, 1.72, 0.385), Vector3(0.18, 0.28, 0.02)).box(Vector3(0, 0.95, 0.405), Vector3(0.18, 0.28, 0.02)); k.pop()
			for q in [[-0.90, 0.95], [0.60, 0.95], [-0.90, 0.35], [0.60, 0.35]]: k.paint(INK).box(Vector3(q[0], q[1] - 0.03, 0.33), Vector3(0.30, 0.42, 0.02)); k.paint(b, 0, 0.85).box(Vector3(q[0], q[1], 0.335), Vector3(0.22, 0.36, 0.02)); k.paint(INK).box(Vector3(q[0], q[1], 0.345), Vector3(0.03, 0.36, 0.02))
			k.paint(b, 0, 0.9).ball(Vector3(-0.15, 1.42, 0.55), 0.14, 3, 8); k.paint(INK).box(Vector3(-0.15, 0.05, 0.56), Vector3(0.36, 0.56, 0.02)); k.paint(WOOD, 2).box(Vector3(-0.15, 0.05, 0.75), Vector3(1.0, 0.10, 0.40)); k.paint(a.darkened(0.3), 4).box(Vector3(-0.15, 0.72, 0.74), Vector3(1.05, 0.06, 0.44)); k.paint(CREAM); for x in [-0.6, 0.3]: k.beam(Vector3(x, 0.1, 0.9), Vector3(x, 0.72, 0.9), 0.03, 4)
			for q in [[-1.6, 0.6], [1.5, 0.75], [1.05, 0.95], [-1.35, 1.0]]: k.add(Props.make("tomb"), Transform3D(Basis(Vector3.UP, q[0]), Vector3(q[0], 0.06, q[1])))
			k.add(Nature.plant(Biome.DEAD), Transform3D(Basis.from_scale(Vector3.ONE * 1.5), Vector3(-1.65, 0.05, -0.8)))
			k.paint("#80563f", 1).box(Vector3(-0.85, 1.7, -0.75), Vector3(0.22, 0.95, 0.22)); var m := Kit.new(); m.paint(INK).ball(Vector3.ZERO, 0.045, 2, 5); for s in [-1, 1]: var p := Vector3(s * 0.17, 0.05, -0.02); m.tri(Vector3(0, 0, 0.04), p, Vector3(s * 0.08, -0.02, -0.07)); m.tri(p, Vector3(0, 0, 0.04), Vector3(s * 0.08, -0.02, -0.07))
			parts.append({ kit = m, n = 6 }); var g := Kit.new(); g.add(Props.make("ghost")); parts.append({ kit = g, n = 1 }); o.seats = 0
		"swings":
			k.paint(a.darkened(0.15)).cyl(Vector3(0, 0.05, 0), 1.15, 1.12, 0.10, 16); k.paint(b, 25).cyl(Vector3(0, 0.15, 0), 0.32, 0.26, 0.62, 10, true, false); k.paint(a).cyl(Vector3(0, 0.77, 0), 0.34, 0.30, 0.08, 10); k.paint(CREAM, 5).cyl(Vector3(0, 0.85, 0), 0.13, 0.13, 1.35, 8, true, false)
			var m := Kit.new(); m.paint(CREAM).cyl(Vector3(0, -0.30, 0), 0.17, 0.24, 0.30, 9, true, false); for i in 16: var t := TAU * i / 16.0; var u := TAU * (i + 1) / 16.0; m.paint(a if i % 2 == 0 else b); m.quad(Vector3(cos(t) * 0.24, 0.0, sin(t) * 0.24), Vector3(cos(u) * 0.24, 0.0, sin(u) * 0.24), Vector3(cos(u) * 1.12, 0.16, sin(u) * 1.12), Vector3(cos(t) * 1.12, 0.16, sin(t) * 1.12)); m.quad(Vector3(cos(u) * 1.12, 0.16, sin(u) * 1.12), Vector3(cos(t) * 1.12, 0.16, sin(t) * 1.12), Vector3(cos(t) * 1.12, 0.36, sin(t) * 1.12), Vector3(cos(u) * 1.12, 0.36, sin(u) * 1.12)); m.tri(Vector3(0, 0.66, 0), Vector3(cos(u) * 1.12, 0.36, sin(u) * 1.12), Vector3(cos(t) * 1.12, 0.36, sin(t) * 1.12)); m.paint("#ffe9a8", 0, 1.0).box(Vector3(cos(t) * 1.135, 0.23, sin(t) * 1.135), Vector3(0.05, 0.05, 0.05))
			m.paint(GOLD).ball(Vector3(0, 0.70, 0), 0.09, 3, 7); parts.append({ kit = m, n = 1 }); var c := Kit.new(); c.paint(STEEL).beam(Vector3(0, 0, 0), Vector3(-0.07, -1.0, 0), 0.009, 3).beam(Vector3(0, 0, 0), Vector3(0.07, -1.0, 0), 0.009, 3); c.paint("#ffffff").box(Vector3(0, -1.04, 0), Vector3(0.17, 0.035, 0.15)).box(Vector3(0, -1.0, -0.07), Vector3(0.17, 0.14, 0.025)); parts.append({ kit = c, n = 20 }); o.tint = ["#e2574f", "#5fa8e0", "#f2bc52", "#6cac4c"]; o.seats = 20
		"bumper":
			k.paint("#565a78", 15).box(Vector3(0, 0.05, -0.05), Vector3(3.62, 0.06, 2.55)); for s in [-1, 1]: k.paint(b, 26).box(Vector3(s * 1.80, 0.05, -0.05), Vector3(0.10, 0.22, 2.6))
			k.paint(b, 26).box(Vector3(0, 0.05, -1.32), Vector3(3.6, 0.22, 0.10)).box(Vector3(0, 0.05, 1.20), Vector3(1.8, 0.20, 0.08))
			for q in [[-1.8, -1.32], [1.8, -1.32], [-1.8, 1.18], [1.8, 1.18]]: k.paint(CREAM, 5).cyl(Vector3(q[0], 0.05, q[1]), 0.06, 0.06, 1.45, 6)
			k.paint(a).box(Vector3(0, 1.48, 1.18), Vector3(3.8, 0.24, 0.10)).box(Vector3(0, 1.48, -1.32), Vector3(3.8, 0.24, 0.10)).box(Vector3(-1.8, 1.48, -0.07), Vector3(0.10, 0.24, 2.5)).box(Vector3(1.8, 1.48, -0.07), Vector3(0.10, 0.24, 2.5)); for i in 15: k.paint(["#ffe27a", "#ff9a8a", "#a5eedb"][i % 3], 0, 1.0).ball(Vector3(-1.75 + i * 0.25, 1.60, 1.24), 0.05, 2, 6)
			k.paint(DARK, 0); for i in 6: k.beam(Vector3(-1.5 + i * 0.6, 1.70, -1.32), Vector3(-1.5 + i * 0.6, 1.70, 1.18), 0.012, 3)
			k.paint(b, 0, 0.3).box(Vector3(0, 1.72, 1.18), Vector3(1.5, 0.38, 0.06)); k.paint(a).ball(Vector3(-0.4, 1.91, 1.22), 0.12, 3, 7).ball(Vector3(0.0, 1.91, 1.22), 0.12, 3, 7).ball(Vector3(0.4, 1.91, 1.22), 0.12, 3, 7)
			var m := Kit.new(); m.paint(INK).cyl(Vector3.ZERO, 0.24, 0.24, 0.07, 9); m.paint("#ffffff").push(Transform3D(Basis.from_scale(Vector3(0.85, 1, 1.12)), Vector3.ZERO)); m.cyl(Vector3(0, 0.07, 0), 0.23, 0.20, 0.11, 9, true, false); m.ring(Vector3(0, 0.16, 0), 0.12, 0.21, 9, 0.03); m.pop(); m.paint("#4a4a5c").ring(Vector3(0, 0.10, 0), 0.0, 0.15, 8); m.paint(STEEL).beam(Vector3(0, 0.1, -0.20), Vector3(0, 1.55, -0.20), 0.01, 3); m.paint("#ffe9a8", 0, 1.0).box(Vector3(0, 0.12, 0.23), Vector3(0.14, 0.05, 0.03)); parts.append({ kit = m, n = 7 }); o.tint = ["#e2574f", "#5fa8e0", "#f2bc52", "#6cac4c", "#d1568e", "#a58ad0", "#fff6e2"]; o.seats = 14
		"galleon":
			for z in [-0.62, 0.62]: for s in [-1, 1]: k.paint(b).beam(Vector3(s * 1.35, 0.05, z * 1.12), Vector3(0, 3.0, z * 0.80), 0.075, 5); k.paint(DARK, 11).box(Vector3(s * 1.35, 0.05, z * 1.12), Vector3(0.30, 0.12, 0.22))
			k.paint(GOLD).beam(Vector3(0, 3.0, -0.58), Vector3(0, 3.0, 0.58), 0.09, 7).ball(Vector3(0, 3.0, 0.60), 0.15, 3, 8).ball(Vector3(0, 3.0, -0.60), 0.15, 3, 8); k.paint(WATER, 24).box(Vector3(0, 0.05, 0), Vector3(3.3, 0.02, 1.0)); k.paint(WOOD, 2).box(Vector3(0, 0.05, 0.72), Vector3(3.6, 0.24, 0.30))
			var m := Kit.new(); var hull := PackedVector2Array([Vector2(-1.72, -1.78), Vector2(-1.25, -2.30), Vector2(-0.6, -2.52), Vector2(0.6, -2.52), Vector2(1.25, -2.30), Vector2(1.85, -1.66), Vector2(1.55, -1.78), Vector2(1.0, -2.02), Vector2(-1.0, -2.02), Vector2(-1.45, -1.86)]); m.paint(a, 2).slab(hull, -0.40, 0.40); m.paint(b).beam(Vector3(-1.0, -2.0, 0.41), Vector3(1.0, -2.0, 0.41), 0.035, 4).beam(Vector3(1.0, -2.0, 0.41), Vector3(1.8, -1.68, 0.41), 0.035, 4).beam(Vector3(-1.0, -2.0, 0.41), Vector3(-1.68, -1.79, 0.41), 0.035, 4)
			m.paint(GOLD).ball(Vector3(1.90, -1.56, 0), 0.14, 4, 7).beam(Vector3(1.80, -1.70, 0), Vector3(1.95, -1.50, 0), 0.08, 5); m.paint(a.lightened(0.15), 3).box(Vector3(-1.52, -1.80, 0), Vector3(0.34, 0.26, 0.72)); m.paint("#ffe27a", 0, 0.8).box(Vector3(-1.70, -1.72, 0), Vector3(0.02, 0.12, 0.44)); m.paint(CREAM); for s in [-1, 1]: m.beam(Vector3(-0.85, -2.05, s * 0.40), Vector3(0, 0, s * 0.42), 0.04, 4).beam(Vector3(0.85, -2.05, s * 0.40), Vector3(0, 0, s * 0.42), 0.04, 4)
			m.paint(WOOD, 9).beam(Vector3(0, -2.05, 0), Vector3(0, -0.35, 0), 0.05, 5); m.paint(CREAM, 6); Props._sheet(m, Vector3(-0.03, -1.5, -0.33), Vector3(0.12, -1.5, 0.33), Vector3(0.05, -0.65, 0.28), Vector3(-0.05, -0.65, -0.28)); parts.append({ kit = m, n = 1 }); o.seats = 24
		"kraken":
			k.paint(b, 24).cyl(Vector3(0, 0.05, 0), 1.86, 1.86, 0.06, 20); k.paint(b.darkened(0.25)).cyl(Vector3(0, 0.1, 0), 0.62, 0.50, 0.24, 12); var m := Kit.new(); m.paint(a).ball(Vector3(0, 0.95, 0), 0.52, 7, 12, 1.15); m.paint(a.lightened(0.2)); for i in 7: var t := i * 2.4; m.ball(Vector3(cos(t) * 0.33, 1.22 + (i % 3) * 0.08, sin(t) * 0.33), 0.10, 2, 6)
			for s in [-1, 1]: m.paint(CREAM).ball(Vector3(s * 0.20, 0.98, 0.42), 0.17, 4, 8); m.paint(INK).ball(Vector3(s * 0.20, 0.98, 0.54), 0.085, 3, 7)
			m.paint(INK).box(Vector3(0, 0.70, 0.46), Vector3(0.24, 0.04, 0.05)); parts.append({ kit = m, n = 1 }); var h := Kit.new(); h.paint(a); var last := Vector3(0.36, 0, 0); for i in 6: var x := 0.36 + (i + 1) * 0.165; var q := Vector3(x, sin((i + 1) * 0.62) * 0.13, 0); h.paint(a if i % 2 == 0 else a.lightened(0.14)).beam(last, q, 0.095 - i * 0.008, 6, 0.088 - i * 0.008); last = q
			parts.append({ kit = h, n = 8 }); var c := Kit.new(); c.paint("#ffffff").cyl(Vector3(0, -0.10, 0), 0.17, 0.30, 0.22, 8, true, false); c.paint(INK).ring(Vector3(0, 0.02, 0), 0.0, 0.25, 8); c.paint("#ffffff").ring(Vector3(0, 0.11, 0), 0.25, 0.315, 8, 0.03); parts.append({ kit = c, n = 8 }); o.tint = ["#f2bc52", "#5fa8e0", "#e2574f", "#a9d97a"]; o.seats = 24
		"plummet":
			k.paint(b, 11).box(Vector3(0, 0.05, 0), Vector3(1.5, 0.16, 1.5)); k.paint(CREAM); for sx in [-1, 1]: for sz in [-1, 1]: k.beam(Vector3(sx * 0.19, 0.2, sz * 0.19), Vector3(sx * 0.19, 12.4, sz * 0.19), 0.035, 4)
			for i in 20: var y := 0.25 + i * 0.61; k.paint(a if i % 2 == 0 else Color(CREAM)); for s in [-1, 1]: k.beam(Vector3(-0.19, y, s * 0.19), Vector3(0.19, y + 0.6, s * 0.19), 0.018, 3).beam(Vector3(s * 0.19, y + 0.6, -0.19), Vector3(s * 0.19, y, 0.19), 0.018, 3); k.beam(Vector3(-0.19, y, s * 0.19), Vector3(0.19, y, s * 0.19), 0.018, 3).beam(Vector3(s * 0.19, y, -0.19), Vector3(s * 0.19, y, 0.19), 0.018, 3)
			k.paint(a).box(Vector3(0, 12.35, 0), Vector3(0.75, 0.32, 0.75)); k.paint("#ffe27a", 0, 1.0); for i in 4: k.box(Vector3([0.38, -0.38, 0, 0][i], 12.44, [0, 0, 0.38, -0.38][i]), Vector3(0.05 if i < 2 else 0.6, 0.12, 0.6 if i < 2 else 0.05))
			k.paint(b).hip(Vector3(0, 12.67, 0), Vector3(0.85, 0.35, 0.85)); k.paint("#e2574f", 0, 1.0).ball(Vector3(0, 13.08, 0), 0.07, 2, 6)
			var m := Kit.new(); m.paint(a).box(Vector3(0, 0.0, 0), Vector3(0.66, 0.42, 0.66)); m.paint(b).box(Vector3(0, 0.42, 0), Vector3(0.74, 0.07, 0.74)).box(Vector3(0, -0.04, 0), Vector3(0.72, 0.05, 0.72)); m.paint(INK); for i in 12: var t := _square(i, 0.43); m.push(t); m.box(Vector3(0, 0.05, 0.02), Vector3(0.16, 0.05, 0.16)).box(Vector3(0, 0.10, -0.05), Vector3(0.16, 0.27, 0.04)); m.pop()
			parts.append({ kit = m, n = 1 }); o.seats = 12
		"tray":
			for s in [-1, 1]: k.paint(b).beam(Vector3(s * 1.78, 0.05, -0.55), Vector3(s * 1.78, 2.05, 0), 0.08, 5).beam(Vector3(s * 1.78, 0.05, 0.45), Vector3(s * 1.78, 2.05, 0), 0.08, 5); k.paint(DARK, 11).box(Vector3(s * 1.78, 0.05, 0), Vector3(0.32, 0.14, 1.35)); k.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 1.78 + 0.12, 2.05, 0))); k.paint(GOLD).cyl(Vector3.ZERO, 0.20, 0.20, 0.24, 9); k.pop()
			k.paint(WATER, 24).box(Vector3(0, 0.05, 0), Vector3(3.0, 0.02, 1.2)); var m := Kit.new(); m.paint(b).box(Vector3(0, -1.42, 0), Vector3(0.12, 2.1, 0.20)); m.paint(DARK, 26).box(Vector3(0, 0.62, 0), Vector3(0.20, 0.42, 0.42)); m.paint(GOLD).ball(Vector3(0, 0, 0), 0.13, 3, 7); parts.append({ kit = m, n = 2 })
			var c := Kit.new(); c.paint(a).box(Vector3(0, -0.20, 0), Vector3(2.9, 0.12, 0.72)).box(Vector3(0, -0.12, 0), Vector3(2.9, 0.42, 0.10)); c.paint(b).box(Vector3(-1.40, -0.20, 0), Vector3(0.12, 0.50, 0.78)).box(Vector3(1.40, -0.20, 0), Vector3(0.12, 0.50, 0.78)); c.paint(GOLD, 0, 0.5); for i in 9: c.box(Vector3(-1.2 + i * 0.3, -0.16, 0.365), Vector3(0.07, 0.05, 0.02)).box(Vector3(-1.2 + i * 0.3, -0.16, -0.365), Vector3(0.07, 0.05, 0.02))
			parts.append({ kit = c, n = 1 }); o.seats = 24
		"metronome":
			for z in [-1.0, 1.0]: for s in [-1, 1]: k.paint(CREAM).beam(Vector3(s * 1.75, 0.05, z * 1.08), Vector3(0, 4.45, z * 0.40), 0.085, 5); k.paint(a, 11).box(Vector3(s * 1.75, 0.05, z * 1.08), Vector3(0.36, 0.16, 0.30))
			k.paint(a).beam(Vector3(0, 4.45, -0.52), Vector3(0, 4.45, 0.52), 0.17, 8); k.paint(b).ball(Vector3(0, 4.45, 0.55), 0.22, 4, 9).ball(Vector3(0, 4.45, -0.55), 0.22, 4, 9); k.paint(DARK, 15).cyl(Vector3(0, 0.05, 0), 1.05, 1.05, 0.10, 14); var m := Kit.new(); m.paint(a).beam(Vector3(0, 0, 0), Vector3(0, -2.95, 0), 0.10, 6); m.paint(CREAM, 5).beam(Vector3(0, -0.6, 0), Vector3(0, -2.5, 0), 0.118, 6); m.paint(b).box(Vector3(0, 0.1, 0), Vector3(0.42, 0.55, 0.34)); parts.append({ kit = m, n = 1 })
			var c := Kit.new(); c.paint(b).cyl(Vector3(0, -0.10, 0), 0.30, 0.24, 0.26, 10); c.paint(CREAM); for i in 6: var t := TAU * i / 6.0; c.beam(Vector3(0, 0, 0), Vector3(cos(t) * 0.82, -0.05, sin(t) * 0.82), 0.04, 4)
			c.paint(b).ring(Vector3(0, -0.14, 0), 0.72, 0.88, 18, 0.14); c.paint(GOLD, 0, 0.8).ring(Vector3(0, -0.02, 0), 0.76, 0.84, 18, 0.03); c.paint(INK).ring(Vector3(0, -0.20, 0), 0.88, 1.06, 18, 0.07); parts.append({ kit = c, n = 1 }); o.seats = 28
		"slingshot":
			for s in [-1, 1]:
				var foot := Vector3(s * 1.08, 0.05, 0); var top := Vector3(s * 1.30, 8.2, 0); k.paint(DARK, 11).box(foot, Vector3(0.60, 0.30, 0.9)); for i in 8: k.paint(a if i % 2 == 0 else Color(CREAM)).beam(foot.lerp(top, i / 8.0), foot.lerp(top, (i + 1) / 8.0), 0.12 - i * 0.007, 6, 0.113 - i * 0.007)
				k.paint(b, 0, 1.0).ball(top + Vector3(0, 0.10, 0), 0.13, 3, 7); k.paint(CREAM).beam(foot + Vector3(0, 0.2, 0.42), foot.lerp(top, 0.24), 0.035, 4).beam(foot + Vector3(0, 0.2, -0.42), foot.lerp(top, 0.24), 0.035, 4)
			k.paint(b, 13).cyl(Vector3(0, 0.05, 0), 0.72, 0.72, 0.08, 12); var m := Kit.new(); m.paint(a).box(Vector3(0, -0.12, 0), Vector3(0.86, 0.10, 0.46)).box(Vector3(0, -0.02, 0), Vector3(0.86, 0.30, 0.07)); m.paint(b, 0, 0.5); for s in [-1, 1]: _arc(m, Vector3(s * 0.40, 0.10, 0), 0.0, 0, 1, 1, 0.01); m.beam(Vector3(s * 0.43, -0.10, -0.24), Vector3(s * 0.43, 0.42, 0), 0.025, 4).beam(Vector3(s * 0.43, -0.10, 0.24), Vector3(s * 0.43, 0.42, 0), 0.025, 4)
			m.paint(b, 0, 0.5).beam(Vector3(-0.43, 0.42, 0), Vector3(0.43, 0.42, 0), 0.025, 4); parts.append({ kit = m, n = 1 }); var r := Kit.new(); r.paint("#ffd35a").beam(Vector3.ZERO, Vector3(0, 1, 0), 0.02, 4); parts.append({ kit = r, n = 2 }); o.seats = 8
		"paddle":
			k.paint(WOOD, 2).box(Vector3(0, 0.05, 0), Vector3(1.8, 0.07, 1.7)); k.paint(CREAM, 3).box(Vector3(-0.38, 0.12, -0.35), Vector3(0.90, 0.68, 0.72)); k.paint(b, 4).gable(Vector3(-0.38, 0.80, -0.35), Vector3(1.10, 0.36, 0.94), CREAM); k.paint(INK).box(Vector3(-0.38, 0.12, 0.015), Vector3(0.26, 0.42, 0.02)); k.paint("#ffdf9a", 0, 0.4).box(Vector3(-0.66, 0.36, 0.015), Vector3(0.18, 0.20, 0.02))
			k.paint("#5fa8e0", 6).box(Vector3(0.52, 0.12, -0.30), Vector3(0.10, 0.44, 0.10)); k.paint(CREAM).ring(Vector3(0.52, 0.56, -0.30), 0.09, 0.19, 9, 0.05); k.paint(b); for i in 2: k.beam(Vector3(0.75, 0.12, -0.6 + i * 0.12), Vector3(0.80, 0.80, -0.72 + i * 0.12), 0.02, 4)
			var m := Kit.new(); m.push(Transform3D(Basis.from_scale(Vector3(0.80, 1, 1.25)), Vector3.ZERO)); m.paint(a).ball(Vector3(0, 0.08, 0), 0.30, 4, 9, 0.55); m.pop(); m.paint(a).beam(Vector3(0, 0.14, 0.26), Vector3(0, 0.42, 0.33), 0.06, 6, 0.045).beam(Vector3(0, 0.42, 0.33), Vector3(0, 0.52, 0.40), 0.05, 6).ball(Vector3(0, 0.53, 0.42), 0.075, 3, 7); m.paint("#e8a33a").beam(Vector3(0, 0.52, 0.47), Vector3(0, 0.49, 0.58), 0.035, 4, 0.01); m.paint(INK).ball(Vector3(-0.055, 0.56, 0.45), 0.018, 2, 4).ball(Vector3(0.055, 0.56, 0.45), 0.018, 2, 4)
			m.paint(a.darkened(0.08)).ball(Vector3(-0.20, 0.20, -0.08), 0.15, 3, 7, 0.7).ball(Vector3(0.20, 0.20, -0.08), 0.15, 3, 7, 0.7); m.paint(b).box(Vector3(0, 0.16, -0.02), Vector3(0.26, 0.05, 0.24)); parts.append({ kit = m, n = 6 }); o.seats = 12
		"splashpad":
			k.paint("#8fd4e4", 12).box(Vector3(0, 0.05, -0.05), Vector3(2.8, 0.03, 2.6)); k.paint(b).box(Vector3(0, 0.05, -1.34), Vector3(2.8, 0.09, 0.08)).box(Vector3(-1.38, 0.05, -0.05), Vector3(0.08, 0.09, 2.6)).box(Vector3(1.38, 0.05, -0.05), Vector3(0.08, 0.09, 2.6))
			k.push(Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.55, 0.05, -0.55))); k.push(Transform3D(Basis.from_scale(Vector3(0.8, 0.8, 1.2)), Vector3.ZERO)); k.paint(a).ball(Vector3(0, 0.20, 0), 0.42, 5, 10, 0.85, 0.0, 0.62); k.pop(); k.paint(CREAM).ball(Vector3(0, 0.12, 0.20), 0.29, 3, 8, 0.6); k.paint(INK).ball(Vector3(-0.205, 0.30, 0.30), 0.045, 2, 6).ball(Vector3(0.205, 0.30, 0.30), 0.045, 2, 6); k.paint(a).beam(Vector3(0, 0.25, -0.45), Vector3(0, 0.46, -0.68), 0.09, 5, 0.05).box(Vector3(0, 0.45, -0.72), Vector3(0.44, 0.05, 0.17)); k.pop()
			k.paint(CREAM, 5).cyl(Vector3(0.80, 0.05, -0.70), 0.06, 0.06, 1.0, 6); k.paint("#e2574f", 17).ball(Vector3(0.80, 0.98, -0.70), 0.46, 4, 11, 0.5, 0.0, 0.5); k.paint(CREAM).beam(Vector3(0.25, 0.05, 0.75), Vector3(0.25, 1.3, 0.75), 0.03, 4).beam(Vector3(0.95, 0.05, 0.75), Vector3(0.95, 1.3, 0.75), 0.03, 4).beam(Vector3(0.25, 1.28, 0.75), Vector3(0.95, 1.28, 0.75), 0.03, 4)
			var j := Kit.new(); j.paint("#e2fbfb", 0, 0.25).cyl(Vector3.ZERO, 0.03, 0.055, 1.0, 5); j.ball(Vector3(0, 1.0, 0), 0.10, 2, 6, 0.4); parts.append({ kit = j, n = 9 }); var c := Kit.new(); c.paint("#e8a33a", 14).cyl(Vector3(0, -0.24, 0), 0.13, 0.20, 0.30, 9, true, false); c.paint(WATER, 24, 0.1).ring(Vector3(0, 0.03, 0), 0.0, 0.18, 8); parts.append({ kit = c, n = 1 }); o.seats = 14
		"wavepool":
			k.paint("#c9ebe8", 12).box(Vector3(0, 0.05, -0.65), Vector3(5.6, 0.05, 3.4)); k.paint(CREAM, 12).box(Vector3(0, 0.05, -2.34), Vector3(5.8, 0.46, 0.16)).box(Vector3(-2.84, 0.05, -0.7), Vector3(0.14, 0.34, 3.2)).box(Vector3(2.84, 0.05, -0.7), Vector3(0.14, 0.34, 3.2)); k.paint(b, 10); k.quad(Vector3(-2.8, 0.05, 2.05), Vector3(2.8, 0.05, 2.05), Vector3(2.8, 0.42, 1.20), Vector3(-2.8, 0.42, 1.20)); k.quad(Vector3(-2.8, 0.42, 1.20), Vector3(2.8, 0.42, 1.20), Vector3(2.8, 0.10, 0.1), Vector3(-2.8, 0.10, 0.1)) if false else k.quad(Vector3(-2.8, 0.42, 1.20), Vector3(2.8, 0.42, 1.20), Vector3(2.8, 0.12, 0.15), Vector3(-2.8, 0.12, 0.15))
			k.paint(b, 10).quad(Vector3(2.8, 0.05, 2.05), Vector3(2.8, 0.05, 0.15), Vector3(2.8, 0.42, 1.2), Vector3(2.8, 0.42, 1.2)); k.paint(a, 11).box(Vector3(-1.9, 0.5, -2.30), Vector3(0.7, 0.62, 0.32)).box(Vector3(1.9, 0.5, -2.30), Vector3(0.7, 0.62, 0.32)).box(Vector3(0, 0.5, -2.30), Vector3(1.4, 0.92, 0.32)); k.paint(GOLD, 0, 0.4).ball(Vector3(0, 1.02, -2.12), 0.24, 4, 9); k.paint(INK).ring(Vector3(0, 0, 0), 0.0, 0.0, 3)
			for i: int in [0, 1, 4, 5]:
				var x := -2.2 + i * 0.88; k.paint(CREAM).beam(Vector3(x, 0.30, 1.42), Vector3(x, 0.98, 1.42), 0.018, 4); k.paint([Color("#e2574f"), a, Color("#f2bc52")][i % 3], 5).cyl(Vector3(x, 0.90, 1.42), 0.36, 0.0, 0.17, 8, false); k.paint([Color("#f2bc52"), Color("#e2574f"), a][i % 3], 6).box(Vector3(x + 0.26, 0.36, 1.32), Vector3(0.18, 0.05, 0.40))
			var m := Kit.new(); m.paint(WATER, 24, 0.05).quad(Vector3(-2.77, 0, 0.72), Vector3(2.77, 0, 0.72), Vector3(2.77, 0, -2.26), Vector3(-2.77, 0, -2.26)); parts.append({ kit = m, n = 1 }); var f := Kit.new(); f.paint("#eefcf8", 0, 0.2); f.push(Transform3D(Basis.from_scale(Vector3(1, 0.55, 1)), Vector3.ZERO)); f.beam(Vector3(-2.7, 0, 0), Vector3(2.7, 0, 0), 0.085, 6); f.pop(); f.paint("#7fd8dc", 24).box(Vector3(0, -0.03, -0.11), Vector3(5.4, 0.045, 0.18)); parts.append({ kit = f, n = 3 })
			var r := Kit.new(); r.paint("#ffffff", 0); for i in 8: var t := TAU * i / 8.0; var u := TAU * (i + 1) / 8.0; r.paint("#ffffff" if i % 2 == 0 else "#fff0d0").beam(Vector3(cos(t) * 0.13, 0, sin(t) * 0.13), Vector3(cos(u) * 0.13, 0, sin(u) * 0.13), 0.045, 5)
			parts.append({ kit = r, n = 24 }); o.tint = ["#e2574f", "#f2bc52", "#d1568e", "#6cac4c", "#a58ad0", "#e8843a"]; o.seats = 24
	return o

# ---- helpers for shapes that riders follow
static func _helix(q: float) -> Vector3: var a := -q * TAU * 2.35 + 1.2; var r := 0.68 + 0.06 * q; return Vector3(cos(a) * r, lerpf(2.92, 0.16, q), sin(a) * r)
static func _square(i: int, r: float) -> Transform3D: var side := i / 3; return Transform3D(Basis(Vector3.UP, side * PI * 0.5), Basis(Vector3.UP, side * PI * 0.5) * Vector3((i % 3 - 1) * 0.22, 0, r))
static var _mz := {}
static func _maze() -> Dictionary: # seven by seven, always the same
	if not _mz.is_empty(): return _mz
	var R := RandomNumberGenerator.new(); R.seed = 11; var n := 7; var s := 0.53; var open := {}; var seen := { Vector2i(0, 6): 1 }; var stack := [Vector2i(0, 6)]; var walk := [Vector2i(0, 6)]
	while not stack.is_empty():
		var c: Vector2i = stack[-1]; var go := []
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var q: Vector2i = c + d
			if q.x >= 0 and q.y >= 0 and q.x < n and q.y < n and not seen.has(q) and q != Vector2i(3, 3): go.append(q)
		if go.is_empty():
			stack.pop_back()
			if not stack.is_empty(): walk.append(stack[-1])
		else:
			var q: Vector2i = go[R.randi() % go.size()]; seen[q] = 1; open[[c, q]] = 1; open[[q, c]] = 1; stack.append(q); walk.append(q)
	var walls := []; var o := -n * s * 0.5
	for y in n:
		for x in n + 1: if not open.has([Vector2i(x - 1, y), Vector2i(x, y)]): walls.append([o + x * s, o + (y + 0.5) * s, 0.12, s + 0.12])
	for y in n + 1:
		for x in n:
			if (y == n and (x == 0 or x == n - 1)) or open.has([Vector2i(x, y - 1), Vector2i(x, y)]): continue
			walls.append([o + (x + 0.5) * s, o + y * s, s - 0.12, 0.12])
	var pts := PackedVector3Array(); for c in walk: pts.append(Vector3(o + (c.x + 0.5) * s, 0.06, o + (c.y + 0.5) * s))
	_mz = { walls = walls, walk = pts }; return _mz

## Total turns so far when speed rises, holds and falls again. 0..1 -> 0..1
static func ramp(u: float, r := 0.16) -> float:
	if u < r: return u * u / (2.0 * r) / (1.0 - r)
	if u > 1.0 - r: return 1.0 - (1.0 - u) * (1.0 - u) / (2.0 * r) / (1.0 - r)
	return (u - r * 0.5) / (1.0 - r)
static func push(u: float, r := 0.16) -> float: return clampf(minf(u, 1.0 - u) / r, 0.0, 1.0)   # how fast right now
static func _t(p: Vector3, b := Basis.IDENTITY) -> Transform3D: return Transform3D(b, p)
static func _y(a: float) -> Basis: return Basis(Vector3.UP, a)
static func _look(d: Vector3) -> Basis: return Basis(Vector3.UP, atan2(d.x, d.z))

# ---- where people sit on something that moves as one piece, seen from that piece. Always the same, so worked out once.
const HALF := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)) # half a turn
const TEES: PackedVector2Array = [Vector2(-1.5, -0.7), Vector2(-1.1, -0.6), Vector2(-0.4, -0.6), Vector2(0.7, -0.65), Vector2(1.4, -0.9), Vector2(-1.5, 0.5), Vector2(-1.2, 0.7), Vector2(-0.4, 0.4), Vector2(0.2, 0.6), Vector2(1.0, 0.5), Vector2(1.4, 0.3), Vector2(1.5, 0.75)]
static var _sits := {}
static func sits(id: String) -> Array[Transform3D]:
	if _sits.has(id): return _sits[id]
	var o: Array[Transform3D] = []
	match id:
		"cups": for j in 3: var e := TAU * j / 3.0; o.append(_t(Vector3(cos(e) * 0.17, 0.12, sin(e) * 0.17), _y(-e - PI * 0.5)))
		"kraken": for j in 3: var w := TAU * j / 3.0; o.append(_t(Vector3(cos(w) * 0.04, 0.07, sin(w) * 0.04), _y(PI * 0.5 - w))) # back to back, so that everybody sees something
		"galleon": for i in 24: var row := i / 3; o.append(_t(Vector3(-1.05 + row * 0.30, -1.94, (i % 3 - 1) * 0.22), _y(PI * 0.5 if row < 4 else -PI * 0.5)))
		"plummet": for i in 12: o.append(_t(Vector3(0, 0.11, 0)) * _square(i, 0.46))
		"tray": for i in 24: o.append(_t(Vector3(-1.18 + (i % 12) * 0.215, -0.08, 0.17 if i < 12 else -0.17), _y(0.0 if i < 12 else PI)))
		"metronome": for i in 28: var q := TAU * i / 28.0; o.append(_t(Vector3(cos(q) * 0.96, -0.13, sin(q) * 0.96), _y(PI * 0.5 - q)))
		"slingshot": for i in 8: o.append(_t(Vector3((i % 4 - 1.5) * 0.19, -0.02, 0.12 if i < 4 else -0.12), _y(0.0 if i < 4 else PI)))
	_sits[id] = o; return o

## A place to look from where nobody is seen sitting, or while everybody still waits. lead: where the first part of the ride is now.
static func perch(id: String, i: int, lead: Transform3D) -> Transform3D:
	match id:
		"tower":
			var q := _y(i * PI * 0.5 + 0.2)
			return lead * _t(q * Vector3(0, 0.065, 0.50), q)
		"lookout": return _t(_helix(0.0) + Vector3(0, 0.02, 0), _look(_helix(0.02) - _helix(0.0)))
	return _t(Vector3(0, 1, 0))

## Puts every moving part in its place. This runs for every ride on screen in every frame: seats come last, and only those that somebody sits on (the first v.wanted).
static func pose(v: RideView, id: String, u: float, go: bool, t: float) -> void:
	if not go: u = 0.0
	var n := v.wanted
	match id:
		"castle":
			for i in n: v.seat(i, Transform3D(Basis(Vector3.UP, i * 1.3 + t * 0.5), Vector3((i % 4 - 1.5) * 0.36, 0.34 + absf(sin(t * 5.2 + i * 1.7)) * (0.42 if go else 0.05), -0.38 + (i / 4) * 0.52)), go)
		"carousel":
			var a := -ramp(u) * TAU * 5.0; v.put(0, 0, _t(Vector3.ZERO, _y(-a)))
			for i in 16:
				var at := Finery.place(i); var q := a + at.x; var r := at.y
				var x := Transform3D(Basis(Vector3.UP, PI - q), Vector3(cos(q) * r, 0.16 + (sin(a * 2.4 + i * 2.1) * 0.09 + 0.05 if go else 0.05), sin(q) * r)); v.put(1, i, x)
				if i < n: v.seat(i, x.translated_local(Vector3(0, 0.385, -0.105)), false)
		"lookout":
			for i in n:
				var q := u * 2.0 - i * 0.12
				if go and q > 0.0 and q < 2.0: q = fposmod(q, 1.0); var p := _helix(q); v.seat(i, Transform3D(_look(_helix(q + 0.02) - p), p + Vector3(0, 0.02, 0)), q > 0.2)
				else: v.seat(i, _t(Vector3(0, -90, 0)), false)
		"cups":
			var a := ramp(u) * TAU * 4.0; v.put(0, 0, _t(Vector3.ZERO, _y(a))); var up := push(u) > 0.9; var three := sits(id)
			for i in 6:
				var q := -a + TAU * i / 6.0; var c := Transform3D(Basis(Vector3.UP, a * (2.6 if i % 2 == 0 else -2.2) + i), Vector3(cos(q) * 0.84, 0.16, sin(q) * 0.84)); v.put(1, i, c)
				for j in range(i * 3, mini(n, i * 3 + 3)): v.seat(j, c * three[j % 3], up)
		"wheel":
			var a := -ramp(u, 0.08) * TAU * 2.0; v.put(0, 0, _t(Vector3(0, 2.75, 0), Basis(Vector3.BACK, a)))
			for i in 12:
				var q := a + TAU * i / 12.0; var x := Transform3D(Basis(Vector3.BACK, sin(t * 1.3 + i) * 0.05), Vector3(cos(q) * 2.2, 2.75 + sin(q) * 2.2, 0)); v.put(1, i, x)
				if i * 2 < n: v.seat(i * 2, x.translated_local(Vector3(-0.09, -0.38, 0)), false)
				if i * 2 + 1 < n: v.seat(i * 2 + 1, x.translated_local(Vector3(0.09, -0.38, 0)), false)
		"maze":
			if n > 0:
				var w: PackedVector3Array = _maze().walk; var m := w.size()
				for i in n: var q := fposmod(t * 0.55 * (1.0 if i % 3 else 0.7) + i * m / 14.0, m); var k := int(q); var p := w[k]; var e := w[(k + 1) % m]; v.seat(i, Transform3D(_look(e - p), p.lerp(e, q - k) + Vector3(0, 0.12, 0)), false)
		"golf":
			v.put(0, 0, _t(Vector3(0.15, 0.86, -0.62), Basis(Vector3.BACK, t * 0.9)))
			for i in n: v.seat(i, Transform3D(Basis(Vector3.UP, i * 1.9 + sin(t * 1.1 + i) * 0.5), Vector3(TEES[i].x, 0.24, TEES[i].y)), false)
		"tower":
			var y := 0.75 + (smoothstep(0.05, 0.38, u) - smoothstep(0.66, 0.96, u)) * 10.2; v.put(0, 0, _t(Vector3(0, y, 0), _y(smoothstep(0.1, 0.9, u) * TAU * 1.5)))
		"manor":
			for i in 6: var a := t * (0.7 + i * 0.08) + i; var r := 0.8 + (i % 3) * 0.35; v.put(0, i, Transform3D(Basis(Vector3.UP, -a).scaled_local(Vector3(1, 1.0 + sin(t * 14 + i * 2) * 1.6, 1)), Vector3(0.8 + cos(a) * r, 2.5 + sin(t * 1.3 + i * 2) * 0.35 + (i % 2) * 0.4, -0.4 + sin(a) * r)))
			var g := fmod(t * 0.16, 1.0); var up := smoothstep(0.0, 0.12, g) - smoothstep(0.35, 0.47, g); v.put(1, 0, _t(Vector3(-0.15, 1.1 + up * 1.35, -0.35), _y(sin(t * 2.0) * 0.5)) if up > 0.02 else _t(Vector3(0, -90, 0)))
		"swings":
			var a := ramp(u) * TAU * 6.5; var s := push(u, 0.25); var up := smoothstep(0, 1, s); var tip := Basis(Vector3(cos(t * 0.9), 0, sin(t * 0.9)), 0.12 * up); var c := Vector3(0, 2.10 + up * 0.42, 0); v.put(0, 0, _t(c, tip * _y(a))); var th := s * s * 0.74
			for i in 20:
				var q := a + (TAU * i / 13.0 if i < 13 else TAU * (i - 13) / 7.0 + 0.2); var arm := tip * Basis(Vector3.UP, q)
				var x := Transform3D(arm * Basis(Vector3.BACK, th + sin(t * 2.0 + i) * 0.03) * HALF, c + arm * Vector3(1.02 if i < 13 else 0.62, 0.16, 0)); v.put(1, i, x)
				if i < n: v.seat(i, Transform3D(x.basis, x.origin - x.basis.y), s > 0.8)
		"bumper":
			for i in 7:
				var f := (t * (0.55 + i * 0.045) if go else 0.0) + i * 2.3; var b := Basis(Vector3.UP, atan2(cos(f * 1.31 + i) * 1.31 * 1.42, cos(f * 0.97 + i * 1.9) * 0.97 * 0.93))
				if go: b *= Basis(Vector3.RIGHT, sin(f * 7.0) * 0.03)
				var x := Transform3D(b, Vector3(sin(f * 1.31 + i) * 1.42, 0.11, sin(f * 0.97 + i * 1.9) * 0.93 - 0.06)); v.put(0, i, x)
				if i * 2 < n: v.seat(i * 2, x.translated_local(Vector3(-0.07, 0.12, -0.02)), false)
				if i * 2 + 1 < n: v.seat(i * 2 + 1, x.translated_local(Vector3(0.07, 0.12, -0.02)), false)
		"galleon":
			var a := sin(u * TAU * 8.0) * 1.18 * push(u, 0.42); var x := _t(Vector3(0, 3.0, 0), Basis(Vector3.BACK, a)); v.put(0, 0, x); v.carry(x, sits(id), absf(a) > 0.6)
		"kraken":
			var a := ramp(u) * TAU * 5.0; var s := push(u); v.put(0, 0, _t(Vector3(0, sin(t * 2) * 0.03, 0), _y(sin(t * 0.7) * 0.4))); var three := sits(id); var c := Vector3(0, 0.42, 0)
			for i in 8:
				var b := Basis(Vector3.UP, a + TAU * i / 8.0) * Basis(Vector3.BACK, 0.15 + s * (0.42 + sin(a * 1.7 + i * 1.57) * 0.34)); v.put(1, i, Transform3D(b, c)); var pod := Transform3D(Basis(Vector3.UP, a * 2.6 + i), c + b.x * 1.40); v.put(2, i, pod)
				for j in range(i * 3, mini(n, i * 3 + 3)): v.seat(j, pod * three[j % 3], s > 0.9)
		"plummet":
			var y := 0.35; if u < 0.55: y += smoothstep(0.02, 0.55, u) * 11.1
			elif u < 0.68: y += 11.1
			else: var q := (u - 0.68) / 0.09; y += maxf(1.6, 11.1 - q * q * 9.5) if q < 1.0 else 1.6 * (1.0 - smoothstep(0.77, 0.97, u)) + sin((u - 0.77) * 90.0) * 0.18 * (1.0 - smoothstep(0.77, 0.85, u))
			var x := _t(Vector3(0, y, 0)); v.put(0, 0, x); v.carry(x, sits(id), u > 0.6 and u < 0.8)
		"tray":
			var s := push(u, 0.10); var a := sin(u * TAU * 1.0) * 2.4 + ramp(u) * TAU * 3.0; var turn := sin(u * TAU * 2.5) * 2.6 * s + (ramp(u) * TAU * 2.0); var c := Vector3(0, 2.05, 0); if not go: a = 0.0; turn = 0.0
			for i in 2: v.put(0, i, _t(Vector3([-1.62, 1.62][i], c.y, 0), Basis(Vector3.RIGHT, a)))
			var x := _t(c + Basis(Vector3.RIGHT, a) * Vector3(0, -1.36, 0), Basis(Vector3.RIGHT, turn)); v.put(1, 0, x); v.carry(x, sits(id), s > 0.9)
		"metronome":
			var a := sin(u * TAU * 7.0) * 1.42 * push(u, 0.40); var x := _t(Vector3(0, 4.45, 0), Basis(Vector3.BACK, a)); v.put(0, 0, x); var r := x * _t(Vector3(0, -2.95, 0), _y(ramp(u) * TAU * 6.0)); v.put(1, 0, r); v.carry(r, sits(id), absf(a) > 0.8)
		"slingshot":
			var y := 0.42; if u > 0.12: var q := (u - 0.12) / 0.80; y = 4.6 + (cos(q * TAU * 4.0) * -4.18) * pow(1.0 - clampf(q, 0, 1), 0.9) - smoothstep(0.55, 1.0, q) * 4.18
			var x := _t(Vector3(0, maxf(0.42, y), 0), Basis(Vector3.RIGHT, sin(u * 40.0) * 0.5 * push(u, 0.3) if u > 0.12 else 0.0)); v.put(0, 0, x)
			for i in 2: var top := Vector3([-1.29, 1.29][i], 8.1, 0); var e := x * Vector3([-0.43, 0.43][i], 0.40, 0); var d := top - e; v.put(1, i, _t(e, Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1))))
			v.carry(x, sits(id), go)
		"splashpad":
			for i in 9: v.put(0, i, Transform3D(Basis.from_scale(Vector3(1, maxf(0.02, sin(t * 1.4 + i * 2.2) * 0.75) if go else 0.12, 1)), Vector3(-0.1 + (i % 3) * 0.42, 0.07, -0.35 + (i / 3) * 0.42) if i < 8 else Vector3(-0.55, 0.42, -0.55)))
			var q := fmod(t * 0.14, 1.0); v.put(1, 0, _t(Vector3(0.6, 1.12, 0.75), Basis(Vector3.RIGHT, smoothstep(0.80, 0.88, q) * 2.1 * (1.0 - smoothstep(0.94, 1.0, q)))))
			for i in n: var f := t * (0.5 + (i % 5) * 0.08) + i * 1.7; v.seat(i, Transform3D(Basis(Vector3.UP, f + PI * 0.5), Vector3(sin(f) * 1.15, 0.19 + absf(sin(t * 6.0 + i)) * 0.06, cos(f * 0.83 + i) * 1.0)), i % 3 == 0)
		"wavepool":
			var big := push(u, 0.2) if go else 0.15; v.put(0, 0, _t(Vector3(0, 0.30 + sin(t * 1.5) * 0.02, 0))); var crest := PackedFloat32Array()
			for i in 3: var q := fmod(t * 0.20 + i / 3.0, 1.0); crest.append(-2.0 + q * 2.65); v.put(1, i, _t(Vector3(0, 0.31 + sin(q * PI) * 0.12 * big, crest[i]), Basis.from_scale(Vector3(1, 0.4 + big * 1.4 * sin(q * PI), 0.6 + big))))
			var a := crest[0]; var b := crest[1]; var c := crest[2]
			for i in 24:
				var z := -1.85 + (i / 8) * 0.72 + cos(i * 2.3) * 0.15; var h := (maxf(0.0, 1.0 - absf(z - a) * 3.2) + maxf(0.0, 1.0 - absf(z - b) * 3.2) + maxf(0.0, 1.0 - absf(z - c) * 3.2)) * 0.16 * big
				var x := Transform3D(Basis(Vector3.UP, i * 1.1 + t * 0.15), Vector3(-2.3 + (i % 8) * 0.66 + sin(i * 3.1) * 0.15 + sin(t * 0.5 + i) * 0.08, 0.31 + h, z)); v.put(2, i, x)
				if i < n: x.origin.y -= 0.02; v.seat(i, x, h > 0.08)
