class_name Land
extends RefCounted
## The ground: heights, soil, water, wild trees and who owns which plot. One whole-number height per tile; slopes are worked out from neighbours.

const N := 512            # tiles along each side
const PLOT := 16          # tiles along each side of a plot, also one drawn chunk
const PN := N / PLOT      # plots along each side
const STEP := 0.5         # world units per level
const SEA := 8            # level of the water in old, hilly land
const GROUND := 10        # level of flat land
const TOP := 60
enum { GRASS, SAND, DIRT, ROCK, SNOW, LUSH, PAVE, TILE }
# natural tile, held flat, or a ramp going up towards direction 0..3
enum { FREE, FLAT, RAMP0, RAMP1, RAMP2, RAMP3 }
const DX := [1, 0, -1, 0]
const DY := [0, 1, 0, -1]

var seed_no := 1
var biome := "meadow"
var recipe := FLAT_LAND
var h := PackedByteArray()
var kind := PackedByteArray()
var water := PackedByteArray()   # level of the surface, 0 = dry
var tree := PackedByteArray()    # species + 1 of a wild tree
var lock := PackedByteArray()
var own := PackedByteArray()
var gate := Vector2i(N / 2, N / 2)
var _base := {}

static func inside(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < N and y < N
static func plot_of(x: int, y: int) -> int: return (y / PLOT) * PN + x / PLOT
func owned(x: int, y: int) -> bool: return inside(x, y) and own[(y / PLOT) * PN + x / PLOT] == 1
func height(x: int, y: int) -> int: return h[clampi(y, 0, N - 1) * N + clampi(x, 0, N - 1)]
func wet(x: int, y: int) -> bool: return inside(x, y) and water[y * N + x] > h[y * N + x]

func make(s: int, b: String, r := FLAT_LAND) -> void:
	seed_no = s
	biome = b
	recipe = r
	if not known(s, b, r): Maker.new(s, b, r).step(1e9)
	var q: Array = _kept[_name(s, b, r)]
	h = q[0].duplicate()
	kind = q[1].duplicate()
	water = q[2].duplicate()
	tree = q[3].duplicate()
	lock.resize(N * N)
	lock.fill(0)
	own.resize(PN * PN)
	own.fill(0)
	_base = { h = q[0], kind = q[1], water = q[2], tree = q[3] } # only ever read

# ---- land that was made before
# Recipes. A saved park holds only what differs from the land it began with, so a recipe that parks were made with never changes and never goes away.
const HILLY := 1                  # hills, rivers and beaches, as all parks had them at first
const FLAT_LAND := 2              # one level, no water. Whoever wants a lake or a hill builds it
static var _kept := {}            # name -> [h, kind, water, tree]
static func _name(s: int, b: String, r: int) -> String: return "%s_%d_%d" % [b, s, r]
## Is this land ready, here or on the disk? Then make() takes no time.
static func known(s: int, b: String, r := FLAT_LAND) -> bool:
	var n := _name(s, b, r)
	if _kept.has(n): return true
	for dir in ["res://art/", "user://land/"]:
		if not FileAccess.file_exists(dir + n + ".land"): continue
		var all := FileAccess.get_file_as_bytes(dir + n + ".land").decompress(N * N * 4, FileAccess.COMPRESSION_ZSTD)
		if all.size() != N * N * 4: continue
		_keep(n, [all.slice(0, N * N), all.slice(N * N, N * N * 2), all.slice(N * N * 2, N * N * 3), all.slice(N * N * 3)])
		return true
	return false
static func _keep(n: String, q: Array) -> void:
	_kept[n] = q
	while _kept.size() > 3: _kept.erase(_kept.keys()[0])
## Small enough to keep on the disk: the next time this park opens at once.
static func store(n: String, dir := "user://land/") -> void:
	if dir.begins_with("user"):
		DirAccess.make_dir_recursive_absolute("user://land")
		var old := Array(DirAccess.get_files_at("user://land"))
		old.sort_custom(func(x: String, y: String) -> bool: return FileAccess.get_modified_time("user://land/" + x) < FileAccess.get_modified_time("user://land/" + y))
		while old.size() > 11: DirAccess.remove_absolute("user://land/" + str(old.pop_front()))
	var f := FileAccess.open(dir + n + ".land", FileAccess.WRITE)
	if f == null: return
	var all := PackedByteArray()
	for p: PackedByteArray in _kept[n]: all.append_array(p)
	f.store_buffer(all.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()

## Makes land in small bites, so that a phone can go on drawing: noise, heights, no steep steps, then what lies and grows where.
class Maker:
	var s := 0
	var b := ""
	var recipe := 0
	var h := PackedByteArray()
	var kind := PackedByteArray()
	var water := PackedByteArray()
	var tree := PackedByteArray()
	var _n: Array[PackedByteArray] = [] # five kinds of noise: big, middle, rivers, woods, spots
	var _phase := 0
	var _y := 0
	var _r := RandomNumberGenerator.new()
	const ROWS := 12
	func _init(seed_: int, biome_: String, recipe_ := FLAT_LAND) -> void:
		s = seed_
		b = biome_
		recipe = recipe_
		for q: PackedByteArray in [h, kind, water, tree]: q.resize(N * N)
		if recipe == FLAT_LAND: h.fill(GROUND)
		_r.seed = s * 7 + 3
	func part() -> float:
		if recipe == FLAT_LAND: return minf(1.0, (minf(_phase, 5) + (_y / float(N)) * 4.0) / 9.0)
		return (_phase * 0.4 + [0.0, 2.0, 5.0, 6.6, 8.2, 9.0][maxi(0, _phase - 4)] * 1.0 + (_y / float(N)) * 1.6) / 11.5
	## Works for so many milliseconds. True when all is done.
	func step(ms: float) -> bool:
		var until := Time.get_ticks_usec() + int(ms * 1000.0)
		while _phase < 10:
			match _phase:
				0: _n.append(Land._noise(s, 0.0055, 4))
				1: _n.append(Land._noise(s + 11, 0.019, 3))
				2: _n.append(Land._noise(s + 23, 0.0045, 2) if recipe == HILLY else PackedByteArray())
				3: _n.append(Land._noise(s + 37, 0.021, 3))
				4: _n.append(Land._noise(s + 51, 0.09, 1))
				5: _heights()
				6: _ease(false)
				7: _ease(true)
				8: _cover()
				9: _spread()
			if _phase < 5: _phase += 1 if recipe == HILLY or _phase < 4 else 5
			else:
				_y += ROWS
				if _y >= N:
					_y = 0
					_phase += 1
					if _phase == 6 and float(Biome.ALL[b].mesa) > 0.0: _phase = 8
					elif _phase == 9: _phase = 10
			if _phase == 10:
				var n := Land._name(s, b, recipe)
				Land._keep(n, [h, kind, water, tree])
				Land.store(n)
			elif Time.get_ticks_usec() > until: return false
		return true
	func _heights() -> void:
		var B: Dictionary = Biome.ALL[b]
		var hills: float = B.hills
		var rough: float = B.rough
		var lift: float = B.lift
		var river: float = B.river
		var mesa: float = B.mesa
		var big := _n[0]
		var mid := _n[1]
		var riv := _n[2]
		var out := h
		var i := _y * N
		var mid_x := N / 2
		for y in range(_y, mini(N, _y + ROWS)):
			for x in N:
				var a := big[i] / 127.5 - 1.0
				var c := mid[i] / 127.5 - 1.0
				var e := lift + a * hills + c * rough
				if mesa > 0.0: # flat tops with steep sides
					var m := e / mesa
					var fl := floorf(m)
					e = (fl + smoothstep(0.38, 0.62, m - fl)) * mesa
				var rv := absf(riv[i] / 127.5 - 1.0)
				if rv < river: e = minf(e, lerpf(-3.4, e, smoothstep(river * 0.35, river, rv)))
				# gentle building ground around the first gate
				var dx := x - mid_x
				var dy := y - mid_x
				var far := sqrt(dx * dx + dy * dy)
				if far < 46.0: e = lerpf(2.0, e, smoothstep(20.0, 46.0, far))
				out[i] = clampi(roundi(SEA + e), 1, TOP)
				i += 1
	## Hills you can walk up: no step higher than one level, except along a few natural cliffs.
	func _ease(back: bool) -> void:
		var o := h
		var rough := _n[1]
		var from := _y * N
		var to := mini(N, _y + ROWS) * N
		if not back:
			for i in range(maxi(N + 1, from), mini(N * N - 1, to)):
				var q := 1 if rough[i] < 214 else 4
				o[i] = mini(o[i], mini(mini(o[i - 1], o[i - N]), mini(o[i - N - 1], o[i - N + 1])) + q)
		else:
			for i in range(mini(N * N - N - 2, N * N - 1 - from), maxi(0, N * N - 1 - to), -1):
				var q := 1 if rough[i] < 214 else 4
				o[i] = mini(o[i], mini(mini(o[i + 1], o[i + N]), mini(o[i + N + 1], o[i + N - 1])) + q)
	func _cover() -> void:
		var B: Dictionary = Biome.ALL[b]
		var woods: float = B.woods
		var scatter: float = B.scatter
		var snow: int = B.snow
		var stone: int = B.rock
		var beach: int = B.beach
		var species: Array = B.trees
		var base_kind: int = B.ground
		var wood := _n[3]
		var spot := _n[4]
		var i := _y * N
		var mid_x := N / 2
		for y in range(_y, mini(N, _y + ROWS)):
			for x in N:
				var lv := h[i]
				var dx := x - mid_x
				var dy := y - mid_x
				var far := sqrt(dx * dx + dy * dy)
				var k := base_kind
				if lv < SEA:
					water[i] = SEA
					k = SAND
				elif lv < SEA + beach: k = SAND
				elif snow > 0 and lv > snow + int(spot[i] / 64.0): k = SNOW
				elif stone > 0 and lv > stone + int(spot[i] / 50.0): k = ROCK
				elif wood[i] > 168: k = LUSH if base_kind == GRASS else base_kind
				kind[i] = k
				if lv >= SEA + beach and far > 13.0:
					var t: float = (wood[i] / 255.0 - 0.5) * 2.0 * woods + scatter
					if far < 34.0: t *= 0.35
					if _r.randf() < t and k != ROCK: tree[i] = 1 + int(species[mini(int(_r.randf() * species.size()), species.size() - 1)])
				i += 1

	## Flat land: the noise that once made the hills now says which soil lies where, and in the woods it grows as before.
	func _spread() -> void:
		var B: Dictionary = Biome.ALL[b]
		var woods: float = B.woods
		var scatter: float = B.scatter
		var species: Array = B.trees
		var base_kind: int = B.ground
		var soils: Array = B.soils
		var wood := _n[3]
		var spot := _n[4]
		var i := _y * N
		var mid_x := N / 2
		for y in range(_y, mini(N, _y + ROWS)):
			for x in N:
				var dx := x - mid_x
				var dy := y - mid_x
				var far := sqrt(dx * dx + dy * dy)
				var k := base_kind
				for q: Array in soils: # [which noise, from, to, how ragged its edge is, soil]
					var v := _n[q[0]][i] + int((spot[i] - 128) * float(q[3]))
					if v >= int(q[1]) and v < int(q[2]):
						k = q[4]
						break
				kind[i] = k
				if far > 13.0 and k != ROCK:
					var t: float = (wood[i] / 255.0 - 0.5) * 2.0 * woods + scatter
					if far < 34.0: t *= 0.35
					if k == SAND and base_kind != SAND: t *= 0.4
					if _r.randf() < t: tree[i] = 1 + int(species[mini(int(_r.randf() * species.size()), species.size() - 1)])
				i += 1

static func _noise(s: int, f: float, oct: int) -> PackedByteArray:
	var q := FastNoiseLite.new(); q.seed = s; q.frequency = f; q.fractal_octaves = oct; q.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	return q.get_image(N, N, false, false, false).get_data()

## Heights of the four corners of a tile, in levels: (-x -z), (+x -z), (+x +z), (-x +z).
func corners(x: int, y: int) -> Vector4i:
	var i := y * N + x; var a := h[i]; var l := lock[i]
	if l == FLAT: return Vector4i(a, a, a, a)
	if l >= RAMP0:
		match l - RAMP0:
			0: return Vector4i(a, a + 1, a + 1, a)
			1: return Vector4i(a, a, a + 1, a + 1)
			2: return Vector4i(a + 1, a, a, a + 1)
			_: return Vector4i(a + 1, a + 1, a, a)
	var up := a + 1
	var x0 := maxi(x - 1, 0); var x1 := mini(x + 1, N - 1); var y0 := maxi(y - 1, 0) * N; var y1 := mini(y + 1, N - 1) * N; var yy := y * N
	var w0 := h[yy + x0] == up; var e0 := h[yy + x1] == up; var n0 := h[y0 + x] == up; var s0 := h[y1 + x] == up
	return Vector4i(up if w0 or n0 or h[y0 + x0] == up else a, up if e0 or n0 or h[y0 + x1] == up else a, up if e0 or s0 or h[y1 + x1] == up else a, up if w0 or s0 or h[y1 + x0] == up else a)

## The soil a tile had when the land was made.
func born_as(i: int) -> int: return _base.kind[i]
func is_flat(x: int, y: int) -> bool: var q := corners(x, y); return q.x == q.y and q.y == q.z and q.z == q.w

## Ground height in world units at any point.
func ground(px: float, pz: float) -> float:
	var x := clampi(floori(px), 0, N - 1); var y := clampi(floori(pz), 0, N - 1); var q := corners(x, y); var u := px - x; var v := pz - y
	return lerpf(lerpf(q.x, q.y, u), lerpf(q.w, q.z, u), v) * STEP

## What changed since the land was made, squeezed small.
func pack() -> Dictionary:
	var o := { seed = seed_no, biome = biome, recipe = recipe, own = own.duplicate(), gate = [gate.x, gate.y] }
	for k in ["h", "kind", "water", "tree"]:
		var now: PackedByteArray = get(k); var was: PackedByteArray = _base[k]; var at := PackedInt32Array(); var val := PackedByteArray()
		if now != was:
			for a in range(0, N * N, N): # most rows are as they were made, and the engine compares a whole row at once
				if now.slice(a, a + N) == was.slice(a, a + N): continue
				for i in range(a, a + N): if now[i] != was[i]: at.append(i); val.append(now[i])
		o[k] = [at, val]
	return o

func unpack(o: Dictionary) -> void:
	make(int(o.seed), String(o.biome), int(o.get("recipe", HILLY))); own = o.own.duplicate(); gate = Vector2i(o.gate[0], o.gate[1])
	for k in ["h", "kind", "water", "tree"]:
		var now: PackedByteArray = get(k); var at: PackedInt32Array = o[k][0]; var val: PackedByteArray = o[k][1]
		for i in at.size(): if at[i] >= 0 and at[i] < N * N: now[at[i]] = val[i]
		set(k, now)
