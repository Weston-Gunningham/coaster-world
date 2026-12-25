class_name Real
extends Node3D
## The picture from a seat. From above the park is a toy. From a seat it is a place: sun, clouds and haze, surfaces one could touch, trees with leaves,
## people with arms and legs, water that mirrors. Sitting down gives everything other paint and finer shapes, getting off gives it back: see _put().
## Only what is near is made, in slices, nearest first: work(). Until all of it can be seen, the last picture of the park stays in front: see still.gd.

const CELL := 256                    # one surface in art/heights.pic
const BOX := 128                     # so many tiles round the ride know about lamps, shade and grass
## What a device can do. scale: size of the picture, msaa: smooth edges, land: how far everything is built, shade: how far shadows reach, parts: how many shadow pictures,
## leaves: how far trees have leaves, grass: how far blades stand, rides: how far away rides get finer shapes, folk: so many people with all their details, drops: of rain.
const LEVELS := [
	{ scale = 0.50, msaa = 0, land = 36.0, shade = 0.0, parts = 1, leaves = 10.0, grass = 0.0, rides = 0.0, folk = 6, drops = 150 },
	{ scale = 0.66, msaa = 0, land = 48.0, shade = 20.0, parts = 1, leaves = 14.0, grass = 3.0, rides = 12.0, folk = 10, drops = 240 },
	{ scale = 0.80, msaa = 0, land = 64.0, shade = 32.0, parts = 1, leaves = 18.0, grass = 5.0, rides = 24.0, folk = 18, drops = 360 },
	{ scale = 1.00, msaa = 0, land = 80.0, shade = 56.0, parts = 2, leaves = 24.0, grass = 7.0, rides = 48.0, folk = 30, drops = 540 },
	{ scale = 1.00, msaa = 1, land = 96.0, shade = 70.0, parts = 2, leaves = 30.0, grass = 9.0, rides = 70.0, folk = 44, drops = 720 },
]
static var on := false                # somebody sits on a ride
const EYE := Vector3(0, 0.232, 0.026) # our eyes, seen from our seat
var g: Game
var view: View
var world: WorldView
var level := 3
var way: Dictionary = LEVELS[3]
var seat: RideView = null
var no := 0                          # which of its seats
var green: Green = null
var us: Us = null
var folk: Bystanders = null
var drops: Drops = null
var lens := ShaderMaterial.new()
var sky := MeshInstance3D.new()
var shut := 1.0                      # how much of the park's last picture is still in front of ours
var _calm := 0                       # so many pictures were drawn behind it since all is there
var _waits := 0.0                    # how long we have waited. A picture that takes long counts for half a second at most, for nothing gets ready meanwhile
var ready_ := false                  # what is near is there
var missing := 0                     # so many paints a browser is still learning
var _paints := 0                     # and so many it was at first
var _two := false                    # near shadows have a picture of their own. That is another program, so it stays as it is for the whole ride
var _sky := ShaderMaterial.new()
var _old := []                       # [object, property, what it was]
var _box := Vector2(-9999, -9999)
var _time := 0.0

func setup(game: Game) -> Real:
	g = game
	view = g.view
	world = g.world
	var wish := int(g.opts.get("real", g.set_.get("real", AUTO)))
	_fixed = wish != AUTO
	level = clampi(wish if _fixed else int(g.set_.get("real_was", 1 if g.phone else (2 if OS.has_feature("web") else 3))), 0, LEVELS.size() - 1)
	way = LEVELS[level]
	return self

## Changes something for the time of the ride.
func _put(o: Object, p: StringName, v: Variant) -> void:
	_old.append([o, p, o.get(p)])
	o.set(p, v)

func sit(v: RideView) -> void:
	seat = v
	no = seat.cars.first_chair() if seat.cars and not seat.fake else 0
	on = true
	_two = way.parts == 2
	sheets()
	for q: String in ["solid", "ground", "water", "flow", "rider"]: _put(world.mats[q], "shader", Paints.of("real/" + q))
	for r: RideView in world.rides.values(): if r.rising: r.rising.shader = Paints.of("real/rising")
	_put(world.folk.mat, "shader", Paints.of("real/people"))
	_put(world.folk.folk.multimesh, "mesh", Figure.simple())
	folk = Bystanders.new().setup(world.folk)
	add_child(folk)
	drops = Drops.new().setup(self)
	add_child(drops)
	for n: Node3D in [world.marks, world.doors]: _put(n, "visible", false)
	var bit := ArrayMesh.new() # smoke and dust are clouds from here, not cubes. A QuadMesh has no colours of its own, and then a copy shows none either
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, -0.5, 0), Vector3(-0.5, 0.5, 0), Vector3(0.5, 0.5, 0), Vector3(0.5, -0.5, 0)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)])
	a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	bit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var cloud := ShaderMaterial.new()
	cloud.shader = Paints.of("real/puff")
	_put(world.fx.mm, "mesh", bit)
	_put(world.fx.mi, "material_override", cloud)
	lens.shader = Paints.of("real/lens")
	_put(view.screen, "material", lens)
	_put(view.screen, "texture_filter", CanvasItem.TEXTURE_FILTER_LINEAR)
	_put(view.edge, "visible", false)
	_put(view.cam, "fov", view.cam.fov) # it changes with our speed
	_put(view.env, "tonemap_mode", Environment.TONE_MAPPER_LINEAR) # the shaders do it, see screen() in real.gdshaderinc
	_put(view.env, "tonemap_exposure", 1.0)
	_put(view.sun, "shadow_blur", 1.4)
	_put(view.sun, "shadow_bias", 0.04)
	_put(view.sun, "shadow_normal_bias", 3.6)
	_put(view.sun, "directional_shadow_fade_start", 0.8)
	_put(view.sun, "directional_shadow_split_1", 0.16)
	_put(view.sun, "directional_shadow_blend_splits", true)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.flip_faces = true
	sky.mesh = q
	sky.extra_cull_margin = 16384.0
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.render_priority = -128
	sky.material_override = _sky
	view.cam.add_child(sky)
	_ours()
	_place()
	green = Green.new().setup(self)
	add_child(green)
	_mount()
	_able()
	light()
	_list_paints(cloud)
	aim(0.0)

