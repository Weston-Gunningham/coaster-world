class_name Crowd
extends RefCounted
## Everybody in the park. Nobody is looked at every frame: each person walks one step at a time and is only thought about when that step ends.
## Pictures are somebody else's job: a view may be plugged in and is told about every new step.

const TICK := 60.0                 # thinking slots a second
const RING := 1024
const GAP := 0.32                  # room for one person in a queue
const MOST := 620
var park: Park = null
var view: Object = null            # leg(g), gone(slot), litter(cell)
var people: Array[Guest] = []
var count := 0
var limit := MOST
var _ring: Array[Array] = []
var _k := 0
var _slots: Array[int] = []
var _top := 0
var R := RandomNumberGenerator.new()
var _in := 0.0
var _net := -1
var dirty := {}                    # path cells with rubbish or worse -> since when
var brooms := Sweepers.new(self)
var last_mood := 55.0              # how people felt when they went home
var said := {}                     # thought -> how often lately
var shows: Array[Vector3] = []     # where performers are working right now
var guards: Array[Guest] = []
var fields := 0                    # new ways worked out in this step
var told := -1                     # playing together: how many people the keeper of the clock has

func _init() -> void:
	_ring.resize(RING); for i in RING: _ring[i] = []
	R.randomize()

func _slot() -> int:
	if not _slots.is_empty(): return _slots.pop_back()
	_top += 1; return _top - 1
func _wake(g: Guest, t: float) -> void:
	g.due = clampf(t, (_k + 1.02) / TICK, park.clock + 15.0); _ring[int(g.due * TICK) % RING].append(g)   # never in a slot that has already gone by
func _leg(g: Guest, to: Vector3, t: float, dur: float, pose: int, turn := -1) -> void:
	var dx := to.x - g.to.x; var dz := to.z - g.to.z
	if absf(dx) + absf(dz) > 0.06: g.face = (0 if dx > 0.0 else 2) if absf(dx) > absf(dz) else (1 if dz > 0.0 else 3)
	g.turn = g.face if turn < 0 else turn; g.from = g.to; g.to = to; g.t0 = t; g.dur = dur; g.pose = pose
	if view: view.leg(g)
func _spot(g: Guest, c: int) -> Vector3: var p := park.net.spot(c); return Vector3(p.x + g.off.x, p.y, p.z + g.off.y)

# ---- time
func step(dt: float) -> void:
	fields = 0
	if _k == 0: _k = int((park.clock - dt) * TICK)
	var net := park.net; var t := park.clock
	if _net != net.version: _net = net.version; _new_paths()
	var end := int(t * TICK)
	if end - _k > RING: _k = end - RING
	while _k < end:
		var slot := _ring[_k % RING]
		if not slot.is_empty():
			_ring[_k % RING] = []
			for g: Guest in slot:
				if g.i >= 0 and int(g.due * TICK) == _k: _think(g, g.due)
		_k += 1
	for r: Ride in park.rides.values():
		if r.sort != "shop": _run(r, t, dt)
	brooms.step(t)
	_in += dt
	if _in > 0.5: _arrivals(_in); _in = 0.0

func _arrivals(dt: float) -> void:
	for k in said: said[k] *= 0.996
	var want := minf(park.pull(), limit); var rate := clampf((want - count) / 45.0, 0.0, 1.5)
	if park.co.puppet and told >= 0:
		rate = clampf((told - count) / 4.0, 0.0, 2.0)
		if count > told + 6 and R.randf() < 0.5: # too many here: somebody has had enough
			var g: Guest = people[R.randi() % people.size()]
			if g.kind == "" and g.mode == Guest.WALK and g.aim != "out": _go_home(g)
	if R.randf() < rate * dt and park.entrance() >= 0: _new_guest()

func _new_guest() -> void:
	var g := Guest.new(); g.i = _slot(); g.look = Guest.dress(R); g.name = "%s %s" % [Guest.FIRST[R.randi() % Guest.FIRST.size()], Guest.LAST[R.randi() % Guest.LAST.size()]]
	var child := (g.look >> 17) & 1; g.off = Vector2(R.randf_range(-0.3, 0.3), R.randf_range(-0.3, 0.3)); g.pace = R.randf_range(0.72, 1.0)
	g.cash = roundf(R.randf_range(45, 140) * (1.0 + park.stars * 0.12)); g.brave = clampf(R.randfn(5.4 if not child else 3.4, 2.2), 0.8, 10.0); g.tum = clampf(R.randfn(5.0, 2.0), 1.0, 9.5)
	g.hunger = R.randf_range(5, 40); g.thirst = R.randf_range(10, 45); g.loo = R.randf_range(0, 35); g.joy = R.randf_range(52, 68); g.stay = R.randf_range(260, 560)
	var t := park.clock; g.seen = t; g.came = t; g.cell = park.entrance(); g.to = _spot(g, g.cell); g.from = g.to; people.append(g); count += 1; park.visitors += 1; park.books[-1].guests += 1
	g.aim = "in"; g.goal = park.inside_gate(); _wake(g, t); _walk(g, t)

func _drop(g: Guest) -> void:
	if view and g.i >= 0: view.gone(g.i)
	if g.i >= 0: _slots.append(g.i)
	g.i = -1; people.erase(g)
	if g.kind == "": count -= 1

func think(g: Guest, what: String, about := "") -> void:
	if not g.mind.is_empty() and g.mind[-1][0] == what and g.mind[-1][1] == about: return
	g.mind.append([what, about, int(park.clock)]); if g.mind.size() > 6: g.mind.pop_front()
	var k := what + ("|" + about if about != "" else ""); said[k] = float(said.get(k, 0.0)) + 1.0
	if said.size() > 160:
		for q in said.keys():
			if said[q] < 0.5: said.erase(q)

