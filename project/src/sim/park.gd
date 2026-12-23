class_name Park
extends RefCounted
## One park: its land, everything built on it, and the rules for changing it. Every change a player makes goes through act(), so saving,
## testing and playing together online all see the same thing. act() answers "" when it worked, or a sentence saying why not.

signal tiles(rect: Rect2i)            # ground or still things changed here
signal ride_new(r: Ride)
signal ride_gone(id: int)
signal ride_changed(r: Ride)
signal news(text: String, kind: String, where: Vector3)
signal spent(amount: float, where: Vector3)

const DAY := 240.0                    # seconds in a park day at normal speed
var co: Company = null
var id := ""
var title := "My Park"
var land := Land.new()
var net := PathNet.new()
var rides := {}
var decor := {}                       # number -> [kind, x, y, slot, turn, colour, level]. slot 0-3 a quarter of the tile, 4 the middle
var on_tile := {}                     # Vector2i -> numbers of decor there
var busy := {}                        # Vector2i -> [[lowest, highest, owner]...] in HU. owner: ride number, -1 path, -2 decor
var next := 1
var clock := 60.0
var fee := 0.0
var staff: Array = []
var crowd: Crowd = null
var books: Array = []                 # one dictionary a day
var stars := 0.5
var best := 0
var visitors := 0                     # ever
var ads := {}                         # kind -> park clock when it ends
var rain := 0.0
var rain_next := 700.0
var feedback := {}
var flow := 0.0                       # dollars a minute, smoothed, without building costs
var _was := 0.0
var acting := false                   # inside act(), so somebody really did this

func _init() -> void: crowd = Crowd.new(); crowd.park = self

func begin(c: Company, key: String, place: String, seed_no: int, name: String) -> void:
	co = c; id = key; title = name; land.make(seed_no, place); var g := land.gate; var p0 := Vector2i(g.x / Land.PLOT - 1, g.y / Land.PLOT - 1)
	for j in 2: for i in 2: land.own[(p0.y + j) * Land.PN + p0.x + i] = 1
	# the gate stands at the near edge of the first land, with a street leading in
	land.gate = Vector2i(g.x, (p0.y + 2) * Land.PLOT - 1); var lv := land.height(land.gate.x, land.gate.y); lv = maxi(lv, Land.SEA + 1)
	for y in range(land.gate.y - 5, land.gate.y + 7): for x in range(land.gate.x - 2, land.gate.x + 3): _level(x, y, lv)
	for y in range(land.gate.y - 5, land.gate.y + 7):
		_path(Vector3i(land.gate.x, y, lv), 0, false, 255)
	_take(land.gate.x - 1, land.gate.y, lv * 2, lv * 2 + 8, -3); _take(land.gate.x + 1, land.gate.y, lv * 2, lv * 2 + 8, -3)
	books = [_page()]

func entrance() -> int: return net.at.get(Vector3i(land.gate.x, land.gate.y + 6, land.height(land.gate.x, land.gate.y)), -1)
func inside_gate() -> int: return net.at.get(Vector3i(land.gate.x, land.gate.y - 1, land.height(land.gate.x, land.gate.y)), -1)
func day() -> int: return int(clock / DAY) + 1
func now() -> float: return co.now()
func _page() -> Dictionary: return { day = day(), gate = 0.0, rides = 0.0, stalls = 0.0, other = 0.0, wages = 0.0, running = 0.0, build = 0.0, land = 0.0, ads = 0.0, guests = 0 }
func book(k: String, v: float) -> void: books[books.size() - 1][k] += absf(v)
func earn(v: float, k: String) -> void:
	if co.puppet and not acting: return
	co.cash += v; book(k, v)
func pay(v: float, k: String, where := Vector3.INF) -> void:
	if co.puppet and not acting: return
	co.cash -= v; book(k, v)
	if where != Vector3.INF and v != 0.0: spent.emit(-v, where)

# ---- what stands where
func _take(x: int, y: int, a: int, b: int, who: int) -> void:
	var k := Vector2i(x, y)
	if not busy.has(k): busy[k] = []
	busy[k].append([a, b, who])
func _leave(x: int, y: int, who: int) -> void:
	var k := Vector2i(x, y)
	if not busy.has(k): return
	busy[k] = busy[k].filter(func(e: Array) -> bool: return e[2] != who)
	if busy[k].is_empty(): busy.erase(k)
func clash(x: int, y: int, a: int, b: int, skip := 0) -> int: # whoever is in the way, or 0
	for e in busy.get(Vector2i(x, y), []): if e[2] != skip and a < e[1] and b > e[0]: return e[2]
	return 0
func at(x: int, y: int) -> int: # the ride whose footprint covers a tile, or 0
	for e in busy.get(Vector2i(x, y), []): if e[2] > 0: return e[2]
	return 0

func _level(x: int, y: int, lv: int) -> void:
	var i := y * Land.N + x
	if land.h[i] != lv: land.h[i] = lv
	if land.water[i] > 0 and land.water[i] <= lv: land.water[i] = 0
	land.tree[i] = 0
