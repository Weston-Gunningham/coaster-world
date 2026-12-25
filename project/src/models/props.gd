class_name Props
extends RefCounted
## Scenery you can place. Each is a small model standing at 0,0,0. Things along an edge run along x with the edge at z = 0.

static var _cache := {}
static func make(id: String, tint := "") -> Kit:
	var key := id + tint + Kit.tag()
	if _cache.has(key): return _cache[key]
	var s: Dictionary = Catalog.SCENERY[id]; var k := Kit.new()
	if s.has("plant"): k.add(Nature.plant(int(s.plant), 0), Transform3D(Basis.from_scale(Vector3.ONE * 1.12), Vector3.ZERO))
	else: _build(k, id, Color(tint) if tint != "" else Color(str(s.cols[0])) if s.has("cols") else Color.WHITE)
	_cache[key] = k; return k

const WOOD := "#9a6b45"; const STONE := "#a9a3b2"; const GOLD := "#f2bc52"; const CREAM := "#fff6e2"; const INK := "#3a3550"; const LEAF := "#5a9e4a"; const WATER := "#4cc0cc"
static func _post(k: Kit, x: float, z: float, h: float, r := 0.03) -> void: k.beam(Vector3(x, 0, z), Vector3(x, h, z), r, 4)

## A thin cloth seen from both sides.
static func _sheet(k: Kit, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void: k.quad(a, b, d, e); k.quad(b, a, e, d)
static func _build(k: Kit, id: String, c: Color) -> void:
	match id:
		"tulips":
			k.paint("#7a5138", 10).box(Vector3.ZERO, Vector3(0.94, 0.07, 0.94)); k.paint(LEAF, 22, 0.0, 0.2).box(Vector3(0, 0.07, 0), Vector3(0.86, 0.06, 0.86))
			for i in 25: var x := (i % 5 - 2) * 0.175; var z := (i / 5 - 2) * 0.175; k.paint(c if (i + i / 5) % 2 == 0 else c.lerp(Color(CREAM), 0.55), 0, 0.0, 0.35).box(Vector3(x, 0.15 + (i * 7 % 3) * 0.02, z), Vector3(0.09, 0.09, 0.09))
		"rosebush":
			k.paint("#4c8a4c", 7).box(Vector3(0, 0, 0), Vector3(0.98, 0.30, 0.17))
			for i in 9: k.paint(c if i % 3 else c.lightened(0.35)).box(Vector3(-0.43 + i * 0.107, 0.10 + (i * 5 % 4) * 0.055, 0.075 if i % 2 else -0.075), Vector3(0.075, 0.075, 0.075)).box(Vector3(-0.40 + i * 0.1, 0.27, (i % 3 - 1) * 0.04), Vector3(0.07, 0.06, 0.07))
		"hedge": k.paint("#5a9a4c", 7).box(Vector3.ZERO, Vector3(1.0, 0.34, 0.18)); k.paint("#76b356", 7).box(Vector3(0, 0.34, 0), Vector3(0.98, 0.03, 0.14))
		"topiary":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.9, 0.05, 0.9)); k.paint("#58994c", 7).ball(Vector3(-0.10, 0.40, 0), 0.30, 5, 8); k.paint("#76b356", 7).ball(Vector3(-0.10, 0.42, 0.20), 0.15, 3, 7).ball(Vector3(-0.10, 0.42, -0.20), 0.15, 3, 7)
			k.paint("#69a852", 7).box(Vector3(0.02, 0.05, 0), Vector3(0.78, 0.14, 0.22)).ball(Vector3(0.34, 0.28, 0), 0.13, 4, 7); k.beam(Vector3(0.38, 0.36, 0.06), Vector3(0.44, 0.56, 0.09), 0.02).beam(Vector3(0.38, 0.36, -0.06), Vector3(0.44, 0.56, -0.09), 0.02); k.paint(CREAM).ball(Vector3(0.44, 0.58, 0.09), 0.04, 2, 5).ball(Vector3(0.44, 0.58, -0.09), 0.04, 2, 5)
		"fountain":
			k.paint("#c9c2cf", 11).ring(Vector3.ZERO, 0.38, 0.47, 12, 0.17); k.paint(WATER, 24, 0.1).ring(Vector3(0, 0.12, 0), 0.0, 0.39, 12); k.paint("#b7b0c0", 10).cyl(Vector3.ZERO, 0.09, 0.07, 0.42, 7); k.paint("#c9c2cf").cyl(Vector3(0, 0.40, 0), 0.07, 0.22, 0.07, 9); k.paint(WATER, 24, 0.1).ring(Vector3(0, 0.475, 0), 0.0, 0.19, 9)
			k.paint("#d6f3f0", 0, 0.15, 0.25).cyl(Vector3(0, 0.46, 0), 0.05, 0.02, 0.26, 5); for i in 6: var a := TAU * i / 6.0; k.beam(Vector3(cos(a) * 0.17, 0.48, sin(a) * 0.17), Vector3(cos(a) * 0.27, 0.13, sin(a) * 0.27), 0.018, 3)
		"pond":
			k.paint(WATER, 24).ring(Vector3(0, 0.03, 0), 0.0, 0.42, 10)
			for i in 10: var a := TAU * i / 10.0 + 0.2; k.paint([STONE, "#8f8a9c", "#bdb6c4"][i % 3], 10).ball(Vector3(cos(a) * 0.42, 0.03, sin(a) * 0.42), 0.085 + (i % 3) * 0.015, 2, 5, 0.7)
			k.paint("#69a852"); for q in [[0.12, 0.1], [-0.15, 0.05], [0.0, -0.18], [-0.05, 0.24]]: k.ring(Vector3(q[0], 0.045, q[1]), 0.0, 0.085, 6)
			k.paint("#ffbfd2").ball(Vector3(0.12, 0.08, 0.1), 0.05, 2, 5); k.add(Nature.plant(Biome.REED, 1), Transform3D(Basis.from_scale(Vector3.ONE * 0.9), Vector3(-0.26, 0, -0.24)))
		"gazebo":
			k.paint("#e6d3b3", 2).cyl(Vector3.ZERO, 0.47, 0.47, 0.10, 8, false); k.paint(CREAM); for i in 8: var a := TAU * i / 8.0; k.beam(Vector3(cos(a) * 0.42, 0.1, sin(a) * 0.42), Vector3(cos(a) * 0.42, 0.62, sin(a) * 0.42), 0.022)
			for i in 8: if i != 1: var a := TAU * i / 8.0; var b := TAU * (i + 1) / 8.0; k.beam(Vector3(cos(a) * 0.42, 0.26, sin(a) * 0.42), Vector3(cos(b) * 0.42, 0.26, sin(b) * 0.42), 0.014)
			k.paint(c, 5).cyl(Vector3(0, 0.60, 0), 0.52, 0.10, 0.30, 8, false); k.paint(CREAM).cyl(Vector3(0, 0.90, 0), 0.10, 0.09, 0.08, 6); k.paint(c).cyl(Vector3(0, 0.97, 0), 0.13, 0.0, 0.12, 8, false); k.paint(GOLD).ball(Vector3(0, 1.12, 0), 0.03, 2, 5)
		"fence":
			k.paint(c); for i in 6: k.box(Vector3(-0.42 + i * 0.168, 0, 0), Vector3(0.085, 0.26, 0.03))
			k.paint(c.darkened(0.12)).box(Vector3(0, 0.08, 0), Vector3(1.0, 0.035, 0.045)).box(Vector3(0, 0.18, 0), Vector3(1.0, 0.035, 0.045))
		"ropes":
			k.paint(WOOD, 9); for x in [-0.46, 0.0, 0.46]: k.cyl(Vector3(x, 0, 0), 0.04, 0.035, 0.30, 5)
			k.paint("#e6d3a3", 27); for x in [-0.46, 0.0]: k.beam(Vector3(x, 0.27, 0), Vector3(x + 0.23, 0.18, 0), 0.02).beam(Vector3(x + 0.23, 0.18, 0), Vector3(x + 0.46, 0.27, 0), 0.02)
		"brick": k.paint(c, 1).box(Vector3.ZERO, Vector3(1.0, 0.36, 0.11)); k.paint(c.lightened(0.35), 11).box(Vector3(0, 0.36, 0), Vector3(1.0, 0.05, 0.15))
		"arch":
			for i in 13:
				var a := PI * i / 12.0; var p := Vector3(-cos(a) * 0.45, 0.10 + sin(a) * 0.92, 0); k.paint([c, Color(CREAM), c.lightened(0.3)][i % 3], 0, 0.0, 0.1).ball(p, 0.095, 3, 6)
		"flag":
			k.paint("#d5d0da").cyl(Vector3.ZERO, 0.022, 0.016, 1.15, 5); k.paint(GOLD).ball(Vector3(0, 1.17, 0), 0.032, 2, 5); k.paint(STONE).cyl(Vector3.ZERO, 0.07, 0.05, 0.06, 6)
			for i in 4: var x0 := i * 0.10; k.paint(c if i % 2 == 0 else c.lightened(0.25), 0, 0.0, 0.25 * i); k.quad(Vector3(x0, 0.86, 0), Vector3(x0 + 0.1, 0.86, 0), Vector3(x0 + 0.1, 1.12, 0), Vector3(x0, 1.12, 0)); k.quad(Vector3(x0 + 0.1, 0.86, 0), Vector3(x0, 0.86, 0), Vector3(x0, 1.12, 0), Vector3(x0 + 0.1, 1.12, 0))
		"pinwheel":
			k.paint(CREAM, 25).cyl(Vector3.ZERO, 0.028, 0.022, 0.92, 5); k.push(Transform3D(Basis(Vector3.UP, 0.78), Vector3(0, 0.92, 0)))
			for i in 6: var a := TAU * i / 6.0; var b := a + 0.72; var p := Vector3(cos(a), sin(a), 0) * 0.34; var q := Vector3(cos(b), sin(b), 0) * 0.20; k.paint([c, Color(GOLD), Color(CREAM)][i % 3]); k.tri(Vector3(0, 0, 0.05), p + Vector3(0, 0, 0.03), q + Vector3(0, 0, 0.09)); k.tri(Vector3(0, 0, 0.05), q + Vector3(0, 0, 0.09), p + Vector3(0, 0, 0.03))
			k.paint(INK).ball(Vector3(0, 0, 0.07), 0.04, 2, 5).pop()
		"statue":
			k.paint("#c9c2cf", 11).box(Vector3.ZERO, Vector3(0.62, 0.12, 0.62)).box(Vector3(0, 0.12, 0), Vector3(0.44, 0.34, 0.44)); k.paint(GOLD).box(Vector3(0, 0.2, 0.225), Vector3(0.26, 0.14, 0.02))
			k.paint("#d9a441"); k.beam(Vector3(-0.06, 0.46, 0), Vector3(-0.06, 0.68, 0), 0.05, 5).beam(Vector3(0.06, 0.46, 0), Vector3(0.06, 0.68, 0), 0.05, 5).cyl(Vector3(0, 0.66, 0), 0.12, 0.13, 0.24, 7).ball(Vector3(0, 1.02, 0), 0.11, 4, 7); k.beam(Vector3(0.12, 0.86, 0), Vector3(0.30, 1.06, 0.06), 0.035, 5).beam(Vector3(-0.12, 0.86, 0), Vector3(-0.17, 0.68, 0.06), 0.035, 5); k.cyl(Vector3(0, 1.09, 0), 0.17, 0.17, 0.02, 8).cyl(Vector3(0, 1.1, 0), 0.10, 0.09, 0.15, 7)
		"gnome":
			k.paint("#3f86c9").cyl(Vector3.ZERO, 0.10, 0.07, 0.17, 7); k.paint("#f0b98c").ball(Vector3(0, 0.21, 0), 0.075, 3, 6); k.paint(CREAM).ball(Vector3(0, 0.165, 0.05), 0.06, 3, 6, 1.3); k.paint(c).cyl(Vector3(0, 0.24, 0), 0.085, 0.0, 0.22, 7); k.paint("#d99a6c").ball(Vector3(0, 0.215, 0.08), 0.022, 2, 4)
		"lolly":
			k.paint(CREAM).cyl(Vector3.ZERO, 0.025, 0.025, 0.62, 5); k.push(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 0.80, 0))); k.paint(c, 24).ball(Vector3.ZERO, 0.24, 5, 9); k.paint(c.darkened(0.15)).ring(Vector3(0, -0.02, 0), 0.235, 0.255, 10, 0.05); k.pop()
		"cane":
			k.paint("#e2574f", 5); var p := Vector3.ZERO; for i in 9: var q := Vector3(0, 0.62 * (i + 1) / 3.0, 0) if i < 3 else Vector3(0.13 - cos(PI * (i - 2) / 6.0) * 0.13, 0.62 + sin(PI * (i - 2) / 6.0) * 0.13, 0); k.paint(["#e2574f", CREAM][i % 2]).beam(p, q, 0.042, 6); p = q
		"cupcake":
			k.paint("#e8a33a", 14).cyl(Vector3.ZERO, 0.28, 0.38, 0.34, 10); k.paint(c, 24); k.ball(Vector3(0, 0.36, 0), 0.42, 4, 10, 0.5); k.paint(c.lightened(0.25), 24).ball(Vector3(0, 0.54, 0), 0.29, 4, 9, 0.6); k.paint(c, 24).ball(Vector3(0, 0.70, 0), 0.17, 3, 8, 0.7); k.paint("#d83a4a").ball(Vector3(0, 0.86, 0), 0.075, 3, 6)
			for i in 9: var a := i * 2.4; k.paint(["#3f86c9", GOLD, CREAM][i % 3]).box(Vector3(cos(a) * 0.31, 0.42 + (i % 3) * 0.05, sin(a) * 0.31), Vector3(0.05, 0.03, 0.03))
		"gumdrop":
			for q in [[0.0, 0.05, 0.15, c], [-0.14, -0.10, 0.11, Color("#f2bc52")], [0.15, -0.08, 0.10, Color("#e2574f")]]: k.paint(q[3]).ball(Vector3(q[0], 0.02, q[1]), q[2], 3, 7, 1.35, 0.0, 0.55)
		"wafer":
			for i in 4: k.paint("#dba768" if i % 2 else "#e8bd80", 13).box(Vector3(-0.375 + i * 0.25, 0, 0), Vector3(0.21, 0.26 + (i % 2) * 0.05, 0.05))
			k.paint("#ffbfd2").box(Vector3(0, 0.12, 0), Vector3(1.0, 0.045, 0.06))
		"mast":
			k.paint(WOOD, 9).cyl(Vector3.ZERO, 0.055, 0.03, 1.75, 6); k.paint("#80563f").beam(Vector3(-0.36, 1.18, 0), Vector3(0.36, 1.18, 0), 0.022); k.paint(CREAM, 6, 0.0, 0.12)
			_sheet(k, Vector3(-0.33, 0.62, 0.10), Vector3(0.33, 0.62, 0.10), Vector3(0.30, 1.17, 0), Vector3(-0.30, 1.17, 0))
			k.paint("#80563f", 3).cyl(Vector3(0, 1.32, 0), 0.09, 0.13, 0.11, 7); k.paint(INK, 0, 0.0, 0.3).box(Vector3(0.12, 1.62, 0), Vector3(0.22, 0.13, 0.015)); k.paint(CREAM, 0, 0.0, 0.3).box(Vector3(0.12, 1.66, 0), Vector3(0.06, 0.05, 0.03))
		"barrels":
			for q in [[-0.11, 0.06, 0.0], [0.12, 0.08, 0.0], [0.0, -0.12, 0.0], [0.01, 0.03, 0.24]]: k.paint("#a86f42", 3).cyl(Vector3(q[0], q[2], q[1]), 0.085, 0.105, 0.12, 7, true, false).cyl(Vector3(q[0], q[2] + 0.12, q[1]), 0.105, 0.085, 0.11, 7); k.paint(INK).ring(Vector3(q[0], q[2] + 0.05, q[1]), 0.09, 0.103, 7, 0.02)
		"chest":
			k.paint("#80563f", 2).box(Vector3.ZERO, Vector3(0.36, 0.16, 0.24)); k.paint(GOLD).box(Vector3(0, 0.15, 0), Vector3(0.30, 0.05, 0.19)); for i in 6: k.paint([GOLD, "#ffe08a"][i % 2]).ball(Vector3(-0.11 + (i % 3) * 0.11, 0.20, -0.04 + (i / 3) * 0.08), 0.05, 2, 5)
			k.push(Transform3D(Basis(Vector3.RIGHT, -1.0), Vector3(0, 0.16, -0.12))); k.paint("#8f6146", 2).box(Vector3(0, 0, 0.11), Vector3(0.36, 0.10, 0.22)); k.paint(GOLD).box(Vector3(0, 0.0, 0.11), Vector3(0.07, 0.105, 0.225)); k.pop(); k.paint(GOLD).box(Vector3(0, 0.05, 0.12), Vector3(0.08, 0.08, 0.02))
		"cannon":
			k.paint("#80563f", 2).box(Vector3(0, 0.06, 0), Vector3(0.18, 0.08, 0.32)); k.paint("#4a4a5c").beam(Vector3(0, 0.17, -0.18), Vector3(0, 0.26, 0.26), 0.065, 7, 0.05); k.paint(INK).beam(Vector3(0, 0.255, 0.24), Vector3(0, 0.27, 0.29), 0.062, 7); k.paint(WOOD); for x in [-0.12, 0.12]: k.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + 0.02, 0.08, 0.06))); k.cyl(Vector3.ZERO, 0.085, 0.085, 0.04, 7); k.pop()
		"wreck":
			var pts := PackedVector2Array([Vector2(-0.45, 0.02), Vector2(0.30, 0.0), Vector2(0.48, 0.40), Vector2(0.36, 0.36), Vector2(0.12, 0.26), Vector2(-0.20, 0.30), Vector2(-0.36, 0.22)]); k.push(Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.0, 0)))
			k.paint("#8f6146", 2).slab(pts, 0.12, 0.20); k.slab(pts, -0.20, -0.12); k.paint("#a67a52", 2).box(Vector3(-0.02, 0.16, 0), Vector3(0.72, 0.03, 0.30)); for x in [-0.28, -0.05, 0.18]: k.paint("#6b4530").beam(Vector3(x, 0.02, -0.17), Vector3(x, 0.40, -0.21), 0.025).beam(Vector3(x, 0.02, 0.17), Vector3(x, 0.36, 0.21), 0.025)
			k.paint(WOOD, 9).beam(Vector3(-0.05, 0.1, 0), Vector3(0.05, 0.98, 0), 0.04, 5); k.paint("#e8dcc4", 6, 0.0, 0.2).quad(Vector3(-0.20, 0.5, 0.05), Vector3(0.22, 0.42, 0.05), Vector3(0.24, 0.84, 0.03), Vector3(-0.18, 0.86, 0.03)); k.pop(); k.paint("#e6c489").ball(Vector3(-0.2, -0.02, 0.25), 0.22, 2, 7, 0.35).ball(Vector3(0.25, -0.02, -0.22), 0.2, 2, 7, 0.4)
		"tomb": k.push(Transform3D(Basis(Vector3.BACK, 0.10) * Basis(Vector3.RIGHT, -0.08), Vector3.ZERO)); k.paint("#8f8a9c", 10).box(Vector3.ZERO, Vector3(0.24, 0.26, 0.08)); k.slab(PackedVector2Array([Vector2(-0.12, 0.26), Vector2(0.12, 0.26), Vector2(0.085, 0.35), Vector2(0, 0.385), Vector2(-0.085, 0.35)]), -0.04, 0.04); k.paint("#5a5570").box(Vector3(0, 0.17, 0.042), Vector3(0.13, 0.025, 0.01)).box(Vector3(0, 0.12, 0.042), Vector3(0.09, 0.025, 0.01)); k.pop(); k.paint("#6b5a4a").ball(Vector3(0, -0.01, 0.12), 0.13, 2, 6, 0.35)
		"pumpkin":
			k.paint("#e8843a", 14).ball(Vector3(0, 0.15, 0), 0.19, 4, 9, 0.8); k.paint("#5a7a3a").beam(Vector3(0, 0.28, 0), Vector3(0.03, 0.37, 0), 0.025, 4); k.paint("#ffe27a", 0, 1.0)
			for q in [[-0.07, 0.19], [0.07, 0.19]]: k.tri(Vector3(q[0] - 0.035, q[1] - 0.02, 0.18), Vector3(q[0] + 0.035, q[1] - 0.02, 0.18), Vector3(q[0], q[1] + 0.04, 0.175))
			k.quad(Vector3(-0.09, 0.10, 0.18), Vector3(0.09, 0.10, 0.18), Vector3(0.06, 0.06, 0.18), Vector3(-0.06, 0.06, 0.18)); k.quad(Vector3(-0.06, 0.06, 0.18), Vector3(0.06, 0.06, 0.18), Vector3(0.09, 0.10, 0.18), Vector3(-0.09, 0.10, 0.18))
		"ghost":
			k.paint("#e9ecf6", 0, 0.35, 0.25).cyl(Vector3(0, 0.10, 0), 0.19, 0.12, 0.30, 8, true, false); k.ball(Vector3(0, 0.40, 0), 0.125, 3, 8, 1.1); for i in 5: var a := TAU * i / 5.0; k.ball(Vector3(cos(a) * 0.14, 0.10, sin(a) * 0.14), 0.065, 2, 5)
			k.paint(INK).ball(Vector3(-0.045, 0.42, 0.105), 0.026, 2, 4, 1.4).ball(Vector3(0.045, 0.42, 0.105), 0.026, 2, 4, 1.4); k.paint(INK).ball(Vector3(0, 0.34, 0.12), 0.02, 2, 4)
		"crypt":
			k.paint("#8f8a9c", 11).box(Vector3.ZERO, Vector3(0.9, 0.08, 0.9)); k.paint("#a39db0", 11).box(Vector3(0, 0.08, -0.06), Vector3(0.66, 0.46, 0.62)); k.paint("#6b6684", 11).gable(Vector3(0, 0.54, -0.02), Vector3(0.86, 0.0, 0.0)); k.push(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)); k.paint("#5f5a78", 4).gable(Vector3(0.02, 0.54, 0), Vector3(0.84, 0.24, 0.80), "#a39db0"); k.pop()
			k.paint(INK).box(Vector3(0, 0.08, 0.26), Vector3(0.26, 0.34, 0.02)); k.paint("#c9c2cf"); for x in [-0.24, 0.24]: k.cyl(Vector3(x, 0.08, 0.32), 0.05, 0.05, 0.46, 6)
			k.paint("#a5eedb", 0, 0.8).box(Vector3(0, 0.62, 0.40), Vector3(0.10, 0.08, 0.02))
		"rocket":
			k.paint("#b7b0c0", 15).cyl(Vector3(0, 0.0, 0), 0.40, 0.40, 0.04, 9); k.paint(CREAM, 15).cyl(Vector3(0, 0.20, 0), 0.15, 0.19, 0.42, 9, true, false).cyl(Vector3(0, 0.62, 0), 0.19, 0.13, 0.42, 9, true, false); k.paint("#e2574f").cyl(Vector3(0, 1.04, 0), 0.13, 0.0, 0.30, 9); k.paint("#6f7690").cyl(Vector3(0, 0.06, 0), 0.13, 0.09, 0.14, 8, true, false)
			for i in 3: var a := TAU * i / 3.0 + 0.5; k.push(Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)); k.paint("#e2574f").slab(PackedVector2Array([Vector2(0.13, 0.22), Vector2(0.34, 0.02), Vector2(0.34, 0.16), Vector2(0.17, 0.50)]), -0.02, 0.02); k.pop()
			k.paint("#7fd4e4", 0, 0.5).ball(Vector3(0.10, 0.74, 0.14), 0.06, 3, 6); k.paint("#3f86c9").ring(Vector3(0, 0.90, 0), 0.10, 0.16, 9, 0.04)
		"dish":
			k.paint("#8f94ac", 16).cyl(Vector3.ZERO, 0.12, 0.05, 0.34, 6); k.push(Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, 0.85), Vector3(0, 0.44, 0))); k.paint(CREAM).cyl(Vector3(0, -0.02, 0), 0.05, 0.27, 0.12, 10, true, false); k.paint("#d5d0da")
			for i in 10: var a := TAU * i / 10.0; var b := TAU * (i + 1) / 10.0; k.tri(Vector3(0, 0.02, 0), Vector3(cos(b) * 0.27, 0.10, sin(b) * 0.27), Vector3(cos(a) * 0.27, 0.10, sin(a) * 0.27))
			k.paint("#e2574f", 0, 0.6).ball(Vector3(0, 0.26, 0), 0.03, 2, 5); k.paint("#8f94ac").beam(Vector3(0, 0.02, 0), Vector3(0, 0.25, 0), 0.012, 3); k.pop()
		"crater":
			for i in 11: var a := TAU * i / 11.0; k.paint(["#8f8a9c", "#a39db0", "#7d7890"][i % 3], 10).ball(Vector3(cos(a) * 0.34, -0.01, sin(a) * 0.34), 0.13 + (i % 3) * 0.02, 2, 5, 0.75)
			k.paint("#5a5570", 10).ring(Vector3(0, 0.035, 0), 0.0, 0.30, 9); k.paint("#a5eedb", 0, 0.9).ball(Vector3(0.05, 0.05, -0.03), 0.07, 2, 5)
		"alien":
			k.paint("#8fcf6a").ball(Vector3(0, 0.44, 0), 0.15, 4, 8, 0.85); k.paint("#7ab85a").cyl(Vector3(0, 0.12, 0), 0.07, 0.09, 0.22, 6); k.paint("#e8679a", 23).cyl(Vector3(0, 0.12, 0), 0.105, 0.10, 0.16, 7); k.paint("#7ab85a"); for x in [-0.045, 0.045]: k.beam(Vector3(x, 0, 0), Vector3(x, 0.13, 0), 0.028)
			k.paint(INK).ball(Vector3(-0.065, 0.45, 0.115), 0.05, 3, 6, 1.2).ball(Vector3(0.065, 0.45, 0.115), 0.05, 3, 6, 1.2); k.paint("#7ab85a").beam(Vector3(0.03, 0.55, 0), Vector3(0.07, 0.70, 0), 0.012, 3); k.paint("#ffe27a", 0, 1.0).ball(Vector3(0.07, 0.72, 0), 0.03, 2, 5); k.paint(INK).box(Vector3(0, 0.20, 0.11), Vector3(0.09, 0.06, 0.05))
		"beacon": k.paint("#6f7690", 15).cyl(Vector3.ZERO, 0.12, 0.09, 0.12, 6, false); k.paint(c, 0, 1.0).cyl(Vector3(0, 0.12, 0), 0.05, 0.085, 0.26, 5, false, false).cyl(Vector3(0, 0.38, 0), 0.085, 0.0, 0.16, 5, false)
		"totem":
			k.paint("#9d9880", 10).box(Vector3.ZERO, Vector3(0.36, 0.10, 0.34)).box(Vector3(0, 0.10, 0), Vector3(0.30, 0.50, 0.26)).box(Vector3(0, 0.56, 0.02), Vector3(0.34, 0.09, 0.30)); k.box(Vector3(0, 0.27, 0.14), Vector3(0.09, 0.20, 0.09)).box(Vector3(0, 0.15, 0.13), Vector3(0.20, 0.05, 0.05)); k.paint("#4a5a48").box(Vector3(-0.085, 0.42, 0.132), Vector3(0.09, 0.06, 0.01)).box(Vector3(0.085, 0.42, 0.132), Vector3(0.09, 0.06, 0.01)); k.paint("#6cac4c", 7).box(Vector3(0.03, 0.65, 0), Vector3(0.26, 0.04, 0.24)).box(Vector3(-0.13, 0.52, 0.08), Vector3(0.10, 0.12, 0.16))
		"torch": k.paint("#80563f", 9).cyl(Vector3.ZERO, 0.03, 0.035, 0.52, 5); k.paint("#5a4030", 27).cyl(Vector3(0, 0.50, 0), 0.045, 0.07, 0.10, 6); k.paint("#f29a3c", 0, 1.0, 0.5).cyl(Vector3(0, 0.59, 0), 0.06, 0.0, 0.21, 5); k.paint("#ffe27a", 0, 1.0, 0.4).cyl(Vector3(0, 0.59, 0), 0.034, 0.0, 0.12, 5)
		"ruin":
			k.paint("#a8a088", 11).box(Vector3(-0.32, 0, 0), Vector3(0.22, 0.86, 0.26)).box(Vector3(0.32, 0, 0), Vector3(0.22, 0.56, 0.26)).box(Vector3(-0.18, 0.86, 0), Vector3(0.54, 0.16, 0.30)); k.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.35), Vector3(0.18, 0.02, 0.28))); k.box(Vector3.ZERO, Vector3(0.26, 0.15, 0.18)); k.pop(); k.paint("#6cac4c", 7).box(Vector3(-0.30, 1.0, 0), Vector3(0.24, 0.05, 0.28)).box(Vector3(-0.435, 0.62, 0.06), Vector3(0.04, 0.36, 0.14)).box(Vector3(0.32, 0.56, 0), Vector3(0.20, 0.04, 0.22))
		"bamboo":
			for i in 7: var a := i * 2.4; var r := 0.05 + i * 0.018; var p := Vector3(cos(a) * r, 0, sin(a) * r); var h := 0.75 + (i * 5 % 4) * 0.13; k.paint("#a3bd5a" if i % 2 else "#8fae4e", 14, 0.0, 0.3).cyl(p, 0.02, 0.016, h, 4, true, false); k.paint("#6fae50", 8, 0.0, 0.7).ball(p + Vector3(0.02, h, 0), 0.09, 2, 5, 0.6)
		"bones":
			k.paint("#e6c489", 10).ring(Vector3(0, 0.02, 0), 0.0, 0.46, 9); k.paint("#f2ead4"); k.beam(Vector3(-0.42, 0.10, 0), Vector3(0.18, 0.13, 0), 0.03, 5)
			for i in 5: var x := -0.26 + i * 0.09; var r := 0.13 + sin(i * 0.8) * 0.05; for s in [-1, 1]: k.beam(Vector3(x, 0.12, 0), Vector3(x + 0.01, 0.12 + r * 0.7, s * r), 0.016, 4).beam(Vector3(x + 0.01, 0.12 + r * 0.7, s * r), Vector3(x + 0.02, 0.03, s * r * 1.25), 0.014, 4)
			k.ball(Vector3(0.28, 0.16, 0), 0.12, 4, 7, 0.85); k.box(Vector3(0.39, 0.07, 0), Vector3(0.17, 0.08, 0.13)); k.paint(INK).ball(Vector3(0.31, 0.20, 0.085), 0.03, 2, 5).ball(Vector3(0.31, 0.20, -0.085), 0.03, 2, 5)

