class_name Bake
extends Node
## Photographs every ride, stall and piece of scenery for the catalogue with the game's own light and colours: ./shot.sh x bake=1
## Writes art/thumbs.png and art/thumbs.json. Run it again after changing a model.

const KEY := Color(1, 0, 1)
var view := View.new()
var mats := {}
var jobs: Array = []          # [name, widest, tallest, what makes it]
var spot := Node3D.new()
var sheet := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
var info := {}
var pen := Vector2i.ZERO
var row := 0
var _move: Callable
var _frame := Vector2i(60, 52)
const CLOSE := { tower = [17.0, 1.5], plummet = [17.0, 1.5], slingshot = [15.0, 1.7], tb_park = [15.0, 1.0], swings = [17.0, 1.8] }

func _ready() -> void:
	mats = WorldView.materials("meadow")
	var B: Dictionary = Biome.ALL.meadow
	add_child(view)
	add_child(view.screen)
	view.resize(get_window().size, 1)
	view.world.add_child(spot)
	view.env.background_color = KEY
	view.sun.light_color = Color(B.sun)
	view.sun.light_energy = 1.0
	RenderingServer.global_shader_parameter_set("sky_tint", WorldView.v3(Color(B.amb)) * 0.62)
	RenderingServer.global_shader_parameter_set("ground_tint", WorldView.v3(Color(B.amb2)) * 0.42)
	RenderingServer.global_shader_parameter_set("night", 0.0)
	sheet.fill(Color(0, 0, 0, 0))
	for k in Catalog.RIDES: jobs.append([k, 60, 52, _ride.bind(k)])
	for k in Catalog.SHOPS: jobs.append([k, 60, 52, _ride.bind(k)])
	for k in Catalog.TRACKS: jobs.append([k, 60, 52, _track.bind(k)])
	for k in Catalog.SCENERY: jobs.append([k, 44, 40, _prop.bind(k)])
	for k in Catalog.PATHS: jobs.append(["path_" + str(k), 40, 30, _path.bind(Catalog.PATHS[k])])
	jobs.append(["path_queue", 40, 30, _path.bind(Catalog.QUEUE)])
	for q in [["rides", _ride.bind("carousel")], ["coasters", _track.bind("looper")], ["water", _track.bind("flume")], ["shops", _ride.bind("burger")], ["scenery", _prop.bind("jacaranda")], ["park", _gate], ["wheel", _ride.bind("wheel")]]: jobs.append(["tb_" + q[0], 27, 24, q[1]])
	_run()