## All that hangs on what the device can do. May change during a ride, see _watch().
func _able() -> void:
	_put(world.folk.folk, "cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_ON if way.parts > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_put(view.sun, "directional_shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if _two else DirectionalLight3D.SHADOW_ORTHOGONAL)
	_put(view.sun, "visible", way.shade > 0.0) # without it everything is painted once instead of twice, and struck() in the shaders lets the sun shine
	_put(view.sun, "directional_shadow_max_distance", maxf(way.shade, 10.0))
	_put(view.vp, "msaa_3d", way.msaa)
	view.scale = way.scale
	g.fit()
	green.able(way)
	folk.able(way.folk)
	_seen = Vector2i(-99, -99)

func leave() -> void:
	on = false
	for r: Ride in world.park.rides.values():
		r.mine = -1
		r.hold = false
	folk.leave()
	drops.leave()
	for v: RideView in world.rides.values(): if v.rising: v.rising.shader = Paints.of("rising")
	for i in range(_old.size() - 1, -1, -1): if is_instance_valid(_old[i][0]): _old[i][0].set(_old[i][1], _old[i][2])
	_old.clear()
	for v: RideView in world.rides.values(): v.plainer()
	if is_instance_valid(seat): seat.plainer()
	for c: Chunk in world.chunks.values(): c.plain()
	RenderingServer.global_shader_parameter_set("cabin", Vector4.ZERO)
	sky.queue_free()
	if _patch: _patch.queue_free()
	if not _patches.is_empty(): _learned.clear() # off again before all were drawn
	view.scale = 0.0
	g.fit()

# ---- behind the picture of the park: a patch of every paint
## A browser learns a paint when something is drawn with it for the first time, and until then such things are missing. So everything that can come into sight on the way is drawn
## once before we see anything, one paint in every picture, and nothing else meanwhile.
const PATCH := 1 << 19               # the layer they are on
static var _learned := {}            # how the light was -> true
var _patches := []                   # [material, how, throws a shadow]. How: 0 one shape, 1 copies, 2 copies that have colours or numbers of their own
var _patch: GeometryInstance3D = null
func _list_paints(cloud: Material) -> void:
	var key := "%s %s" % [_two, way.shade > 0.0]
	_put(view.sun, "layers", PATCH | 1)
	if _learned.has(key): return
	_learned[key] = true
	var m := world.mats
	for q: Array in [[cloud, 2, false], [drops._rain.material_override, 1, false], [drops._spray[0].material_override, 1, false], [drops._glow.material_override, 1, false], [m.flow, 0, false],
		[m.water, 0, false], [green.lawn, 1, false], [world.folk.mat, 1, true], [m.rider, 2, true], [green.near, 1, true], [_sky, 0, false], [m.ground, 0, true], [m.solid, 0, true], [m.solid, 1, true], [m.solid, 2, true]]:
		_patches.append(q)
	_put(view.cam, "cull_mask", PATCH)
func _next_paint() -> void:
	if _patch: _patch.queue_free()
	_patch = null
	if _patches.is_empty():
		view.cam.cull_mask = 0xFFFFF
		return
	var q: Array = _patches.pop_back()
	var k := Kit.new()
	k.paint("#ffffff").box(Vector3.ZERO, Vector3.ONE * 0.02)
	if q[1] > 0:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = q[1] > 1
		mm.use_custom_data = q[1] > 1
		mm.mesh = k.mesh()
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		if q[1] > 1: mm.set_instance_color(0, Color.WHITE)
		_patch = MultiMeshInstance3D.new()
		_patch.multimesh = mm
	else:
		_patch = MeshInstance3D.new()
		_patch.mesh = k.mesh()
	_patch.material_override = q[0]
	_patch.layers = PATCH
	_patch.position = Vector3(0, 0, -0.5)
	_patch.custom_aabb = AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
	_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.cam.add_child(_patch)

## How much of all that is near is there, for "Hold on tight!".
func progress() -> float:
	var all := 20.0 + _paints * 2.0
	var there := (6.0 if seat.sharp else 0.0) + 14.0 - _patches.size() + (_paints - missing) * 2.0
	for k: Vector2i in world._want:
		var c: Chunk = world.chunks.get(k)
		all += 1.0
		if c and not c.rough: there += 1.0
	return there / all

