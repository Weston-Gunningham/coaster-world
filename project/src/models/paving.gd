class_name Paving
extends RefCounted
## Paths and queue lines for one chunk: slabs, kerbs, ramps, bridges with railings and legs, and whatever stands along them.

static func build(k: Kit, park: Park, ox: int, oy: int, plant := Callable()) -> void: # plant: takes what grows, see Green
	var net := park.net; var S := Land.PLOT
	for j in S:
		for i in S:
			var ls: Array = net.columns.get(Vector2i(ox + i, oy + j), [])
			for l in ls: _cell(k, park, net.at[Vector3i(ox + i, oy + j, l)], i, j, plant)

static func _cell(k: Kit, park: Park, c: int, i: int, j: int, plant: Callable) -> void:
	var net := park.net; var p := net.cell[c]; var r := net.ramp[c]; var q := net.queue[c] == 1; var y := p.z * Land.STEP + 0.035; var ground := park.land.height(p.x, p.y) * Land.STEP; var high := p.z * Land.STEP > ground + 0.26 or park.land.wet(p.x, p.y)
	var up := [0.0, 0.0, 0.0, 0.0]
	if r < 4: var s := Land.STEP; up[(r + 1) % 4] = s; up[(r + 2) % 4] = s
	var a := [Vector3(i, y + up[0], j), Vector3(i + 1, y + up[1], j), Vector3(i + 1, y + up[2], j + 1), Vector3(i, y + up[3], j + 1)]
	var look: Dictionary = Catalog.QUEUE if q else Catalog.PATHS[PathNet.STYLES[net.style[c]]]; var col := Color(str(look.col)); var kerb := col.darkened(0.30) if not q else Color("#fff6e2")
	k.paint(col, int(look.pat)).quad(a[3], a[2], a[1], a[0])
	var deep := Vector3(0, -0.13, 0); var open := 0
	for d in 4:
		var A: Vector3 = a[(d + 1) % 4]; var B: Vector3 = a[(d + 2) % 4]; var n := Vector3(-Land.DX[d], 0, -Land.DY[d])
		if net.link[c * 4 + d] >= 0: continue
		open += 1; var w := n * 0.085; var h := Vector3(0, 0.05, 0)
		k.paint(kerb).quad(B + h, A + h, A + w + h, B + w + h); k.quad(A + w, B + w, B + w + h, A + w + h)
		if high: k.paint(col.darkened(0.42), 2).quad(B + deep, A + deep, A + h, B + h)
		if q or high:
			var rail := Color("#e2574f") if q else col.lightened(0.45); var m := w * 0.5; var t := Vector3(0, 0.33, 0); k.paint(rail if not q else Color("#3d3f6b")); k.beam(A + m, A + m + t, 0.02, 4); k.beam((A + B) * 0.5 + m, (A + B) * 0.5 + m + t, 0.02, 4); k.paint(rail); k.beam(A + m + t, B + m + t, 0.022, 4)
			if high: k.beam(A + m + t * 0.5, B + m + t * 0.5, 0.012, 4)
	if q: # a small arch where the line begins, so that everybody sees where to join it
		for d in 4:
			var o := net.link[c * 4 + d]
			if o < 0 or net.queue[o] == 1: continue
			var A: Vector3 = a[(d + 1) % 4]; var B: Vector3 = a[(d + 2) % 4]; var into := Vector3(-Land.DX[d], 0, -Land.DY[d]) * 0.07; var wide := (B - A).normalized() * 0.07; var up_ := Vector3(0, 0.95, 0)
			k.paint(Color("#1f8f96")); k.beam(A + into + wide, A + into + wide + up_, 0.034, 5); k.beam(B + into - wide, B + into - wide + up_, 0.034, 5)
			k.paint(Color("#fff6e2")).beam(A + into + wide + up_ * 0.97, B + into - wide + up_ * 0.97, 0.085, 4)
			k.paint(Color("#e2574f")).beam(A + into + wide + up_ * 1.1, B + into - wide + up_ * 1.1, 0.03, 4)
	# small kerb stones where two arms of the path meet round a corner
	for d in 4:
		var e := (d + 1) % 4; var o1 := net.link[c * 4 + d]; var o2 := net.link[c * 4 + e]
		if o1 < 0 or o2 < 0 or q: continue
		if net.link[o1 * 4 + e] >= 0 and net.link[o2 * 4 + d] >= 0: continue
		var v: Vector3 = a[(e + 1) % 4]; k.paint(kerb).box(v + Vector3(-(Land.DX[d] + Land.DX[e]) * 0.043, 0, -(Land.DY[d] + Land.DY[e]) * 0.043), Vector3(0.086, 0.05, 0.086))
	if high: # legs
		var mid := Vector3(i + 0.5, y, j + 0.5); var foot := ground - 0.1
		if park.land.wet(p.x, p.y): foot = ground - 0.2
		var under := Vector3(mid.x, foot, mid.z); var busy := false
		for e in park.busy.get(Vector2i(p.x, p.y), []): if e[1] <= p.z * 2 and e[2] != -2 and e[2] != Dig.SITE: busy = true
		if not busy and ((p.x + p.y) % 2 == 0 or open >= 3):
			k.paint(col.darkened(0.38), 9); for s in [-0.28, 0.28]: var sx: float = s if net.link[c * 4] < 0 or net.link[c * 4 + 2] < 0 else 0.0; var sz: float = s if sx == 0.0 else 0.0; k.beam(under + Vector3(sx, 0, sz), mid + Vector3(sx, -0.05, sz), 0.038, 4)
	var f := net.extra[c]
	if f:
		var s := net.side[c]; var at := Vector3(i + 0.5 + Land.DX[s] * 0.36, y, j + 0.5 + Land.DY[s] * 0.36)
		if r < 4: at.y += Land.STEP * 0.5
		var t := Transform3D(Basis(Vector3.UP, (1 - (s + 2) % 4) * PI * 0.5), at)
		if plant.is_valid() and f & (31 | PathNet.SMASHED) == PathNet.PLANTER: plant.call(Green.bed("planter", ""), 0, t)
		else: k.add(Props.furniture(f & 31, (f & PathNet.SMASHED) != 0), t)