# ---- thinking
func _think(g: Guest, t: float) -> void:
	match g.mode:
		Guest.WALK: _walk(g, t)
		Guest.LINE: _line(g, t)
		Guest.BOARD:
			g.mode = Guest.RIDE
			if view: view.gone(g.i)
		Guest.SERVE: _served(g, t)
		Guest.SIT: g.off = Vector2(R.randf_range(-0.3, 0.3), R.randf_range(-0.3, 0.3)); g.energy = minf(100.0, g.energy + 38.0); g.sick = maxf(0.0, g.sick - 18.0); g.mode = Guest.WALK; g.seen = t; _walk(g, t)
		Guest.WORK: _worked(g, t)

# hunger, thirst and the rest since we last looked
func _live(g: Guest, t: float) -> void:
	var d := t - g.seen
	if d < 0.4: return
	g.seen = t
	if g.kind != "": return
	g.hunger = minf(100.0, g.hunger + d * 0.115); g.thirst = minf(100.0, g.thirst + d * 0.15); g.loo = minf(100.0, g.loo + d * 0.075); g.energy = maxf(0.0, g.energy - d * (0.10 if g.mode == Guest.WALK else 0.05)); g.sick = maxf(0.0, g.sick - d * 0.35)
	var j := -0.030; if g.hunger > 75.0: j -= 0.07
	if g.thirst > 75.0: j -= 0.09
	if g.loo > 80.0: j -= 0.13
	if g.energy < 15.0: j -= 0.05
	if park.rain > 0.0 and not (g.has & Guest.PONCHO) and g.mode != Guest.RIDE:
		j -= 0.09
		if R.randf() < d * 0.02: think(g, "rain")
	g.joy = clampf(g.joy + j * d, 0.0, 100.0)
	if g.hold != "" and t > g.hold_till: _finish_food(g)

func _finish_food(g: Guest) -> void:
	g.hold = ""; var net := park.net; var c := g.cell
	if c < 0 or g.mode != Guest.WALK: return
	for d in [-1, 0, 1, 2, 3]: # a bin here or one step away
		var o := c if d < 0 else net.link[c * 4 + d]
		if o < 0 or not (net.extra[o] & PathNet.BIN) or net.extra[o] & PathNet.SMASHED or net.full[o] >= 12: continue
		net.full[o] += 1
		if net.full[o] >= 9: brooms.soil(o, park.clock)
		return
	if R.randf() < 0.8:
		net.litter[c] = mini(3, net.litter[c] + 1); brooms.soil(c, park.clock)
		if view: view.litter(c)

func _admire(g: Guest, c: Vector3i) -> void: # what is so lovely here?
	for i in 10:
		var d := park.dig_at(Vector2i(c.x + R.randi_range(-3, 3), c.y + R.randi_range(-3, 3)))
		if d and d.job == "": think(g, d.kind, d.title); return
	think(g, "pretty")
func _walk(g: Guest, t: float) -> void:
	var net := park.net; var c := g.cell
	if c < 0 or c >= net.cell.size() or net.cell[c].x < 0: _lost(g, t); return
	_live(g, t)
	if g.kind != "": _work(g, t); return
	# what this bit of path is like
	if net.litter[c] > 1 and R.randf() < 0.25: g.joy -= 1.6; think(g, "litter")
	if net.puddle[c] and R.randf() < 0.5: g.joy -= 2.0; think(g, "puddle")
	var nice := net.nice[c]
	if nice > 60 and R.randf() < 0.10:
		g.joy = minf(100.0, g.joy + 1.4)
		if R.randf() < 0.12: _admire(g, net.cell[c])
	if net.extra[c] & PathNet.SPEAKER and R.randf() < 0.3: g.joy = minf(100.0, g.joy + 1.5); think(g, "music")
	for q in shows:
		if absf(q.x - g.to.x) + absf(q.z - g.to.z) < 3.0 and R.randf() < 0.3: g.joy = minf(100.0, g.joy + 4.0); think(g, "show"); break
	if g.sick > 72.0 and R.randf() < 0.22 and net.queue[c] == 0:
		g.sick -= 45.0; g.hunger = minf(100.0, g.hunger + 20.0); net.puddle[c] = 1; brooms.soil(c, t)
		if view: view.litter(c)
		_leg(g, g.to, t, 1.6, Guest.P_SICK); _wake(g, t + 1.6); return
	if g.joy < 22.0 and net.extra[c] & 27 and not (net.extra[c] & PathNet.SMASHED) and R.randf() < 0.05 and not _guarded(g.to): net.extra[c] |= PathNet.SMASHED; think(g, "smash"); park.news.emit("Somebody smashed a bench or bin.", "bad", g.to); park.tiles.emit(Rect2i(net.cell[c].x, net.cell[c].y, 1, 1)); g.joy += 12.0
	if (g.energy < 45.0 or g.sick > 50.0) and net.extra[c] & PathNet.BENCH and not (net.extra[c] & PathNet.SMASHED) and R.randf() < 0.7:
		var s := net.side[c]; var p := net.spot(c); var along := R.randf_range(-0.22, 0.22); g.mode = Guest.SIT; g.off = Vector2(Land.DX[s] * 0.33 + Land.DY[s] * along, Land.DY[s] * 0.33 + Land.DX[s] * along)
		_leg(g, Vector3(p.x + g.off.x, p.y + 0.02, p.z + g.off.y), t, 0.5, Guest.P_SIT, (s + 2) % 4); _wake(g, t + 9.0 + R.randf() * 6.0); return
	# somewhere to be
	if g.goal >= 0 and (c == g.goal or (g.ride != null and net.queue[c] == 1 and g.ride.lane_at.has(c))):
		if not _there(g, t): return
	if g.goal < 0 and t > g.think: g.think = t + 3.0 + R.randf() * 4.0; _choose(g, t)
	var n := -1
	if g.goal >= 0:
		var f := _way(g.goal)
		if f.size() > c and f[c] < 4: n = net.link[c * 4 + f[c]]
		elif f.size() > c: # no way through
			if g.aim == "out": n = -1
			else:
				g.goal = -1; g.ride = null
				if R.randf() < 0.2: think(g, "lost"); g.joy -= 1.0
	if n < 0: n = _stroll(g, c)
	if n < 0: _leg(g, g.to, t, 1.0, Guest.P_STAND); _wake(g, t + 1.2); return
	_step_to(g, n, t)

