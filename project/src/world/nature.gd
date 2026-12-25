class_name Nature
extends RefCounted
## Trees, shrubs and stones. Kept light: a wood has hundreds of them.

static var _cache := {}

static func plant(id: int, variant := 0) -> Kit:
	var key := id * 8 + variant + (1024 if Kit.fine else 0)
	if not _cache.has(key): _cache[key] = _grow(id, variant)
	return _cache[key]

static func _blob(k: Kit, p: Vector3, r: float, sq := 0.9, sides := 6) -> void: k.ball(p, r, 3, sides, sq)

static func _grow(id: int, z: int) -> Kit:
	var k := Kit.new(); var j: float = [0.0, 0.07, -0.06, 0.11][z % 4]
	match id:
		Biome.OAK:
			k.paint("#7a5138", 9).cyl(Vector3.ZERO, 0.075, 0.05, 0.55, 5, true, false)
			k.paint(["#4c9148", "#5a9e4a", "#42864c", "#66a850"][z % 4], 7, 0.0, 0.5); _blob(k, Vector3(0, 0.78, 0), 0.40 + j); k.paint(["#66ab50", "#74b653", "#589f52", "#82bf5a"][z % 4], 7, 0.0, 0.8); _blob(k, Vector3(0.10, 1.05 + j, -0.06), 0.28)
		Biome.BIRCH:
			k.paint("#e9e2d6", 9).cyl(Vector3.ZERO, 0.05, 0.035, 0.75, 5, true, false)
			k.paint(["#8dbb55", "#9cc45c", "#7fb055", "#a9cb66"][z % 4], 7, 0.0, 0.9); _blob(k, Vector3(0, 0.95 + j, 0), 0.27, 1.5)
		Biome.PINE:
			k.paint("#6d4734", 9).cyl(Vector3.ZERO, 0.06, 0.045, 0.5, 5, true, false)
			for i in 3: k.paint(["#3d7f5c", "#46895f", "#357556"][i], 8, 0.0, 0.3 + i * 0.25).cyl(Vector3(0, 0.36 + i * 0.32, 0), 0.40 - i * 0.10 + j * 0.5, 0.0, 0.50, 7, true, false, i * 0.4)
		Biome.SPRUCE:
			k.paint("#5a3d34", 9).cyl(Vector3.ZERO, 0.055, 0.04, 0.4, 5, true, false)
			for i in 4: k.paint(["#2f6f5c", "#387a62", "#2c6757", "#43866a"][i], 8, 0.0, 0.2 + i * 0.2).cyl(Vector3(0, 0.24 + i * 0.30, 0), 0.36 - i * 0.075 + j * 0.4, 0.0, 0.46, 6, true, false, i * 0.5)
		Biome.SNOWPINE:
			k.paint("#5a3d34", 9).cyl(Vector3.ZERO, 0.055, 0.04, 0.4, 5, true, false)
			for i in 4: k.paint(["#dfe9f4", "#5f8f8a", "#eef4fa", "#f6fafd"][i], 8, 0.0, 0.2 + i * 0.2).cyl(Vector3(0, 0.24 + i * 0.30, 0), 0.36 - i * 0.075 + j * 0.4, 0.0, 0.46, 6, true, false, i * 0.5)
		Biome.PALM:
			k.paint("#a57c54", 24)
			var p := Vector3.ZERO; var bend := 0.10 + j
			for i in 4: var q := Vector3(bend * (i + 1) * (i + 1) * 0.12, 0.30 * (i + 1), 0); k.beam(p, q, 0.055 - i * 0.006, 5); p = q
			for i in 7:
				var a := TAU * i / 7.0 + z; var d := Vector3(cos(a), 0, sin(a)); var s := Vector3(-d.z, 0, d.x) * 0.11
				k.paint("#57a354" if i % 2 else "#6db55a", 8, 0.0, 1.0)
				var m := p + d * 0.34 + Vector3(0, 0.10, 0); var e := p + d * 0.66 + Vector3(0, -0.16, 0)
				for f in 2: # both faces
					if f == 0: k.quad(p - s * 0.3, p + s * 0.3, m + s, m - s); k.tri(m - s, m + s, e)
					else: k.quad(p + s * 0.3, p - s * 0.3, m - s, m + s); k.tri(m + s, m - s, e)
			k.paint("#8a5a3c"); k.box(p + Vector3(0.05, -0.12, 0.04), Vector3(0.1, 0.1, 0.1)); k.box(p + Vector3(-0.07, -0.13, -0.02), Vector3(0.09, 0.09, 0.09))
		Biome.CACTUS:
			k.paint("#5d9a5e", 14).cyl(Vector3.ZERO, 0.11, 0.10, 0.80 + j * 2.0, 7); k.paint("#6aa866", 14)
			k.beam(Vector3(0, 0.38, 0), Vector3(0.24, 0.42, 0), 0.055, 5).cyl(Vector3(0.24, 0.38, 0), 0.06, 0.055, 0.30, 6); k.beam(Vector3(0, 0.26, 0), Vector3(-0.2, 0.28, 0.03), 0.05, 5).cyl(Vector3(-0.2, 0.25, 0.03), 0.055, 0.05, 0.22, 6)
			k.paint("#e8679a").ball(Vector3(0, 0.82 + j * 2.0, 0), 0.05, 2, 5)
		Biome.MAPLE:
			k.paint("#6b4436", 9).cyl(Vector3.ZERO, 0.075, 0.05, 0.5, 5, true, false)
			var t: Array = [["#d9643c", "#ea8a45"], ["#e29a3c", "#f2bc52"], ["#c04c3e", "#dc6c48"], ["#d3803a", "#eba84c"]][z % 4]
			k.paint(t[0], 7, 0.0, 0.5); _blob(k, Vector3(0, 0.76, 0), 0.38 + j); k.paint(t[1], 7, 0.0, 0.8); _blob(k, Vector3(-0.08, 1.04 + j, 0.05), 0.27)
		Biome.JACARANDA:
			k.paint("#7a5a4a", 9).cyl(Vector3.ZERO, 0.06, 0.045, 0.55, 5, true, false)
			k.paint("#9a72c4", 23, 0.0, 0.6); _blob(k, Vector3(0, 0.82, 0), 0.40 + j, 0.7); k.paint("#b794dc", 23, 0.0, 0.8); _blob(k, Vector3(0.08, 1.02, 0.04), 0.25, 0.7)
		Biome.SHRUB:
			k.paint(["#5a9a4c", "#6fa850", "#4c8a4c", "#7db05a"][z % 4], 7, 0.0, 0.3); _blob(k, Vector3(0, 0.14, 0), 0.24 + j * 0.6, 0.8); k.paint("#7cb556", 7, 0.0, 0.3); _blob(k, Vector3(0.18, 0.10, 0.10), 0.15, 0.8, 5)
		Biome.BOULDER:
			k.paint(["#9a94a4", "#8a8698", "#a69c9c", "#938c9e"][z % 4], 10); k.push(Transform3D(Basis(Vector3(0.3, 1, 0.1).normalized(), z * 1.3), Vector3(0, 0.08, 0))); k.ball(Vector3.ZERO, 0.24 + j, 3, 5, 0.75); k.pop(); k.push(Transform3D(Basis(Vector3.UP, z + 0.7), Vector3(0.22, 0.04, 0.12))); k.ball(Vector3.ZERO, 0.13, 2, 5, 0.8); k.pop()
		Biome.DEAD:
			k.paint("#8a7468", 9); k.beam(Vector3.ZERO, Vector3(0.02, 0.62, 0), 0.05, 5, 0.03); k.beam(Vector3(0.01, 0.4, 0), Vector3(0.26, 0.74, 0.06), 0.028, 4, 0.012); k.beam(Vector3(0.02, 0.55, 0), Vector3(-0.2, 0.92, -0.05), 0.026, 4, 0.01); k.beam(Vector3(0.02, 0.6, 0), Vector3(0.1, 1.0, -0.1), 0.022, 4, 0.01)
		Biome.FERN:
			for i in 6:
				var a := TAU * i / 6.0 + z * 0.5; var d := Vector3(cos(a), 0, sin(a)); var s := Vector3(-d.z, 0, d.x) * 0.07; k.paint("#4f9d52" if i % 2 else "#63b05a", 8, 0.0, 0.6)
				var m := d * 0.2 + Vector3(0, 0.26, 0); var e := d * 0.4 + Vector3(0, 0.12, 0)
				k.quad(s * 0.3, s * -0.3, m - s, m + s); k.tri(m + s, m - s, e); k.quad(s * -0.3, s * 0.3, m + s, m - s); k.tri(m - s, m + s, e)
		Biome.REED:
			for i in 7:
				var a := i * 2.4 + z; var p := Vector3(cos(a), 0, sin(a)) * (0.06 + 0.03 * i); k.paint("#8fa552", 0, 0.0, 1.0).beam(p, p + Vector3(0.02, 0.36 + 0.03 * (i % 3), 0), 0.013, 3)
				if i % 2: k.paint("#8a5a3a", 0, 0.0, 1.0).beam(p + Vector3(0.02, 0.36, 0), p + Vector3(0.02, 0.48, 0), 0.025, 4)
	return k
