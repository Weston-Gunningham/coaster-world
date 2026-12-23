class_name Gate
extends RefCounted
## The way into a park. It grows with your fame: a wooden sign, then painted towers, then a golden arch with the world on top.
## Middle of the gate tile at the origin; the path runs along z and +z is the street.

const CREAM := "#fff6e2"; const GOLD := "#f2bc52"; const CORAL := "#e2574f"; const TEAL := "#1f9aa3"; const WOOD := "#b98a5e"; const NAVY := "#3d3f6b"; const STONE := "#b7b0c0"
# letters three wide and five high
const ABC := { "A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111", "M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100", "Q": "010101101110011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101", "Y": "101101010010010", "Z": "111001010100111", "0": "111101101101111", "1": "010110010010111", "2": "110001010100111", "3": "110001010001110", "4": "101101111001001", "5": "111100110001110", "6": "011100111101111", "7": "111001010010010", "8": "111101111101111", "9": "111101111001110", "'": "010010000000000", "&": "010101010101011", "!": "010010010000010", "-": "000000111000000", ".": "000000000000010" }

const DOT := 0.0625              # one pixel of the picture at the usual zoom, so that letters stay crisp
static func _dot(letters: int, lines: int, wide: float, high: float) -> float:
	var u := minf(wide / (letters * 4 - 1), high / (lines * 6 - 1) / 0.816)
	return floorf(u / DOT + 0.02) * DOT if u >= DOT * 0.98 else u
## Writes a name as large as it fits, on two lines when that makes it larger. Facing +z.
static func write(k: Kit, text: String, mid: Vector3, wide: float, high: float) -> void:
	var words := text.strip_edges().to_upper().split(" ", false)
	if words.is_empty(): return
	var rows: Array = [" ".join(words)]
	var u := _dot(rows[0].length(), 1, wide, high)
	for i in range(1, words.size()):
		var two: Array = [" ".join(words.slice(0, i)), " ".join(words.slice(i))]
		var s := _dot(maxi(two[0].length(), two[1].length()), 2, wide, high)
		if s > u + 0.001:
			u = s
			rows = two
	var v := u * 0.816 # looked at from above, a row is as tall as a column is wide
	var y0 := mid.y + (rows.size() * 6 - 1) * v * 0.5
	for line: String in rows:
		var x0 := mid.x - roundf((line.length() * 4 - 1) * 0.5) * u
		for i in line.length():
			var g: String = ABC.get(line[i], "")
			for q in g.length():
				if g[q] != "1": continue
				var x := x0 + (i * 4 + q % 3) * u
				var y := y0 - (q / 3) * v
				k.quad(Vector3(x, y - v, mid.z), Vector3(x + u, y - v, mid.z), Vector3(x + u, y, mid.z), Vector3(x, y, mid.z))
		y0 -= v * 6.0

static func build(k: Kit, rank: int, name: String) -> void:
	if rank < 2: _wooden(k, name)
	elif rank < 5: _painted(k, name)
	else: _golden(k, name)
	_street(k)

static func _flag(k: Kit, p: Vector3, h: float, c: String) -> void:
	k.paint(CREAM).beam(p, p + Vector3(0, h, 0), 0.022, 4); var a := p + Vector3(0.02, h, 0); k.paint(c, 0, 0.0, 0.8); k.tri(a + Vector3(0, -0.22, 0), a + Vector3(0.36, -0.11, 0), a); k.tri(a + Vector3(0.36, -0.11, 0), a + Vector3(0, -0.22, 0), a)
static func _boards(k: Kit, y: float, w: float, h: float, c: String, edge: String, name: String, ink: String, out: float) -> void:
	k.paint(edge).box(Vector3(0, y + 0.02, 0), Vector3(w - 0.24, h + 0.02, out * 2.0))
	for a: float in [0.0, PI]:
		k.push(Transform3D(Basis(Vector3.UP, a), Basis(Vector3.UP, a) * Vector3(0, 0, out)))
		_board(k, y, w, h, c, edge, name, ink)
		k.pop()
static func _board(k: Kit, y: float, w: float, h: float, c: String, edge: String, name: String, ink := CREAM) -> void:
	k.paint(edge).box(Vector3(0, y - 0.05, 0), Vector3(w + 0.12, h + 0.12, 0.12)); k.paint(c).box(Vector3(0, y, 0), Vector3(w, h, 0.17)); k.paint(ink, 0, 0.7); write(k, name, Vector3(0, y + h * 0.5, 0.092), w * 0.95, h * 0.88); k.push(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)); write(k, name, Vector3(0, y + h * 0.5, 0.092), w * 0.95, h * 0.88); k.pop()
	var n := int(w / 0.17)
	for i in n + 1:
		k.paint("#ffe9a8", 0, 1.0); for yy: float in [y - 0.02, y + h + 0.04]: k.ball(Vector3(-w * 0.5 + w * i / n, yy, 0.09), 0.028, 2, 5)