## The ride knows that we are here: it waits until we see something, and then it does not wait for many more.
func _ours() -> void:
	seat.r.mine = seat.cars._ours if seat.cars else 0
	seat.r.hold = shut > 0.5
## Sits down on this seat.
func _mount() -> void:
	if us: us.queue_free()
	us = Us.new().setup(seat.r, world.mats.solid, int(g.set_.get("me", 0b0_0_000_000_0001_011_001)))
	add_child(us)
	_up = Vector3.ZERO
## Our ride was made again, because the land below it or a ride beside it is new. We stay in our seat.
func change(v: RideView) -> void:
	seat = v
	g.sits(v)
func other() -> void:
	no = (no + 1) % maxi(1, seat.chairs())
	_up = Vector3.ZERO

# ---- what every ride needs is made once
static var _todo: Array[Callable] = []
static var _pieces := 0               # so many there were at first
static var _sheets := {}              # what surfaces look like
## Makes some of it, for about so many milliseconds, so that the game goes on meanwhile. True when all is there.
static func prepare(ms: float) -> bool:
	if _pieces == 0:
		for q: String in ["solid", "ground", "people", "rider", "water", "flow", "sky", "leaf", "grass", "lens", "puff", "spray", "rain", "halo", "rising"]:
			_todo.append(func() -> void: Paints.of("real/" + q).get_rid()) # that is when the engine reads it
		_todo.append(_heights)
		for i in PATTERNS: _todo.append(_surface.bind(i))
		for q: String in ["stuff", "bumps"]: _todo.append(_bind_up.bind(q))
		for q: String in ["noises", "leaves"]: _todo.append(_flat.bind(q))
		_todo.append(func() -> void: Figure.simple())
		for fine: bool in [true, false]: _todo.append(func() -> void: Figure.standing(fine))
		_pieces = _todo.size()
	var until := Time.get_ticks_usec() + int(ms * 1000.0)
	while not _todo.is_empty():
		_todo.pop_front().call()
		if Time.get_ticks_usec() > until: break
	return _todo.is_empty()
## How much of it is there, 0 to 1.
static func prepared() -> float: return 1.0 - float(_todo.size()) / _pieces if _pieces > 0 else 0.0
static func sheets() -> Dictionary:
	prepare(INF)
	return _sheets
const PATTERNS := 40                 # in art/heights.pic, see tools/surfaces.mjs
static func _heights() -> void:
	_sheets.all = picture("heights")
	_sheets.all.convert(Image.FORMAT_R8)
	for q: String in ["stuff", "bumps"]: _sheets[q] = [] as Array[Image]
static func _surface(i: int) -> void:
	var row: int = _sheets.all.get_width() / CELL
	var one: Image = _sheets.all.get_region(Rect2i(i % row * CELL, i / row * CELL, CELL, CELL))
	var slope := one.duplicate() as Image
	slope.bump_map_to_normal_map(6.0)
	slope.convert(Image.FORMAT_RG8)
	slope.generate_mipmaps()
	one.generate_mipmaps()
	_sheets.stuff.append(one)
	_sheets.bumps.append(slope)
static func _bind_up(q: String) -> void:
	var t := Texture2DArray.new()
	t.create_from_images(_sheets[q])
	_sheets[q] = t
	_sheets.erase("all")
	RenderingServer.global_shader_parameter_set(q, t)
static func _flat(q: String) -> void:
	var im := picture(q)
	im.generate_mipmaps()
	_sheets[q] = ImageTexture.create_from_image(im)
	if q == "noises": RenderingServer.global_shader_parameter_set(q, _sheets[q])
static func picture(k: String) -> Image:
	var im := Image.new()
	im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://art/%s.pic" % k))
	return im

# ---- the light of the day
static func lin(c: Color) -> Vector3: return Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2))
## Where the sun stands at this time of the park's day, or below the ground.
static func sun_at(u: float) -> Vector3:
	var t := fposmod(u + 0.05, 1.0) / 0.83
	if t > 1.0: return Vector3(0, -1, 0)
	var h := sin(t * PI) * 0.80
	var a := lerpf(-1.35, 1.35, t) + 0.5
	return Vector3(sin(a) * cos(h), sin(h), cos(a) * cos(h)).normalized()