func _step_to(g: Guest, n: int, t: float) -> void:
	g.last = g.cell; g.cell = n; var p := _spot(g, n); var d := Vector2(p.x - g.to.x, p.z - g.to.z).length() / g.pace
	if g.energy < 25.0: d *= 1.25
	_leg(g, p, t, maxf(d, 0.05), Guest.P_EAT if g.hold != "" else Guest.P_WALK); _wake(g, t + maxf(d, 0.05))

# ways are worked out only a few at a time so that changing paths never stops the game
func _way(goal: int) -> PackedByteArray:
	var net := park.net
	if net.fresh(goal): return net.fields[goal].way
	if fields < 2: fields += 1; return net.field(goal).way
	return net.fields[goal].way if net.fields.has(goal) else PackedByteArray()
func _far(goal: int, c: int) -> int:
	var net := park.net
	if not net.fresh(goal):
		if fields < 2: fields += 1; net.field(goal)
		elif not net.fields.has(goal): return 9999
	var f: PackedInt32Array = net.fields[goal].far; return f[c] if c < f.size() else 9999

func _stroll(g: Guest, c: int) -> int:
	var net := park.net; var pick := -1; var seen := 0
	for d in 4:
		var o := net.link[c * 4 + d]
		if o < 0 or o == g.last or (net.queue[o] == 1 and net.queue[c] == 0) or net.cell[o].y > park.land.gate.y - 1 and net.cell[o].x == park.land.gate.x and net.cell[c].y <= net.cell[o].y: continue
		var straight := g.last >= 0 and net.link[c * 4 + (d + 2) % 4] == g.last; seen += 3 if straight else 1
		if R.randi() % seen < (3 if straight else 1): pick = o
	return pick if pick >= 0 else (g.last if g.last >= 0 and g.last < net.cell.size() and net.cell[g.last].x >= 0 and (net.link[c * 4] == g.last or net.link[c * 4 + 1] == g.last or net.link[c * 4 + 2] == g.last or net.link[c * 4 + 3] == g.last) else -1)

func _lost(g: Guest, t: float) -> void: # the path went away under them
	var e := park.inside_gate()
	if e < 0: _drop(g); return
	g.cell = e; g.last = -1; g.goal = -1; g.ride = null; g.trail.clear(); g.to = _spot(g, e); g.from = g.to; _leg(g, g.to, t, 0.5, Guest.P_STAND); _wake(g, t + 0.5)

# ---- wanting things
func _choose(g: Guest, t: float) -> void:
	var b := t - g.came
	if g.aim == "out": g.goal = park.entrance(); return
	if b > g.stay + (g.joy - 50.0) * 4.0 or g.energy < 5.0 or g.joy < 8.0 or (g.cash < 4.0 and b > 90.0): _go_home(g); return
	if g.sick > 55.0 and _shop(g, "sick"): return
	if g.loo > 62.0:
		if _shop(g, "loo"): return
		if g.loo > 85.0: think(g, "no_loo"); g.joy -= 3.0
		else: think(g, "need_loo")
	if g.thirst > 58.0:
		if _shop(g, "drink"): return
		if g.thirst > 80.0: think(g, "no_drink"); g.joy -= 2.0
		else: think(g, "thirsty")
	if g.hunger > 58.0:
		if _shop(g, "food"): return
		if g.hunger > 80.0: think(g, "no_food"); g.joy -= 2.0
		else: think(g, "hungry")
	if g.energy < 22.0: think(g, "tired" if R.randf() < 0.6 else "no_bench"); g.joy -= 0.5
	if park.rain > 0.0 and not (g.has & Guest.PONCHO) and _shop(g, "dry"): return
	if g.cash < 12.0 and _shop(g, "cash"): return
	if not (g.has & Guest.MAP) and b > 15.0 and R.randf() < 0.25 and _shop(g, "map"): return
	if g.joy > 58.0 and g.cash > 28.0 and R.randf() < 0.10 and _shop(g, "toy"): return
	if g.hunger > 30.0 and R.randf() < 0.05 and _shop(g, "food"): return
	_pick_ride(g, t)

func _go_home(g: Guest) -> void: g.aim = "out"; g.ride = null; g.goal = park.entrance(); think(g, "home_happy" if g.joy > 66.0 else ("home" if g.joy > 34.0 else "home_sad"))

func _shop(g: Guest, need: String) -> bool:
	var best: Ride = null; var near := 60.0 if g.has & Guest.MAP else 42.0
	for r: Ride in park.rides.values():
		if r.sort != "shop" or r.gate < 0 or not r.working() or r.def.need != need: continue
		if need == "toy" and (g.has & _toy(r.def.sells)): continue
		var d := float(_far(r.gate, g.cell)) + R.randf() * 8.0
		if d >= near: continue
		if r.price > g.cash: continue
		if r.price > worth(r, g) * (1.5 if g.hunger > 80.0 or g.thirst > 80.0 or g.loo > 80.0 else 1.0):
			if R.randf() < 0.3: think(g, "dear", r.title); g.joy -= 0.8
			continue
		best = r; near = d
	if best == null: return false
	g.ride = best; g.goal = best.gate; g.aim = need; return true
static func _toy(sells: String) -> int: return { balloon = Guest.BALLOON, hat = Guest.HAT, plush = Guest.PLUSH }.get(sells, 0)