func _lock(x: int, y: int, v: int) -> void: land.lock[y * Land.N + x] = v
func _path(p: Vector3i, style: int, queue: bool, ramp: int, prev := -1) -> int:
	if land.height(p.x, p.y) == p.z: land.tree[p.y * Land.N + p.x] = 0; _lock(p.x, p.y, Land.FLAT if ramp > 3 else Land.RAMP0 + ramp)
	_leave(p.x, p.y, -1000 - p.z); _take(p.x, p.y, p.z * 2, p.z * 2 + (5 if ramp > 3 else 7), -1000 - p.z); return net.put(p, style, queue, ramp, prev)
static func is_path(owner: int) -> bool: return owner <= -1000

# ---- checking before building. All return "" when fine
func ours(x: int, y: int) -> String:
	if not Land.inside(x, y): return "That is off the edge of the map."
	return "" if land.owned(x, y) else "You do not own that land yet."

func can_place(k: String, x: int, y: int, rot: int) -> Dictionary: # { why, z, cost }
	var r := Ride.new().setup(k); r.place(x, y, 0, rot); var tally := {}; var o := { why = "", z = 0, cost = float(r.value()), ride = r }; var wet := 0; var top := 0; var low := 99
	for j in range(y, y + r.d):
		for i in range(x, x + r.w):
			var no := ours(i, j)
			if no != "": o.why = no; return o
			var h := land.height(i, j); tally[h] = int(tally.get(h, 0)) + 1; top = maxi(top, h); low = mini(low, h)
			if land.wet(i, j): wet += 1
	var z := low; for h in tally: if tally[h] > int(tally.get(z, 0)): z = h
	# stand level with a path at the door when there is one
	for l in net.columns.get(Vector2i(r.door.x, r.door.y), []): if absi(l - z) <= 3: z = l
	if r.def.has("lake"):
		var near := 0
		for j in range(y - 5, y + r.d + 5): for i in range(x - 5, x + r.w + 5): if land.wet(i, j): near += 1
		if near < 24: o.why = "Swans need a lake. Build this beside plenty of water."; return o
	elif wet > 0: o.why = "Too wet to build on. Fill in the water first."; return o
	if top - low > 6: o.why = "The ground is too steep here."; return o
	o.z = z; r.place(x, y, z, rot)
	for j in range(y, y + r.d):
		for i in range(x, x + r.w):
			var c := clash(i, j, z * 2, (z + int(r.def.get("h", 5))) * 2)
			if c != 0 and c != -2: o.why = "A path is in the way." if is_path(c) else ("The gate is in the way." if c == -3 else "%s is in the way." % rides[c].title if rides.has(c) else "Something is in the way."); return o
			o.cost += absi(land.height(i, j) - z) * 12.0 + (8.0 if land.tree[j * Land.N + i] else 0.0)
	return o

## Is anything in the way of these track cells? Cells: [x, z, lowest, highest].
func track_blocked(cells: Array, skip := 0) -> String:
	for c in cells:
		var no := ours(c[0], c[1])
		if no != "": return no
		var h := land.height(c[0], c[1]) * 2
		if c[2] < h - 4 and c[3] > h - 1: return "Not enough room under the hill. Go deeper or higher."
		if c[2] < 2: return "That is as deep as you can dig."
		var w := clash(c[0], c[1], c[2], c[3], skip)
		if w != 0 and w != -2: return "A path is in the way." if is_path(w) else ("%s is in the way." % rides[w].title if rides.has(w) else "The gate is in the way.")
	return ""

func can_track(k: String, start: Track.Head, list: PackedStringArray, flip: bool, skip := 0) -> Dictionary:
	var r := Ride.new().setup(k); r.lay(start, list, flip); var o := { why = "", cost = float(r.value()), ride = r }
	if r.stations() < 2: o.why = "Start with at least two station pieces."; return o
	if not r.line.closed: o.why = "The track has to join up with the station."; return o
	var taken := {}; var cells := Track.cells(r.line, list, r.def.has("under"))
	if not Track.knot(list, cells).is_empty(): o.why = "The track runs into itself."; return o
	for c in cells: taken[Vector2i(c[0], c[1])] = taken.get(Vector2i(c[0], c[1]), []) + [c]
	o.why = track_blocked(cells, skip)
	if o.why != "": return o
	for p in r.platform():
		for e in taken.get(p, []): if e[2] < r.z * 2 + 6 and e[3] > r.z * 2: o.why = "The track runs through its own platform."; return o
	o.why = platform_blocked(r, skip)
	if o.why == "" and not r.result.ok: o.why = r.result.why
	return o
func platform_blocked(r: Ride, skip := 0) -> String:
	for p in r.platform():
		var no := ours(p.x, p.y)
		if no != "": return no
		var c := clash(p.x, p.y, r.z * 2, r.z * 2 + 6, skip)
		if c != 0 and c != -2: return "The platform needs one clear row beside the station."
		if absi(land.height(p.x, p.y) - r.z) > 4: return "The platform needs level ground beside the station."
	return ""

# ---- actions. m.a is what to do
func act(m: Dictionary) -> String:
	var f := "do_" + str(m.get("a", ""))
	if not has_method(f): return "Unknown action."
	acting = true; var why: Variant = call(f, m); acting = false
	return why if why is String else "That did not work."
## Numbers for new things. Playing together, everybody picks from their own eighth (i, chosen before the action goes round), so no two are ever the same.
func _new_id(m: Dictionary) -> int:
	var n := int(m.get("i", 0))
	if n < 1 or n > 1000000000 or rides.has(n) or decor.has(n): n = next
	next = maxi(next, n + 1); return n