func light() -> void:
	var p := world.park
	var B: Dictionary = Biome.ALL[p.land.biome]
	var u := fmod(p.clock, Park.DAY) / Park.DAY if world.nights else 0.30
	var n := world.dark
	var wet := clampf(p.rain / 12.0, 0.0, 1.0)
	var at := sun_at(u)
	var day := smoothstep(0.0, 0.16, at.y)
	var low := 1.0 - smoothstep(0.08, 0.50, at.y)
	var sun := Vector3(2.60, 2.40, 2.02).lerp(Vector3(2.9, 1.30, 0.46), low) * day * (1.0 - wet * 0.80)
	if at.y <= 0.0 or n > 0.6:
		at = Vector3(-0.45, 0.62, 0.64).normalized()
		sun = Vector3(0.13, 0.18, 0.32) * n * (1.0 - wet * 0.7)
	var top := Vector3(0.085, 0.235, 0.62).lerp(lin(Color(B.sky)) * Vector3(0.30, 0.38, 0.70), 0.35)
	var bottom := Vector3(0.50, 0.70, 0.92).lerp(lin(Color(B.haze)) * 0.95, 0.45)
	var dusk := low * (1.0 - n) * (1.0 if world.nights else 0.0)
	top = top.lerp(Vector3(0.10, 0.12, 0.34), dusk * 0.75)
	bottom = bottom.lerp(Vector3(0.98, 0.52, 0.27), dusk * 0.80)
	top = top.lerp(Vector3(0.24, 0.28, 0.34), wet * 0.85)
	bottom = bottom.lerp(Vector3(0.42, 0.47, 0.52), wet * 0.85)
	top = top.lerp(Vector3(0.0035, 0.0075, 0.027), n)
	bottom = bottom.lerp(Vector3(0.016, 0.025, 0.058), n)
	if _sunk:
		var glow := maxf(day * (1.0 - wet * 0.5), 0.10)
		top = Vector3(0.06, 0.34, 0.40) * glow
		bottom = Vector3(0.012, 0.15, 0.20) * glow
		sun *= Vector3(0.16, 0.50, 0.55)
	var R := RenderingServer
	R.global_shader_parameter_set("night", n)
	R.global_shader_parameter_set("sun_dir", at)
	R.global_shader_parameter_set("sun_col", sun)
	R.global_shader_parameter_set("sky_top", top)
	R.global_shader_parameter_set("sky_low", bottom)
	_open_eyes()
	R.global_shader_parameter_set("air", Vector4(0.42 if _sunk else 0.0050 + wet * 0.014 + n * 0.003, wet, 0.30 + wet * 0.5, 0.45 * (1.0 - n)))
	var most := maxf(maxf(sun.x, sun.y), maxf(sun.z, 0.001))
	view.sun.light_color = Color(sun.x / most, sun.y / most, sun.z / most).linear_to_srgb()
	view.sun.light_energy = most / PI
	view.sun.transform = Transform3D(Basis.looking_at(-at, Vector3.UP), Vector3.ZERO)
## What kind of land lies behind the park.
func _place() -> void:
	var p := world.park
	var B: Dictionary = Biome.ALL[p.land.biome]
	var far: Array = { meadow = [0.10, 0.0, 0.0, 9.0], maple = [0.14, 0.15, 0.0, 9.0], mesa = [0.13, 0.35, 1.0, 9.0], coast = [0.03, 0.0, 0.0, 9.0], alpine = [0.32, 1.0, 0.0, 0.42], ember = [0.27, 1.0, 0.0, 9.0] }[p.land.biome]
	_sky.shader = Paints.of("real/peaks" if far[1] == 1.0 else "real/sky")
	_sky.set_shader_parameter("grass", lin(Color(B.grass)) * 0.74)
	_sky.set_shader_parameter("lush", lin(Color(B.lush)) * 0.74)
	_sky.set_shader_parameter("stone", lin(Color(B.rock_c)))
	var G := Biome.ground_colors(p.land.biome)
	var turf := func(c: Vector3) -> Vector3: return (Vector3(1.06, 1.0, 0.62) * c.dot(Vector3(0.25, 0.65, 0.10))).lerp(c, 0.66) * 0.74 # as in real.gdshaderinc
	var other: Array = { mesa = [Land.DIRT, 0.50, 0.60, 0.9], alpine = [Land.SNOW, 0.40, 0.47, 1.0], ember = [Land.LUSH, 0.60, 0.68, 0.9] }.get(p.land.biome, [Land.LUSH, 0.34, 0.68, 0.6])
	for q: Array in [["plain", int(B.ground)], ["patches", other[0]]]:
		var c := lin(G[q[1]])
		_sky.set_shader_parameter(q[0], turf.call(c) if q[1] == Land.GRASS or q[1] == Land.LUSH else c * 0.84)
	_sky.set_shader_parameter("patch_edge", Vector3(other[1], other[2], other[3]))
	_sky.set_shader_parameter("woods", clampf(float(B.woods) * 2.4 - 0.15, 0.0, 1.0))
	_sky.set_shader_parameter("mist", 0.62 if p.land.biome == "mesa" else 1.0)
	_sky.set_shader_parameter("fire", 1.0 if p.land.biome == "ember" else 0.0)
	_sky.set_shader_parameter("peaks", far[0])
	_sky.set_shader_parameter("sharp", far[1])
	_sky.set_shader_parameter("flat_top", far[2])
	_sky.set_shader_parameter("snow", far[3])
	_sky.set_shader_parameter("sea", 1.0 if p.land.biome == "coast" else 0.0)

