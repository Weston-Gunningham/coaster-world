class_name Ride
extends RefCounted
## One thing you built: a ride, a stall or a tracked ride. Keeps its own numbers and, while running, its own rhythm.

enum { WAIT, FILL, GO, OFF }
var id := 0
var key := ""
var def := {}
var sort := "ride"            # ride, shop, track
var x := 0                    # corner of the footprint
var y := 0
var z := 0                    # level it stands on
var rot := 1                  # way the front faces
var w := 1                    # footprint after turning
var d := 1
var title := ""
var cols: Array[Color] = []
var price := 0.0
var open := false
var built := false
var job := "new"              # what the crew is doing: new, up, or nothing
var from_t := 0.0             # real time the crew started and will finish
var done_t := 0.0
var level := 1
var buzz := 1.0
var thrill := 1.0
var queasy := 1.0
var door := Vector3i.ZERO     # path cells at the way in and the way out
var out := Vector3i.ZERO
var worn := 0.0               # 0 new, 1 falling apart
var broken := false
var fixer := -1
var since_check := 0.0
var riders := 0               # totals since it opened
var earned := 0.0
var spent := 0.0
var today := 0
var likes := 0.0              # running average of how people felt
var born := 0.0               # park clock when it opened
# tracked rides
var start: Track.Head = null
var list := PackedStringArray()
var flip := false             # platform on the left instead of the right
var trains := 1
var line := {}
var result := {}
# while running, not saved
var queue: Array = []
var aboard: Array = []
var phase := WAIT
var t := 0.0
var cars: Array = []          # for tracks: one dictionary per train
var gate := -1                # path cell numbers for the way in and out, kept up to date by the crowd
var way_out := -1
var lane := PackedInt32Array() # queue line, front first
var lane_at := {}
var mine := -1                # we sit in this train ourselves (0 on other rides): it leaves soon, even when nobody else gets in or the ride is closed. On this device only, see Real
var hold := false             # we are just sitting down, and it waits for us
var cap := 5                  # how many can wait
var next_in := 0.0
var halt := 0.0

func setup(k: String) -> Ride:
	key = k; def = Catalog.find(k); sort = "shop" if Catalog.SHOPS.has(k) else ("track" if Catalog.TRACKS.has(k) else "ride")
	cols.clear(); for c in def.cols: cols.append(Color(str(c)))
	if sort == "ride": buzz = def.buzz; thrill = def.thrill; queasy = def.queasy
	price = usual(); return self
## The most an ordinary guest would pay, and the price it opens with.
func fair() -> float: return float(def.pay) * 1.75 if sort == "shop" else fun() * 2.0 + thrill * 0.6 + 1.0
func usual() -> float: return float(def.pay) if sort == "shop" else roundf(fair() * 0.7)

func place(px: int, py: int, pz: int, r: int) -> void:
	x = px; y = py; z = pz; rot = r; var a: int = def.get("w", 1); var b: int = def.get("d", 1)
	w = a if r % 2 == 1 else b; d = b if r % 2 == 1 else a
	var front := (a - 1) * 0.5; var ahead := b * 0.5 + 0.5
	door = _front(-front, ahead); out = _front(front, ahead)

func middle() -> Vector3: return Vector3(x + w * 0.5, z * Land.STEP, y + d * 0.5)
func facing() -> Basis: return Basis(Vector3.UP, (1 - rot) * PI * 0.5)
func _front(side: float, ahead: float) -> Vector3i: var p := middle() + facing() * Vector3(side, 0, ahead); return Vector3i(floori(p.x), floori(p.z), z)

func lay(s: Track.Head, words: PackedStringArray, left: bool) -> void:
	list = words; line = Track.line(s, words); result = Physics.run(def, words, line)
	if result.ok: buzz = result.buzz; thrill = result.thrill; queasy = result.queasy; price = usual()
	stand(s, left)
## Only its station, with the doors. The track itself stays where it was laid.
func stand(s: Track.Head, left: bool) -> void:
	start = s; flip = left; var t0 := s.tile(); x = t0.x; y = t0.y; z = floori((s.y - deck()) / 2.0); rot = s.way; w = 1; d = 1
	var n := stations(); var q := (s.way + (3 if left else 1)) % 4; var a := t0; var b := t0 + Vector2i(Land.DX[s.way], Land.DY[s.way]) * (n - 1); var o := Vector2i(Land.DX[q], Land.DY[q]) * 2
	door = Vector3i(a.x + o.x, a.y + o.y, z); out = Vector3i(b.x + o.x, b.y + o.y, z)