func free_id(slot: int) -> int:
	var n := next
	while n % 8 != slot: n += 1
	return n
static func _wide(m: Dictionary) -> int: return clampi(int(m.get("n", 1)), 1, 32)

func _afford(v: float) -> String: return "" if co.free or co.trust or co.cash >= v or v <= 0.0 else "You need %s." % UiText.money(v)
func _cost(v: float) -> float: return 0.0 if co.free else v

func do_build(m: Dictionary) -> String:
	var k := str(m.k)
	if not co.known(k): return "Invent this in the Idea Lab first."
	if co.crews_free() < 1: return "All your crews are busy. Wait, or use hammers to finish a job."
	var c: Dictionary; var tr := Catalog.TRACKS.has(k)
	if tr: c = can_track(k, Track.Head.new(int(m.s[0]), int(m.s[1]), int(m.s[2]), int(m.s[3])), Track.words(str(m.l)), bool(m.get("flip", false)))
	else: c = can_place(k, int(m.x), int(m.y), int(m.r))
	if c.why != "": return c.why
	var no := _afford(c.cost)
	if no != "": return no
	var r: Ride = c.ride; r.id = _new_id(m); r.title = _fresh_name(r.def.name)
	if m.has("n") and str(m.n) != "": r.title = UiText.clean(str(m.n), 24)
	if m.has("c"): r.cols.clear(); for q in m.c: r.cols.append(Color(str(q)))
	r.from_t = float(m.get("t", now())); r.done_t = r.from_t + r.build_time() * co.pace(); r.job = "new"; rides[r.id] = r
	_settle(r); pay(_cost(c.cost), "build", r.middle() + Vector3.UP * 2.0); r.spent += c.cost; ride_new.emit(r); co.did("build", k); return ""

func _fresh_name(n: String) -> String:
	var used := {}; for r in rides.values(): used[r.title] = 1
	if not used.has(n): return n
	var i := 2
	while used.has("%s %d" % [n, i]): i += 1
	return "%s %d" % [n, i]

# levels the ground and marks the tiles as taken
func _settle(r: Ride) -> void:
	var box := Rect2i(r.x - 1, r.y - 1, r.w + 2, r.d + 2)
	if r.sort == "track":
		for c in Track.cells(r.line, r.list, r.def.has("under")):
			_take(c[0], c[1], c[2], c[3], r.id); box = box.expand(Vector2i(c[0] - 1, c[1] - 1)).expand(Vector2i(c[0] + 2, c[1] + 2)); _sweep(c[0], c[1], c[2], c[3])
			var h := land.height(c[0], c[1])
			if c[3] > h * 2 - 1:
				var want := h
				while want > 1 and _roof(c[0], c[1], want) > c[2]: want -= 1
				if want < h: _level(c[0], c[1], want)
				if c[2] - want * 2 <= 1: _lock(c[0], c[1], Land.FLAT)
				if c[2] - want * 2 < 5: land.tree[c[1] * Land.N + c[0]] = 0
		for p in r.platform(): _sweep(p.x, p.y, r.z * 2, r.z * 2 + 6); _level(p.x, p.y, r.z); _lock(p.x, p.y, Land.FLAT); _take(p.x, p.y, r.z * 2, r.z * 2 + 6, r.id)
	else:
		for j in range(r.y, r.y + r.d): for i in range(r.x, r.x + r.w): _sweep(i, j, r.z * 2, r.z * 2 + 99); _level(i, j, r.z); _lock(i, j, Land.FLAT); _take(i, j, r.z * 2, (r.z + int(r.def.get("h", 5))) * 2, r.id)
	crowd.relink(); tiles.emit(box)
func _roof(x: int, y: int, h: int) -> int: # highest corner a tile would have at height h
	var top := h
	for j in range(-1, 2): for i in range(-1, 2): if Land.inside(x + i, y + j) and land.height(x + i, y + j) == h + 1: top = h + 1
	return top * 2 if land.lock[y * Land.N + x] == 0 else h * 2
func _sweep(x: int, y: int, a: int, b: int) -> void: # clears decor that is in the way
	for n in on_tile.get(Vector2i(x, y), []).duplicate():
		var e: Array = decor[n]
		if e[6] * 2 < b and e[6] * 2 + 6 > a: _undecor(n)

func do_scrap(m: Dictionary) -> String:
	var r: Ride = rides.get(int(m.id))
	if r == null: return "It is already gone."
	crowd.clear_ride(r); var back := 0.0
	if not r.built: back = r.value() * 0.9
	else: back = r.value() * 0.35 * (1.0 - r.worn * 0.5)
	var box := Rect2i(r.x - 1, r.y - 1, r.w + 2, r.d + 2)
	if r.sort == "track":
		for c in Track.cells(r.line, r.list, r.def.has("under")): _leave(c[0], c[1], r.id); _unlock(c[0], c[1]); box = box.expand(Vector2i(c[0] - 1, c[1] - 1)).expand(Vector2i(c[0] + 2, c[1] + 2))
		for p in r.platform(): _leave(p.x, p.y, r.id); _unlock(p.x, p.y)
	else:
		for j in range(r.y, r.y + r.d): for i in range(r.x, r.x + r.w): _leave(i, j, r.id); _unlock(i, j)
	rides.erase(r.id); earn(_cost(back), "other"); spent.emit(_cost(back), r.middle()); ride_gone.emit(r.id); tiles.emit(box); return ""
