class_name Coaches
extends RefCounted
## The trains of Cars for somebody who sits in one: curved bodies, cushions, trims, wheels. x is ahead, y = 0 the top of the rail, z to the right.
## People sit in the same places as in the toy, so the hands on the bar end up just before the dashboard.

const INK := "#2b2b44"
const CREAM := "#fff6e2"
const GOLD := "#d9a441"
const STEEL := "#c9ccd6"
const PAD := 30                      # patterns of Kit: leather, bare metal, bark, planks
const METAL := 21
const BARK := 9

## Fills a (the first car) and b (all others). False when the toy will do, which gets rounder by itself.
static func build(car: String, c: Array[Color], a: Kit, b: Kit) -> bool:
	var m := c[2]
	match car:
		"wagon":
			for k: Kit in [a, b]:
				_tub(k, [[-0.29, 0.175, 0.06, 0.225], [-0.26, 0.192, 0.04, 0.228], [-0.20, 0.195, 0.035, 0.170], [-0.08, 0.195, 0.035, 0.170], [-0.03, 0.195, 0.035, 0.226], [0.02, 0.195, 0.035, 0.226], [0.08, 0.195, 0.035, 0.170], [0.21, 0.195, 0.035, 0.175], [0.28, 0.192, 0.035, 0.232], [0.335, 0.178, 0.045, 0.250]], m, Color(GOLD), 0.42)
				_benches(k, [0.12, -0.15], 0.12, 0.080, Color("#4a2f28"))
				_bogies(k, 0.19)
				k.paint(GOLD, 0).box(Vector3(0.0, 0.085, 0.1955), Vector3(0.48, 0.010, 0.004)).box(Vector3(0.0, 0.085, -0.1955), Vector3(0.48, 0.010, 0.004))
			var bow := [[0.335, 0.178, 0.045, 0.262], [0.37, 0.180, 0.045, 0.268], [0.42, 0.172, 0.050, 0.262], [0.48, 0.148, 0.060, 0.236], [0.52, 0.105, 0.075, 0.200], [0.545, 0.050, 0.100, 0.160]]
			_nose(a, bow, m.lightened(0.10), 0.55)
			a.paint(GOLD, METAL)
			for z: float in [-0.085, 0.0, 0.085]: _stripe(a, bow, z, 0.55, Vector2(0.004, 0.006), 0.05, 0.8)
			a.push(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.50, 0.150, 0))).cyl(Vector3.ZERO, 0.040, 0.050, 0.055, 9).pop()
			a.paint("#ffe9b8", 0, 0.7).ball(Vector3(0.553, 0.150, 0), 0.040, 3, 8, 0.9)
			for s: float in [-1.0, 1.0]: # the horns of the wolf's favourite bull
				a.paint("#efe4cc", 0)
				_line(a, [Vector3(0.40, 0.236, s * 0.135), Vector3(0.405, 0.262, s * 0.170), Vector3(0.420, 0.300, s * 0.180), Vector3(0.440, 0.330, s * 0.168)], [0.017, 0.014, 0.009, 0.001])
		"hound", "comet":
			var body := m if car == "hound" else c[0]
			var trim := Color(CREAM) if car == "hound" else m
			for k: Kit in [a, b]:
				_tub(k, [[-0.27, 0.150, 0.07, 0.215], [-0.24, 0.172, 0.05, 0.225], [-0.18, 0.178, 0.04, 0.165], [-0.07, 0.178, 0.04, 0.160], [-0.02, 0.178, 0.04, 0.218], [0.03, 0.178, 0.04, 0.218], [0.09, 0.178, 0.04, 0.160], [0.21, 0.178, 0.04, 0.165], [0.28, 0.172, 0.045, 0.236], [0.325, 0.158, 0.055, 0.252]], body, trim, 0.62)
				_benches(k, [0.13, -0.13], 0.13, 0.077, Color("#26262e"))
				_bogies(k, 0.18)
				k.paint(trim, 0, 0.0 if car == "hound" else 0.3)
				for s: float in [-1.0, 1.0]: _line(k, [Vector3(-0.23, 0.112, s * 0.176), Vector3(0.0, 0.102, s * 0.180), Vector3(0.27, 0.112, s * 0.176)], 0.006)
			if car == "hound":
				var bow := [[0.325, 0.158, 0.055, 0.262], [0.37, 0.160, 0.050, 0.268], [0.44, 0.145, 0.055, 0.256], [0.52, 0.108, 0.070, 0.216], [0.59, 0.070, 0.085, 0.172], [0.635, 0.040, 0.095, 0.148]]
				_nose(a, bow, body, 0.75, 0, null, 0.0, Color("#8f8a94"))
				a.paint(INK).ball(Vector3(0.645, 0.130, 0), 0.030, 3, 8)
				for s: float in [-1.0, 1.0]:
					a.paint(CREAM).ball(Vector3(0.50, 0.200, s * 0.078), 0.034, 4, 8, 1.0)
					a.paint(INK).ball(Vector3(0.527, 0.206, s * 0.086), 0.015, 3, 7)
					a.paint(body.darkened(0.25))
					_line(a, [Vector3(0.44, 0.236, s * 0.108), Vector3(0.43, 0.262, s * 0.132), Vector3(0.40, 0.272, s * 0.156), Vector3(0.36, 0.264, s * 0.176)], [0.013, 0.016, 0.012, 0.002])
				a.paint(trim)
				for z: float in [-0.024, 0.024]: _stripe(a, bow, z, 0.75, Vector2(0.0035, 0.015))
			else:
				var bow := [[0.325, 0.158, 0.055, 0.262], [0.40, 0.156, 0.052, 0.266], [0.50, 0.128, 0.065, 0.244], [0.60, 0.082, 0.090, 0.205], [0.68, 0.036, 0.115, 0.170]]
				_nose(a, bow, body, 1.0, 0, null, 0.0, Color("#8f8a94"))
				a.paint(CREAM)
				_stripe(a, bow, 0.0, 1.0, Vector2(0.0035, 0.022))
				a.paint(m, 0, 0.3)
				for z: float in [-0.036, 0.036]: _stripe(a, bow, z, 1.0, Vector2(0.004, 0.007))
				a.paint(m, 0, 0.7).ball(Vector3(0.70, 0.142, 0), 0.036, 4, 9)
				for s: float in [-1.0, 1.0]:
					a.paint(m)
					a.tri(Vector3(0.24, 0.10, s * 0.172), Vector3(0.50, 0.11, s * 0.120), Vector3(0.18, 0.14, s * 0.330)).tri(Vector3(0.50, 0.11, s * 0.120), Vector3(0.24, 0.10, s * 0.172), Vector3(0.18, 0.14, s * 0.330))
		"bug":
			for k: Kit in [a, b]:
				_tub(k, [[-0.245, 0.085, 0.09, 0.200], [-0.21, 0.135, 0.06, 0.215], [-0.14, 0.168, 0.045, 0.215], [-0.07, 0.178, 0.04, 0.170], [0.02, 0.178, 0.04, 0.160], [0.10, 0.168, 0.045, 0.180], [0.17, 0.145, 0.055, 0.215]], m, Color(INK), 0.8)
				_benches(k, [-0.02], 0.10, 0.076, Color("#2b2b34"))
				_bogies(k, 0.10)
				k.paint(INK)
				for s: float in [-1.0, 1.0]:
					for q in [[-0.165, 0.135, 0.150, 0.030], [-0.065, 0.110, 0.172, 0.032], [0.045, 0.105, 0.170, 0.030], [0.125, 0.130, 0.155, 0.022]]: k.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.35)), Vector3(q[0], q[1], s * q[2]))).ball(Vector3.ZERO, q[3], 3, 7).pop()
			_nose(a, [[0.18, 0.125, 0.06, 0.232], [0.215, 0.135, 0.055, 0.246], [0.27, 0.132, 0.055, 0.246], [0.33, 0.108, 0.065, 0.220], [0.375, 0.062, 0.090, 0.180], [0.390, 0.020, 0.115, 0.150]], Color(INK), 1.0)
			for s: float in [-1.0, 1.0]:
				a.paint(CREAM).ball(Vector3(0.350, 0.178, s * 0.060), 0.040, 4, 9)
				a.paint(INK).ball(Vector3(0.384, 0.184, s * 0.066), 0.018, 3, 7)
				a.paint("#3d3d58")
				_line(a, [Vector3(0.27, 0.235, s * 0.050), Vector3(0.295, 0.285, s * 0.074), Vector3(0.335, 0.322, s * 0.098)], [0.008, 0.006, 0.005])
				a.paint(GOLD).ball(Vector3(0.341, 0.328, s * 0.101), 0.017, 4, 8)
		"mouse": # a round tub that spins, with a mouse on its edge
			var pink := m.lightened(0.06)
			a.paint("#3a3b48", 14)
			_turned(a, [[0.150, -0.030], [0.178, 0.000], [0.178, 0.045]])
			a.paint(pink)
			_turned(a, [[0.170, 0.030], [0.225, 0.045], [0.262, 0.085], [0.276, 0.135], [0.272, 0.188]])
			a.paint("#a58a74", PAD)
			_turned(a, [[0.255, 0.190], [0.252, 0.130], [0.240, 0.092], [0.0, 0.090]])
			_torus(a, Vector3(0, 0.190, 0), 0.264, 0.015, Color(CREAM), Color(CREAM), 8)
			a.paint("#8a5a48", PAD)
			_turned(a, [[0.050, 0.09], [0.050, 0.225], [0.042, 0.240], [0.0, 0.243]], 16)
			for i in 4:
				var t := TAU * (i + 0.5) / 4.0
				a.push(Transform3D(Basis(Vector3.UP, PI * 0.5 - t), Vector3(cos(t) * 0.12, 0.12, sin(t) * 0.12)))
				cushion(a, Vector3(0, -0.020, -0.002), Vector3(0.066, 0.022, 0.060))
				cushion(a, Vector3(0, 0.055, -0.066), Vector3(0.062, 0.075, 0.013))
				a.pop()
			_nose(a, [[0.235, 0.070, 0.080, 0.205], [0.28, 0.084, 0.070, 0.222], [0.34, 0.072, 0.080, 0.206], [0.39, 0.042, 0.098, 0.170], [0.412, 0.016, 0.115, 0.146]], pink, 1.0)
			a.paint("#ffbfd2").ball(Vector3(0.418, 0.136, 0), 0.018, 4, 8)
			for s: float in [-1.0, 1.0]:
				a.paint(pink).push(Transform3D(Basis(Vector3.UP, s * 0.35) * Basis.from_scale(Vector3(0.22, 1, 1)), Vector3(0.262, 0.232, s * 0.066))).ball(Vector3.ZERO, 0.043, 5, 10).pop()
				a.paint("#ffbfd2").push(Transform3D(Basis(Vector3.UP, s * 0.35) * Basis.from_scale(Vector3(0.16, 1, 1)), Vector3(0.269, 0.230, s * 0.067))).ball(Vector3.ZERO, 0.030, 4, 9).pop()
				a.paint(INK).ball(Vector3(0.362, 0.186, s * 0.040), 0.011, 3, 7)
				a.paint(CREAM)
				for q: float in [-0.10, 0.05, 0.20]: _line(a, [Vector3(0.398, 0.137, s * 0.026), Vector3(0.402, 0.140 + q * 0.12, s * 0.062), Vector3(0.392, 0.140 + q * 0.30, s * 0.100)], [0.0018, 0.0015, 0.0006])
			a.paint(pink.darkened(0.15))
			_line(a, [Vector3(-0.268, 0.090, 0.0), Vector3(-0.330, 0.082, 0.015), Vector3(-0.385, 0.110, 0.0), Vector3(-0.410, 0.165, -0.020), Vector3(-0.395, 0.210, -0.030)], [0.013, 0.011, 0.009, 0.007, 0.003])
			b.add(a)
		"ore":
			_tub(b, [[-0.265, 0.140, 0.07, 0.232], [-0.24, 0.160, 0.055, 0.232], [-0.05, 0.168, 0.05, 0.215], [0.15, 0.168, 0.05, 0.210], [0.29, 0.158, 0.055, 0.226], [0.322, 0.138, 0.07, 0.230]], m.darkened(0.25), Color("#6d728a"), 0.36, 3, Color("#b98c62"), 3)
			_benches(b, [0.12, -0.11], 0.09, 0.070, Color("#5a4030"))
			_bogies(b, 0.17)
			b.paint("#5b5f73", 14)
			for x: float in [-0.17, 0.02, 0.21]:
				var q := _u(x, 0.171, 0.046, 0.215, 0.36)
				for i in q.size() - 1: b.beam(q[i], q[i + 1], 0.010, 4)
			return _engine(a, m)
		"log":
			var wood := Color("#e8c48f")
			_tub(a, [[-0.44, 0.120, -0.05, 0.170], [-0.41, 0.150, -0.085, 0.195], [-0.20, 0.160, -0.095, 0.200], [0.10, 0.160, -0.095, 0.200], [0.28, 0.158, -0.095, 0.206], [0.34, 0.152, -0.090, 0.214]], m.darkened(0.25), wood, 0.95, BARK)
			_nose(a, [[0.335, 0.152, -0.090, 0.224], [0.40, 0.150, -0.085, 0.238], [0.46, 0.136, -0.072, 0.228]], m.darkened(0.25), 0.95, BARK, wood)
			for i in 4:
				var x := 0.20 - i * 0.15
				a.paint("#7a4a30", PAD)
				cushion(a, Vector3(x - 0.004, 0.160, 0), Vector3(0.055, 0.022, 0.088))
				if i < 3: cushion(a, Vector3(x - 0.066, 0.215, 0), Vector3(0.012, 0.055, 0.075))
			a.paint(m.darkened(0.3), BARK)
			_line(a, [Vector3(0.30, 0.17, 0.13), Vector3(0.335, 0.24, 0.175), Vector3(0.350, 0.275, 0.182)], [0.032, 0.024, 0.017])
			for i in 9: a.paint(Color("#5f9e4a").lightened((i % 3) * 0.08), 7).push(Transform3D(Basis(Vector3.UP, i * 1.25) * Basis(Vector3.RIGHT, 0.7), Vector3(0.352, 0.285, 0.184))).quad(Vector3(-0.003, 0, 0), Vector3(0.003, 0, 0), Vector3(0.011, 0.022, 0.003), Vector3(-0.011, 0.022, 0.003)).quad(Vector3(-0.011, 0.022, 0.003), Vector3(0.011, 0.022, 0.003), Vector3(0.001, 0.050, 0.0), Vector3(-0.001, 0.050, 0.0)).quad(Vector3(0.003, 0, 0), Vector3(-0.003, 0, 0), Vector3(-0.011, 0.022, 0.003), Vector3(0.011, 0.022, 0.003)).quad(Vector3(0.011, 0.022, 0.003), Vector3(-0.011, 0.022, 0.003), Vector3(-0.001, 0.050, 0.0), Vector3(0.001, 0.050, 0.0)).pop()
			b.add(a)
		"ring":
			for x: float in [-0.13, 0.13]: _torus(a, Vector3(x, 0.045, 0), 0.125, 0.055, m, Color(CREAM), 8)
			a.paint(m.darkened(0.2)).box(Vector3(0, 0.0, 0), Vector3(0.10, 0.05, 0.10))
			b.add(a)
		"raft":
			a.paint(m.darkened(0.35), 12).cyl(Vector3(0, -0.03, 0), 0.30, 0.31, 0.055, 14)
			_torus(a, Vector3(0, 0.035, 0), 0.335, 0.075, m, c[1], 14)
			for i in 8:
				var t := TAU * i / 8.0
				a.push(Transform3D(Basis(Vector3.UP, -t), Vector3.ZERO))
				a.paint("#4d7391", PAD)
				cushion(a, Vector3(0.222, 0.042, 0), Vector3(0.050, 0.022, 0.066))
				a.push(Transform3D(Basis(Vector3.BACK, -0.16), Vector3(0.290, 0.112, 0)))
				cushion(a, Vector3.ZERO, Vector3(0.015, 0.056, 0.058))
				a.paint("#e8e2d4", PAD)
				cushion(a, Vector3(-0.004, 0.068, 0), Vector3(0.013, 0.020, 0.036))
				a.pop()
				a.pop()
			a.paint(STEEL, METAL).cyl(Vector3(0, 0.02, 0), 0.026, 0.018, 0.16, 8)
			_torus(a, Vector3(0, 0.181, 0), 0.044, 0.0075, Color(STEEL), Color(STEEL), 1, Transform3D.IDENTITY, METAL)
			for i in 4: a.beam(Vector3(0, 0.178, 0), Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * 0.044 + Vector3(0, 0.181, 0), 0.005)
			b.add(a)
		"barge":
			_tub(a, [[-0.64, 0.24, 0.02, 0.235], [-0.60, 0.33, -0.03, 0.240], [-0.40, 0.365, -0.055, 0.240], [0.20, 0.365, -0.055, 0.245], [0.45, 0.355, -0.05, 0.270], [0.62, 0.325, -0.03, 0.335]], m, Color(CREAM), 0.5)
			_nose(a, [[0.615, 0.325, -0.03, 0.352], [0.67, 0.315, -0.02, 0.362], [0.73, 0.285, 0.01, 0.340], [0.79, 0.225, 0.07, 0.290], [0.83, 0.140, 0.14, 0.240]], m, 0.6)
			for i in 4:
				var x := 0.41 - i * 0.25
				for z in 4:
					a.paint(c[0], PAD)
					cushion(a, Vector3(x - 0.005, 0.200, -0.225 + z * 0.15), Vector3(0.060, 0.022, 0.068))
					cushion(a, Vector3(x - 0.080, 0.290, -0.225 + z * 0.15), Vector3(0.018, 0.080, 0.066))
				a.paint(STEEL, METAL).beam(Vector3(x - 0.10, 0.345, -0.30), Vector3(x - 0.10, 0.345, 0.30), 0.008)
			b.add(a)
		"kart":
			a.paint("#3a3b48", 14).box(Vector3(-0.02, 0.015, 0), Vector3(0.40, 0.022, 0.16))
			_nose(a, [[0.150, 0.055, 0.04, 0.130], [0.20, 0.078, 0.03, 0.165], [0.25, 0.085, 0.022, 0.168], [0.30, 0.080, 0.020, 0.125], [0.34, 0.055, 0.025, 0.070]], m, 0.7)
			for s: float in [-1.0, 1.0]:
				_nose(a, [[-0.09, 0.020, 0.02, 0.075], [-0.06, 0.030, 0.015, 0.090], [0.05, 0.030, 0.015, 0.085], [0.09, 0.018, 0.02, 0.065]], m, 0.6, 0, null, s * 0.125)
				for q in [[0.165, 0.040, 0.150, 0.045], [-0.155, 0.048, 0.150, 0.062]]: _wheel(a, Vector3(q[0], q[1], s * q[2]), q[1], q[3])
			a.paint("#26262e", PAD)
			cushion(a, Vector3(-0.055, 0.050, 0), Vector3(0.065, 0.022, 0.066))
			cushion(a, Vector3(-0.135, 0.130, 0), Vector3(0.018, 0.090, 0.066))
			a.paint(STEEL, METAL).beam(Vector3(0.135, 0.11, 0), Vector3(0.118, 0.175, 0), 0.007)
			a.paint("#4a4c58", 14).box(Vector3(-0.21, 0.035, 0), Vector3(0.09, 0.085, 0.11))
			a.paint(STEEL, METAL)
			_line(a, [Vector3(-0.21, 0.09, 0.06), Vector3(-0.25, 0.10, 0.085), Vector3(-0.30, 0.09, 0.085)], 0.013)
			a.paint(CREAM).push(Transform3D(Basis.from_scale(Vector3(1, 0.3, 1)), Vector3(0.225, 0.166, 0))).ball(Vector3.ZERO, 0.045, 3, 9).pop()
			b.add(a)
		"hook":
			for k: Kit in [a, b]:
				k.paint("#3a3b48", 14).box(Vector3(0, -0.065, 0), Vector3(0.44, 0.045, 0.34))
				_nose(k, [[-0.26, 0.05, -0.150, -0.095], [-0.23, 0.095, -0.170, -0.070], [0.0, 0.105, -0.175, -0.065], [0.22, 0.095, -0.170, -0.070], [0.26, 0.05, -0.150, -0.095]], m, 0.6)
				_bogies(k, 0.15, -0.055, -1.0)
				for x: float in [-0.13, 0.13]:
					k.paint("#3a3b48", 14)
					_line(k, [Vector3(x - 0.02, -0.15, 0), Vector3(x - 0.055, -0.27, 0), Vector3(x - 0.085, -0.40, 0), Vector3(x - 0.085, -0.56, 0)], [0.030, 0.026, 0.024, 0.022])
					for s: float in [-1.0, 1.0]:
						k.paint(m, 0)
						cushion(k, Vector3(x - 0.075, -0.440, s * 0.08), Vector3(0.022, 0.150, 0.070))
						k.paint("#26262e", PAD)
						cushion(k, Vector3(x - 0.002, -0.590, s * 0.08), Vector3(0.060, 0.022, 0.062))
						cushion(k, Vector3(x - 0.058, -0.450, s * 0.08), Vector3(0.012, 0.115, 0.052))
						cushion(k, Vector3(x - 0.050, -0.345, s * 0.08), Vector3(0.016, 0.034, 0.040))
			_nose(a, [[0.24, 0.095, -0.170, -0.070], [0.30, 0.092, -0.168, -0.074], [0.38, 0.065, -0.155, -0.088], [0.45, 0.025, -0.135, -0.108]], m, 0.8)
			a.paint("#ffe9b8", 0, 0.8).ball(Vector3(0.36, -0.12, 0.066), 0.020, 3, 7).ball(Vector3(0.36, -0.12, -0.066), 0.020, 3, 7)
		"puffer": # a small steam engine with its driver, and open coaches with a striped roof
			_park_engine(a, m)
			_bogies(b, 0.20)
			_tub(b, [[-0.345, 0.150, 0.075, 0.196], [-0.325, 0.182, 0.055, 0.208], [-0.24, 0.190, 0.050, 0.178], [0.0, 0.190, 0.050, 0.174], [0.24, 0.190, 0.050, 0.178], [0.325, 0.182, 0.055, 0.208], [0.345, 0.150, 0.075, 0.196]], m, Color(CREAM), 0.35, 0, Color("#c39566"), 3)
			for x: float in [0.20, -0.01, -0.22]:
				b.paint("#b57f4c", 3)
				for q: float in [-0.036, 0.0, 0.036]: b.box(Vector3(x + q, 0.082, 0), Vector3(0.030, 0.011, 0.335), false)
				b.push(Transform3D(Basis(Vector3.BACK, 0.14), Vector3(x - 0.062, 0.095, 0)))
				for q: float in [0.012, 0.050, 0.088]: b.box(Vector3(0, q, 0), Vector3(0.010, 0.030, 0.335), false)
				b.pop()
			b.paint("#e3b352", 0)
			for x: float in [-0.315, 0.315]:
				for s: float in [-1.0, 1.0]: b.beam(Vector3(x, 0.20, s * 0.170), Vector3(x, 0.575, s * 0.186), 0.0075)
			for x: float in [-0.345, 0.0, 0.345]:
				var bow := []
				for j in 9: bow.append(Vector3(x, 0.565 + 0.050 * cos((j - 4.0) / 4.0 * PI * 0.5), 0.232 * (j - 4.0) / 4.0))
				_line(b, bow, 0.006)
			for up in 2:
				var rows := []
				for x: float in [-0.365, 0.0, 0.365]:
					var row := PackedVector3Array()
					for j in 13: row.append(Vector3(x, 0.572 + up * 0.008 + 0.050 * cos((j - 6.0) / 6.0 * PI * 0.5), 0.240 * (j - 6.0) / 6.0))
					rows.append(row)
				b.paint(m.lightened(0.12) if up else Color(CREAM), 6 if up else 5)
				skin(b, rows, -1.0 if up else 1.0)
			b.paint(m.lightened(0.12), 6)
			for s: float in [-1.0, 1.0]: # the edge of the cloth hangs down in little waves
				for j in 24:
					var x0 := -0.365 + 0.73 * j / 24.0
					var x1 := x0 + 0.73 / 24.0
					var y0 := 0.550 - 0.012 * absf(sin(j * PI / 4.0))
					var y1 := 0.550 - 0.012 * absf(sin((j + 1) * PI / 4.0))
					for q: Array in [[x0, x1, y0, y1], [x1, x0, y1, y0]]: b.quad(Vector3(q[0], q[2], s * 0.240), Vector3(q[1], q[3], s * 0.240), Vector3(q[1], 0.576, s * 0.240), Vector3(q[0], 0.576, s * 0.240))
		_: return false
	return true

