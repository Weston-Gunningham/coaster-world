class_name Sound
extends Node
## Music, the clicks of the menus, and what the park sounds like where you are looking: trains, screams, chatter, birds, rain, hammers.
## Every sound comes from tools/audio.mjs.
##
## Who is heard, in this order: the train we sit in, which has players of its own (aboard.gd), then trains with people in them, then empty ones and everything else that keeps sounding.
## The faster we go, the further all the others step back.

const DIR := "res://audio/"
const LEVEL := { "hi": -9.0, "click": -9.0, "tick": -14.0, "open": -10.0, "no": -8.0, "piece": -6.0, "unpiece": -8.0, "path": -8.0, "plant": -8.0, "put": -7.0, "dig": -7.0, "sweep": -9.0, "idea": -5.0, "cash": -8.0, "hire": -8.0, "land": -4.0, "wand": -7.0, "fanfare": -6.0, "rank": -3.0, "title": -8.0, "thud": -5.0, "crash": -5.0, "break": -9.0 }
const WOBBLE := ["piece", "unpiece", "path", "plant", "put", "dig", "hammer", "click", "scream", "splash", "laugh", "cheer"]
const MANY := { scream = 3, splash = 2 }
const VOICES := 6              # things that keep sounding at a place, the most important first
const BESIDE := 4              # so many of them while we ride
const EMPTY := 0.4             # a train without people counts for so much of one with
const STAYS := 1.2             # and what sounds already for a little more, or two that are alike would take turns

var g: Game
var _lib := {}
var _fx: Array[AudioStreamPlayer] = []
var _here: Array[AudioStreamPlayer2D] = []
var _voice: Array = []         # { p: player, key, want }
var _ride: Aboard = null       # what we hear of our own ride
var _in := 0.0                 # how much we are in our seat: 0 above the park, 1 there. It goes with the picture, see still.gd
var _air := {}                 # name -> player: sounds that are everywhere
var _tune: AudioStreamPlayer = null
var _old: AudioStreamPlayer = null
var _song := ""
var _song_left := 0.0
var _rest := 0.0
var _turn := 0
var _i := 0
var _j := 0
var _t := 0.0
var _duck := 1.0
var _wild := {}                # when a ride may scream again
var _was := {}                 # what a ride was doing a moment ago
var _knock := 0.0
var _chat := 4.0
var _near := 0                 # guests on screen
var _count := 0.0
var _full := false             # somebody waits for a voice

func setup(game: Game) -> Sound:
	g = game
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_fx.append(p)
	for i in 6: _here.append(_placed())
	for i in VOICES: _voice.append({ p = _placed(), key = "", want = 0.0, vol = 0.0 })
	_ride = Aboard.new().setup(self)
	add_child(_ride)
	for n in ["hum", "birds", "crickets", "rain"]:
		var p := AudioStreamPlayer.new()
		p.stream = _wav(n)
		p.volume_db = -80.0
		p.set_meta("vol", 0.0)
		add_child(p)
		_air[n] = p
	return self
func _placed() -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.max_distance = 1000000.0
	p.attenuation = 0.0001
	p.panning_strength = 0.8
	add_child(p)
	return p
func _wav(n: String) -> AudioStream:
	if not _lib.has(n):
		var f := DIR + n + ".wav"
		_lib[n] = load(f) if ResourceLoader.exists(f) else null
	return _lib[n]
func _vol(k: String, was: float) -> float: return clampf(float(g.set_.get(k, was)), 0.0, 1.0)
func _db(v: float) -> float: return linear_to_db(maxf(0.0001, v))
## For sounds that go on: every new volume goes to the browser and costs time there, so only a change that somebody could hear is one.
func _loud(p: Node, v: float) -> void:
	var db := _db(v)
	if absf(p.volume_db - db) > 0.25: p.volume_db = db

# ---- short sounds
func play(n: String, loud := 0.0) -> void:
	var v := _vol("sfx", 0.8)
	var s := _wav(n + (str(randi() % MANY[n] + 1) if MANY.has(n) else ""))
	if v <= 0.0 or s == null: return
	var p := _fx[_i]
	_i = (_i + 1) % _fx.size()
	p.stream = s
	p.volume_db = _db(v) + LEVEL.get(n, -6.0) + loud
	p.pitch_scale = randf_range(0.95, 1.06) if n in WOBBLE else 1.0
	p.play()
