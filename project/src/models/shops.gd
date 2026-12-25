class_name Shops
extends RefCounted
## Stalls. Each fills one tile, looks towards +z, and wears what it sells on its roof.

const CREAM := "#fff6e2"; const INK := "#3a3550"; const WOOD := "#9a6b45"; const GLASS := "#bfe6ee"
static var _cache := {}
static func make(id: String, cols: Array[Color], level := 1) -> Kit:
	var key := id + str(cols) + str(level)
	key += Kit.tag()
	if _cache.has(key): return _cache[key]
	var k := Kit.new(); _build(k, id, cols[0], cols[1])
	if level >= 2: # a string of bulbs, then pennants, as it gets better
		for i in 7: k.paint(["#ffe27a", "#ff9a8a", "#a5eedb"][i % 3], 0, 1.0).ball(Vector3(-0.42 + i * 0.14, 0.78 - absf(sin(i * 1.05)) * 0.05, 0.47), 0.032, 2, 5)
	if level >= 4:
		for x in [-0.42, 0.42]: k.paint("#d5d0da").beam(Vector3(x, 0.7, -0.35), Vector3(x, 1.35, -0.35), 0.016, 4); k.paint(cols[0], 0, 0.0, 0.3).tri(Vector3(x, 1.18, -0.35), Vector3(x + 0.22, 1.26, -0.35), Vector3(x, 1.34, -0.35)); k.tri(Vector3(x + 0.22, 1.26, -0.35), Vector3(x, 1.18, -0.35), Vector3(x, 1.34, -0.35))
	_cache[key] = k; return k

# a plain hut with a counter and a striped awning
static func _hut(k: Kit, wall: Variant, trim: Color, pat := 3, w := 0.84, h := 0.70, awn := true) -> void:
	k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint(wall, pat).box(Vector3(0, 0.05, -0.05), Vector3(w, h, 0.72))
	k.paint(INK).box(Vector3(0, 0.30, 0.305), Vector3(w * 0.74, 0.30, 0.02)); k.paint("#ffdf9a", 0, 0.35).box(Vector3(0, 0.32, 0.312), Vector3(w * 0.66, 0.24, 0.02)); k.paint(WOOD, 2).box(Vector3(0, 0.26, 0.35), Vector3(w * 0.86, 0.05, 0.15))
	if awn: # striped cloth sloping out over the counter
		for i in 6: var x := -w * 0.5 + w * (i + 0.5) / 6.0; var q := w / 12.0; k.paint(trim if i % 2 == 0 else Color(CREAM)); k.quad(Vector3(x - q, 0.58, 0.50), Vector3(x + q, 0.58, 0.50), Vector3(x + q, 0.72, 0.29), Vector3(x - q, 0.72, 0.29)); k.quad(Vector3(x - q, 0.52, 0.50), Vector3(x + q, 0.52, 0.50), Vector3(x + q, 0.58, 0.50), Vector3(x - q, 0.58, 0.50))
	k.paint(trim.darkened(0.15)).box(Vector3(0, h + 0.05, -0.05), Vector3(w + 0.06, 0.05, 0.78))

