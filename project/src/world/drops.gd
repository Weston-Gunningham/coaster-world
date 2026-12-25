class_name Drops
extends Node3D
## What is in the air round a seat: rain, the spray when a boat hits the water, and the glow round lamps at night. The graphics chip moves all of it.

const WIND := Vector3(0.7, -5.2, 0.4)  # how rain falls, in tiles a second
var wet := 0.0                         # drops in our eyes, 0 to 1
var _rain: MultiMeshInstance3D
var _spray: Array[MultiMeshInstance3D] = []
var _age := PackedFloat32Array()
var _next := 0
var _glow: MultiMeshInstance3D
var _quad := QuadMesh.new()
var _fallen := Vector3.ZERO
var _was := Vector3.ZERO
var _go := WIND
var _fx: Fx

func setup(real: Real) -> Drops:
	_quad.size = Vector2.ONE
	_quad.center_offset = Vector3(0, 0.5, 0)
	_rain = _make("rain", real.way.drops)
	for i in 3:
		_spray.append(_make("spray", real.way.drops * 2 / 5))
		_age.append(99.0)
	_glow = _make("halo", 0)
	_fx = real.world.fx
	_fx.splashed.connect(_splash)
	return self
func leave() -> void: _fx.splashed.disconnect(_splash)
func _make(paint: String, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _quad
	mm.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(700, 300, 700))
	mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D.IDENTITY)
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.custom_aabb = mm.custom_aabb
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.visible = false
	var m := ShaderMaterial.new()
	m.shader = Paints.of("real/" + paint)
	o.material_override = m
	add_child(o)
	return o

func lamps(at: PackedVector3Array) -> void:
	_glow.multimesh.instance_count = at.size()
	for i in at.size(): _glow.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at[i]))
	_glow.visible = not at.is_empty()

func _splash(p: Vector3, power: float) -> void:
	var o := _spray[_next]
	var m: ShaderMaterial = o.material_override
	var way := Vector3.RIGHT
	var best := 9.0
	var bow := 0.45
	for v: RideView in (get_parent() as Real).world.rides.values(): # the boat that did it
		if v.cars == null: continue
		for i in v.cars.where.size():
			var d := v.cars.where[i].origin.distance_to(p)
			if d < best:
				best = d
				way = v.cars.where[i].basis.x * v.cars.speed[i]
				bow = 0.78 if v.r.def.car == "barge" else 0.45
	m.set_shader_parameter("at", p)
	m.set_shader_parameter("ahead", way)
	m.set_shader_parameter("bow", bow)
	m.set_shader_parameter("power", 0.65 + power * 0.32)
	_age[_next] = 0.0
	o.visible = true
	_next = (_next + 1) % _spray.size()
	if p.distance_to(_was) < 1.6: wet = clampf(0.45 + power * 0.3, 0.0, 1.0)

func frame(eye: Vector3, rain: float, dt: float) -> void:
	for i in _age.size():
		if _age[i] > 3.0: continue
		_age[i] += dt
		_spray[i].material_override.set_shader_parameter("age", _age[i])
		if _age[i] > 3.0: _spray[i].visible = false
	var us := (eye - _was) / maxf(dt, 0.001) if _was != Vector3.ZERO and dt > 0.0 else Vector3.ZERO
	_was = eye
	wet = maxf(maxf(0.0, wet - dt * 0.28), rain * 0.55)
	_rain.visible = rain > 0.02
	if not _rain.visible: return
	if us.length() < 40.0: _go = _go.lerp(WIND - us, 1.0 - exp(-dt * 6.0))
	_fallen = (_fallen + WIND * dt).posmodv(Vector3(8.0, 6.0, 8.0))
	var m: ShaderMaterial = _rain.material_override
	m.set_shader_parameter("much", rain)
	m.set_shader_parameter("fallen", _fallen)
	m.set_shader_parameter("go", _go)