func _unlock(x: int, y: int) -> void: if not busy.has(Vector2i(x, y)): _lock(x, y, Land.FREE)

func do_open(m: Dictionary) -> String:
	var r: Ride = rides.get(int(m.id))
	if r == null: return "It is gone."
	if not r.built: return "Your crew is still building it."
	r.open = bool(m.v)
	if r.open and r.born == 0.0: r.born = clock
	if not r.open: crowd.clear_queue(r)
	ride_changed.emit(r); return ""
func do_price(m: Dictionary) -> String:
	var r: Ride = rides.get(int(m.id))
	if r == null: return "It is gone."
	r.price = clampf(float(m.v), 0, 99); ride_changed.emit(r); return ""
func do_name(m: Dictionary) -> String:
	var n := UiText.clean(str(m.n), 24)
	if n == "": return "Give it a name."
	if not m.has("id"):
		if co.title == title: co.title = n # a company that is called after its park stays so
		title = n
		return ""
	var r: Ride = rides.get(int(m.id))
	if r == null: return "It is gone."
	r.title = n; ride_changed.emit(r); return ""
func do_paint(m: Dictionary) -> String:
	var r: Ride = rides.get(int(m.id))
	if r == null: return "It is gone."
	for i in mini(m.c.size(), r.cols.size()): r.cols[i] = Color(str(m.c[i]))
	ride_changed.emit(r); return ""
func do_trains(m: Dictionary) -> String:
	var r: Ride = rides.get(int(m.id))
	if r == null or r.sort != "track": return "It is gone."
	r.trains = clampi(int(m.v), 1, max_trains(r)); r.cars.clear(); crowd.clear_aboard(r); ride_changed.emit(r); return ""
func max_trains(r: Ride) -> int:
	var blocks := 1; for w in r.list: if w == "blk": blocks += 1
	return clampi(int(r.def.get("trains", 0)), blocks, 9) if r.def.has("trains") and r.line.length > r.def.trains * 7.0 else maxi(blocks, clampi(int(r.line.length / 14.0), 1, int(r.def.get("trains", 1))))
func do_upgrade(m: Dictionary) -> String:
	var r: Ride = rides.get(int(m.id))
	if r == null or not r.built or r.job != "": return "Not right now."
	if r.level >= 5: return "It is already as good as it gets."
	if co.crews_free() < 1: return "All your crews are busy."
	var no := _afford(r.up_cost())
	if no != "": return no
	pay(_cost(r.up_cost()), "build", r.middle() + Vector3.UP * 2.0); r.spent += r.up_cost(); crowd.clear_ride(r); r.from_t = float(m.get("t", now())); r.done_t = r.from_t + r.up_time() * co.pace(); r.job = "up"; ride_changed.emit(r); co.did("upgrade", r.key); return ""
func hammers(left: float) -> int: return 0 if left <= 0.0 else maxi(1, ceili(left / 600.0))
func do_hurry(m: Dictionary) -> String:
	var r: Ride = rides.get(int(m.id))
	if r == null or r.job == "": return "Nothing to hurry."
	var n := hammers(r.left(float(m.get("t", now()))))
	if co.hammers < n and not co.free and not co.trust: return "You need %d golden hammer%s. Goals pay them out." % [n, "" if n == 1 else "s"]
	if not co.free: co.hammers -= n
	r.done_t = 0.0; finish_jobs(); return ""

## Called often: hands over anything the crews have finished.
func finish_jobs() -> void:
	var t := now()
	for r in rides.values():
		if r.job != "" and t >= r.done_t:
			var was: String = r.job; r.job = ""
			if was == "up": r.level += 1; r.worn = 0.0; news.emit("%s is now level %d." % [r.title, r.level], "good", r.middle())
			else: r.built = true; r.open = true; r.born = clock; news.emit("%s is ready and open!" % r.title, "built", r.middle()); co.did("open", r.key)
			ride_changed.emit(r)

func do_land(m: Dictionary) -> String:
	var p := int(m.p)
	if p < 0 or p >= Land.PN * Land.PN: return "That is off the edge of the map."
	if land.own[p] == 1: return "You already own this plot."
	if not plot_joined(p): return "Buy land next to what you own."
	var c := plot_cost(p); var no := _afford(c)
	if no != "": return no
	land.own[p] = 1; var x := (p % Land.PN) * Land.PLOT; var y := (p / Land.PN) * Land.PLOT; pay(_cost(c), "land", Vector3(x + 8, land.ground(x + 8, y + 8) + 1, y + 8)); tiles.emit(Rect2i(x - 1, y - 1, Land.PLOT + 2, Land.PLOT + 2)); co.did("land", ""); return ""
func plot_joined(p: int) -> bool:
	var x := p % Land.PN; var y := p / Land.PN
	for d in 4: var a: int = x + Land.DX[d]; var b: int = y + Land.DY[d]; if a >= 0 and b >= 0 and a < Land.PN and b < Land.PN and land.own[b * Land.PN + a] == 1: return true
	return false
func plots() -> int: return land.own.count(1)
func plot_cost(p: int) -> float: # steadily dearer, a little cheaper when most of it is water
	var x := (p % Land.PN) * Land.PLOT; var y := (p / Land.PN) * Land.PLOT; var wet := 0
	for j in range(0, 16, 4): for i in range(0, 16, 4): wet += 1 if land.wet(x + i, y + j) else 0
	return roundf((700.0 + 230.0 * maxi(0, plots() - 4)) * (1.0 - wet / 16.0 * 0.35) / 50.0) * 50.0