## What a guest thinks something is worth, in dollars.
func worth(r: Ride, g: Guest) -> float:
	if r.sort == "shop": return r.fair() + (0.6 if r.def.pay == 0 else 0.0) + (g.joy - 50.0) * 0.02
	var v := r.fair()
	if park.fee > 0.0: v *= clampf(1.0 - park.fee / 110.0, 0.25, 1.0)
	return v

func _pick_ride(g: Guest, t: float) -> void:
	var best: Ride = null; var top := 4.0; var any := false; var wide := g.has & Guest.MAP
	for r: Ride in park.rides.values():
		if r.sort == "shop" or r.gate < 0 or not r.working(): continue
		any = true
		if not wide and R.randf() < 0.35: continue
		var d := _far(r.gate, g.cell)
		if d > 400: continue
		var times: int = g.done.get(r.id, 0); var wild := r.thrill - g.brave; var s := r.fun() * 9.0 - d * (0.30 if wide else 0.45) - times * 9.0 + R.randf() * 16.0
		if wild > 2.2:
			s -= 60.0
			if R.randf() < 0.04: think(g, "too_wild", r.title)
		elif wild > 0.0: s -= wild * 7.0
		elif wild < -4.0:
			s += (wild + 4.0) * 7.0
			if R.randf() < 0.02: think(g, "too_tame", r.title)
		if r.queasy > g.tum + 1.0: s -= (r.queasy - g.tum) * 6.0
		if g.hunger < 12.0 and r.queasy > 4.0: s -= 8.0
		if r.queue.size() >= r.cap: s -= 40.0
		else: s -= r.wait() * 0.4
		if park.rain > 0.0 and not r.def.get("indoor", false): s -= 12.0
		if s <= top: continue
		var w := worth(r, g)
		if r.price > g.cash: continue
		if r.price > w:
			if R.randf() < 0.25: think(g, "dear", r.title); g.joy -= 0.7
			continue
		if r.price < w * 0.45 and R.randf() < 0.05: think(g, "cheap", r.title)
		s -= r.price / w * 10.0
		if s > top: best = r; top = s
	if best: g.ride = best; g.goal = best.gate; g.aim = "ride"
	elif any and t - g.came > 60.0 and R.randf() < 0.10: think(g, "bored"); g.joy -= 2.0

## Reached the goal. False when that already decided what happens next.
func _there(g: Guest, t: float) -> bool:
	var aim := g.aim; var r := g.ride; g.goal = -1
	if aim == "out": last_mood = lerpf(last_mood, g.joy, 0.04); _drop(g); return false
	if aim == "in":
		g.aim = ""; think(g, "hello")
		if park.fee > 0.0:
			if park.fee > g.cash or park.fee > gate_worth() * 1.35: g.joy -= 12.0; think(g, "gate_dear"); _go_home(g); return true
			g.cash -= park.fee; g.spent += park.fee; park.earn(park.fee, "gate"); if park.fee > gate_worth(): think(g, "gate_dear"); g.joy -= 5.0
		return true
	g.ride = null
	if r == null or not park.rides.has(r.id): return true
	if not r.working(): think(g, "broke" if r.broken else "shut", r.title); g.joy -= 2.0; return true
	if r.sort == "shop": g.ride = r; g.mode = Guest.SERVE; var p := r.middle(); _leg(g, g.to.lerp(Vector3(p.x, g.to.y, p.z), 0.32), t, 0.4, Guest.P_WALK); _wake(g, t + 2.0 + R.randf()); return false
	return _join(g, r, t)
func gate_worth() -> float: return 6.0 + park.stars * 10.0

func _served(g: Guest, t: float) -> void:
	var r := g.ride; g.ride = null; g.mode = Guest.WALK; g.aim = ""
	if r and r.working() and r.price <= g.cash:
		var d := r.def; var sells: String = d.sells; _pay(g, r, "stalls"); park.pay(float(d.unit), "running"); r.riders += 1; r.today += 1; g.joy = minf(100.0, g.joy + float(d.get("joy", 1)) * (1.0 if r.level < 2 else 1.0 + r.level * 0.1)); r.likes = lerpf(r.likes, 7.0 + r.level * 0.4, 0.05)
		match String(d.need):
			"food": g.hunger = maxf(0.0, g.hunger - float(d.fill)); g.thirst = minf(100.0, g.thirst + (9.0 if sells in ["popcorn", "fries"] else 2.0)); g.loo = minf(100.0, g.loo + 7.0); g.hold = sells; g.hold_till = t + 14.0 + R.randf() * 12.0; think(g, "ate", sells)
			"drink": g.thirst = maxf(0.0, g.thirst - float(d.fill)); g.loo = minf(100.0, g.loo + 16.0); g.energy = minf(100.0, g.energy + float(d.get("pep", 4))); g.hold = sells; g.hold_till = t + 10.0 + R.randf() * 10.0; think(g, "drank", sells)
			"loo": g.loo = 0.0; g.joy = minf(100.0, g.joy + 4.0); think(g, "relief")
			"sick": g.sick = 0.0; g.energy = minf(100.0, g.energy + 20.0); think(g, "mended")
			"map": g.has |= Guest.MAP
			"dry": g.has |= Guest.PONCHO; think(g, "dry")
			"cash": g.cash += 50.0 + R.randi() % 50
			"toy": g.has |= _toy(sells); think(g, "bought", sells)
		if g.has & Guest.HAT and ((g.look >> 14) & 7) == 0: g.look |= (1 + R.randi() % 3) << 14
	g.seen = t; _step_back(g, t)
func _step_back(g: Guest, t: float) -> void: var p := _spot(g, g.cell); _leg(g, p, t, 0.45, Guest.P_WALK); _wake(g, t + 0.45)
func _pay(g: Guest, r: Ride, book: String) -> void:
	if r.price <= 0.0: return
	g.cash -= r.price; g.spent += r.price; r.earned += r.price; park.earn(r.price, book)

