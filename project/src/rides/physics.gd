class_name Physics
extends RefCounted
## Sends a train round a finished line and writes down what happened: speed everywhere, forces, and how people will feel about it.
## One tile is four metres.

const G := 2.45            # gravity in tiles per second squared
const DT := 1.0 / 30.0
const M := 4.0             # metres in a tile

## Result: ok, why, at (where it went wrong), time, speed (per point), when (seconds at each point), table (distance every TICK), and the numbers for the ride panel.
const TICK := 0.1
## open: the track is not finished yet. Goes as far as it can and says how fast it is at the end.
static func run(type: Dictionary, list: PackedStringArray, ln: Dictionary, open := false) -> Dictionary:
	var pos: PackedVector3Array = ln.pos; var tan: PackedVector3Array = ln.tan; var up: PackedVector3Array = ln.up; var dist: PackedFloat32Array = ln.dist; var who: PackedInt32Array = ln.who
	var n := pos.size(); var total: float = ln.length; var out := { ok = false, why = "", at = 0, time = 0.0 }
	if n < 8 or (not ln.closed and not open): out.why = "The track does not join up yet."; return out
	# what each piece does to the train
	var jobs := PackedInt32Array(); jobs.resize(list.size())   # 1 chain, 2 brake, 3 boost, 4 station, 5 holding brake, 6 slow churn
	var stations := 0
	for i in list.size():
		var w: String = Track.piece(list[i]).word
		jobs[i] = 4 if w == "stn" else (2 if w == "brk" else (3 if w == "bst" else (5 if w == "blk" else (6 if w == "churn" else (1 if Track.chained(list[i]) else 0)))))
		if w == "stn": stations += 1
	var cars: int = type.cars; var gap: float = type.gap; var span := (cars - 1) * gap; var wet := type.has("wet"); var power: float = type.get("power", 0.0); var lift: float = type.lift
	var flow := 1.1 if wet else 0.0
	var drag := 0.0032 if not wet else 0.030; var roll := 0.013 if not wet else 0.035
	var step := total / (n - 1); var v := 0.5; var s := 0.0; var t := 0.0
	var speed := PackedFloat32Array(); speed.resize(n); speed.fill(-1.0); var table := PackedFloat32Array([0.0]); var next := TICK; var idx := 0
	var vmax := 0.0; var gmax := 1.0; var gmin := 1.0; var lat := 0.0; var air := 0.0; var wild := 0.0; var still := 0.0; var gsum := 0.0; var latsum := 0.0
	while s < total and t < 400.0:
		# pull of gravity on every car
		var pull := 0.0; var job := 0
		for c in cars:
			var i := clampi(int((s - c * gap) / step), 0, n - 1)
			if s - c * gap < 0: i = maxi(0, n - 1 + int((s - c * gap) / step)) if ln.closed else 0
			pull += tan[i].y
			var j := jobs[who[i]]
			if j == 1 or j == 3 or j == 2 or j == 5: job = j
			elif c == 0 and job == 0: job = j
		while idx < n - 1 and dist[idx + 1] <= s: idx += 1
		var a := -G * pull / cars - signf(v) * roll * G - drag * v * absf(v)
		match job:
			1: a = maxf(a, (lift - v) * 4.0) if v < lift else a
			2: a = minf(a, a - 5.0) if v > 1.6 else maxf(a, 1.0 if v < 1.2 else a)
			3: a = maxf(a, 5.2) if v < float(type.get("top", 8.8 if type.has("boost") else 5.6)) else a
			4: a = (0.9 - v) * 5.0 if (s > total * 0.5 and ln.closed) or not type.has("boost") else (3.6 if v < 3.4 else a)
			5: a = a - 6.0 if v > 1.3 else maxf(a, (1.2 - v) * 4.0)
			6: a = minf(a, (0.9 - v) * 2.0)
		if power > 0.0 and v < power: a = maxf(a, (power - v) * 2.4)
		if flow > 0.0 and v < flow and pull / cars < 0.05: a = maxf(a, (flow - v) * 1.6)
		v += a * DT
		if v < 0.06:
			still += DT
			if v < -0.05 or still > 0.6:
				out.why = "The train runs out of speed here."; out.at = idx; out.time = t; out.end = 0.0; out.kmh = vmax * M * 3.6; return out
			v = maxf(v, 0.0)
		else: still = 0.0
		s += v * DT; t += DT
		if t >= next: table.append(s); next += TICK
		if speed[idx] < 0.0: speed[idx] = v
		# forces on somebody in the middle of the train
		var mid := clampi(int((s - span * 0.5) / step), 1, n - 2)
		if s > span * 0.5 and s < total - 0.5:
			var i0 := maxi(mid - 2, 0); var i1 := mini(mid + 2, n - 1); var bend := (tan[i1] - tan[i0]) / maxf(dist[i1] - dist[i0], 0.05); var f := bend * v * v / G * 0.62 + Vector3.UP # tiles make curves tighter than real ones, so forces are eased
			var gv := f.dot(up[mid]) - 1.0; var gl := absf(f.dot(tan[mid].cross(up[mid]))); gv = 1.0 + gv / (1.0 + 0.10 * absf(gv)); gl = gl / (1.0 + 0.12 * gl) # and the wildest peaks are rounded off
			gmax = lerpf(gmax, maxf(gmax, gv), 0.5); gmin = lerpf(gmin, minf(gmin, gv), 0.5); lat = lerpf(lat, maxf(lat, gl), 0.4)
			if gv < 0.25: air += DT
			gsum += absf(gv - 1.0) * DT; latsum += gl * DT
		vmax = maxf(vmax, v)
	if s < total: out.why = "The train never makes it back."; out.at = idx; return out
	table.append(total)
	for i in range(1, n): if speed[i] < 0.0: speed[i] = speed[i - 1]
	# shape of the ride
	var drops := 0; var big := 0.0; var turns := 0; var inv := 0; var falling := false; var top := pos[0].y; var kinds := {}; var high := -99.0; var low := 99.0
	for i in n:
		var y := pos[i].y; high = maxf(high, y); low = minf(low, y)
		if tan[i].y < -0.12:
			if not falling: falling = true; top = y
		elif falling:
			falling = false
			big = maxf(big, top - y)
			if top - y > 0.7: drops += 1
		if tan[i].y > -0.12: top = y
	for w in list:
		var p := Track.piece(w); inv += int(p.inv); kinds[p.group + str(p.get("inv", 0)) + str(p.word).left(2)] = 1
		if p.turn != 0 and p.inv == 0: turns += 1
	var kmh := vmax * M * 3.6; var metres := total * M; var fall := big * M; var avg := total / t * M * 3.6; var spins: bool = type.get("car", "") in ["mouse", "raft", "ring"]
	var buzz: float = type.buzz + clampf(kmh / 95.0, 0.0, 1.5) * 1.35 + minf(drops, 9) * 0.13 + clampf(fall / 40.0, 0, 1.6) * 0.8 + minf(inv, 7) * 0.17 + minf(air, 7.0) * 0.09 + clampf(metres / 600.0, 0, 1.6) * 0.8 + minf(kinds.size(), 14) * 0.055 + minf(turns, 12) * 0.03
	var thrill := kmh / 100.0 * 2.5 + clampf(fall / 40.0, 0, 2.0) * 1.5 + inv * 0.34 + maxf(0.0, gmax - 2.4) * 0.8 + maxf(0.0, lat - 1.0) * 1.1 + minf(air, 8.0) * 0.12 + float(type.steep) * 0.25
	var queasy := thrill * 0.32 + inv * 0.36 + turns * 0.055 + lat * 0.55 + (1.1 if spins else 0.0)
	if metres < 110.0: buzz *= 0.55 + 0.45 * metres / 110.0
	var warn := ""
	if lat > 2.3: buzz -= (lat - 2.3) * 0.9; warn = "Fast corners throw people sideways. Bank them or slow down."
	if gmax > 5.2: buzz -= (gmax - 5.2) * 0.6; warn = "Riders are squashed at the bottom of a drop. Smooth it out."
	if thrill > 10.0: buzz -= (thrill - 10.0) * 0.7; warn = "This is too wild for nearly everybody."
	out.merge({ ok = ln.closed, end = v, time = t, speed = speed, table = table, vmax = vmax, kmh = kmh, avg = avg, metres = metres, drops = drops, fall = fall, inv = inv, turns = turns, air = air, gmax = gmax, gmin = gmin, lat = lat, high = (high - pos[0].y) * M, buzz = snappedf(clampf(buzz, 0.3, 10.0), 0.01), thrill = snappedf(clampf(thrill, 0.2, 10.0), 0.01), queasy = snappedf(clampf(queasy, 0.1, 10.0), 0.01), warn = warn, stations = stations }, true)
	return out