func do_shape(m: Dictionary) -> String: # raise, lower or level a square of land. d: +1, -1, or 0 with to = level
	var n := _wide(m); var x0 := int(m.x) - (n - 1) / 2; var y0 := int(m.y) - (n - 1) / 2; var dd := int(m.d); var cost := 0.0; var todo := []; var why := ""
	for y in range(y0, y0 + n):
		for x in range(x0, x0 + n):
			var no := ours(x, y)
			if no == "" and busy.has(Vector2i(x, y)): no = "Something is standing here."
			if no != "": why = no; continue
			var h := land.height(x, y); var to := clampi(h + dd if dd != 0 else int(m.to), 1, Land.TOP)
			if to == h: continue
			cost += absi(to - h) * 9.0; todo.append([x, y, to])
	if todo.is_empty(): return why if why != "" else "It is already level."
	var q := _afford(cost)
	if q != "": return q
	for e in todo: _level(e[0], e[1], e[2]); _lift_decor(e[0], e[1], e[2])
	pay(_cost(cost), "land", Vector3(int(m.x) + 0.5, land.height(int(m.x), int(m.y)) * 0.5 + 0.5, int(m.y) + 0.5)); tiles.emit(Rect2i(x0 - 1, y0 - 1, n + 2, n + 2)); return ""
func _lift_decor(x: int, y: int, lv: int) -> void: for n in on_tile.get(Vector2i(x, y), []): decor[n][6] = lv
func do_soil(m: Dictionary) -> String:
	var n := _wide(m); var x0 := int(m.x) - (n - 1) / 2; var y0 := int(m.y) - (n - 1) / 2; var k := clampi(int(m.k), 0, 7); var c := 0
	for y in range(y0, y0 + n): for x in range(x0, x0 + n): if ours(x, y) == "" and land.kind[y * Land.N + x] != k: c += 1
	if c == 0: return ""
	var no := _afford(c * 3.0)
	if no != "": return no
	for y in range(y0, y0 + n): for x in range(x0, x0 + n): if ours(x, y) == "": land.kind[y * Land.N + x] = k
	pay(_cost(c * 3.0), "land"); tiles.emit(Rect2i(x0 - 1, y0 - 1, n + 2, n + 2)); return ""
func do_water(m: Dictionary) -> String: # fills a hollow up to one level above its floor, or drains it
	var x := int(m.x); var y := int(m.y); var no := ours(x, y)
	if no != "": return no
	var lv := land.height(x, y); var i := y * Land.N + x; var fill: bool = m.v; var todo := [Vector2i(x, y)]; var seen := { Vector2i(x, y): 1 }; var top := land.water[i]
	var to := (top + 1 if top > lv else lv + 1) if fill else 0
	if not fill and top <= lv: return "There is no water here."
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		for d in 4:
			var q := p + Vector2i(Land.DX[d], Land.DY[d])
			if seen.has(q) or not Land.inside(q.x, q.y): continue
			var h := land.height(q.x, q.y); var wl := land.water[q.y * Land.N + q.x]
			if (fill and h < to) or (not fill and wl > h):
				if fill and wl >= to: continue
				if ours(q.x, q.y) != "":
					if fill: return "The water would run off your land. Dig a hollow with banks first."
					continue
				if busy.has(q) and fill: return "Something would get wet. Clear it first."
				seen[q] = 1; todo.append(q)
				if seen.size() > 900: return "That is too much water for one go."
	var c := seen.size() * 6.0; no = _afford(c)
	if no != "": return no
	var box := Rect2i(x, y, 1, 1)
	for p in seen: land.water[p.y * Land.N + p.x] = to if fill else 0; land.tree[p.y * Land.N + p.x] = 0; box = box.expand(p).expand(p + Vector2i.ONE); if fill: _sweep(p.x, p.y, 0, 999)
	pay(_cost(c), "land", Vector3(x + 0.5, lv * 0.5 + 0.5, y + 0.5)); tiles.emit(box.grow(1)); return ""

func do_path(m: Dictionary) -> String: # c: [x, y, level, ramp] four by four. s: style, q: queue line
	var c: Array = m.c; var s := clampi(int(m.get("s", 0)), 0, 5); var q: bool = m.get("q", false); var last := -1; var why := ""; var made := 0
	if s == 5 and not co.known("t_candy") and not q: return "Invent Sweet Street first."
	for i in range(0, c.size() - 3, 4):
		var p := Vector3i(int(c[i]), int(c[i + 1]), int(c[i + 2])); var ramp := int(c[i + 3]); var no := can_path(p, ramp)
		if no != "": why = no; last = -1; continue
		var old: int = net.at.get(p, -1)
		if old >= 0 and net.style[old] == s and net.queue[old] == (1 if q else 0) and net.ramp[old] == ramp: last = old; continue
		var g := land.height(p.x, p.y); var price: float = Catalog.QUEUE.cost if q else float(Catalog.PATHS[PathNet.STYLES[s]].cost)
		if g != p.z: price += absi(p.z - g) * 6.0
		if old >= 0: price *= 0.6
		if _afford(price) != "": why = _afford(price); break
		if g > p.z or (g < p.z and not bool(m.get("up", false)) and g >= p.z - 2 and not land.wet(p.x, p.y)): _level(p.x, p.y, p.z)
		_sweep(p.x, p.y, p.z * 2, p.z * 2 + 5); last = _path(p, s, q, ramp, last if q else -1); pay(_cost(price), "build"); made += 1; tiles.emit(Rect2i(p.x - 1, p.y - 1, 3, 3))
	if made > 0: co.did("path", "queue" if q else "", made)
	return why if made == 0 else ""