# ---- queues
func _join(g: Guest, r: Ride, t: float) -> bool:
	if r.queue.size() >= r.cap: think(g, "full", r.title); g.joy -= 1.5; g.done[r.id] = int(g.done.get(r.id, 0)) + 1; return true
	g.ride = r; g.mode = Guest.LINE; g.slot = r.queue.size(); r.queue.append(g); g.joined = t; g.qd = r.lane_at.get(g.cell, 0) + 0.35; g.off = Vector2(R.randf_range(-0.13, 0.13), R.randf_range(-0.13, 0.13)); _line(g, t); return false
# where in the world a distance along a queue is
func _lane(r: Ride, d: float) -> Vector3:
	var net := park.net; var n := r.lane.size()
	if n == 0: var p := net.spot(r.gate); var q := r.mouth(); return p.lerp(Vector3(q.x, p.y, q.z), clampf(0.42 - d * 0.35, -0.3, 0.5))
	if d < 0.35: var p := net.spot(r.lane[0]); var q := r.mouth(); return p + Vector3(q.x - p.x, 0, q.z - p.z).normalized() * (0.35 - d)
	var k := mini(int(d - 0.35), n - 1); var a := net.spot(r.lane[k]); var f := d - 0.35 - k
	if k + 1 < n: return a.lerp(net.spot(r.lane[k + 1]), f)
	var back := a - net.spot(r.lane[k - 1]) if k > 0 else Vector3(a.x - r.mouth().x, 0, a.z - r.mouth().z).normalized(); return a + back * f
func _line(g: Guest, t: float) -> void:
	var r := g.ride
	if r == null: g.mode = Guest.WALK; _walk(g, t); return
	_live(g, t); var want := 0.08 + g.slot * (GAP if r.lane.size() else 0.2); g.cell = r.lane[clampi(int(g.qd), 0, r.lane.size() - 1)] if r.lane.size() else r.gate
	if absf(g.qd - want) > 0.03:
		var next := want
		if g.qd > want:
			var corner := floorf(g.qd - 0.35 - 0.001) + 0.35
			if corner > want and corner < g.qd: next = corner
		var p := _lane(r, next) + Vector3(g.off.x, 0, g.off.y); var d := maxf(0.08, p.distance_to(g.to) / g.pace); g.qd = next; _leg(g, p, t, d, Guest.P_WALK); _wake(g, t + d); return
	if g.pose != Guest.P_STAND: _leg(g, g.to, t, 0.1, Guest.P_STAND)
	var waited := t - g.joined
	if waited > 35.0 and R.randf() < 0.30: g.joy -= 1.2; think(g, "queue", r.title)
	if (waited > 60.0 + g.joy * 1.1 and g.slot > 5) or g.loo > 96.0 or (r.broken and R.randf() < 0.4): think(g, "broke" if r.broken else "queue", r.title); g.joy -= 4.0; quit_line(g); return
	_wake(g, t + 5.0 + R.randf() * 4.0)
func quit_line(g: Guest) -> void:
	var r := g.ride; g.ride = null; g.goal = -1; g.aim = ""; g.mode = Guest.WALK; g.off = Vector2(R.randf_range(-0.3, 0.3), R.randf_range(-0.3, 0.3))
	if r:
		var k := r.queue.find(g)
		if k >= 0: r.queue.remove_at(k); _close_up(r, k)
	if park.net.queue[g.cell] == 1 and r and r.lane.size(): g.goal = park.inside_gate(); g.aim = "back"
	_wake(g, park.clock + 0.05)
func _close_up(r: Ride, from: int) -> void:
	var t := park.clock
	for k in range(from, r.queue.size()):
		var q: Guest = r.queue[k]; q.slot = k
		if q.arrived(t) and q.mode == Guest.LINE: _wake(q, t + 0.05 + (k - from) * 0.045)

# ---- rides
func _run(r: Ride, t: float, dt: float) -> void:
	if not r.built or r.job != "": return
	if r.broken: r.halt += dt; return
	if not r.open and r.aboard.is_empty() and r.cars.is_empty() and r.mine < 0 and r.phase != Ride.GO: return
	if r.sort == "track": _run_track(r, t, dt); return
	if r.phase != Ride.GO:
		if r.phase != Ride.FILL: r.phase = Ride.FILL; r.t = t
		if r.aboard.size() < r.seats(): _load(r, r.aboard, t, -1)
		var n := r.aboard.size()
		if r.hold or (n == 0 and r.mine < 0): r.t = t
		elif (t - r.t > 3.0 if r.mine >= 0 else n >= r.seats() or t - r.t > 9.0) and (n == 0 or (r.aboard[-1] as Guest).mode == Guest.RIDE): r.phase = Ride.GO; r.t = t
	elif t - r.t >= float(r.def.run) / r.fast():
		var k := 0
		for g: Guest in r.aboard: _off_ride(g, r, t + k * 0.12); k += 1
		r.aboard.clear(); r.phase = Ride.FILL; r.t = t; _wear(r, float(r.def.run))
func _load(r: Ride, into: Array, t: float, train: int) -> void:
	if r.queue.is_empty() or t < r.next_in or not r.open: return
	var g: Guest = r.queue[0]
	if g.mode != Guest.LINE or not g.arrived(t) or g.qd > 0.4: return
	r.queue.pop_front(); _close_up(r, 0); r.next_in = t + (0.28 if r.sort == "track" else 0.36)
	if r.price > g.cash: g.ride = null; g.mode = Guest.WALK; g.aim = ""; think(g, "dear", r.title); g.joy -= 3.0; _wake(g, t); return
	_pay(g, r, "rides"); r.riders += 1; r.today += 1; g.mode = Guest.BOARD; g.train = train; into.append(g); var m := r.mouth(); _leg(g, Vector3(m.x, g.to.y, m.z), t, 0.45, Guest.P_WALK); _wake(g, t + 0.45)