# ---- what the ground knows: where grass grows, what stands in the shade, and where lamps shine
var _maps := []                      # the two pictures
var _row := -1                       # the next row of the survey, or -1
var _bytes := PackedByteArray()
var _at := Vector2i.ZERO
# where tracks go into the ground
var roof := {}                       # tiles with a tunnel below
var bare := {}                       # tiles that a cutting goes through: no grass grows there
var _cuts := {}                      # piece of land -> the boxes to leave out of it
var _asked := {}                     # tracks that have been looked at
var _cabin := 0.0                    # we are in one: 0 no, 1 yes
func _dig(until: int) -> bool:
	for v: RideView in world.rides.values():
		if v.cars == null and v.inside == null or _asked.has(v.r.id) or v.r.job == "new": continue
		_asked[v.r.id] = 1
		var boxes := []
		var n := roof.size() + bare.size()
		if v.cars: v.cars.maker().room(boxes, roof)
		else: v.inside.room(boxes, v.global_transform)
		for q: Array in boxes:
			var t: Transform3D = q[0]
			var far: Vector3 = t.basis.x.abs() * q[1].x + t.basis.y.abs() * q[1].y + t.basis.z.abs() * q[1].z
			for y in range(floori(t.origin.z - far.z), floori(t.origin.z + far.z) + 1):
				for x in range(floori(t.origin.x - far.x), floori(t.origin.x + far.x) + 1): bare[Vector2i(x, y)] = 1
			for y in range(int((t.origin.z - far.z) / 16.0), int((t.origin.z + far.z) / 16.0) + 1):
				for x in range(int((t.origin.x - far.x) / 16.0), int((t.origin.x + far.x) / 16.0) + 1): _cuts.get_or_add(Vector2i(x, y), []).append(q)
		if roof.size() + bare.size() != n: _due = true
		if Time.get_ticks_usec() > until: return false
	return true
func _survey(until: int) -> void:
	var L := world.park.land
	if _row < 0:
		_at = Vector2i(int(view.cam.global_position.x), int(view.cam.global_position.z)) - Vector2i.ONE * BOX / 2
		_bytes.resize(BOX * BOX * 4)
		_row = 0
	while _row < BOX:
		var i := _row * BOX * 4
		for x in BOX:
			var tx := _at.x + x
			var ty := _at.y + _row
			var open := 255
			var grass := 0
			var h := 0
			if Land.inside(tx, ty):
				var t := ty * Land.N + tx
				var k := L.kind[t]
				h = L.h[t]
				var here := Vector2i(tx, ty)
				var tree := L.tree[t]
				if tree > 0: open = 150 if tree - 1 != Biome.SHRUB else 215
				var busy: Array = world.park.busy.get(here, [])
				for e in busy:
					if e[2] > 0 or e[2] == -2: open = mini(open, 120 if e[0] < h * 2 + 6 else 185)
				if (k == Land.GRASS or k == Land.LUSH) and busy.is_empty() and L.water[t] <= h and not world.park.net.columns.has(here) and not bare.has(here):
					var c := L.corners(tx, ty)
					if c.x == h and c.y == h and c.z == h and c.w == h: grass = (170 if L.own[Land.plot_of(tx, ty)] == 1 else 255) - (10 if k == Land.LUSH else 0)
			_bytes[i] = open
			_bytes[i + 1] = grass
			_bytes[i + 2] = h
			_bytes[i + 3] = 0 if not roof.is_empty() and roof.has(Vector2i(tx, ty)) else 255
			i += 4
		_row += 1
		if Time.get_ticks_usec() > until: return
	_row = -1
	_box = Vector2(_at)
	_globes.clear()
	var dark := ImageTexture.create_from_image(Image.create_from_data(BOX, BOX, false, Image.FORMAT_RGBA8, _bytes))
	var lamps := ImageTexture.create_from_image(_lamps())
	RenderingServer.global_shader_parameter_set("near_dark", dark)
	RenderingServer.global_shader_parameter_set("near_light", lamps)
	RenderingServer.global_shader_parameter_set("near_box", Vector4(_at.x, _at.y, 1.0 / BOX, Land.GROUND * Land.STEP))
	_maps = [dark, lamps]
	drops.lamps(_globes)
static var _spot: Image = null
var _globes := PackedVector3Array()  # the lamps themselves
func _lamps() -> Image:
	if _spot == null:
		_spot = Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64: for x in 64: _spot.set_pixel(x, y, Color(1, 1, 1, pow(maxf(0.0, 1.0 - Vector2(x - 31.5, y - 31.5).length() / 32.0), 1.7)))
	var im := Image.create(BOX * 2, BOX * 2, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 1))
	var p := world.park
	var add := func(x: float, z: float, r: float, c: Color) -> void: # r in tiles
		var n := int(r * 4.0)
		var at := Vector2i(int((x - _at.x) * 2.0), int((z - _at.y) * 2.0)) - Vector2i.ONE * (n / 2)
		if at.x < -n or at.y < -n or at.x > BOX * 2 or at.y > BOX * 2: return
		var one := _spot.duplicate() as Image
		one.resize(n, n, Image.INTERPOLATE_BILINEAR)
		var tint := Image.create(n, n, false, Image.FORMAT_RGBA8)
		tint.fill(Color(c.r, c.g, c.b, 1.0))
		im.blend_rect_mask(tint, one, Rect2i(0, 0, n, n), at)
	for i in p.net.size():
		if p.net.cell[i].x < 0 or not (p.net.extra[i] & PathNet.LAMP) or (p.net.extra[i] & PathNet.SMASHED): continue
		var q := p.net.spot(i)
		var s := p.net.side[i]
		add.call(q.x + Land.DX[s] * 0.25, q.z + Land.DY[s] * 0.25, 3.6, Color(1.0, 0.82, 0.56))
		_globes.append(q + Vector3(Land.DX[s] * 0.25, 0.74, Land.DY[s] * 0.25))
	for r: Ride in p.rides.values():
		if not r.built: continue
		var m := r.middle()
		var f := r.facing().z
		if r.sort == "shop": add.call(m.x + f.x * 0.7, m.z + f.z * 0.7, 2.2, Color(1.0, 0.84, 0.60))
		elif r.sort == "track": add.call(m.x, m.z, 3.4, Color(0.95, 0.84, 0.70))
		else: add.call(m.x, m.z, maxf(r.w, r.d) * 1.3 + 1.6, Color(1.0, 0.80, 0.60).lerp(r.cols[0], 0.25))
	im.convert(Image.FORMAT_RGB8)
	return im