## The same at a place in the park. Too far from the middle of the screen, or from far up, and nothing is heard.
func at(n: String, where: Vector3, loud := 0.0, pitch := 1.0) -> void:
	var v := _vol("sfx", 0.8) * hear(where)
	if v < 0.03: return
	var s := _wav(n + (str(randi() % MANY[n] + 1) if MANY.has(n) else ""))
	if s == null: return
	var p := _here[_j]
	_j = (_j + 1) % _here.size()
	p.stream = s
	p.position = _spot(where)
	p.volume_db = _db(v) + loud
	p.pitch_scale = pitch * (randf_range(0.93, 1.08) if n in WOBBLE else 1.0)
	p.play()
func _spot(w: Vector3) -> Vector2:
	var o := g.view.win * 0.5 + _above(w)
	if _in <= 0.0: return o
	var to := g.view.cam.global_transform.affine_inverse() * w # left and right of where we look
	return o.lerp(g.view.win * (Vector2(0.5, 0.5) + Vector2(clampf(to.x / maxf(2.0, to.length()), -1, 1) * 0.5, 0.0)), _in)
## Where a place is on the screen when we look at the park from above, measured from the middle. The camera itself may be in a seat already.
func _above(w: Vector3) -> Vector2:
	var b := g.view.basis_now()
	var d := w - g.view.focus
	return Vector2(d.dot(b.x), -d.dot(b.y)) * g.view.tile / sqrt(2.0) * g.view.px
## How loud something at a place is, 0 to 1.
func hear(w: Vector3) -> float:
	var there := 1.0 / (1.0 + w.distance_squared_to(g.view.cam.global_position) / 18.0) if _in > 0.0 else 0.0
	if _in >= 1.0: return there
	var d := _above(w).length() / (minf(g.view.win.x, g.view.win.y) * 0.62)
	return lerpf(clampf(g.view.tile / 44.0, 0.22, 1.15) / (1.0 + d * d * 1.5) if d <= 2.4 else 0.0, there, _in)

# ---- every frame
func _process(dt: float) -> void:
	if g == null: return
	var real := g.view.real
	_in = 1.0 - smoothstep(0.0, 1.0, real.shut) if real else 0.0
	if real and _in <= 0.0 and is_instance_valid(real.seat): _ride.fetch(real.seat.r)
	_ride.frame(dt, real, _in, g.speed == 0 and g.playing)
	_music(dt)
	_t += dt
	if g.park and _t > 0.08:
		_places(_t)
		_t = 0.0
	for q in _voice:
		q.vol = move_toward(q.vol, q.want, dt * (2.2 if q.want > 0.0 or not _full else 5.0))
		var p: AudioStreamPlayer2D = q.p
		if q.vol <= 0.004:
			if p.playing: p.stop()
			if q.want <= 0.0: q.key = ""
		else: _loud(p, q.vol)
	if g.park: _everywhere(dt)

func _places(dt: float) -> void: # what goes on at the rides on screen
	var sfx := _vol("sfx", 0.8)
	var l := []
	var now := Time.get_ticks_msec() / 1000.0
	var still: bool = g.speed == 0 and g.playing
	_duck = 1.0
	_knock -= dt
	for id in g.world.rides:
		var v: RideView = g.world.rides[id]
		if not is_instance_valid(v) or v.r == null: continue
		var r := v.r
		if r.job != "":
			if _knock <= 0.0 and hear(v.smoke()) > 0.1:
				_knock = randf_range(0.7, 2.2)
				at("hammer", v.smoke(), -10.0, randf_range(0.9, 1.15))
			if r.job == "new": continue
		if still: continue
		if v.cars: _train(v, l, now)
		elif r.sort == "ride": _flat(v, l, now)
	for d: Dig in g.park.digs.values() if g.park else []:
		if d.job == "" or still or _knock > 0.0 or hear(d.middle()) <= 0.1: continue
		_knock = randf_range(1.2, 2.8)
		at("dig", d.middle(), -9.0, randf_range(0.85, 1.1))
	if g.riding and g._seat and is_instance_valid(g._seat) and g._seat.fake: _train(g._seat, l, now)
	_share_out(l, sfx * _back())