func _run_track(r: Ride, t: float, dt: float) -> void:
	if r.cars.size() != r.trains: # trains come out of the shed one at a time
		for q: Dictionary in r.cars:
			for g: Guest in q.on: _off_ride(g, r, t)
		r.cars.clear(); for i in r.trains: r.cars.append({ s = "shed", t = 0.0, on = [], at = 0.0 })
	var lap: float = r.result.time; var here := -1; var next := INF; var newest := INF
	for i in r.cars.size():
		var q: Dictionary = r.cars[i]
		if q.s == "go": q.t += dt * r.fast(); next = minf(next, lap - q.t); newest = minf(newest, q.t)
		if q.s == "go" and q.t >= lap - 0.02: # home again
			var k := 0
			for g: Guest in q.on: _off_ride(g, r, t + 0.3 + k * 0.10); k += 1
			q.on.clear(); q.s = "in"; q.t = 0.0; q.at = t; _wear(r, lap)
			if r.broken: return # its trains are gone now
		if q.s == "in": here = i
	if here < 0:
		if not r.open and r.mine < 0: return
		for i in r.cars.size():
			if r.cars[i].s == "shed" and next > 6.0: r.cars[i].s = "in"; r.cars[i].at = t; here = i; break
	if here < 0: return
	var q: Dictionary = r.cars[here]; var ours := here == r.mine
	if ours and r.hold and next > 4.5: q.at = maxf(q.at, t - 1.3)
	var stay: float = t - q.at
	if stay > 1.2 and q.on.size() < r.seats(): _load(r, q.on, t, here)
	var n: int = q.on.size(); var ready := n == 0 or (q.on[-1] as Guest).mode == Guest.RIDE; var gap := lap / r.cars.size() * 0.8
	var due := next < 4.5 or (stay > 4.0 if ours else n >= r.seats() or (n > 0 and (stay > 11.0 or (r.queue.is_empty() and stay > 7.0))))
	if ready and due and stay > 2.5 and newest > minf(gap, lap * 0.7) and (n > 0 or r.cars.size() > 1 or ours): q.s = "go"; q.t = 0.0
	elif not r.open and n == 0 and next == INF and r.mine < 0: r.cars.clear()

func _wear(r: Ride, run: float) -> void:
	r.worn = minf(1.0, r.worn + run * 0.00008); r.since_check += run
	if park.co.free or park.co.puppet or r.riders < 25 or R.randf() > (1.0 - float(r.def.get("sure", 0.98))) * (0.12 + r.worn * 1.6): return
	break_down(r)
func break_down(r: Ride) -> void:
	r.broken = true; r.halt = 0.0; park.news.emit("%s has broken down." % r.title, "broken", r.middle()); clear_aboard(r); park.ride_changed.emit(r)
func mend(r: Ride) -> void:
	r.broken = false; r.fixer = -1; r.worn *= 0.35; r.since_check = 0.0; park.news.emit("%s is running again." % r.title, "good", r.middle()); park.ride_changed.emit(r)

func _off_ride(g: Guest, r: Ride, t: float) -> void:
	g.mode = Guest.WALK; g.ride = null; g.aim = ""; g.goal = -1; g.seen = t; g.rode += 1; var times := int(g.done.get(r.id, 0)); g.done[r.id] = times + 1; g.off = Vector2(R.randf_range(-0.3, 0.3), R.randf_range(-0.3, 0.3))
	var c := r.way_out if r.way_out >= 0 else r.gate
	if c < 0: _lost(g, t); return
	var m := r.mouth(true); g.cell = c; g.last = -1; g.to = Vector3(m.x, park.net.spot(c).y, m.z)
	# how was it?
	var wild := maxf(0.0, r.thrill - g.brave - 0.8); var tame := maxf(0.0, g.brave - 4.5 - r.thrill); var bad := maxf(0.0, r.queasy - g.tum); var f := r.fun() * maxf(0.1, 1.0 - wild * 0.16 - tame * 0.10) - bad * 0.5
	g.joy = clampf(g.joy + f * 2.5 / (1.0 + times * 0.35) - wild * 1.5, 0.0, 100.0); g.sick = clampf(g.sick + r.queasy * 7.5 * (1.35 - g.tum * 0.1) * (1.3 if g.hunger < 20.0 else 1.0), 0.0, 100.0); g.energy = maxf(0.0, g.energy - 2.0 - r.thrill * 0.5); r.likes = lerpf(r.likes, clampf(f + 1.5, 0, 10), 0.06) if r.likes > 0.0 else clampf(f + 1.5, 0, 10)
	if bad > 1.5 and R.randf() < 0.6: think(g, "dizzy", r.title)
	elif wild > 1.0: think(g, "scared", r.title)
	elif f > 5.4: think(g, "loved", r.title)
	elif f > 3.0: think(g, "good", r.title)
	elif R.randf() < 0.5: think(g, "dull", r.title)
	_leg(g, _spot(g, c), t, 0.7, Guest.P_CHEER if f > 5.0 else Guest.P_WALK); _wake(g, t + 0.7)
	if f > 5.4 and times < 2 and r.queue.size() < r.cap / 2.0 and R.randf() < 0.35: g.ride = r; g.goal = r.gate; g.aim = "ride"

func clear_queue(r: Ride) -> void:
	for g: Guest in r.queue.duplicate(): think(g, "shut", r.title); quit_line(g)
	r.queue.clear()
func clear_aboard(r: Ride) -> void:
	var t := park.clock
	for g: Guest in r.aboard: _bail(g, r, t)
	r.aboard.clear()
	for q in r.cars:
		for g: Guest in q.on: _bail(g, r, t)
	r.cars.clear(); r.phase = Ride.WAIT
