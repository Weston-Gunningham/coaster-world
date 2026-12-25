class_name Aboard
extends Node
## What a ride sounds like to those who sit on it: wheels, rails, chain, brakes and wind, each louder, faster and higher with our speed.
## These players belong to our seat alone, so no other sound of the park can take one away. They are not in a place either: we sit in the middle of them, and they follow at once.
## Volume and pitch are all that may change on the way, because a browser plays these sounds by itself.
##
## Speeds are in tiles a second: 1 is 14 km/h, a chain pulls with 1 to 2, a big drop ends at 8 or 9.

const LAYERS := ["roll", "roar", "joint", "lift", "boom", "wind", "rush"]
## How loud each of them gets, by what we sit in. roar: the sound of its rails.
const TRAINS := {
	steel = { roar = "steel", roll = 0.62, loud = 0.50, joint = 0.16 },
	light = { roar = "steel", roll = 0.50, loud = 0.42, joint = 0.34 },    # short cars on thin rails
	wood = { roar = "wood", roll = 0.66, loud = 0.80, joint = 0.0 },       # the planks have their own rattle
	rail = { roar = "steel", roll = 0.50, loud = 0.16, joint = 0.62 },
	kart = { roar = "motor", roll = 0.30, loud = 0.55, joint = 0.0 },
	water = { roar = "stream", roll = 0.20, loud = 0.70, joint = 0.0 },
	none = { roar = "", roll = 0.34, loud = 0.0, joint = 0.0 },            # a ride that stays where it is
}
const KINDS := { junior = "light", mouse = "light", timber = "wood", mine = "wood", rail = "rail", karts = "kart" }
const MOST := 1.95                   # louder than this together and the loudspeaker would crack

var rush := 0.0                      # how much there is to hear, 0 to 1: everything else steps back
var _s: Sound
var _p := {}                         # layer -> { p: player, vol, want, pitch }
var _once: Array[AudioStreamPlayer] = []
var _next := 0
var _t := 0.0
var _was := 0                        # what the track did to us a moment ago
var _held := false                   # the chain has us
var _stood := true
var _known := {}                     # sounds the browser has already

func setup(sound: Sound) -> Aboard:
	_s = sound
	for n: String in LAYERS:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		_p[n] = { p = p, vol = 0.0, want = 0.0, pitch = 1.0 }
	for i in 3:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_once.append(p)
	return self

static func kind(r: Ride) -> Dictionary:
	if r.sort != "track": return TRAINS.none
	return TRAINS.water if r.def.has("wet") else TRAINS[KINDS.get(r.key, "steel")]

## Fetches one of the sounds that this ride will need, while there is still nothing to hear. A browser has to take them in first, and that is no work for the first drop.
func fetch(r: Ride) -> void:
	for n: String in ["roll", kind(r).roar, "lift", "wind", "rush", "joint", "boom", "catch", "brake", "scream1", "scream2", "scream3"]:
		if n == "" or _known.has(n): continue
		_known[n] = true
		var s := _s._wav(n)
		if s and OS.has_feature("web") and not AudioServer.is_stream_registered_as_sample(s): AudioServer.register_stream_as_sample(s)
		return

## A short sound in our own ears.
func once(n: String, vol: float, pitch := 1.0) -> void:
	var s := _s._wav(n)
	var v := vol * _s._vol("sfx", 0.8)
	if s == null or v < 0.01: return
	var p := _once[_next]
	_next = (_next + 1) % _once.size()
	p.stream = s
	p.volume_db = _s._db(v)
	p.pitch_scale = pitch
	p.play()

## near: how much of the seat we see already, 0 to 1. real is null when nobody sits there any more.
func frame(dt: float, real: Real, near: float, still: bool) -> void:
	_t += dt
	if _t < 0.03: return # often enough for an ear, and every change costs a browser time
	dt = _t
	_t = 0.0
	for n: String in LAYERS: _p[n].want = 0.0
	if real and is_instance_valid(real.seat) and not still: _listen(real, near)
	else:
		rush = move_toward(rush, 0.0, dt * 2.0)
		_was = 0
		_held = false
		_stood = true
	var sfx := _s._vol("sfx", 0.8)
	for n: String in LAYERS:
		var o: Dictionary = _p[n]
		var p: AudioStreamPlayer = o.p
		o.vol = move_toward(o.vol, o.want * sfx, dt * (6.0 if n == "lift" else 3.2))
		if o.vol < 0.004:
			if p.playing: p.stop()
			continue
		_s._loud(p, o.vol)
		if absf(p.pitch_scale / o.pitch - 1.0) > 0.012: p.pitch_scale = o.pitch
		if not p.playing: p.play(randf() * p.stream.get_length())