## The same track with its platform on the other side of the station. For trying out.
func turned() -> Ride:
	var o := Ride.new().setup(key); o.list = list; o.line = line; o.result = result; o.trains = trains; o.stand(start, not flip); return o

func deck() -> int: return 7 if def.has("under") else 2      # rail height above the ground at the station, in HU
## Where people step on, or off.
func mouth(leaving := false) -> Vector3:
	var p := out if leaving else door; var m := middle(); var q := Vector3(p.x + 0.5, z * Land.STEP, p.y + 0.5)
	if sort == "track": return q - Vector3(Land.DX[_side()], 0, Land.DY[_side()]) * 0.75
	return q - facing() * Vector3(0, 0, 0.72) if m != q else q
func _side() -> int: return (start.way + (3 if flip else 1)) % 4
func ahead() -> int: # the way one walks off from the door, 0..3
	if sort == "track": return _side()
	var v := facing() * Vector3(0, 0, 1); return Planner.way(Vector2i.ZERO, Vector2i(roundi(v.x), roundi(v.z)))
## Roughly how long the queue takes, in seconds.
func wait() -> float:
	if queue.is_empty(): return 0.0
	var lap: float = float(result.get("time", 30)) / maxi(1, trains) + 6.0 if sort == "track" else float(def.run) / fast() + 9.0
	return ceilf(float(queue.size()) / maxi(1, seats())) * lap
func stations() -> int:
	var n := 0
	while n < list.size() and list[n] == "stn": n += 1
	return n
func platform() -> Array[Vector2i]:
	var o: Array[Vector2i] = []; var q := (start.way + (3 if flip else 1)) % 4; var t0 := start.tile()
	for i in stations(): o.append(t0 + Vector2i(Land.DX[start.way] * i + Land.DX[q], Land.DY[start.way] * i + Land.DY[q]))
	return o

func seats() -> int: return int(def.get("seats", 0)) * (int(def.cars) if sort == "track" else 1)
func fast() -> float: return 1.0 + (level - 1) * 0.12          # upgrades make it quicker and better liked
func fun() -> float: return buzz * (1.0 + (level - 1) * 0.07) * (1.0 - worn * 0.25)
func working() -> bool: return built and open and not broken and job == ""
func left(now: float) -> float: return maxf(0.0, done_t - now)
func progress(now: float) -> float: return 1.0 if done_t <= from_t else clampf((now - from_t) / (done_t - from_t), 0, 1)
func up_cost() -> int: return roundi(value() * [0.0, 0.45, 0.7, 1.0, 1.5][mini(level, 4)] / 10.0) * 10
func up_time() -> float: return maxf(20.0, build_time() * [0.0, 1.2, 2.0, 3.2, 5.0][mini(level, 4)])
func value() -> int: return Track.cost(def, list) if sort == "track" else int(def.cost)
func build_time() -> float: return Track.time(def, list) if sort == "track" else float(def.time)
func keep() -> float: return float(def.get("keep", 3)) * (1.0 + (level - 1) * 0.15) * (1.0 + (trains - 1) * 0.12 if sort == "track" else 1.0)

func pack() -> Dictionary:
	var o := { id = id, key = key, x = x, y = y, z = z, rot = rot, title = title, cols = cols.map(func(c: Color) -> String: return c.to_html(false)), price = price, open = open, built = built, job = job, from = from_t, done = done_t, level = level, worn = snappedf(worn, 0.001), broken = broken, riders = riders, earned = roundf(earned), spent = roundf(spent), likes = snappedf(likes, 0.01), born = born }
	if sort == "track": o.merge({ track = [start.x2, start.z2, start.y, start.way], list = " ".join(list), flip = flip, trains = trains })
	return o
static func unpack(o: Dictionary) -> Ride:
	var r := Ride.new().setup(str(o.key))
	if r.def.is_empty(): return null
	r.id = int(o.id)
	if r.sort == "track": var q: Array = o.track; r.lay(Track.Head.new(int(q[0]), int(q[1]), int(q[2]), int(q[3])), Track.words(str(o.list)), bool(o.flip)); r.trains = int(o.trains)
	else: r.place(int(o.x), int(o.y), int(o.z), int(o.rot))
	r.title = str(o.title); r.cols.clear(); for c in o.cols: r.cols.append(Color(str(c)))
	r.price = float(o.price); r.open = bool(o.open); r.built = bool(o.built); r.job = str(o.job); r.from_t = float(o.from); r.done_t = float(o.done); r.level = int(o.level); r.worn = float(o.worn); r.broken = bool(o.broken)
	r.riders = int(o.riders); r.earned = float(o.earned); r.spent = float(o.spent); r.likes = float(o.likes); r.born = float(o.born); return r