# ---- path furniture. +z looks at the path
## The same from a seat, where one sees every board and bolt.
static func _finer(k: Kit, bit: int, smashed: bool) -> bool:
	match bit:
		PathNet.BENCH:
			k.paint("#b9793d", 9)
			k.grain = 2.6
			for i in 4: k.box(Vector3(0, 0.150 + absf(i - 1.4) * 0.003, -0.045 + i * 0.043), Vector3(0.64, 0.014, 0.036), false)
			for i in 3:
				if smashed and i > 0: break
				k.push(Transform3D(Basis(Vector3.RIGHT, -0.20), Vector3(0, 0.195 + i * 0.045, -0.077 - i * 0.009))).box(Vector3.ZERO, Vector3(0.64, 0.036, 0.013), false).pop()
			k.grain = 1.0
			for x: float in [-0.26, 0.26]:
				k.paint("#2f3142", 14)
				Figure.limb(k, [Vector3(x, 0.0, 0.110), Vector3(x, 0.020, 0.100), Vector3(x, 0.080, 0.078), Vector3(x, 0.142, 0.090), Vector3(x, 0.143, 0.0), Vector3(x, 0.143, -0.065), Vector3(x, 0.230, -0.088), Vector3(x, 0.335, -0.110)], [0.013, 0.011, 0.010, 0.011, 0.011, 0.011, 0.010, 0.008], 8)
				Figure.limb(k, [Vector3(x, 0.143, -0.050), Vector3(x, 0.080, -0.060), Vector3(x, 0.020, -0.090), Vector3(x, 0.0, -0.105)], [0.010, 0.010, 0.011, 0.013], 8)
				Figure.limb(k, [Vector3(x, 0.235, -0.088), Vector3(x, 0.232, -0.020), Vector3(x, 0.222, 0.060), Vector3(x, 0.195, 0.092), Vector3(x, 0.143, 0.088)], [0.008, 0.009, 0.010, 0.010, 0.008], 8)
		PathNet.BIN:
			k.paint("#1c8790", 14).cyl(Vector3(0, 0.012, 0), 0.080, 0.094, 0.205, 10, true, false)
			k.paint("#2f3142", 14).cyl(Vector3.ZERO, 0.086, 0.084, 0.020, 10).ring(Vector3(0, 0.205, 0), 0.086, 0.102, 10, 0.016)
			k.paint("#f4ead6", 30).cyl(Vector3(0, 0.221, 0), 0.098, 0.082, 0.034, 10, true, false).ball(Vector3(0, 0.255, 0), 0.082, 3, 10, 0.42, 0.0, 0.5)
			k.paint("#15151f").box(Vector3(0, 0.226, 0.080), Vector3(0.092, 0.026, 0.030))
		PathNet.LAMP:
			k.paint("#34364a", 14).cyl(Vector3.ZERO, 0.050, 0.046, 0.022, 8).cyl(Vector3(0, 0.022, 0), 0.034, 0.018, 0.075, 8, true, false).cyl(Vector3(0, 0.095, 0), 0.0155, 0.012, 0.640, 7, true, false)
			for y: float in [0.100, 0.300, 0.690]: k.push(Transform3D(Basis.from_scale(Vector3(1, 0.5, 1)), Vector3(0, y, 0))).ball(Vector3.ZERO, 0.021, 3, 6).pop()
			Figure.limb(k, [Vector3(0, 0.700, 0), Vector3(0, 0.790, 0.004), Vector3(0, 0.835, 0.040), Vector3(0, 0.848, 0.080), Vector3(0, 0.825, 0.118)], [0.011, 0.010, 0.009, 0.008, 0.007], 8)
			Figure.limb(k, [Vector3(0, 0.690, 0.010), Vector3(0, 0.735, 0.045), Vector3(0, 0.795, 0.052), Vector3(0, 0.830, 0.035)], [0.005, 0.005, 0.005, 0.004], 6)
			k.cyl(Vector3(0, 0.788, 0.12), 0.074, 0.020, 0.032, 9).ball(Vector3(0, 0.822, 0.12), 0.012, 2, 5).ring(Vector3(0, 0.776, 0.12), 0.046, 0.076, 9, 0.013)
			k.paint("#ffe9a8", 0, 1.0).ball(Vector3(0, 0.735, 0.12), 0.056, 4, 9, 1.05)
		_: return false
	return true