func _layer(n: String, file: String, vol: float, pitch: float) -> void:
	var o: Dictionary = _p[n]
	var s := _s._wav(file) if file != "" else null
	if s == null: return
	if o.p.stream != s:
		if o.vol > 0.02: return # the one from before fades first
		o.p.stop()
		o.p.stream = s
	o.want = vol
	o.pitch = clampf(pitch, 0.4, 2.2)

func _listen(real: Real, near: float) -> void:
	var r := real.seat.r
	var cars := real.seat.cars
	var k := kind(r)
	var v := real._pace
	var fast := clampf(v / 8.5, 0.0, 1.2)
	rush = clampf(fast, 0.0, 1.0) * near
	# pressed into the seat the wheels growl, and where we float they hardly touch the rail
	var g := real._g if cars else 1.0
	if g < 0.0: g *= -0.7 # pulled out of the seat: now the wheels below the rail carry us
	var press := lerpf(0.40, 1.0, clampf(g, 0.0, 1.0)) + 0.20 * clampf(g - 1.0, 0.0, 2.5)
	var dry := 0.25 if real._sunk else 1.0
	var job := cars.job(real.no) if cars else 0
	var lift: float = r.def.get("lift", 1.0)
	var chain := job == 1 and not r.def.has("power")
	var layers := {
		roll = ["roll", k.roll * press * pow(clampf(v / 5.5, 0.0, 1.25), 0.8), 0.55 + v * 0.080],
		roar = [k.roar, k.loud * lerpf(1.0, press, 0.5) * pow(fast, 1.2) * lerpf(dry, 1.0, 0.3), 0.55 + v * 0.072],
		joint = ["joint", k.joint * clampf(v * 1.4 - 0.1, 0.0, 1.0) * press * (1.0 - 0.35 * fast), pow(maxf(v, 0.1) / 3.6, 0.75)],
		lift = ["lift", 0.0, pow(maxf(v, 0.1) / 1.25, 0.9)],
		boom = ["boom", real._cabin * (0.10 + 0.75 * fast), 0.80 + v * 0.040],
		wind = ["wind", 0.95 * pow(clampf((v - 0.7) / 7.6, 0.0, 1.15), 1.25) * dry * (1.0 - 0.4 * real._cabin), 0.78 + v * 0.052],
		rush = ["rush", 0.80 * pow(clampf((v - 3.0) / 6.0, 0.0, 1.15), 1.6) * dry * dry, 0.84 + v * 0.050],
	}
	if k.roar == "stream": layers.roar = ["stream", 0.24 + 0.55 * fast, 0.80 + v * 0.06]
	elif k.roar == "motor": layers.roar = ["motor", 0.20 + 0.40 * fast, 0.62 + v * 0.42]
	if chain and v > 0.12: layers.lift[1] = 0.40 if r.def.has("wet") else 0.78 # tooth by tooth, as fast as we go
	var sum := 0.0
	for n: String in layers: sum += layers[n][1]
	var ease := minf(1.0, MOST / maxf(sum, 0.001)) * near
	for n: String in layers: if layers[n][1] > 0.0: _layer(n, layers[n][0], layers[n][1] * ease, layers[n][2] * (0.62 if real._sunk and n in ["roll", "roar", "boom"] else 1.0))
	if near < 0.5: return
	# what happens once
	var held := chain and v <= lift * 1.12
	if held and not _held: once("catch", 0.95 if not r.def.has("wet") else 0.4)
	elif _held and not chain: once("catch", 0.34, 1.32) # over the top it lets go
	_held = held or (_held and chain)
	if job in [2, 5] and not _was in [2, 5] and v > 1.5: once("brake", clampf(v * 0.13, 0.25, 0.85), clampf(0.86 + v * 0.03, 0.9, 1.15))
	_was = job
	if cars and _stood and v > 0.15:
		_stood = false
		if not r.def.has("wet"): once("brake", 0.28, 1.45) # the gates open, and the brakes let go
	elif v < 0.05: _stood = true

## How loud each of them is, for those who measure.
func levels() -> Dictionary:
	var o := {}
	for n: String in LAYERS: o[n] = snappedf(_p[n].vol, 0.01)
	return o