# ---- which pieces of land are built, nearest first
var _seen := Vector2i(-99, -99)
var _on := []                        # those we want, as chunks, when they are there
var _stale := true                   # the plants have to be joined again
func look() -> void:
	var c := view.cam.global_position
	var at := Vector2i(floori(c.x / 6.0), floori(c.z / 6.0))
	if at == _seen: return
	_seen = at
	_stale = true
	var o := []
	var n := int(way.land / 16.0) + 1
	var m := Vector2i(int(c.x / 16.0), int(c.z / 16.0))
	for y in range(maxi(0, m.y - n), mini(Land.PN - 1, m.y + n) + 1):
		for x in range(maxi(0, m.x - n), mini(Land.PN - 1, m.x + n) + 1):
			var d := Vector2(x * 16 + 8 - c.x, y * 16 + 8 - c.z).length()
			if d < way.land + 8.0: o.append([d, Vector2i(x, y)])
	o.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var on := {}
	world._want.clear()
	for q in o:
		world._want.append(q[1])
		on[q[1]] = 1
	for k in world.chunks: world.chunks[k].visible = on.has(k)
	if (c.x - _box.x < 40.0 or c.z - _box.y < 40.0 or c.x - _box.x > BOX - 40.0 or c.z - _box.y > BOX - 40.0) and _row < 0: _due = true
var _due := true                     # a new survey is due

## Makes what is missing, for about so many milliseconds. True when nothing is left to do.
func work(ms: float) -> bool:
	var until := Time.get_ticks_usec() + int(ms * 1000.0)
	if not _dig(until): return false
	if _due or _row >= 0:
		_due = false
		_survey(until)
		if _row >= 0: return false
	for k: Vector2i in world._want:
		var c: Chunk = world.chunks.get(k)
		if c == null:
			c = Chunk.new()
			c.setup(k.x, k.y, world.mats)
			world.add_child(c)
			world.chunks[k] = c
		if c.dirty_ground: # the tunnels may have changed with it
			c.build_ground(world.park.land)
			if not roof.is_empty() or not _cuts.is_empty():
				_asked.clear()
				_cuts.clear()
				roof.clear()
				bare.clear()
				_due = true
				return false
		var cut: Array = _cuts.get(k, [])
		if c.holes != cut: c.carve(cut.duplicate())
		if c.rough:
			c.detail(world.park)
			_stale = true
		else: continue
		if Time.get_ticks_usec() > until: return false
	if _stale:
		_stale = false
		_on.clear()
		for k: Vector2i in world._want: _on.append(world.chunks[k])
		green.gather(_on, view.cam.global_position)
	if not green.plant(until): return false
	while not world._queue.is_empty():
		var r: Ride = world.park.rides.get(world._queue.pop_front())
		if r: world._make(r)
		if Time.get_ticks_usec() > until: return false
	Doll.ours = 2 if way.folk > 12 else 1 # those who sit with us are seen from very near
	var there := seat.finer(ms)
	Doll.ours = 0
	if not there: return false
	if not seat.open_up(until): return false
	var best: RideView = null
	var near: float = way.rides
	var from := view.cam.global_position
	for v: RideView in world.rides.values():
		if v.sharp or v.r.job != "": continue
		var d := Vector2(v.r.middle().x - from.x, v.r.middle().z - from.z).length() - maxf(v.r.w, v.r.d) * 0.5
		if d < near:
			near = d
			best = v
	if best:
		best.finer(maxf(1.0, (until - Time.get_ticks_usec()) / 1000.0))
		return false
	return true