func _run() -> void:
	for j in jobs:
		for c in spot.get_children():
			spot.remove_child(c)
			c.queue_free()
		_move = Callable()
		var size: Vector3 = j[3].call()          # how wide, tall and deep it is
		var wide := (size.x + size.z) * 0.5
		var high := (size.x + size.z) * 0.25 + size.y * 0.866 / sqrt(2.0)
		var t := minf((j[1] - 3) / wide, (j[2] - 3) / high)
		var close: Array = CLOSE.get(j[0], [])       # tall things: only the interesting part
		view.tile = clampf(t, 5.5, 56.0) if close.is_empty() else float(close[0])
		view.focus = Vector3(256, size.y * 0.5 if close.is_empty() else float(close[1]), 256)
		_frame = Vector2i(j[1], j[2])
		for i in 3:
			view.step(0.0)
			if _move.is_valid(): _move.call()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_cut(j[0])
	var out := Image.create(1024, nearest_po2(pen.y + row + 1), false, Image.FORMAT_RGBA8)
	out.blit_rect(sheet, Rect2i(0, 0, 1024, out.get_height()), Vector2i.ZERO)
	out.save_png("res://art/thumbs.png")
	var f := FileAccess.open("res://art/thumbs.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	f.close()
	print("baked ", info.size(), " pictures, sheet ", out.get_size())
	get_tree().quit()

func _cut(name_: String) -> void:
	var raw := view.vp.get_texture().get_image()
	var fine := get_viewport().get_texture().get_image()
	var off := Vector2i(view.screen.position)
	var a := Vector2i(9999, 9999)
	var b := Vector2i(-1, -1)
	fine.convert(Image.FORMAT_RGBA8)
	var mid := fine.get_size() / 2
	var from := mid - _frame / 2
	for y in range(from.y, from.y + _frame.y):
		for x in range(from.x, from.x + _frame.x):
			var c := raw.get_pixel(x - off.x, y - off.y)
			if c.r > 0.97 and c.g < 0.03 and c.b > 0.97:
				fine.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				a = Vector2i(mini(a.x, x), mini(a.y, y))
				b = Vector2i(maxi(b.x, x), maxi(b.y, y))
	if b.x < 0:
		print("nothing to see for ", name_)
		return
	var s := b - a + Vector2i.ONE
	if pen.x + s.x + 1 > 1024: pen = Vector2i(0, pen.y + row + 1); row = 0
	sheet.blit_rect(fine, Rect2i(a, s), pen)
	info[name_] = [pen.x, pen.y, s.x, s.y]
	pen.x += s.x + 1
	row = maxi(row, s.y)

func _show(k: Kit) -> void:
	var m := MeshInstance3D.new()
	m.mesh = k.mesh()
	m.material_override = mats.solid
	m.position = Vector3(256, 0, 256)
	spot.add_child(m)

func _ride(k: String) -> Vector3:
	var r := Ride.new().setup(k)
	r.place(0, 0, 0, 1)
	r.built = true
	r.job = ""
	var v := RideView.new()
	v.fake = true
	spot.add_child(v)
	v.setup(r, mats)
	v.position = Vector3(256, 0, 256)
	var u: float = { plummet = 0.02, tower = 0.02, slingshot = 0.0, swings = 0.5, galleon = 0.42, metronome = 0.44, tray = 0.4 }.get(k, 0.4)
	if r.sort == "ride": _move = func() -> void: v.frame(u * float(r.def.run), 0.0)
	return Vector3(r.w, v.tall if r.sort == "ride" else 1.5, r.d)

func _track(k: String) -> Vector3:
	var r := Ride.new().setup(k)
	var words: String = { looper = "st lpl", comet = "u22 u22", hanger = "st st st", timber = "u01 u11 u10", flume = "d22 d21 d10", tubes = "d22 d21 d10", plunge = "d22 d21 d10", rapids = "st churn st", karts = "st st st", rail = "st st st", mine = "d01 d11 d10" }.get(k, "u01 u11 u10")
	var list := Track.words(words)
	var n := 8 if k == "looper" else list.size() * 2
	var up: int = { flume = 15, tubes = 15, plunge = 15, hanger = 10, mine = 6, timber = 4, comet = 4 }.get(k, 2)
	r.lay(Track.Head.new(512 - n / 2, 513, up, 0), list, false)
	r.built = true
	r.job = ""
	var v := RideView.new()
	v.fake = true
	var m2 := mats.duplicate()
	m2.land_at = func(_x: float, _z: float) -> float: return 0.0
	spot.add_child(v)
	v.setup(r, m2)
	var c := v.cars
	var total: float = r.line.length
	var top: float = total * { looper = 0.36, flume = 0.62, plunge = 0.66, tubes = 0.66, comet = 0.86, rapids = 0.5, karts = 0.6, mouse = 0.6 }.get(k, 0.88)
	_move = func() -> void:
		var cars: int = r.def.cars
		var seats: Array = c.car.seats
		var spare: int = 1 if c.car.get("empty_lead", false) else 0
		for i in c.lead.instance_count: c.lead.set_instance_transform(i, RideView.AWAY)
		c.riders.visible_instance_count = -1
		for i in cars:
			var s: float = top - i * float(r.def.gap)
			var x: Transform3D = c.place(s) if s > 0.0 else RideView.AWAY
			if i == 0: c.lead.set_instance_transform(0, x)
			else: c.rest.set_instance_transform(i - 1, x)
			for j in seats.size():
				c.riders.set_instance_transform(i * seats.size() + j, x * (seats[j] as Transform3D) if i >= spare and s > 0.0 else RideView.AWAY)
				c.riders.set_instance_custom_data(i * seats.size() + j, Doll.dress((i * 5 + j) * 7919 + 13, 1.0 if k == "looper" else 0.0))
	return { looper = Vector3(3.6, 3.6, 1.2), flume = Vector3(3.0, 2.6, 1.0), tubes = Vector3(3.0, 2.6, 1.0), plunge = Vector3(3.0, 2.8, 1.4), comet = Vector3(2.2, 4.0, 1.0), hanger = Vector3(3.0, 2.0, 1.0), rapids = Vector3(3.0, 0.8, 1.6) }.get(k, Vector3(3.0, 1.5, 1.0))

func _prop(k: String) -> Vector3:
	var s: Dictionary = Catalog.SCENERY[k]
	var kit: Kit = Props.furniture({ bench = 1, bin = 2, lamp = 4, planter = 8, speaker = 16 }[k], false) if s.on == "path" else Props.make(k)
	_show(kit)
	var box: AABB = kit.mesh().get_aabb()
	(spot.get_child(0) as Node3D).position -= Vector3(box.get_center().x, box.position.y, box.get_center().z)
	return Vector3(maxf(0.3, box.size.x), box.size.y, maxf(0.3, box.size.z))

func _path(s: Dictionary) -> Vector3:
	var k := Kit.new()
	k.paint(s.col, s.pat).box(Vector3(0, 0, 0), Vector3(1.9, 0.16, 1.9))
	_show(k)
	return Vector3(2, 0.2, 2)

func _gate() -> Vector3:
	var k := Kit.new()
	Gate.build(k, 3, "PARK")
	_show(k)
	var m := spot.get_child(0) as MeshInstance3D
	var box: AABB = m.mesh.get_aabb()
	m.position -= Vector3(0, box.position.y, 0)
	return Vector3(2.6, 2.2, 0.8)