## Who gets a voice. l: [key, sound, how loud, where, pitch, nobody sits in it].
## What counts is how loud it is, whether anybody sits in it, and whether it sounds already.
func _share_out(l: Array, all: float) -> void:
	var sounds := {}
	for q in _voice: if q.want > 0.0: sounds[q.key] = true
	for q in l: q.append(q[2] * (EMPTY if q.size() > 5 and q[5] else 1.0) * (STAYS if sounds.has(q[0]) else 1.0))
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[-1] > b[-1])
	# keep the players that already have the right sound, give the free ones to the newcomers
	l = l.slice(0, VOICES if _in < 0.5 else BESIDE)
	_full = false
	var wanted := {}
	for q in l: wanted[q[0]] = q
	for q in _voice:
		if q.key != "" and not wanted.has(q.key): q.want = 0.0
	for q in l:
		var mine: Dictionary = {}
		for o in _voice:
			if o.key == q[0]: mine = o
		if mine.is_empty():
			for o in _voice:
				if o.key == "" or (o.want <= 0.0 and o.vol < 0.03):
					mine = o
					break
			if mine.is_empty():
				_full = true
				continue
			mine.key = q[0]
			mine.vol = 0.0
			mine.p.stream = _wav(q[1])
			if mine.p.stream == null: continue
			mine.p.volume_db = -80.0
			mine.p.play(randf() * mine.p.stream.get_length() if q[1] != "a_organ" else 0.0)
		mine.want = q[2] * all
		mine.p.position = _spot(q[3])
		mine.p.pitch_scale = clampf(q[4], 0.4, 2.2)
		if q[1] == "a_organ": _duck = minf(_duck, clampf(1.0 - (q[2] - 0.05) * 6.0, 0.06, 1.0)) # never two tunes at once

## How loud everything else is while our own train roars.
func _back() -> float: return 1.0 - _in * 0.25 - _ride.rush * 0.45
func _train(v: RideView, l: Array, now: float) -> void:
	var c := v.cars
	var kind: String = v.r.key
	var wet: bool = v.r.def.has("wet")
	var ours := c._train(g.view.real.no) if g.view.real and g.view.real.seat == v else -1
	for i in c.where.size():
		var x := c.where[i]
		var s := c.speed[i]
		if s < 0.25: continue
		var h := hear(x.origin)
		if h < 0.04: continue
		var steep := x.basis.x.y
		var id := "%d.%d" % [v.r.id, i]
		var full := v.fake or _anybody(v.r, i)
		if steep < -0.42 and s > 3.0 and now > _wild.get(id, 0.0) and full: # down they go
			_wild[id] = now + randf_range(3.0, 5.0)
			if i == ours and _in > 0.5: _ride.once("scream%d" % (randi() % 3 + 1), 0.55, randf_range(0.94, 1.12)) # those behind us
			else: at("scream", x.origin, -3.0 + minf(4.0, v.r.thrill * 0.5) + _db(_back()), randf_range(0.94, 1.12))
		if i == ours: h *= 1.0 - _in # we hear it from inside, see aboard.gd
		if h < 0.04: continue
		if steep > 0.12 and s < 2.6 and not v.r.def.has("power"): l.append([id + "u", "lift", h * 0.42, x.origin, pow(s / 1.25, 0.9), not full])
		elif wet: l.append([id, "stream", h * clampf(0.16 + s * 0.05, 0.0, 0.7), x.origin, 0.7 + s * 0.05, not full])
		elif kind in ["timber", "mine"]: l.append([id, "wood", h * clampf(s * 0.09, 0.0, 0.85), x.origin, 0.55 + s * 0.075, not full])
		elif kind == "karts": l.append([id, "motor", h * clampf(0.12 + s * 0.07, 0.0, 0.5), x.origin, 0.62 + s * 0.42, not full])
		else: l.append([id, "steel", h * clampf(s * 0.07, 0.0, 0.7), x.origin, 0.5 + s * 0.08, not full])
	if kind == "rail": # it whistles as it leaves
		var out := 0
		for q in v.r.cars: if q.s == "go": out += 1
		if out > _was.get(v.r.id, 0): at("whistle", c.where[0].origin, -6.0)
		_was[v.r.id] = out
func _anybody(r: Ride, i: int) -> bool: return i < r.cars.size() and not r.cars[i].get("on", []).is_empty()

func _flat(v: RideView, l: Array, now: float) -> void:
	var r := v.r
	var p := v.position + Vector3.UP
	var h := hear(p)
	if h < 0.04: return
	if r.key == "carousel" and r.working() and g.playing: l.append(["o%d" % r.id, "a_organ", h * 0.62, p, 1.0])
	elif r.key in ["splashpad", "wavepool"]: l.append(["w%d" % r.id, "stream", h * 0.42, p, 0.75 if r.key == "wavepool" else 1.1])
	var goes := r.phase == Ride.GO and not r.broken
	if goes and not _was.get(r.id, false) and not r.aboard.is_empty(): at("bell", p, -17.0)
	_was[r.id] = goes
	if goes and r.thrill > 4.0 and now > _wild.get(r.id, 0.0) and r.aboard.size() > 2:
		_wild[r.id] = now + randf_range(3.5, 8.0)
		if now - _wild.get("s%d" % r.id, 0.0) > 2.5: at("scream", p + Vector3(0, 2, 0), -7.0 + r.thrill * 0.5, randf_range(0.95, 1.15))
		_wild["s%d" % r.id] = now