# ---- parts
## Half a pipe across the car at x, from the right edge under the floor to the left one. sq: 1 is round, near 0 is a box.
static func _u(x: float, w: float, lo: float, hi: float, sq: float, z := 0.0) -> PackedVector3Array:
	var o := PackedVector3Array()
	for j in 17:
		var a := PI * j / 16.0
		var q := cos(a)
		o.append(Vector3(x, hi - (hi - lo) * pow(sin(a) if j > 0 and j < 16 else 0.0, sq), z + w * signf(q) * pow(absf(q), sq)))
	return o
## All the way round.
static func _o(x: float, w: float, lo: float, hi: float, sq: float, z := 0.0) -> PackedVector3Array:
	var o := PackedVector3Array()
	for j in 33:
		var a := TAU * j / 32.0
		var q := cos(a)
		var u := sin(a)
		o.append(Vector3(x, (lo + hi) * 0.5 + (hi - lo) * 0.5 * signf(u) * pow(absf(u), sq), z + w * signf(q) * pow(absf(q), sq)))
	return o
## A smooth skin over rows of points. out: 1 when the rows seen from outside run up to the left of the way ahead, otherwise -1.
static func skin(k: Kit, rows: Array, out := 1.0, closed := false) -> void:
	var n := rows.size()
	var m: int = rows[0].size()
	var nn: Array[PackedVector3Array] = []
	for i in n:
		var a := PackedVector3Array()
		for j in m:
			var du: Vector3 = rows[mini(i + 1, n - 1)][j] - rows[maxi(i - 1, 0)][j]
			var dv: Vector3 = rows[i][(j + 1 if j < m - 1 else (1 if closed else j))] - rows[i][(j - 1 if j > 0 else (m - 2 if closed else j))]
			a.append(du.cross(dv).normalized() * out)
		nn.append(a)
	var x := 0.0
	for i in n - 1:
		var on: float = x + rows[i][m / 2].distance_to(rows[i + 1][m / 2])
		var y := 0.0
		for j in m - 1:
			var to: float = y + rows[i][j].distance_to(rows[i][j + 1])
			if out > 0.0: k.quad_s(rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1], nn[i][j], nn[i + 1][j], nn[i + 1][j + 1], nn[i][j + 1], Vector2(x, to), Vector2(on, y))
			else: k.quad_s(rows[i + 1][j], rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], nn[i + 1][j], nn[i][j], nn[i][j + 1], nn[i + 1][j + 1], Vector2(on, to), Vector2(x, y))
			y = to
		x = on