static func furniture(bit: int, smashed: bool) -> Kit:
	var key := "f%d%s%s" % [bit, smashed, Kit.tag()]
	if _cache.has(key): return _cache[key]
	var k := Kit.new()
	if smashed: k.push(Transform3D(Basis(Vector3.BACK, 0.35) * Basis(Vector3.UP, 0.3), Vector3(0.02, 0.04, 0.03)))
	match 0 if Kit.fine and _finer(k, bit, smashed) else bit:
		PathNet.BENCH:
			k.paint("#c98a4a", 2).box(Vector3(0, 0.14, 0.02), Vector3(0.62, 0.035, 0.17)); k.box(Vector3(0, 0.21, -0.07), Vector3(0.62, 0.05, 0.03)); if not smashed: k.box(Vector3(0, 0.28, -0.08), Vector3(0.62, 0.05, 0.03))
			k.paint("#3d3f6b"); for x in [-0.25, 0.25]: k.box(Vector3(x, 0, 0.02), Vector3(0.04, 0.14, 0.15)).box(Vector3(x, 0.14, -0.085), Vector3(0.04, 0.20, 0.025))
		PathNet.BIN: k.paint("#1f9aa3", 14).cyl(Vector3.ZERO, 0.085, 0.10, 0.22, 8, true, false); k.paint("#fff6e2").cyl(Vector3(0, 0.22, 0), 0.11, 0.08, 0.05, 8); k.paint("#23233f").box(Vector3(0, 0.225, 0.075), Vector3(0.09, 0.035, 0.05))
		PathNet.LAMP: k.paint("#3d3f6b").cyl(Vector3.ZERO, 0.05, 0.03, 0.07, 6).cyl(Vector3.ZERO, 0.018, 0.018, 0.78, 5); k.beam(Vector3(0, 0.76, 0), Vector3(0, 0.80, 0.10), 0.014, 4); k.paint("#ffe9a8", 0, 1.0).ball(Vector3(0, 0.74, 0.12), 0.065, 3, 7); k.paint("#3d3f6b").cyl(Vector3(0, 0.79, 0.12), 0.07, 0.02, 0.035, 7)
		PathNet.PLANTER: k.paint("#d8c3a8", 11).box(Vector3.ZERO, Vector3(0.42, 0.13, 0.20)); k.paint("#5a9a4c", 7, 0.0, 0.2).box(Vector3(0, 0.13, 0), Vector3(0.36, 0.07, 0.15)); for i in 6: k.paint(["#e2574f", "#ffeb9c", "#e8679a"][i % 3], 0, 0.0, 0.3).box(Vector3(-0.14 + (i % 3) * 0.14, 0.19 + (i % 2) * 0.02, -0.035 + (i / 3) * 0.07), Vector3(0.065, 0.065, 0.065))
		PathNet.SPEAKER: k.paint("#7a4a9c").cyl(Vector3.ZERO, 0.03, 0.025, 0.46, 5); k.push(Transform3D(Basis(Vector3.RIGHT, 1.35), Vector3(0, 0.50, -0.03))); k.paint("#f2bc52").cyl(Vector3.ZERO, 0.03, 0.115, 0.17, 8, true, false); k.paint("#7a2f3a").ring(Vector3(0, 0.12, 0), 0.0, 0.085, 8); k.pop()
	_cache[key] = k; return k