func can_path(p: Vector3i, _ramp: int) -> String:
	var no := ours(p.x, p.y)
	if no != "": return no if p.x != land.gate.x else "The street outside belongs to the town."
	var g := land.height(p.x, p.y)
	if p.z < g - 6 or p.z > g + 24: return "Too far from the ground."
	if land.wet(p.x, p.y) and p.z * 2 < land.water[p.y * Land.N + p.x] * 2: return "Water is in the way. Raise the path."
	var c := clash(p.x, p.y, p.z * 2, p.z * 2 + 5, -1000 - p.z)
	if c == 0 or c == -2 : return ""
	return "Another path is in the way." if is_path(c) else ("The gate is in the way." if c == -3 else "%s is in the way." % rides[c].title if rides.has(c) else "Something is in the way.")
func do_unpath(m: Dictionary) -> String:
	var p := Vector3i(int(m.x), int(m.y), int(m.z))
	if not net.has(p): return "No path here."
	if p.x == land.gate.x and p.y >= land.gate.y - 1: return "Guests need the way in."
	crowd.lift(net.at[p]); net.drop(p); _leave(p.x, p.y, -1000 - p.z); _unlock(p.x, p.y); pay(_cost(-2.0), "build"); tiles.emit(Rect2i(p.x - 1, p.y - 1, 3, 3)); return ""
func do_extra(m: Dictionary) -> String: # bench, bin, lamp... on the edge of a path
	var p := Vector3i(int(m.x), int(m.y), int(m.z)); var k := str(m.k); var bit: int = { bench = 1, bin = 2, lamp = 4, planter = 8, speaker = 16 }.get(k, 0)
	if not net.has(p) or bit == 0: return "Put this on a path."
	var i: int = net.at[p]
	if net.ramp[i] < 4 and bit != 4: return "It would roll away. Pick a level spot."
	if net.queue[i] == 1 and bit in [1, 2]: return "Keep queue lines clear."
	var c: float = Catalog.SCENERY[k].cost; var no := _afford(c)
	if no != "": return no
	net.extra[i] = bit; net.side[i] = int(m.get("r", 0)) & 3; net.full[i] = 0; pay(_cost(c), "build", net.spot(i) + Vector3.UP); tiles.emit(Rect2i(p.x, p.y, 1, 1)); _pretty(p.x, p.y); co.did("decor", k); return ""

func do_decor(m: Dictionary) -> String:
	var k := str(m.k); var s: Dictionary = Catalog.SCENERY.get(k, {}); var x := int(m.x); var y := int(m.y)
	if s.is_empty(): return "Unknown thing."
	if s.has("need") and not co.known(s.need): return "Invent this theme first."
	var no := ours(x, y)
	if no != "": return no
	var h := land.height(x, y); var slot := int(m.get("q", 4))
	if land.wet(x, y): return "It would float away."
	if s.on == "tile": slot = 4
	var c := clash(x, y, h * 2, h * 2 + 4)
	if c != 0 and (s.on != "edge" or not is_path(c)) and c != -2: return "Something is standing here."
	for n in on_tile.get(Vector2i(x, y), []):
		var e: Array = decor[n]; var on: String = Catalog.SCENERY[e[0]].on
		if (s.on == "edge" and on == "edge" and e[4] == int(m.get("r", 0))) or (s.on != "edge" and on != "edge" and (e[3] == slot or e[3] == 4 or slot == 4)): return "Something is standing here."
	no = _afford(s.cost)
	if no != "": return no
	land.tree[y * Land.N + x] = 0 if s.on == "tile" else land.tree[y * Land.N + x]
	var n := _new_id(m); decor[n] = [k, x, y, slot, int(m.get("r", 0)) & 3, str(m.get("c", s.cols[0] if s.has("cols") else "")), h]
	if not on_tile.has(Vector2i(x, y)): on_tile[Vector2i(x, y)] = []
	on_tile[Vector2i(x, y)].append(n)
	if s.on == "tile": _take(x, y, h * 2, h * 2 + 6, -2); _lock(x, y, Land.FLAT)
	pay(_cost(s.cost), "build", Vector3(x + 0.5, h * 0.5 + 1.0, y + 0.5)); tiles.emit(Rect2i(x, y, 1, 1)); _pretty(x, y); co.did("decor", k); return ""
func _undecor(n: int) -> void:
	var e: Array = decor[n]; var k := Vector2i(e[1], e[2]); decor.erase(n); on_tile[k].erase(n)
	if on_tile[k].is_empty(): on_tile.erase(k)
	if Catalog.SCENERY[e[0]].on == "tile": _leave(k.x, k.y, -2); _unlock(k.x, k.y)
	_pretty(k.x, k.y)