func _bail(g: Guest, r: Ride, t: float) -> void:
	g.mode = Guest.WALK; g.ride = null; g.goal = -1; g.aim = ""; g.joy -= 4.0; think(g, "broke", r.title); var c := r.way_out if r.way_out >= 0 else r.gate
	if c < 0: _lost(g, t); return
	g.cell = c; g.last = -1; g.to = _spot(g, c); g.from = g.to; _leg(g, g.to, t, 0.3, Guest.P_STAND); _wake(g, t + R.randf() * 2.0)
func clear_ride(r: Ride) -> void:
	clear_queue(r); clear_aboard(r)
	for g in people:
		if g.ride != r: continue
		g.ride = null; g.goal = -1; g.aim = ""
		if g.mode == Guest.SERVE or g.mode == Guest.WORK: g.mode = Guest.WALK

# ---- paths changed
func relink() -> void: _net = -1
func _new_paths() -> void:
	var net := park.net
	for r: Ride in park.rides.values():
		r.gate = net.find(r.door.x, r.door.y, r.door.z, 1); r.way_out = net.find(r.out.x, r.out.y, r.out.z, 1); var was := r.lane
		r.lane = net.line_from(r.gate) if r.gate >= 0 and r.sort != "shop" else PackedInt32Array(); r.lane_at.clear(); for k in r.lane.size(): r.lane_at[r.lane[k]] = k
		r.cap = int((r.lane.size() - 0.1) / GAP) if r.lane.size() else 5
		if was != r.lane or r.gate < 0:
			if r.gate < 0: clear_queue(r); continue
			for k in range(r.queue.size() - 1, -1, -1):
				var g: Guest = r.queue[k]; g.qd = minf(g.qd, r.lane.size() + 0.3) + 0.05; g.cell = r.lane[clampi(int(g.qd), 0, r.lane.size() - 1)] if r.lane.size() else r.gate # the line may lie elsewhere now: they walk over
				if k >= r.cap: quit_line(g)
				else: _wake(g, park.clock + 0.1)
	for c in dirty.keys():
		if net.cell[c].x < 0: brooms.clean(c, park.clock)
	brooms.redo()
func lift(c: int, stay: Ride = null) -> void: # called just before a path cell goes. stay: those who wait for this ride keep their place, its line only moves
	brooms.clean(c, park.clock)
	for g in people:
		if g.cell != c or g.mode in [Guest.RIDE, Guest.BOARD]: continue
		if stay and g.mode == Guest.LINE and g.ride == stay: g.cell = stay.gate if stay.gate != c else -1; continue
		if g.mode == Guest.LINE: quit_line(g)
		g.mode = Guest.WALK; g.goal = -1; g.ride = null; g.trail.clear(); var n := -1
		for d in 4:
			if park.net.link[c * 4 + d] >= 0: n = park.net.link[c * 4 + d]
		if n >= 0: g.cell = n; g.last = -1; _leg(g, _spot(g, n), park.clock, 0.4, Guest.P_WALK); _wake(g, park.clock + 0.4)
		else: g.cell = -1; _wake(g, park.clock + 0.05)

# ---- people who work here
func new_staff(kind: String, id: int, name := "") -> Dictionary:
	var g := Guest.new(); g.kind = kind; g.i = _slot(); g.look = Guest.dress(R, kind); g.name = name if name != "" else Guest.FIRST[R.randi() % Guest.FIRST.size()]; g.pace = 0.95 if kind == "performer" else 1.15; g.off = Vector2(R.randf_range(-0.25, 0.25), R.randf_range(-0.25, 0.25))
	g.cell = maxi(0, park.inside_gate()); g.to = _spot(g, g.cell) if park.net.size() else Vector3.ZERO; g.from = g.to; people.append(g)
	if kind == "guard": guards.append(g)
	if kind == "sweeper": brooms.add(g)
	_wake(g, park.clock + 0.1); return { id = id, kind = kind, name = g.name, g = g }
func drop_staff(s: Dictionary) -> void:
	var g: Guest = s.g; guards.erase(g); brooms.drop(g)
	if g.ride: g.ride.fixer = -1
	_drop(g)
func _guarded(p: Vector3) -> bool:
	for g in guards: if absf(g.to.x - p.x) + absf(g.to.z - p.z) < 12.0: return true
	return false

func _work(g: Guest, t: float) -> void:
	var net := park.net; var c := g.cell
	match g.kind:
		"sweeper":
			if net.litter[c] or net.puddle[c] or net.full[c] > 5: g.mode = Guest.WORK; _leg(g, g.to, t, 1.0, Guest.P_SWEEP); _wake(g, t + 1.5); return
			var n := brooms.next(g, c, t)
			if n >= 0: _step_to(g, n, t); return
			if n == -1: _leg(g, g.to, t, 0.5, Guest.P_STAND); _wake(g, t + 0.8 + R.randf() * 0.8); return
		"mechanic":
			if g.ride == null: _find_job(g, c)
			if g.ride:
				if c == g.goal or g.ride.lane_at.has(c): g.mode = Guest.WORK; _leg(g, g.to, t, 1.0, Guest.P_FIX); _wake(g, t + (9.0 if g.ride.broken else 5.0)); return
				var f := _way(g.goal)
				if f.size() > c and f[c] < 4 and net.link[c * 4 + f[c]] >= 0: _step_to(g, net.link[c * 4 + f[c]], t); return
				if f.size() > c: g.ride.fixer = -1; g.ride = null
		"performer":
			if g.goal < 0 and t > g.think:
				g.think = t + 12.0; var lines: Array = park.rides.values().filter(func(r: Ride) -> bool: return r.queue.size() > 3 and r.gate >= 0)
				if not lines.is_empty(): var r: Ride = lines[R.randi() % lines.size()]; g.goal = r.lane[-1] if r.lane.size() else r.gate
			if g.goal == c or (g.goal < 0 and R.randf() < 0.12): g.goal = -1; g.mode = Guest.WORK; shows.append(g.to); _leg(g, g.to, t, 1.0, Guest.P_DANCE); _wake(g, t + 7.0); return
			if g.goal >= 0:
				var f := _way(g.goal)
				if f.size() > c and f[c] < 4 and net.link[c * 4 + f[c]] >= 0: _step_to(g, net.link[c * 4 + f[c]], t); return
				g.goal = -1
	var n := _stroll(g, c)
	if n < 0: _leg(g, g.to, t, 0.5, Guest.P_STAND); _wake(g, t + 1.0)
	else: _step_to(g, n, t)