func _everywhere(dt: float) -> void:
	var sfx := _vol("sfx", 0.8)
	_count -= dt
	if _count <= 0.0: # how many people are on screen
		_count = 0.6
		_near = 0
		var reach := (minf(g.view.win.x, g.view.win.y) / g.view.px) / g.view.tile * 0.9
		var f := g.view.focus if _in < 0.5 else g.view.cam.global_position
		for q in g.park.crowd.people: if absf(q.to.x - f.x) + absf(q.to.z - f.z) < reach * 1.3: _near += 1
	var close := lerpf(clampf(g.view.tile / 40.0, 0.25, 1.1), 0.5 * (1.0 - 0.7 * _ride.rush), _in)
	var many := clampf(sqrt(_near / 90.0), 0.0, 1.15)
	var dark := g.world.dark
	var wet := clampf(g.park.rain * 0.1, 0.0, 1.0)
	var want := { hum = many * 0.42 * close, birds = (1.0 - dark) * (1.0 - wet) * (0.30 - many * 0.16), crickets = dark * (1.0 - wet) * 0.22, rain = wet * 0.5 }
	if _in > 0.0: want.birds *= 1.0 - 0.8 * _ride.rush
	if g.speed == 0 and g.playing: want.hum *= 0.25
	for n in want:
		var p: AudioStreamPlayer = _air[n]
		if p.stream == null: continue
		var v := move_toward(float(p.get_meta("vol")), want[n] * sfx, dt * 0.35)
		p.set_meta("vol", v)
		if v < 0.003:
			if p.playing: p.stop()
			continue
		_loud(p, v)
		if not p.playing: p.play(randf() * p.stream.get_length())
	_chat -= dt
	if _chat <= 0.0: # somebody laughs
		_chat = randf_range(3.0, 11.0) / (0.5 + many)
		var all: Array = g.park.crowd.people
		if many > 0.15 and g.speed > 0 and not all.is_empty(): # the count may still be that of the park before, and a new park has nobody
			var q: Guest = all[randi() % all.size()]
			if q.kind == "" and q.joy > 62.0: at("laugh" if randf() < 0.75 else "cheer", q.from, -13.0, randf_range(0.85, 1.3))

## How loud all of it is, for those who measure (dev_board.gd).
func heard() -> Dictionary:
	var o := _ride.levels()
	o.others = _voice.map(func(q: Dictionary) -> float: return snappedf(q.vol, 0.01))
	return o

# ---- music
func _music(dt: float) -> void:
	var v := _vol("music", 0.6)
	var want := "m_title"
	if g.playing: want = "m_night" if g.world.dark > 0.55 else ["m_day", "m_day2"][_turn % 2]
	if _rest > 0.0:
		_rest -= dt
		if want == "m_title": _rest = 0.0
	elif v <= 0.0 and _song != "": _swap("")
	elif want != _song and v > 0.0: _swap(want)
	if _tune:
		_song_left -= dt
		if g.playing and _song_left <= 0.0 and _song in ["m_day", "m_day2"]: # a pause, to hear the park
			_turn += 1
			_rest = randf_range(14.0, 28.0)
			_swap("")
	for p in [_tune, _old]:
		if p == null: continue
		var aim: float = (v * 0.5 * _duck * (1.0 - _in * 0.45 - _ride.rush * 0.25)) if p == _tune else 0.0
		var x: float = move_toward(p.get_meta("vol"), aim, dt * (0.5 if p == _tune else 0.28))
		p.set_meta("vol", x)
		_loud(p, x)
	if _old and _old.get_meta("vol") <= 0.001:
		_old.queue_free()
		_old = null
func _swap(n: String) -> void:
	if _old: _old.queue_free()
	_old = _tune
	_tune = null
	_song = n
	if n == "": return
	var s := _wav(n)
	if s == null: return
	_tune = AudioStreamPlayer.new()
	_tune.stream = s
	_tune.volume_db = -80.0
	_tune.set_meta("vol", 0.0)
	add_child(_tune)
	_tune.play()
	_song_left = s.get_length() * 2.0 - 3.0
