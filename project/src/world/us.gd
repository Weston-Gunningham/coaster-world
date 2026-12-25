class_name Us
extends Node3D
## We ourselves on a ride, seen from our own eyes: hands on the bar, knees, and feet in the air when there is no floor. Its place is our seat: y is up, z ahead.

const SHOULDER := Vector3(0.060, 0.142, 0.0)
# what each kind of car gives us to hold on to
const HOLD := { bug = "bar", wagon = "bar", ore = "bar", mouse = "bar", hound = "bar", hook = "vest", comet = "vest", log = "rim", ring = "grips", raft = "hold", barge = "bar", puffer = "", kart = "wheel",
	carousel = "pole", cups = "cup", wheel = "bar", swings = "chains", bumper = "wheel", galleon = "bar", kraken = "ring", lookout = "", plummet = "vest", tray = "vest", metronome = "vest", slingshot = "vest", paddle = "bar", wavepool = "grips", manor = "bar" }
const DANGLE := ["hook", "swings", "plummet", "metronome", "paddle"]
# where a hand closes round something the ride itself has, and how far it is turned on its wrist: 1 is thumb up. The left one, then the right one if it is no mirror image
const GRIP := { pole = [Vector3(0, 0.168, 0.167), 1.0, Vector3(0, 0.114, 0.167)], chains = [Vector3(0.0801, 0.245, 0.0690), 1.0], cup = [Vector3(0.034, 0.116, 0.139), 0.3], ring = [Vector3(0.045, 0.096, 0.139), 0.0] }
var _rest: Array[Basis] = []
var kind := ""
var _arms: Array[MeshInstance3D] = []
var _open: Array[MeshInstance3D] = []  # the same with open hands, for when they are in the air
var _lap: MeshInstance3D = null
var _held: MeshInstance3D = null       # what turns with our hands, or stays when we let go
var _up := 0.0
var _swing := 0.0

func setup(r: Ride, mat: Material, look: int) -> Us:
	var key: String = r.def.car if r.sort == "track" else r.key
	kind = HOLD.get(key, "") if key in HOLD else ("" if r.sort == "track" else "none")
	var was := Kit.fine
	Kit.fine = true
	var skin: Color = Guest.SKINS[look & 7]
	var shirt: Color = Guest.SHIRTS[(look >> 6) & 15]
	if kind != "none":
		for s: float in [1.0, -1.0]:
			_arms.append(_add(Figure.arm(s, skin, shirt, kind != ""), mat))
			if kind in UP: _open.append(_add(Figure.arm(s, skin, shirt, false), mat))
			if GRIP.has(kind):
				var q: Array = GRIP[kind]
				_rest.append(_reach(s, q[0] * Vector3(s, 1, 1) if s > 0.0 or q.size() < 3 else q[2], q[1]))
		_add(Figure.trunk(shirt), mat)
		_lap = _add(Figure.lap(Guest.LEGS[(look >> 11) & 7], key in DANGLE, kind == "pole"), mat)
		var k := Kit.new()
		_grip(k, r)
		if not k.empty(): _held = _add(k.mesh(), mat)
	Kit.fine = was
	pose(0.0, 0.0, 0.0, 0.0)
	return self
func _add(m: Mesh, mat: Material) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = m
	o.material_override = mat
	add_child(o)
	return o

const UP := ["bar", "vest", "rim", "ring"] # one can let go here
## Turns an arm so that its fist closes round this place.
static func _reach(s: float, to: Vector3, roll: float) -> Basis:
	var r := Basis(Vector3.BACK, -s * roll * PI * 0.5)
	var g := r * Vector3(-0.015 * s, -0.020, 0.181)
	var d := to - SHOULDER * Vector3(s, 1, 1)
	var l := sqrt(maxf(d.length_squared() - g.x * g.x - g.y * g.y, 0.003)) / g.z
	g.z *= l
	return Basis(Quaternion(g.normalized(), d.normalized())) * r.scaled_local(Vector3(1, 1, l))