static func _lid(k: Kit, row: PackedVector3Array, back: bool) -> void:
	var mid := Vector3.ZERO
	for p in row: mid += p
	mid /= row.size()
	for j in row.size(): # a half pipe is closed along its top
		var on := row[(j + 1) % row.size()]
		if on.distance_squared_to(row[j]) < 0.0000001: continue
		if back: k.tri(mid, on, row[j])
		else: k.tri(mid, row[j], on)
static func _line(k: Kit, pts: Array, size: Variant) -> void:
	var s := []
	for i in pts.size(): s.append(size[i] if size is Array else size)
	Figure.limb(k, pts, s, 8)
## An open body: outside, lining, a rolled edge. secs: x, half as wide, lowest and highest place.
static func _more(secs: Array, times: int) -> Array: # sections in between, on a soft curve
	var o := []
	for i in secs.size() - 1:
		for q in times:
			var t := float(q) / times
			var s := []
			for c in 4: s.append(cubic_interpolate(secs[i][c], secs[i + 1][c], secs[maxi(i - 1, 0)][c], secs[mini(i + 2, secs.size() - 1)][c], t))
			o.append(s)
	o.append(secs[-1])
	return o
## up: how far its floor lies above its bottom.
static func _tub(k: Kit, secs: Array, col: Color, trim: Color, sq: float, pat := 0, pad := Color("#bfa088"), pad_pat := PAD, up := 0.030) -> void:
	secs = _more(secs, 2)
	var o := []
	var i := []
	var r := []
	var l := []
	for s in secs:
		o.append(_u(s[0], s[1], s[2], s[3], sq))
		i.append(_u(s[0], s[1] - 0.014, s[2] + up, s[3], sq))
		r.append(Vector3(s[0], s[3] + 0.001, s[1] - 0.007))
		l.append(Vector3(s[0], s[3] + 0.001, -s[1] + 0.007))
	k.paint(col, pat)
	skin(k, o, -1.0)
	_lid(k, o[0], true)
	_lid(k, o[-1], false)
	k.paint(pad, pad_pat)
	var from := k.w.size()
	skin(k, i, 1.0)
	_lid(k, i[0], false)
	_lid(k, i[-1], true)
	for q in range(from, k.w.size()): k.w[q].y = -0.15 - 0.30 * clampf((0.21 - k.v[q].y) / 0.16, 0.0, 1.0) # the inside, and how deep: the sun gets there from above only
	k.paint(trim, 0)
	_rim(k, r, l, 0.0085)