static func _booth(k: Kit, x: float) -> void:
	k.push(Transform3D(Basis.IDENTITY, Vector3(x, 0, 0.1))); k.paint(CREAM, 5).box(Vector3.ZERO, Vector3(0.74, 0.92, 0.70)); k.paint("#5a3a4a").box(Vector3(-0.06, 0.40, 0.33), Vector3(0.44, 0.34, 0.06)); k.paint(WOOD, 2).box(Vector3(-0.06, 0.34, 0.38), Vector3(0.52, 0.05, 0.16))
	for i in 6: k.paint(CORAL if i % 2 == 0 else CREAM); var a := -0.42 + i * 0.14; k.quad(Vector3(a, 0.90, 0.56), Vector3(a + 0.14, 0.90, 0.56), Vector3(a + 0.14, 1.22, 0), Vector3(a, 1.22, 0)); k.quad(Vector3(a + 0.14, 0.90, -0.42), Vector3(a, 0.90, -0.42), Vector3(a, 1.22, 0), Vector3(a + 0.14, 1.22, 0)); k.quad(Vector3(a, 0.83, 0.56), Vector3(a + 0.14, 0.83, 0.56), Vector3(a + 0.14, 0.90, 0.56), Vector3(a, 0.90, 0.56))
	k.paint(CREAM); k.tri(Vector3(0.42, 0.90, 0.56), Vector3(0.42, 0.90, -0.42), Vector3(0.42, 1.22, 0)); k.tri(Vector3(-0.42, 0.90, -0.42), Vector3(-0.42, 0.90, 0.56), Vector3(-0.42, 1.22, 0)); k.pop()

static func _wooden(k: Kit, name: String) -> void:
	k.paint(WOOD, 9); for x: float in [-1.0, 1.0]: k.beam(Vector3(x, 0, 0), Vector3(x, 1.95, 0), 0.085, 6, 0.07); k.beam(Vector3(x, 1.35, 0), Vector3(x * 0.62, 1.62, 0), 0.04, 4)
	k.beam(Vector3(-1.16, 1.62, 0), Vector3(1.16, 1.62, 0), 0.065, 5); k.paint(STONE, 10); for x: float in [-1.0, 1.0]: k.cyl(Vector3(x, 0, 0), 0.20, 0.13, 0.20, 7)
	_board(k, 1.50, 1.86, 0.66, CORAL, GOLD, name); _flag(k, Vector3(-1.0, 1.92, 0), 0.62, TEAL); _flag(k, Vector3(1.0, 1.92, 0), 0.62, GOLD); _booth(k, 1.62)
static func _tower(k: Kit, x: float, h: float, body: String, roof: String, gold: bool) -> void:
	k.paint(STONE, 11).box(Vector3(x, 0, 0), Vector3(0.86, 0.30, 0.86)); k.paint(body, 6).box(Vector3(x, 0.30, 0), Vector3(0.70, h - 0.3, 0.70)); k.paint(GOLD if gold else CREAM).box(Vector3(x, h, 0), Vector3(0.86, 0.12, 0.86)).box(Vector3(x, h * 0.55, 0), Vector3(0.76, 0.07, 0.76)); k.paint("#ffdf9a", 0, 0.8).box(Vector3(x, h * 0.68, 0), Vector3(0.24, 0.40, 0.72)).box(Vector3(x, h * 0.68, 0), Vector3(0.72, 0.40, 0.24)); k.paint(roof, 4).cyl(Vector3(x, h + 0.12, 0), 0.56, 0.0, 0.95, 8, false); _flag(k, Vector3(x, h + 0.98, 0), 0.55, GOLD if not gold else CORAL)
static func _painted(k: Kit, name: String) -> void:
	_tower(k, -1.12, 2.1, TEAL, CORAL, false); _tower(k, 1.12, 2.1, TEAL, CORAL, false); var pts := PackedVector2Array()
	for i in 13: var a := PI * i / 12.0; pts.append(Vector2(cos(a) * 0.80, 1.55 + sin(a) * 0.55))
	k.paint(CREAM); for i in 12: k.beam(Vector3(pts[i].x, pts[i].y, 0), Vector3(pts[i + 1].x, pts[i + 1].y, 0), 0.055, 5)
	_boards(k, 1.86, 2.3, 0.70, NAVY, GOLD, name, GOLD, 0.42); k.paint(CORAL).ball(Vector3(0, 2.62, 0), 0.13, 4, 8); _booth(k, 1.98)