# ---- as pretty as this device can do it
const AUTO := -1
static var _most := 99               # this level was too much for this device
var _fixed := false                  # somebody chose it in the settings
var _clock := 0.0
var _count := 0
var _good := 0
var _before := 0.0                   # how long a picture took before the last step down
var _vain := 0                       # steps down that did not help
func _watch(dt: float) -> void:
	if _fixed or not ready_ or shut > 0.0 or dt > 0.4:
		_clock = 0.0
		_count = 0
		return
	_clock += dt
	_count += 1
	if _clock < 1.2: return
	var each := _clock / _count * 1000.0
	_clock = 0.0
	_count = 0
	if _before > 0.0: # did it help? Some phones never show more than 30 pictures a second to save power
		if each > _before * 0.92: _vain += 1
		else: _vain = 0
		_before = 0.0
		if _vain >= 2:
			_fixed = true
			_step(mini(level + 2, LEVELS.size() - 1))
			return
	if each > 27.0 and level > 0:
		_most = level
		_good = 0
		_before = each
		_step(maxi(0, level - (2 if each > 48.0 else 1)))
	elif each < 17.8:
		_good += 1
		if _good >= 5 and level + 1 < mini(_most, LEVELS.size()):
			_good = 0
			if way.shade > 0.0: _step(level + 1)
			else: g.set_.real_was = 1 # shadows need other paints, and those are learned before we see anything: next time
	else: _good = 0
func _step(to: int) -> void:
	level = to
	way = LEVELS[to]
	g.set_.real_was = to
	g.keep_options()
	_able()

# ---- the eye
var held := false                    # somebody drags: we look where they want
var _turn := Vector2.ZERO            # how far our head is turned
var _free := 9.0                     # seconds since they let go
var _g := 1.0
var _up := Vector3.ZERO
var _eyes := Vector3.FORWARD
var _hands := 0.0
var _rush := 0.0
var _last := Vector3.ZERO
func turn_head(by: Vector2) -> void:
	_free = 0.0
	var k := deg_to_rad(view.cam.fov) / maxf(view.win.y, 1.0)
	_turn = (_turn + by * k * 1.15).clamp(Vector2(-2.7, -0.9), Vector2(2.7, 1.1))
## How fast in km/h, how high in metres, and how hard we are pressed into the seat.
func numbers() -> Array:
	var p := view.cam.global_position
	return [_pace * Physics.M * 3.6, maxf(0.0, p.y - world.park.land.ground(p.x, p.z) - EYE.y) * Physics.M, _g]
var _pace := 0.0
var stand := Transform3D(Basis(), Vector3.INF) # for pictures: the eye is here and not on the ride, see dev_see.gd
func aim(dt: float) -> void:
	_time += dt
	if not is_instance_valid(seat): return
	var c := view.cam
	var t := seat.chair(no)
	_ours()
	us.global_transform = t
	var from := t * EYE
	var ahead := t.basis.z
	var pace := 0.0
	var falling := false
	if seat.cars:
		var q := seat.cars.pace(no)
		pace = q.y
		if seat.cars._spin <= 0.0: # look where the line goes
			var on := seat.cars.place(seat.cars.shown(q.x) + 1.4 + pace * 0.10)
			var to := on.origin + on.basis.y * (t.origin + t.basis.y * EYE.y - seat.cars.place(seat.cars.shown(q.x)).origin).dot(t.basis.y) - from
			if to.length() > 0.3: ahead = (ahead * 0.35 + to.normalized() * 0.65).normalized()
		falling = pace > 3.0 and t.basis.z.y < -0.22
		var a := seat.cars.place(seat.cars.shown(q.x) - 0.35).basis.x # the same sum as in Physics
		var b := seat.cars.place(seat.cars.shown(q.x) + 0.35).basis.x
		var gv := ((b - a) / 0.7 * pace * pace / Physics.G * 0.62 + Vector3.UP).dot(t.basis.y) - 1.0
		_g = lerpf(_g, 1.0 + gv / (1.0 + 0.10 * absf(gv)), 1.0 - exp(-dt * 9.0))
	else:
		pace = _last.distance_to(from) / maxf(dt, 0.001) if _last != Vector3.ZERO else 0.0
		falling = pace > 3.4 and (from.y - _last.y) / maxf(dt, 0.001) < -1.5
	_last = from
	_pace = lerpf(_pace, pace if pace < 40.0 else 0.0, 1.0 - exp(-dt * 8.0))
	_rush = lerpf(_rush, clampf((pace - 4.0) / 13.0, 0.0, 1.0), 1.0 - exp(-dt * 3.0))
	_hands = lerpf(_hands, 1.0 if falling else 0.0, 1.0 - exp(-dt * 5.0))
	if _up == Vector3.ZERO:
		_up = t.basis.y
		_eyes = ahead
	_in_the_dark(from, dt)
	_in_the_water(from)
	_up = _up.lerp(t.basis.y, 1.0 - exp(-dt * 16.0)).normalized() if _up.dot(t.basis.y) > -0.9 else t.basis.y
	_eyes = _eyes.lerp(ahead, 1.0 - exp(-dt * 14.0)).normalized() if _eyes.dot(ahead) > -0.9 else ahead
	us.pose(_hands, 0.0, _rush, dt)
	_steam_up(dt)
	c.projection = Camera3D.PROJECTION_PERSPECTIVE
	c.near = 0.03
	c.far = 320.0
	var flat := deg_to_rad(66.0 + 14.0 * _rush) # upright, a phone would see little to the sides
	var aspect := view.win.x / maxf(view.win.y, 1.0)
	c.fov = clampf(rad_to_deg(maxf(flat, 2.0 * atan(tan(deg_to_rad(29.0 + 5.0 * _rush)) / aspect))), 40.0, 100.0)
	_free += dt
	if not held and _free > 1.2: _turn *= exp(-dt * 2.6)
	var gaze := Basis.looking_at(_eyes.rotated(_eyes.cross(_up).normalized(), -0.10), _up)
	gaze = gaze * Basis(Vector3.UP, _turn.x) * Basis(Vector3.RIGHT, _turn.y)
	var shake := _rush * _rush * 0.0035 # the wind, and the rails
	c.global_transform = Transform3D(gaze * Basis(Vector3.BACK, sin(_time * 31.0) * shake), from + t.basis.y * sin(_time * 43.0) * shake * 0.35)
	if stand.origin.is_finite():
		c.global_transform = stand
		from = stand.origin
		us.visible = false
	green.eye(from)
	folk.look(from, dt)
	drops.frame(from, clampf(world.park.rain / 12.0, 0.0, 1.0), dt)
	lens.set_shader_parameter("wet", drops.wet)
	_watch(dt)
	lens.set_shader_parameter("smooth_edges", way.msaa == 0)
	lens.set_shader_parameter("wide", aspect)
	lens.set_shader_parameter("rush", _rush * _rush)
	if shut > 0.0:
		if view.cam.cull_mask == PATCH: _next_paint()
		missing = Paints.missing() + _patches.size() + (1 if _patch else 0)
		_paints = maxi(_paints, missing)
		_waits += minf(dt, 0.5)
		if view.cam.cull_mask != PATCH and (ready_ and missing == 0 or _waits > (6.0 if missing == 0 else 15.0)): _calm += 1 # while patches are drawn there is nothing else to see, however long it takes
		if _calm > 8 or (_calm > 2 and dt < 0.06) or shut < 1.0: shut = maxf(0.0, shut - minf(dt, 0.05) * 2.2) # the first ones take longer, and nobody should see that
	_glare()