## The rolled edge: along the right side, across the front, back along the left, across the back, with round corners.
static func _rim(k: Kit, r: Array, l: Array, thick: float) -> void:
	var n := r.size()
	var way := [(r[0] + l[0]) * 0.5]
	var corner := func(a: Vector3, p: Vector3, b: Vector3) -> void:
		var from := p + (a - p).normalized() * 0.026
		var to := p + (b - p).normalized() * 0.026
		for i in 5: way.append(from.lerp(p, i / 4.0).lerp(p.lerp(to, i / 4.0), i / 4.0))
	corner.call(way[0], r[0], r[1])
	for i in range(1, n - 1): way.append(r[i])
	corner.call(r[n - 2], r[n - 1], l[n - 1])
	corner.call(r[n - 1], l[n - 1], l[n - 2])
	for i in range(n - 2, 0, -1): way.append(l[i])
	corner.call(l[1], l[0], way[0])
	way.append(way[0])
	var rows := []
	for i in way.size():
		var d: Vector3 = way[(i + 1) % (way.size() - 1)] - way[(i - 1 + way.size() - 1) % (way.size() - 1)]
		var side := d.cross(Vector3.UP).normalized()
		var up := side.cross(d).normalized()
		var row := PackedVector3Array()
		for j in 9: row.append(way[i] + (side * cos(TAU * j / 8.0) + up * sin(TAU * j / 8.0)) * thick)
		rows.append(row)
	skin(k, rows, 1.0, true)