func do_clear(m: Dictionary) -> String: # takes away decor, wild trees, path furniture
	var n := _wide(m); var x0 := int(m.x) - (n - 1) / 2; var y0 := int(m.y) - (n - 1) / 2; var c := 0
	for y in range(y0, y0 + n):
		for x in range(x0, x0 + n):
			if ours(x, y) != "": continue
			for e in on_tile.get(Vector2i(x, y), []).duplicate(): _undecor(e); c += 1
			if land.tree[y * Land.N + x]: land.tree[y * Land.N + x] = 0; c += 1; pay(_cost(6.0), "land")
			for l in net.columns.get(Vector2i(x, y), []): var i: int = net.at[Vector3i(x, y, l)]; if net.extra[i]: net.extra[i] = 0; c += 1
	if c: tiles.emit(Rect2i(x0, y0, n, n))
	return "" if c else "Nothing to clear here."

## How pretty paths near a tile are, from what stands around them.
func _pretty(x: int, y: int) -> void:
	for j in range(y - 3, y + 4):
		for i in range(x - 3, x + 4):
			for l in net.columns.get(Vector2i(i, j), []):
				var s := 0.0
				for b in range(j - 3, j + 4):
					for a in range(i - 3, i + 4):
						for n in on_tile.get(Vector2i(a, b), []): s += float(Catalog.SCENERY[decor[n][0]].nice) / (1.0 + absi(a - i) + absi(b - j))
						if land.tree[b * Land.N + a] if Land.inside(a, b) else 0: s += 1.0 / (1.0 + absi(a - i) + absi(b - j))
				net.nice[net.at[Vector3i(i, j, l)]] = mini(255, int(s * 6.0))

func do_fee(m: Dictionary) -> String: fee = clampf(float(m.v), 0, 200); return ""
func do_hire(m: Dictionary) -> String:
	var k := str(m.k)
	if not Catalog.STAFF.has(k): return "Nobody applied."
	var c: float = Catalog.STAFF[k].hire; var no := _afford(c)
	if no != "": return no
	if staff.size() >= 60: return "The staff room is full."
	pay(_cost(c), "wages"); staff.append(crowd.new_staff(k, _new_id(m), UiText.clean(str(m.get("n", "")), 16))); co.did("hire", k); return ""
func do_fire(m: Dictionary) -> String:
	for s in staff: if s.id == int(m.id): crowd.drop_staff(s); staff.erase(s); return ""
	return "They already left."
const ADS := { flyers = { name = "Flyers in town", cost = 250.0, days = 2.0, pull = 0.25 }, radio = { name = "Radio jingle", cost = 700.0, days = 3.0, pull = 0.5 }, tv = { name = "TV spot", cost = 2200.0, days = 4.0, pull = 1.0 } }
func do_ad(m: Dictionary) -> String:
	var k := str(m.k); if not ADS.has(k): return "No such advert."
	if ads.get(k, 0.0) > clock: return "It is already running."
	var no := _afford(ADS[k].cost)
	if no != "": return no
	pay(_cost(ADS[k].cost), "ads"); ads[k] = clock + ADS[k].days * DAY; co.did("ad", k); return ""
## A van from town mends a ride for money, for parks without a mechanic to hand.
func van(r: Ride) -> float: return roundf(60.0 + r.value() * 0.03)
func do_van(m: Dictionary) -> String:
	var r: Ride = rides.get(int(m.id))
	if r == null or not r.broken: return "It is running fine."
	var no := _afford(van(r))
	if no != "": return no
	pay(_cost(van(r)), "running"); crowd.mend(r); return ""
func do_co(m: Dictionary) -> String: return co.act(m)

# ---- time passes
var _slow := 0.0
var _wage := 0.0
func step(dt: float) -> void: # dt in park seconds
	var d0 := day(); clock += dt; crowd.step(dt); _slow += dt; _wage += dt
	if _slow >= 1.0: _slow -= 1.0; finish_jobs(); _weather()
	if _wage >= 10.0: # running costs and wages go out every ten seconds
		_wage -= 10.0; var run := 0.0; var pay_ := 0.0
		for r in rides.values(): if r.built and r.open: run += r.keep() / 6.0
		for s in staff: pay_ += float(Catalog.STAFF[s.kind].wage) / 6.0
		if not co.free: pay(run, "running"); pay(pay_, "wages")
		var b: Dictionary = books[-1]; var sum: float = b.gate + b.rides + b.stalls - b.wages - b.running; flow = lerpf(flow, (sum - _was) * 6.0, 0.12); _was = sum
		if co.puppet: return
		stars = lerpf(stars, _judge(), 0.06)
		best = maxi(best, crowd.count)
	if day() != d0:
		books.append(_page()); _was = 0.0
		if books.size() > 30: books.pop_front()
		for r in rides.values(): r.today = 0
func _weather() -> void:
	if co.puppet: return
	if rain > 0.0:
		rain = maxf(0.0, rain - 1.0)
		if rain == 0.0: rain_next = clock + 500.0 + randf() * 900.0
		return
	if clock > rain_next: rain = 60.0 + randf() * 90.0; rain_next = INF; news.emit("It is starting to rain.", "rain", Vector3.INF)