static func _golden(k: Kit, name: String) -> void:
	_tower(k, -1.22, 2.9, CREAM, "#7a4a9c", true); _tower(k, 1.22, 2.9, CREAM, "#7a4a9c", true); k.paint(GOLD); var last := Vector3(-0.86, 2.0, 0)
	for i in range(1, 15): var a := PI - PI * i / 14.0; var p := Vector3(cos(a) * 0.86, 2.0 + sin(a) * 1.15, 0); k.beam(last, p, 0.075, 6); last = p
	_boards(k, 2.06, 2.6, 0.74, "#7a4a9c", GOLD, name, "#ffeb9c", 0.42); k.paint(GOLD).cyl(Vector3(0, 3.10, 0), 0.24, 0.16, 0.16, 8); k.paint("#3f86c9", 0, 0.25).ball(Vector3(0, 3.72, 0), 0.52, 7, 12)
	k.paint("#6cac4c", 0, 0.2); for q in [[0.2, 0.35, 0.30], [2.0, 0.1, 0.34], [3.4, 0.5, 0.26], [4.6, -0.2, 0.32], [5.5, 0.4, 0.22]]: var d := Vector3(cos(q[0]) * cos(q[1]), sin(q[1]), sin(q[0]) * cos(q[1])); k.ball(Vector3(0, 3.72, 0) + d * 0.36, q[2] * 0.72, 3, 7)
	for i in 20: var a := TAU * i / 20.0; k.paint("#ffe9a8", 0, 1.0).ball(Vector3(cos(a) * 0.72, 3.72 + sin(a) * 0.20, sin(a) * 0.72), 0.035, 2, 5)
	k.paint(GOLD); for i in 20: var a := TAU * i / 20.0; var b := TAU * (i + 1) / 20.0; k.beam(Vector3(cos(a) * 0.72, 3.72 + sin(a) * 0.20, sin(a) * 0.72), Vector3(cos(b) * 0.72, 3.72 + sin(b) * 0.20, sin(b) * 0.72), 0.018, 3)
	_booth(k, 2.02)
static func _street(k: Kit) -> void: # a coach that brought everybody, and somewhere to wait for it
	k.push(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.35, 0, 4.7))); k.paint("#3a3550"); for x: float in [-0.75, 0.75]: for z: float in [-0.34, 0.34]: k.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 0.15, z - 0.05))).cyl(Vector3.ZERO, 0.15, 0.15, 0.10, 8).pop()
	k.paint(GOLD).box(Vector3(0, 0.14, 0), Vector3(2.35, 0.44, 0.76)); k.paint(CREAM).box(Vector3(0, 0.58, 0), Vector3(2.35, 0.09, 0.78)); k.paint("#8fd3de", 0, 0.15).box(Vector3(0, 0.67, 0), Vector3(2.22, 0.30, 0.70)); k.paint(CREAM); for i in 6: k.box(Vector3(-1.1 + i * 0.44, 0.67, 0), Vector3(0.06, 0.30, 0.73)); 
	k.box(Vector3(0, 0.97, 0), Vector3(2.30, 0.09, 0.76)); k.paint(CORAL).box(Vector3(0, 0.36, 0), Vector3(2.37, 0.07, 0.78)); k.paint("#ffe9a8", 0, 1.0).box(Vector3(1.18, 0.26, 0.24), Vector3(0.03, 0.09, 0.12)).box(Vector3(1.18, 0.26, -0.24), Vector3(0.03, 0.09, 0.12)); k.pop()
	k.push(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(1.30, 0, 4.8))); k.paint(STONE, 12).box(Vector3.ZERO, Vector3(1.5, 0.05, 0.75)); k.paint(TEAL).box(Vector3(-0.68, 0.05, -0.28), Vector3(0.05, 0.98, 0.05)).box(Vector3(0.68, 0.05, -0.28), Vector3(0.05, 0.98, 0.05)).box(Vector3(-0.68, 0.05, 0.26), Vector3(0.05, 0.98, 0.05)).box(Vector3(0.68, 0.05, 0.26), Vector3(0.05, 0.98, 0.05)); k.box(Vector3(0, 1.03, 0), Vector3(1.62, 0.07, 0.86)); k.paint("#bfeef2").box(Vector3(0, 0.20, -0.30), Vector3(1.34, 0.72, 0.03)); k.paint(WOOD, 2).box(Vector3(0, 0.24, -0.16), Vector3(1.2, 0.05, 0.22)); k.pop()