## A closed body before the riders: bonnet and dashboard. front: what its last face is made of.
static func _nose(k: Kit, secs: Array, col: Color, sq: float, pat := 0, front: Variant = null, z := 0.0, pad := Color("#bfa088")) -> void:
	var o := []
	for s in _more(secs, 3): o.append(_o(s[0], s[1], s[2], s[3], sq, z))
	k.paint(col, pat)
	skin(k, o, 1.0, true)
	if front != null: k.paint(front, BARK)
	_lid(k, o[-1], true)
	k.paint(pad.darkened(0.25), PAD)
	var back: PackedVector3Array = o[0].duplicate()
	var top: float = secs[0][3]
	for j in back.size(): back[j].x -= 0.004 * smoothstep(top - 0.012, top - 0.05, back[j].y) # not in one plane with the inside of the tub, but behind its rim
	_lid(k, back, false)
## A stripe that lies on a nose, so far from its middle. size: half as thick and half as wide. from, to: which part of the nose.
static func _stripe(k: Kit, secs: Array, z: float, sq: float, size: Vector2, from := 0.0, to := 1.0) -> void:
	var l := []
	var all := _more(secs, 3)
	for i in all.size():
		var t := float(i) / (all.size() - 1)
		var s: Array = all[i]
		if t < from or t > to or absf(z) >= s[1] * 0.96: continue
		var u := pow(sqrt(1.0 - pow(absf(z) / s[1], 2.0 / sq)), sq)
		l.append(Vector3(s[0], (s[2] + s[3]) * 0.5 + (s[3] - s[2]) * 0.5 * u - size.x * 0.3, z))
	if l.size() > 1: _line(k, l, size)