## 0 to 5 stars: happy guests, enough to do, clean paths, and something worth travelling for.
func _judge() -> float:
	var n := 0; var fun_ := 0.0; var sorts := {}; var top := 0.0; var shops := 0
	for r in rides.values():
		if not r.built or not r.open: continue
		if r.sort == "shop": shops += 1; continue
		n += 1; fun_ += r.fun(); sorts[r.key] = 1; top = maxf(top, r.fun())
	var happy: float = crowd.mood(); var dirt: float = crowd.mess(); var o := clampf(sorts.size() / 24.0, 0, 1) * 1.5 + pow(clampf(top / 9.0, 0, 1), 1.5) * 1.1 + clampf((happy - 35.0) / 55.0, 0, 1) * 1.1 + clampf(1.0 - dirt * 5.0, 0, 1) * 0.5 + clampf(shops / 12.0, 0, 1) * 0.4 + clampf(crowd.charm() / 60.0, 0, 1) * 0.4
	return clampf(o * clampf(0.35 + n / 12.0, 0.0, 1.0), 0.0, 5.0)

## How many people would like to be here right now.
func pull() -> float:
	var p := 8.0; var sorts := {}
	for r in rides.values():
		if not r.built or not r.open or r.broken: continue
		if r.sort == "shop": p += 0.8; continue
		sorts[r.key] = int(sorts.get(r.key, 0)) + 1; p += (3.0 + pow(r.fun(), 1.35) * 1.25) / sorts[r.key]
	var ad := 0.0; for k in ads: if ads[k] > clock: ad += ADS[k].pull
	var worth := 10.0 + p * 0.11; var dear := clampf(1.25 - fee / maxf(worth, 1.0), 0.05, 1.1)
	return p * (0.55 + stars * 0.17) * (1.0 + ad) * dear * (0.6 if rain > 0.0 else 1.0) * co.fame()
func value() -> float:
	var v := 0.0
	for r in rides.values(): v += r.value() * (1.0 - r.worn * 0.4) * (0.7 + r.level * 0.3)
	return v + plots() * 500.0

## One number for everything that stands here, to compare with somebody else's copy.
func mark() -> int:
	var s := hash(land.h) + hash(land.water) * 3 + hash(land.own) * 5 + hash(land.kind) * 7
	for r: Ride in rides.values(): s += hash(PackedInt32Array([r.id, r.x, r.y, r.z, r.rot, r.level, 1 if r.built else 0, r.list.size(), hash(r.key)]))
	for p: Vector3i in net.at: var i: int = net.at[p]; s += (p.x * 73856093 ^ p.y * 19349663 ^ p.z * 83492791) + net.style[i] * 31 + net.queue[i] * 101 + net.extra[i] % 32 * 211
	for n in decor: s += n * 2654435 + int(decor[n][1]) * 97 + int(decor[n][2]) * 89
	for q in staff: s += int(q.id) * 10133
	return (s + roundi(fee * 10.0) * 17 + title.hash()) & 0x7fffffff

func pack() -> Dictionary:
	var rs := []; for r in rides.values(): rs.append(r.pack())
	var ds := []; for n in decor: ds.append([n] + decor[n])
	return { id = id, title = title, land = land.pack(), net = net.pack(), rides = rs, decor = ds, next = next, clock = clock, fee = fee, staff = staff.map(func(s: Dictionary) -> Dictionary: return { id = s.id, kind = s.kind, name = s.name }), books = books, stars = stars, best = best, visitors = visitors, ads = ads, guests = crowd.pack(), rain = rain, rain_next = rain_next if rain_next < 1e12 else -1.0, flow = roundf(flow) }
func unpack(c: Company, o: Dictionary) -> void:
	co = c; id = str(o.id); title = str(o.title); land.unpack(o.land); net.unpack(o.net); next = int(o.next); clock = float(o.clock); fee = float(o.fee); books = o.books; stars = float(o.stars); best = int(o.best); visitors = int(o.visitors); ads = o.ads; flow = float(o.get("flow", 0)); rain = float(o.get("rain", 0)); rain_next = float(o.get("rain_next", clock + 600)); if rain_next < 0: rain_next = INF
	var lv := land.height(land.gate.x, land.gate.y); _take(land.gate.x - 1, land.gate.y, lv * 2, lv * 2 + 8, -3); _take(land.gate.x + 1, land.gate.y, lv * 2, lv * 2 + 8, -3)
	for p in net.at:
		var i: int = net.at[p]; _take(p.x, p.y, p.z * 2, p.z * 2 + (5 if net.ramp[i] > 3 else 7), -1000 - p.z)
		if land.height(p.x, p.y) == p.z: _lock(p.x, p.y, Land.FLAT if net.ramp[i] > 3 else Land.RAMP0 + net.ramp[i])
	for q in o.rides: var r := Ride.unpack(q); if r: rides[r.id] = r; _settle(r)
	for q in o.decor:
		var n := int(q[0]); var e := [str(q[1]), int(q[2]), int(q[3]), int(q[4]), int(q[5]), str(q[6]), int(q[7])]
		if not Catalog.SCENERY.has(e[0]): continue
		decor[n] = e; var k := Vector2i(e[1], e[2])
		if not on_tile.has(k): on_tile[k] = []
		on_tile[k].append(n)
		if Catalog.SCENERY[e[0]].on == "tile": _take(k.x, k.y, e[6] * 2, e[6] * 2 + 6, -2); _lock(k.x, k.y, Land.FLAT)
	for k in on_tile: _pretty(k.x, k.y)
	for s in o.staff: staff.append(crowd.new_staff(str(s.kind), int(s.id), str(s.name)))
	crowd.unpack(o.get("guests", {}))