const METAL := 21
const FOAM := 30
func _grip(k: Kit, r: Ride) -> void:
	match kind:
		"bar":
			k.paint("#c9ccd6", METAL).beam(Vector3(-0.078, 0.121, 0.181), Vector3(0.078, 0.121, 0.181), 0.0085)
			for s: float in [-1.0, 1.0]: k.beam(Vector3(s * 0.078, 0.121, 0.181), Vector3(s * 0.080, 0.03, 0.215), 0.0085).ball(Vector3(s * 0.078, 0.121, 0.181), 0.0085, 2, 4)
			k.paint("#26262e", FOAM).beam(Vector3(-0.018, 0.121, 0.181), Vector3(0.018, 0.121, 0.181), 0.0125)
		"vest": # a padded frame over both shoulders, with handles
			for s: float in [-1.0, 1.0]:
				k.paint("#2a2b34", FOAM)
				Figure.limb(k, [Vector3(s * 0.044, 0.196, -0.05), Vector3(s * 0.045, 0.206, -0.01), Vector3(s * 0.046, 0.186, 0.040), Vector3(s * 0.045, 0.140, 0.066), Vector3(s * 0.040, 0.075, 0.074), Vector3(s * 0.034, 0.045, 0.070)], [0.012, 0.0145, 0.0155, 0.0150, 0.0140, 0.006], 12)
				k.paint("#d9dbe2", METAL)
				Figure.limb(k, [Vector3(s * 0.045, 0.118, 0.076), Vector3(s * 0.045, 0.122, 0.130), Vector3(s * 0.045, 0.121, 0.181)], [0.0065, 0.0065, 0.0065], 8)
				k.paint("#33343f", FOAM)
				Figure.limb(k, [Vector3(s * 0.020, 0.121, 0.181), Vector3(s * 0.022, 0.121, 0.181), Vector3(s * 0.068, 0.121, 0.181), Vector3(s * 0.070, 0.121, 0.181)], [0.004, 0.0085, 0.0085, 0.004], 10)
			k.paint(r.cols[0], 0).beam(Vector3(-0.036, 0.060, 0.080), Vector3(0.036, 0.060, 0.080), 0.011)
		"rim", "grips":
			for s: float in [-1.0, 1.0]:
				k.paint("#c9ccd6", METAL)
				Figure.limb(k, [Vector3(s * 0.017, 0.060, 0.190), Vector3(s * 0.017, 0.100, 0.184), Vector3(s * 0.019, 0.112, 0.182), Vector3(s * 0.027, 0.120, 0.181), Vector3(s * 0.045, 0.121, 0.181), Vector3(s * 0.063, 0.120, 0.181), Vector3(s * 0.071, 0.112, 0.182), Vector3(s * 0.073, 0.100, 0.184), Vector3(s * 0.073, 0.060, 0.190)], [0.0055, 0.0055, 0.0055, 0.0055, 0.0055, 0.0055, 0.0055, 0.0055, 0.0055], 9)
				k.paint("#33343f", FOAM)
				Figure.limb(k, [Vector3(s * 0.027, 0.1205, 0.181), Vector3(s * 0.029, 0.121, 0.181), Vector3(s * 0.061, 0.121, 0.181), Vector3(s * 0.063, 0.1205, 0.181)], [0.005, 0.0080, 0.0080, 0.005], 9)
		"wheel":
			k.push(Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(0, 0.0, 0)))
			Coaches._torus(k, Vector3.ZERO, 0.052, 0.0078, Color("#3a3b45"), Color("#3a3b45"), 1, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), FOAM)
			for i in 3: k.paint("#c9ccd6", METAL).beam(Vector3.ZERO, Vector3(cos(i * TAU / 3.0 - PI * 0.5), sin(i * TAU / 3.0 - PI * 0.5), 0) * 0.050, 0.005)
			k.paint(r.cols[0], 0).ball(Vector3.ZERO, 0.013, 3, 6).pop()
		"chains":
			for s: float in [-1.0, 1.0]:
				k.paint("#c9ccd6", METAL)
				for i in 40: # link in link, along those of Finery
					var a := Vector3(s * 0.086, 0.0, 0.080).lerp(Vector3(s * 0.062, 1.0, 0.035), i * 0.025 - 0.003)
					var b := Vector3(s * 0.086, 0.0, 0.080).lerp(Vector3(s * 0.062, 1.0, 0.035), i * 0.025 + 0.028)
					var o := Vector3(0.0052, 0, 0) if i % 2 else Vector3(0, 0, 0.0052)
					k.beam(a + o, b + o, 0.0019, 4).beam(a - o, b - o, 0.0019, 4).beam(a + o, a - o, 0.0019, 4).beam(b + o, b - o, 0.0019, 4)
			k.beam(Vector3(-0.084, 0.078, 0.078), Vector3(0.084, 0.078, 0.078), 0.0062)

## up: hands in the air, 0..1. turn: how far the wheel is turned. rush: how hard the wind pulls at our feet. dt: seconds since the last picture.
func pose(up: float, turn: float, rush: float, dt: float) -> void:
	if _arms.is_empty(): return
	_up = lerpf(_up, up if kind in UP else 0.0, 1.0 - exp(-dt * 7.0))
	_swing = lerpf(_swing, rush, 1.0 - exp(-dt * 3.0))
	var u := _up * _up * (3.0 - 2.0 * _up)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var b := Basis.IDENTITY
		var at := SHOULDER * Vector3(s, 1, 1)
		match kind:
			"wheel": b = Basis(Vector3.RIGHT, 0.05 + turn * s * 0.30)
			"pole", "chains", "cup", "ring": b = _rest[i]
			"": b = Basis(Vector3.RIGHT, 0.52)
		if u > 0.001:
			b = Basis(Vector3.UP, s * 0.62 * u) * Basis(Vector3.RIGHT, -0.80 * u + sin(Time.get_ticks_msec() * 0.009 + s) * 0.05 * u) * b
			b = b.scaled_local(Vector3(1, 1, 1.0 + 0.50 * u))
		_arms[i].transform = Transform3D(b, at)
		if _open.is_empty(): continue
		_open[i].transform = Transform3D(b * Basis(Vector3.BACK, s * -0.20 * u), at)
		_open[i].visible = u > 0.22
		_arms[i].visible = u <= 0.22
	if _held and kind == "wheel": _held.transform = Transform3D(Basis(Vector3.BACK, turn), Vector3(0, 0.108, 0.178))
	_lap.transform = Transform3D(Basis(Vector3.RIGHT, -0.30 * _swing + sin(Time.get_ticks_msec() * 0.0021) * 0.03), Vector3.ZERO)