## Something round: turns a profile (how far from the middle, how high) round the upright axis. Going up it is seen from outside, going down from inside.
static func _turned(k: Kit, prof: Array, n := 24) -> void:
	var rows := []
	for q in prof:
		var row := PackedVector3Array()
		for j in n + 1: row.append(Vector3(cos(TAU * j / n) * q[0], q[1], sin(TAU * j / n) * q[0]))
		rows.append(row)
	skin(k, rows, 1.0, true)
## Something soft to sit on. half: half its size.
static func cushion(k: Kit, p: Vector3, half: Vector3, sq := 0.42) -> void:
	var rows := []
	for i in 6:
		var a := lerpf(-PI * 0.5, PI * 0.5, i / 5.0)
		var r := pow(maxf(cos(a), 0.0), sq) if i > 0 and i < 5 else 0.0
		var row := PackedVector3Array()
		for j in 13:
			var t := TAU * j / 12.0
			row.append(p + Vector3(half.x * r * signf(cos(t)) * pow(absf(cos(t)), sq), half.y * signf(sin(a)) * pow(absf(sin(a)), sq), half.z * r * signf(sin(t)) * pow(absf(sin(t)), sq)))
		if i == 0 or i == 5: # nearly closed, so that the light still knows which way is up
			for j in 13: row[j] = p + (rows[-1][j] - p if i == 5 else Vector3(half.x * signf(cos(TAU * j / 12.0)) * pow(absf(cos(TAU * j / 12.0)), sq), 0, half.z * signf(sin(TAU * j / 12.0)) * pow(absf(sin(TAU * j / 12.0)), sq))) * Vector3(0.6, 0, 0.6) + Vector3(0, half.y * (1.0 if i == 5 else -1.0), 0)
		rows.append(row)
	skin(k, rows, 1.0, true)
	_lid(k, rows[-1], true)
static func _benches(k: Kit, at: Array, y: float, z: float, col: Color) -> void:
	for x: float in at:
		k.paint(col, PAD)
		for s: float in [-1.0, 1.0]:
			cushion(k, Vector3(x - 0.004, y - 0.021, s * z), Vector3(0.062, 0.022, 0.070))
			k.push(Transform3D(Basis(Vector3.BACK, 0.10), Vector3(x - 0.066, y + 0.050, s * z)))
			cushion(k, Vector3.ZERO, Vector3(0.015, 0.075, 0.068))
			cushion(k, Vector3(-0.002, 0.098, 0), Vector3(0.013, 0.030, 0.046))
			k.pop()
## up: -1 when the car hangs under its rails.
static func _bogies(k: Kit, x: float, y := 0.0, up := 1.0) -> void:
	for sx: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			k.paint("#3a3b48", 14).box(Vector3(sx * x, y + 0.005 * up - 0.018, s * 0.176), Vector3(0.125, 0.040, 0.020))
			for q: float in [-0.038, 0.038]: _wheel(k, Vector3(sx * x + q, y + 0.052 * up, s * 0.158), 0.024, 0.024)
			k.paint("#c98a3a", PAD).cyl(Vector3(sx * x, y - 0.012, s * 0.208), 0.020, 0.020, 0.020, 6).cyl(Vector3(sx * x, y - 0.012, s * 0.208), 0.008, 0.008, 0.024, 4)