## Fences, flowers, statues: everything placed by hand in this chunk.
static func gardens(k: Kit, park: Park, ox: int, oy: int, plant := Callable()) -> void: # plant: takes every plant instead of k
	for j in Land.PLOT:
		for i in Land.PLOT:
			for n in park.on_tile.get(Vector2i(ox + i, oy + j), []):
				var e: Array = park.decor[n]; var on: String = Catalog.SCENERY[e[0]].on; var turn: float = (1 - int(e[4])) * PI * 0.5; var at := Vector3(i + 0.5, 0, j + 0.5)
				if on == "free" and e[3] < 4: at += Vector3(-0.25 if e[3] % 2 == 0 else 0.25, 0, -0.25 if e[3] < 2 else 0.25)
				elif on == "edge": at += Vector3(Land.DX[e[4]], 0, Land.DY[e[4]]) * 0.46
				at.y = park.land.ground(ox + at.x, oy + at.z) if on != "tile" else int(e[6]) * Land.STEP
				if plant.is_valid() and Catalog.SCENERY[e[0]].has("plant"):
					plant.call(int(Catalog.SCENERY[e[0]].plant), n, Transform3D(Basis(Vector3.UP, turn + n).scaled(Vector3.ONE * 1.12), at))
					continue
				var t := Transform3D(Basis(Vector3.UP, turn), at)
				if on == "edge": # follow the slope of the land
					var b := Basis(Vector3.UP, turn); var side := b * Vector3(0.45, 0, 0); var h1 := park.land.ground(ox + at.x + side.x, oy + at.z + side.z); var h0 := park.land.ground(ox + at.x - side.x, oy + at.z - side.z); at.y = (h0 + h1) * 0.5
					t = Transform3D(b * Basis(Vector3(1, h1 - h0, 0), Vector3.UP, Vector3.BACK), at)
				if plant.is_valid() and e[0] in Green.BEDS: plant.call(Green.bed(e[0], str(e[5])), 0, t)
				else: k.add(Props.make(e[0], e[5]), t)