## The little engines blow steam.
const CHIMNEY := { ore = Vector3(0.20, 0.375, 0), puffer = Vector3(0.285, 0.41, 0) }
var _steam := 0.0
func _steam_up(dt: float) -> void:
	if seat.cars == null or not CHIMNEY.has(seat.r.def.car): return
	_steam += dt * (5.0 + _pace * 4.0)
	if _steam < 1.0: return
	_steam = 0.0
	for i in seat.cars.where.size():
		var t := seat.cars.where[i]
		if t.basis.x.length_squared() > 0.1: world.fx.puff(t * CHIMNEY[seat.r.def.car], Color("#fbf8f4"), 0.085, (t.basis.x * 0.45 + t.basis.y * 0.10) * seat.cars.speed[i])
## In a tunnel our eyes get used to the dark, and its lamps run over our hands.
func _in_the_dark(from: Vector3, dt: float) -> void:
	var here := seat.inside.within() if seat.inside else not roof.is_empty() and roof.has(Vector2i(floori(from.x), floori(from.z))) and from.y < world.park.land.ground(from.x, from.z) - 0.1
	if not here and _cabin == 0.0: return
	_cabin = move_toward(_cabin, 1.0 if here else 0.0, dt * 2.2)
	_open_eyes()
	var c := Color(0.04, 0.045, 0.06)
	if here and seat.inside: c = seat.inside.gleam()
	elif here and seat.cars: c = seat.cars.gleam(no)
	RenderingServer.global_shader_parameter_set("cabin", Vector4(c.r, c.g, c.b, _cabin))
## A track may go through a lake. Under water all is green, and what is far off is lost.
var _sunk := false
func _in_the_water(from: Vector3) -> void:
	var L := world.park.land
	var x := floori(from.x)
	var y := floori(from.z)
	var here := L.wet(x, y) and from.y < L.water[y * Land.N + x] * Land.STEP - 0.14 and from.y > L.ground(from.x, from.z) - 0.1
	if here == _sunk: return
	_sunk = here
	lens.set_shader_parameter("deep", 1.0 if here else 0.0)
	light()
## How wide our eyes are: wider at night and in tunnels.
func _open_eyes() -> void:
	RenderingServer.global_shader_parameter_set("pupil", Vector4(float(g.opts.get("expo", 1.0)) * (1.0 + 0.75 * _cabin) * (1.0 + world.dark * 0.5), 1.0 if view.sun.visible else 0.0, 0.0, 0.0))
func _glare() -> void: # the sun shines into the lens
	var c := view.cam
	var d := sun_at(fmod(world.park.clock, Park.DAY) / Park.DAY if world.nights else 0.30)
	var f := -c.global_basis.z.dot(d)
	var k := 0.0
	if f > 0.2 and d.y > 0.0:
		var p := c.unproject_position(c.global_position + d * 100.0) / Vector2(view.vp.size)
		var out := Vector2(maxf(0.0, absf(p.x - 0.5) - 0.5), maxf(0.0, absf(p.y - 0.5) - 0.5)).length()
		k = clampf(1.0 - out * 2.5, 0.0, 1.0) * (1.0 - clampf(world.park.rain / 8.0, 0.0, 1.0))
		lens.set_shader_parameter("sun_at", p)
	lens.set_shader_parameter("glare", Vector3(1.0, 0.82, 0.55) * k * 0.5)