static func _wheel(k: Kit, p: Vector3, r: float, wide: float) -> void:
	k.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p))
	k.paint("#1f1f27", PAD).cyl(Vector3(0, -wide * 0.5, 0), r, r, wide, 8)
	k.push(Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)).cyl(Vector3(0, -wide * 0.5, 0), r, r, wide, 8).pop()
	k.paint(STEEL, METAL).cyl(Vector3(0, -wide * 0.55, 0), r * 0.5, r * 0.5, wide * 1.1, 6)
	k.push(Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)).cyl(Vector3(0, -wide * 0.55, 0), r * 0.5, r * 0.5, wide * 1.1, 6).pop(2)
## A swimming ring in two colours, so many pieces of them.
static func _torus(k: Kit, p: Vector3, r: float, thick: float, one: Color, two: Color, parts: int, lean := Transform3D.IDENTITY, pat := 0) -> void:
	k.push(lean)
	var each := maxi(2, 32 / parts)
	for q in parts:
		var rows := []
		for i in each + 1:
			var a := TAU * (q + float(i) / each) / parts
			var row := PackedVector3Array()
			for j in 13:
				var t := TAU * j / 12.0
				row.append(p + Vector3(cos(a), 0, sin(a)) * (r + cos(t) * thick) + Vector3(0, sin(t) * thick, 0))
			rows.append(row)
		k.paint(one if q % 2 == 0 else two, pat)
		skin(k, rows, -1.0, true)
	k.pop()
static func _park_engine(a: Kit, m: Color) -> void:
	a.paint("#33323f", 14).box(Vector3(0.02, 0.045, 0), Vector3(0.72, 0.040, 0.30))
	_bogies(a, 0.21)
	# the tender: coal, and a seat
	_tub(a, [[-0.350, 0.128, 0.085, 0.196], [-0.335, 0.146, 0.080, 0.204], [-0.20, 0.150, 0.080, 0.200], [-0.09, 0.150, 0.080, 0.176], [-0.045, 0.142, 0.085, 0.172]], m, Color(GOLD), 0.30, 0, Color("#4b4450"))
	a.paint("#5d5c68", 10)
	for i in 40: a.push(Transform3D(Basis(Vector3(1.0, 0.7, 0.4).normalized(), i * 1.9), Vector3(-0.325 + (i % 5) * 0.031, 0.158 + (i * 7 % 6) * 0.006, -0.112 + (i * 11 % 8) * 0.032))).box(Vector3(0, -0.018, 0), Vector3(0.044, 0.036, 0.038) * (0.80 + (i * 5 % 4) * 0.12), false).pop()
	a.paint("#7a4a30", PAD)
	cushion(a, Vector3(-0.135, 0.155, -0.030), Vector3(0.040, 0.020, 0.070))
	_driver(a, Vector3(-0.135, 0.176, -0.045))
	# the boiler, with all its brass
	_nose(a, [[-0.015, 0.082, 0.100, 0.264], [0.10, 0.082, 0.100, 0.264], [0.245, 0.082, 0.100, 0.264]], m, 1.0)
	_nose(a, [[0.240, 0.090, 0.092, 0.272], [0.325, 0.090, 0.092, 0.272], [0.332, 0.078, 0.104, 0.260], [0.350, 0.066, 0.116, 0.248], [0.355, 0.030, 0.152, 0.212]], Color("#2f2f3b"), 1.0, 14)
	for x: float in [0.03, 0.10, 0.17, 0.236]: _torus(a, Vector3.ZERO, 0.083, 0.0055, Color(GOLD), Color(GOLD), 1, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.182, 0)), METAL)
	a.paint(GOLD, METAL).cyl(Vector3(0.10, 0.258, 0), 0.034, 0.030, 0.026, 9, true, false).ball(Vector3(0.10, 0.284, 0), 0.030, 4, 9)
	a.paint("#2f2f3b", 14)
	_line(a, [Vector3(0.285, 0.262, 0), Vector3(0.285, 0.285, 0), Vector3(0.285, 0.335, 0), Vector3(0.285, 0.362, 0), Vector3(0.285, 0.390, 0)], [0.036, 0.026, 0.028, 0.034, 0.044])
	a.paint(GOLD, METAL)
	_torus(a, Vector3(0.285, 0.390, 0), 0.040, 0.007, Color(GOLD), Color(GOLD), 1, Transform3D.IDENTITY, METAL)
	for s: float in [-1.0, 1.0]: _line(a, [Vector3(-0.02, 0.215, s * 0.096), Vector3(0.10, 0.218, s * 0.098), Vector3(0.26, 0.215, s * 0.100)], 0.0045)
	a.ball(Vector3(0.18, 0.276, 0), 0.013, 3, 7).beam(Vector3(0.18, 0.262, 0), Vector3(0.18, 0.276, 0), 0.006) # the whistle
	for q in [[0.215, 0.030, 0.021], [0.212, -0.026, 0.017]]:
		a.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.022, q[0], q[1])))
		a.paint(GOLD, METAL).cyl(Vector3.ZERO, q[2], q[2], 0.008, 9)
		a.paint("#f7f2e4", 0, 0.15).cyl(Vector3(0, 0.0065, 0), q[2] * 0.82, q[2] * 0.82, 0.003, 9).pop()
	a.paint("#ffe9b8", 0, 0.9).ball(Vector3(0.352, 0.292, 0), 0.024, 3, 8)
	a.paint(GOLD, METAL).cyl(Vector3(0.335, 0.262, 0), 0.010, 0.010, 0.012, 6)
	a.paint("#d8473f", 0).box(Vector3(0.375, 0.040, 0), Vector3(0.020, 0.060, 0.30), false)
	a.paint("#33323f", 14)
	for i in 7: a.beam(Vector3(0.38, 0.045, -0.13 + i * 0.0433), Vector3(0.45, -0.035, (-0.13 + i * 0.0433) * 0.72), 0.007)