func _worked(g: Guest, t: float) -> void:
	var net := park.net; var c := g.cell; g.mode = Guest.WALK
	match g.kind:
		"sweeper":
			if c >= 0 and c < net.cell.size():
				net.litter[c] = 0; net.puddle[c] = 0; net.full[c] = 0; brooms.clean(c, t)
				if view: view.litter(c)
		"mechanic":
			var r := g.ride; g.ride = null; g.goal = -1
			if r and park.rides.has(r.id):
				if r.broken and park.co.puppet: r.fixer = -1 # we shall hear when it runs again
				elif r.broken: mend(r)
				else: r.worn *= 0.6; r.since_check = 0.0; r.fixer = -1
		"performer":
			shows.erase(g.to)
			for r: Ride in park.rides.values():
				if r.queue.is_empty() or r.middle().distance_to(g.to) > 12.0: continue
				for q: Guest in r.queue:
					if q.to.distance_to(g.to) > 5.0: continue
					q.joy = minf(100.0, q.joy + 6.0); q.joined += 14.0
					if R.randf() < 0.3: think(q, "show")
	_work(g, t)
func _find_job(g: Guest, c: int) -> void:
	var best: Ride = null; var top := 0.0
	for r: Ride in park.rides.values():
		if r.sort == "shop" or r.gate < 0 or r.fixer >= 0 or not r.built: continue
		var s := 1000.0 if r.broken else (r.since_check - 260.0 if r.since_check > 260.0 and r.open else 0.0)
		if s <= 0.0: continue
		s -= _far(r.gate, c) * 1.2
		if s > top: top = s; best = r
	if best: g.ride = best; g.goal = best.gate; best.fixer = g.i

# ---- how it is going
func mood() -> float:
	if count == 0: return last_mood
	var s := 0.0
	for g in people:
		if g.kind == "": s += g.joy
	return s / count * 0.65 + last_mood * 0.35
func mess() -> float:
	var s := 0.0; var net := park.net
	for c in dirty: s += net.litter[c] + net.puddle[c] * 2.0
	return s / maxf(20.0, net.at.size())
func charm() -> float:
	var s := 0.0; var n := 0; var net := park.net
	for g in people:
		if g.kind == "" and g.mode == Guest.WALK and g.cell >= 0 and g.cell < net.nice.size(): s += net.nice[g.cell]; n += 1
	return s / n if n else 0.0

func pack() -> Dictionary:
	var a := []; var net := park.net
	for g in people:
		if g.kind != "" or a.size() >= 300 * 16: continue
		var c := g.cell if g.cell >= 0 and g.cell < net.cell.size() and net.cell[g.cell].x >= 0 else park.inside_gate()
		var p := net.cell[c]; a.append_array([p.x, p.y, p.z, g.look, roundi(g.cash), roundi(g.joy), roundi(g.energy), roundi(g.hunger), roundi(g.thirst), roundi(g.loo), roundi(g.sick), roundi(g.brave * 10), roundi(g.tum * 10), roundi(park.clock - g.came), roundi(g.stay), g.has | (roundi(g.spent) << 5)])
	var mess_ := []
	for c in dirty: var p := net.cell[c]; mess_.append_array([p.x, p.y, p.z, net.puddle[c], net.full[c]])
	return { list = a, mood = roundi(last_mood), mess = mess_ }
func unpack(o: Dictionary) -> void:
	last_mood = float(o.get("mood", 55)); var a: Array = o.get("list", []); var net := park.net; var t := park.clock; var w: Array = o.get("mess", [])
	for k in range(0, w.size() - 4, 5):
		var c: int = net.at.get(Vector3i(int(w[k]), int(w[k + 1]), int(w[k + 2])), -1)
		if c >= 0: net.puddle[c] = int(w[k + 3]); net.full[c] = int(w[k + 4]); dirty[c] = t
	for c in net.cell.size():
		if net.litter[c]: dirty[c] = t
	for k in range(0, a.size() - 15, 16):
		var c: int = net.at.get(Vector3i(int(a[k]), int(a[k + 1]), int(a[k + 2])), -1)
		if c < 0: continue
		var g := Guest.new(); g.i = _slot(); g.look = int(a[k + 3]); g.name = "%s %s" % [Guest.FIRST[R.randi() % Guest.FIRST.size()], Guest.LAST[R.randi() % Guest.LAST.size()]]; g.off = Vector2(R.randf_range(-0.3, 0.3), R.randf_range(-0.3, 0.3)); g.pace = R.randf_range(0.72, 1.0)
		g.cash = a[k + 4]; g.joy = a[k + 5]; g.energy = a[k + 6]; g.hunger = a[k + 7]; g.thirst = a[k + 8]; g.loo = a[k + 9]; g.sick = a[k + 10]; g.brave = a[k + 11] / 10.0; g.tum = a[k + 12] / 10.0; g.came = t - float(a[k + 13]); g.stay = a[k + 14]; g.has = int(a[k + 15]) & 31; g.spent = int(a[k + 15]) >> 5
		g.seen = t; g.cell = c; g.to = _spot(g, c); g.from = g.to; people.append(g); count += 1; _wake(g, t + R.randf() * 1.5)