static func _build(k: Kit, id: String, a: Color, b: Color) -> void:
	match id:
		"burger":
			_hut(k, CREAM, a, 3); k.at(0, 0.80, -0.05)
			k.paint("#e0a055").cyl(Vector3.ZERO, 0.30, 0.34, 0.10, 11); k.paint("#6cac4c", 7).cyl(Vector3(0, 0.10, 0), 0.38, 0.37, 0.05, 11, false); k.paint("#7a4030", 10).cyl(Vector3(0, 0.15, 0), 0.34, 0.34, 0.09, 11); k.paint("#ffc93c").box(Vector3(0, 0.24, 0), Vector3(0.58, 0.025, 0.58)); k.paint("#d83a4a").cyl(Vector3(0, 0.265, 0), 0.33, 0.33, 0.04, 11)
			k.paint("#e8ae62").ball(Vector3(0, 0.30, 0), 0.36, 6, 11, 0.72, 0.0, 0.5); k.paint("#fff1c9"); for i in 9: var t := i * 2.4; var r := 0.08 + i * 0.024; k.box(Vector3(cos(t) * r, 0.30 + sqrt(maxf(0.0, 0.1296 - r * r)) * 0.72 - 0.008, sin(t) * r), Vector3(0.04, 0.025, 0.03))
			k.pop()
		"drink":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint(a, 5).cyl(Vector3(0, 0.05, 0), 0.31, 0.43, 1.02, 12, true, false); k.paint(CREAM).cyl(Vector3(0, 1.07, 0), 0.47, 0.47, 0.07, 12).cyl(Vector3(0, 1.14, 0), 0.40, 0.36, 0.05, 12)
			k.paint("#e2574f", 5).beam(Vector3(0.05, 1.12, 0), Vector3(0.12, 1.55, 0), 0.045, 6).beam(Vector3(0.12, 1.55, 0), Vector3(0.36, 1.66, 0), 0.045, 6)
			k.paint(INK).box(Vector3(0, 0.34, 0.33), Vector3(0.46, 0.30, 0.10)); k.paint("#ffdf9a", 0, 0.35).box(Vector3(0, 0.36, 0.335), Vector3(0.40, 0.24, 0.10)); k.paint(WOOD, 2).box(Vector3(0, 0.29, 0.40), Vector3(0.56, 0.05, 0.16)); k.paint(b).box(Vector3(0, 0.70, 0.36), Vector3(0.40, 0.20, 0.08)); k.paint(a.darkened(0.1)).ball(Vector3(-0.09, 0.80, 0.41), 0.045, 2, 6).ball(Vector3(0.02, 0.84, 0.41), 0.03, 2, 6).ball(Vector3(0.10, 0.77, 0.41), 0.055, 2, 6)
		"loo":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint(b, 12).box(Vector3(0, 0.05, -0.05), Vector3(0.84, 0.62, 0.66)); k.paint(a, 4).gable(Vector3(0, 0.67, -0.05), Vector3(0.98, 0.34, 0.82), b)
			for x in [-0.22, 0.22]: k.paint(a.lightened(0.12), 3).box(Vector3(x, 0.05, 0.285), Vector3(0.24, 0.44, 0.02)); k.paint(CREAM).box(Vector3(x, 0.34, 0.30), Vector3(0.08, 0.08, 0.01))
			k.paint("#d5d0da").beam(Vector3(0, 0.6, 0.30), Vector3(0, 0.66, 0.40), 0.015, 4); k.paint("#fff6e2").ball(Vector3(0, 0.78, 0.36), 0.12, 4, 8); k.paint(a.darkened(0.2)).ball(Vector3(0.05, 0.80, 0.43), 0.075, 3, 7); k.paint("#8f94ac").cyl(Vector3(0.28, 0.72, -0.2), 0.04, 0.04, 0.36, 6)
		"icecream":
			_hut(k, a, b.darkened(0.1), 6); k.at(0, 0.78, -0.05); k.paint("#dba768", 13).cyl(Vector3.ZERO, 0.05, 0.24, 0.40, 9, true, false); k.paint("#ffbfd2").ball(Vector3(-0.11, 0.50, 0.03), 0.18, 4, 8); k.paint("#a5eedb").ball(Vector3(0.13, 0.50, 0.03), 0.18, 4, 8); k.paint("#fff1c9").ball(Vector3(0.01, 0.70, 0.0), 0.18, 4, 8); k.paint("#d83a4a").ball(Vector3(0.02, 0.90, 0), 0.06, 3, 6); k.paint("#80563f").beam(Vector3(-0.08, 0.7, -0.05), Vector3(-0.2, 0.98, -0.1), 0.03, 4); k.pop()
		"info":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint(b, 3).cyl(Vector3(0, 0.05, 0), 0.33, 0.33, 0.62, 8, false, false); k.paint(CREAM).cyl(Vector3(0, 0.67, 0), 0.45, 0.45, 0.05, 8, false); k.paint(INK).box(Vector3(0, 0.32, 0.27), Vector3(0.34, 0.26, 0.08)); k.paint("#ffdf9a", 0, 0.35).box(Vector3(0, 0.34, 0.275), Vector3(0.28, 0.20, 0.08)); k.paint(WOOD, 2).box(Vector3(0, 0.27, 0.34), Vector3(0.42, 0.045, 0.14))
			k.paint(a).cyl(Vector3(0, 0.76, 0), 0.0, 0.17, 0.32, 9, true, false).ball(Vector3(0, 1.14, 0), 0.205, 5, 9); k.paint(CREAM).ball(Vector3(0, 1.17, 0.14), 0.095, 3, 8); k.paint("#86b8e8", 13).box(Vector3(-0.36, 0.30, 0.18), Vector3(0.05, 0.30, 0.22))
		"popcorn":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint(INK); for x in [-0.30, 0.30]: for z in [-0.28, 0.22]: k.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + 0.025, 0.18, z))); k.paint("#e8a33a").cyl(Vector3.ZERO, 0.13, 0.13, 0.05, 9); k.pop()
			k.paint(a, 6).box(Vector3(0, 0.18, -0.03), Vector3(0.62, 0.34, 0.60)); k.paint(CREAM).box(Vector3(0, 0.52, -0.03), Vector3(0.70, 0.05, 0.68)); k.paint(GLASS, 0, 0.15).box(Vector3(0, 0.57, -0.03), Vector3(0.52, 0.28, 0.50)); k.paint("#fff1c9", 10); for i in 9: k.ball(Vector3((i % 3 - 1) * 0.15, 0.62 + (i * 7 % 3) * 0.03, (i / 3 - 1) * 0.14 - 0.03), 0.11, 2, 6)
			k.paint(a, 5).hip(Vector3(0, 0.88, -0.03), Vector3(0.86, 0.26, 0.84), 0.25); k.paint("#fff1c9", 10).ball(Vector3(0, 1.20, -0.03), 0.17, 3, 7).ball(Vector3(0.12, 1.14, 0.06), 0.11, 2, 6).ball(Vector3(-0.12, 1.13, 0.02), 0.12, 2, 6).ball(Vector3(0.02, 1.33, -0.05), 0.10, 2, 6); k.paint(WOOD, 2).box(Vector3(0, 0.40, 0.34), Vector3(0.5, 0.04, 0.12))
		"balloon":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint(a, 25).box(Vector3(0, 0.05, 0), Vector3(0.58, 0.40, 0.42)); k.paint(b).box(Vector3(0, 0.45, 0), Vector3(0.66, 0.05, 0.50)); k.paint("#d5d0da").cyl(Vector3(0, 0.5, -0.1), 0.02, 0.02, 0.34, 5)
			for i in 12: var t := i * 2.4; var r := 0.09 + i * 0.024; var y := 1.40 - i * 0.045; k.paint(Color(["#e2574f", "#3f86c9", "#ffeb9c", "#6cac4c", "#d1568e", "#a5eedb"][i % 6]), 0, 0.0, 0.5 + y * 0.3).ball(Vector3(cos(t) * r, y, sin(t) * r - 0.08), 0.13, 3, 7, 1.15); k.paint(CREAM).beam(Vector3(0, 0.55, -0.1), Vector3(cos(t) * r, y - 0.13, sin(t) * r - 0.08), 0.006, 3)
		"fries":
			_hut(k, a, b, 3); k.at(0, 0.79, -0.05); k.paint(b); k.quad(Vector3(-0.26, 0, 0.16), Vector3(0.26, 0, 0.16), Vector3(0.32, 0.36, 0.22), Vector3(-0.32, 0.36, 0.22)).quad(Vector3(0.26, 0, -0.16), Vector3(-0.26, 0, -0.16), Vector3(-0.32, 0.44, -0.22), Vector3(0.32, 0.44, -0.22)).quad(Vector3(0.26, 0, 0.16), Vector3(0.26, 0, -0.16), Vector3(0.32, 0.44, -0.22), Vector3(0.32, 0.36, 0.22)).quad(Vector3(-0.26, 0, -0.16), Vector3(-0.26, 0, 0.16), Vector3(-0.32, 0.36, 0.22), Vector3(-0.32, 0.44, -0.22)); k.paint(CREAM).ball(Vector3(0, 0.18, 0.17), 0.10, 3, 8)
			for i in 15: var x := (i % 5 - 2) * 0.115; var z := (i / 5 - 1) * 0.12; k.paint("#ffd35a" if i % 2 else "#f2bc52").push(Transform3D(Basis(Vector3.BACK, -x * 0.7), Vector3(x, 0.2, z))); k.box(Vector3.ZERO, Vector3(0.075, 0.34 + (i * 7 % 5) * 0.05, 0.075)); k.pop()
			k.pop()
		"coffee":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint(CREAM).cyl(Vector3(0, 0.05, 0), 0.36, 0.40, 0.74, 12, true, false); k.paint(a, 14).ring(Vector3(0, 0.52, 0), 0.395, 0.42, 12, 0.14); k.paint("#5a3420").ring(Vector3(0, 0.74, 0), 0.0, 0.37, 12); k.paint(CREAM).ring(Vector3(0, 0.74, 0), 0.35, 0.42, 12, 0.06)
			for i in 5: var t := -0.9 + i * 0.36; var u := t + 0.36; k.paint(CREAM).beam(Vector3(-0.38 - cos(t) * 0.17, 0.42 + sin(t) * 0.22, 0), Vector3(-0.38 - cos(u) * 0.17, 0.42 + sin(u) * 0.22, 0), 0.05, 6)
			for i in 3: k.paint("#f4eee6", 0, 0.1, 0.9).ball(Vector3(-0.10 + i * 0.10, 0.92 + i * 0.14, (i % 2) * 0.08 - 0.04), 0.09 - i * 0.012, 3, 6)
			k.paint(INK).box(Vector3(0.04, 0.30, 0.34), Vector3(0.40, 0.26, 0.08)); k.paint("#ffdf9a", 0, 0.35).box(Vector3(0.04, 0.32, 0.345), Vector3(0.34, 0.20, 0.08)); k.paint(WOOD, 2).box(Vector3(0.04, 0.25, 0.40), Vector3(0.48, 0.045, 0.14)); k.paint("#80563f").ball(Vector3(0.05, 1.0, 0.0), 0.0, 2, 4)
		"hats":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint(a).cyl(Vector3(0, 0.05, 0), 0.35, 0.38, 0.92, 12); k.paint(b).cyl(Vector3(0, 0.60, 0), 0.385, 0.385, 0.12, 12, true, false); k.paint(a.darkened(0.12)).ring(Vector3(0, 0.05, 0), 0.33, 0.475, 14, 0.05); k.paint("#e2574f").beam(Vector3(0.30, 0.64, 0.16), Vector3(0.42, 1.12, 0.10), 0.05, 5, 0.01)
			k.paint(INK).box(Vector3(0, 0.22, 0.33), Vector3(0.42, 0.28, 0.08)); k.paint("#ffdf9a", 0, 0.35).box(Vector3(0, 0.24, 0.335), Vector3(0.36, 0.22, 0.08)); k.paint(WOOD, 2).box(Vector3(0, 0.18, 0.39), Vector3(0.50, 0.045, 0.14))
		"firstaid":
			_hut(k, a, b, 12); k.at(0, 0.78, -0.02); k.paint(b).ball(Vector3(-0.115, 0.30, 0), 0.165, 4, 8).ball(Vector3(0.115, 0.30, 0), 0.165, 4, 8); k.slab(PackedVector2Array([Vector2(-0.265, 0.245), Vector2(0, -0.02), Vector2(0.265, 0.245), Vector2(0, 0.36)]), -0.11, 0.11); k.paint("#f0b98c").push(Transform3D(Basis(Vector3.BACK, 0.6), Vector3(0.02, 0.24, 0.13))); k.box(Vector3(0, -0.05, 0), Vector3(0.34, 0.10, 0.08)); k.paint(CREAM).box(Vector3(0, -0.05, 0.01), Vector3(0.12, 0.10, 0.08)); k.pop(2)
		"noodles":
			_hut(k, a, a, 2); k.paint("#5a3a3a", 4).hip(Vector3(0, 0.78, -0.05), Vector3(1.06, 0.20, 0.96), 0.5); k.at(0, 0.98, -0.05); k.paint("#3f86c9").cyl(Vector3.ZERO, 0.16, 0.34, 0.22, 11, true, false); k.paint(CREAM).ring(Vector3(0, 0.18, 0), 0.30, 0.355, 11, 0.05); k.paint(b, 24).ball(Vector3(0, 0.18, 0), 0.30, 3, 10, 0.45, 0.0, 0.5); k.paint("#e8679a").cyl(Vector3(0.12, 0.29, 0.10), 0.08, 0.08, 0.03, 7); k.paint("#c98a4a").beam(Vector3(-0.05, 0.25, 0.0), Vector3(-0.42, 0.62, -0.1), 0.018, 4).beam(Vector3(0.02, 0.27, -0.03), Vector3(-0.34, 0.66, -0.14), 0.018, 4); k.pop()
			for x in [-0.44, 0.44]: k.paint("#e2574f", 14, 0.7, 0.2).ball(Vector3(x, 0.60, 0.44), 0.075, 3, 7, 1.15)
		"poncho":
			_hut(k, b, a, 3, 0.70, 0.62, false); k.paint("#80563f").beam(Vector3(0, 0.6, -0.03), Vector3(0, 1.26, -0.03), 0.028, 5); for i in 8: var t := TAU * i / 8.0; var u := TAU * (i + 1) / 8.0; k.paint(a if i % 2 == 0 else b); k.tri(Vector3(0, 1.24, -0.03), Vector3(cos(u) * 0.62, 0.86, sin(u) * 0.62 - 0.03), Vector3(cos(t) * 0.62, 0.86, sin(t) * 0.62 - 0.03))
			k.paint("#80563f").ball(Vector3(0, 1.30, -0.03), 0.045, 3, 6); for i in 3: k.paint(["#e2574f", "#3f86c9", "#ffeb9c"][i]).box(Vector3(-0.42, 0.18, -0.2 + i * 0.17), Vector3(0.05, 0.32, 0.12))
		"plush":
			_hut(k, CREAM, b, 23); k.at(0, 0.78, -0.05); k.paint(a).ball(Vector3(0.05, 0.13, 0), 0.17, 4, 8, 0.8).box(Vector3(0, 0.0, 0), Vector3(0.66, 0.13, 0.24)).ball(Vector3(0.30, 0.22, 0), 0.14, 4, 8); k.paint(b, 24).ball(Vector3(-0.08, 0.32, 0), 0.27, 5, 9); k.paint(b.lightened(0.3)).ball(Vector3(-0.08, 0.32, 0.19), 0.13, 3, 8).ball(Vector3(-0.08, 0.32, -0.19), 0.13, 3, 8); k.paint(a).beam(Vector3(0.33, 0.30, 0.06), Vector3(0.40, 0.50, 0.09), 0.022, 4).beam(Vector3(0.33, 0.30, -0.06), Vector3(0.40, 0.50, -0.09), 0.022, 4); k.paint(INK).ball(Vector3(0.40, 0.52, 0.09), 0.04, 2, 5).ball(Vector3(0.40, 0.52, -0.09), 0.04, 2, 5); k.pop()
		"candy":
			_hut(k, b, a, 6); k.at(0, 0.78, -0.05); k.paint(CREAM, 25).cyl(Vector3.ZERO, 0.035, 0.05, 0.32, 6); k.paint(a, 24).ball(Vector3(0, 0.50, 0), 0.27, 5, 9, 1.05); k.paint(a.lightened(0.25), 24).ball(Vector3(-0.13, 0.62, 0.08), 0.17, 4, 8).ball(Vector3(0.15, 0.58, 0.04), 0.17, 4, 8).ball(Vector3(0.0, 0.76, 0), 0.17, 4, 8); k.pop()
		"cash":
			k.paint("#d8c3a8", 12).box(Vector3.ZERO, Vector3(0.96, 0.05, 0.96)); k.paint("#9a6b45", 9).cyl(Vector3(0, 0.05, -0.04), 0.33, 0.24, 0.66, 9, true, false); k.paint(INK).box(Vector3(0, 0.24, 0.23), Vector3(0.28, 0.26, 0.10)); k.paint("#a5eedb", 0, 0.8).box(Vector3(0, 0.36, 0.24), Vector3(0.20, 0.11, 0.10)); k.paint(a, 7).ball(Vector3(0, 0.92, -0.04), 0.42, 5, 9, 0.8); k.paint(a.lightened(0.15), 7).ball(Vector3(0.10, 1.12, 0.02), 0.27, 4, 8, 0.85)
			for i in 9: var t := i * 2.4; var h := 0.72 + (i % 4) * 0.14; var r := 0.41 - absf(h - 0.92) * 0.45; k.paint("#ffd35a", 0, 0.2).ball(Vector3(cos(t) * r, h, sin(t) * r - 0.04), 0.07, 2, 6)