## Whoever drives it: blue clothes, a red scarf, a cap. Looks ahead.
static func _driver(k: Kit, at: Vector3) -> void:
	k.push(Transform3D(Basis(Vector3.UP, PI * 0.5), at))
	k.paint("#4a6fa5", PAD)
	Figure.soft(k, [Vector3(0, -0.010, 0), Vector3(0, 0.0, 0), Vector3(0, 0.05, -0.002), Vector3(0, 0.108, 0.002), Vector3(0, 0.145, -0.002), Vector3(0, 0.162, -0.003), Vector3(0, 0.172, -0.003)], [Vector2(0.03, 0.03), Vector2(0.054, 0.042), Vector2(0.050, 0.039), Vector2(0.060, 0.043), Vector2(0.062, 0.036), Vector2(0.036, 0.028), Vector2(0.019, 0.018)], 12, true)
	for s: float in [-1.0, 1.0]:
		Figure.soft(k, [Vector3(s * 0.048, 0.146, 0), Vector3(s * 0.063, 0.138, 0.002), Vector3(s * 0.076, 0.105, 0.012), Vector3(s * 0.077, 0.082, 0.032), Vector3(s * 0.066, 0.080, 0.070), Vector3(s * 0.058, 0.082, 0.084)], [0.020, 0.0225, 0.0205, 0.0195, 0.0165, 0.0145], 9, true)
		Figure.limb(k, [Vector3(s * 0.027, 0.012, 0.0), Vector3(s * 0.032, 0.016, 0.06), Vector3(s * 0.034, 0.014, 0.10)], [0.028, 0.027, 0.020], 8)
		k.paint("#e3a981", 31)
		Figure._egg(k, Vector3(s * 0.052, 0.083, 0.094), Vector3(0.012, 0.012, 0.017), 3, 5)
		k.paint("#4a6fa5", PAD)
	_torus(k, Vector3(0, 0.176, 0), 0.020, 0.010, Color("#d8473f"), Color("#d8473f"), 1, Transform3D.IDENTITY, PAD)
	k.paint("#e3a981", 31)
	Figure._egg(k, Vector3(0, 0.225, 0.004), Vector3(0.0385, 0.049, 0.044), 4, 7)
	for s: float in [-1.0, 1.0]: Figure._egg(k, Vector3(s * 0.038, 0.222, 0.002), Vector3(0.006, 0.011, 0.009), 2, 4)
	k.paint("#6b4a35", PAD)
	Figure._egg(k, Vector3(0, 0.232, -0.004), Vector3(0.0430, 0.0470, 0.0480), 4, 7, 0.56, -0.42)
	k.paint("#33456f", PAD)
	Figure._egg(k, Vector3(0, 0.243, -0.002), Vector3(0.0480, 0.046, 0.0520), 4, 8, 0.50)
	_torus(k, Vector3(0, 0.243, -0.002), 0.046, 0.006, Color("#26345a"), Color("#26345a"), 1, Transform3D.IDENTITY, PAD)
	k.box(Vector3(0, 0.239, 0.056), Vector3(0.060, 0.006, 0.040), false).pop()
static func _engine(a: Kit, m: Color) -> bool:
	a.paint("#33323f", 14).box(Vector3(0.035, 0.045, 0), Vector3(0.51, 0.05, 0.32)) # not so far back that it reaches into our wagon where the line dips
	_bogies(a, 0.17)
	# low enough to look over it, and an open cab: we sit right behind
	_nose(a, [[-0.08, 0.084, 0.092, 0.260], [0.10, 0.084, 0.092, 0.260], [0.27, 0.084, 0.092, 0.260], [0.275, 0.074, 0.102, 0.250], [0.300, 0.064, 0.112, 0.240], [0.306, 0.046, 0.130, 0.222]], m.darkened(0.1), 1.0, 14, INK)
	a.paint(GOLD, METAL)
	for x: float in [-0.04, 0.10, 0.24]: _torus(a, Vector3.ZERO, 0.084, 0.006, Color(GOLD), Color(GOLD), 4, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.176, 0)), METAL)
	a.ball(Vector3(0.31, 0.176, 0), 0.018, 3, 7)
	for q in [[0.196, 0.040, 0.026], [0.192, -0.030, 0.021], [0.140, 0.006, 0.019]]: # what the driver looks at
		a.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.111, q[0], q[1])))
		a.paint(GOLD, METAL).cyl(Vector3.ZERO, q[2], q[2], 0.010, 9)
		a.paint("#f7f2e4", 0, 0.15).cyl(Vector3(0, 0.0085, 0), q[2] * 0.82, q[2] * 0.82, 0.004, 9)
		a.paint("#d8473f").box(Vector3(q[2] * 0.25, 0.0125, 0), Vector3(q[2] * 0.7, 0.001, 0.003)).pop()
	a.paint(INK, 14).cyl(Vector3(0.20, 0.245, 0), 0.022, 0.028, 0.085, 9).cyl(Vector3(0.20, 0.330, 0), 0.042, 0.031, 0.036, 10)
	a.paint(GOLD, METAL).ball(Vector3(0.07, 0.262, 0), 0.032, 3, 8, 1.1)
	a.paint("#ffe9a8", 0, 1.0).ball(Vector3(0.285, 0.262, 0), 0.025, 3, 7)
	a.paint(m, 3)
	for s: float in [-1.0, 1.0]: a.box(Vector3(-0.160, 0.095, s * 0.148), Vector3(0.12, 0.13, 0.022))
	a.box(Vector3(-0.092, 0.095, 0), Vector3(0.020, 0.137, 0.30))
	a.paint(GOLD, METAL)
	for s: float in [-1.0, 1.0]: _line(a, [Vector3(-0.216, 0.226, s * 0.148), Vector3(-0.17, 0.236, s * 0.148), Vector3(-0.110, 0.238, s * 0.148), Vector3(-0.092, 0.240, s * 0.130)], 0.0065)
	_line(a, [Vector3(-0.092, 0.240, -0.130), Vector3(-0.092, 0.241, 0.0), Vector3(-0.092, 0.240, 0.130)], 0.0065)
	a.beam(Vector3(-0.118, 0.225, -0.085), Vector3(-0.165, 0.262, -0.088), 0.005).paint("#d8473f").ball(Vector3(-0.165, 0.264, -0.088), 0.011, 3, 8) # the lever
	return true
