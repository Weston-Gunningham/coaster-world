class_name Gallery
extends Node
## Lays models out on a table and takes a picture: ./shot.sh name gallery=props|shops|flat|cars|track [only=key] [zoom=5] [turn=0] [t=0.4] [list="stn stn ..."] [seq=4]
var view := View.new(); var o := {}; var frame := 0; var mats := {}; var rides: Array[RideView] = []; var t := 0.0
func _init(opts: Dictionary) -> void: o = opts
func _ready() -> void:
	mats = WorldView.materials("meadow"); var B: Dictionary = Biome.ALL.meadow
	add_child(view); add_child(view.screen); view.resize(get_window().size, int(o.get("px", "2"))); view.zoom = int(o.get("zoom", "5")); view.tile = View.ZOOMS[view.zoom]; view.quarter = int(o.get("turn", "0")); view.yaw = 45 + 90 * view.quarter; view.sun.light_color = Color(B.sun)
	RenderingServer.global_shader_parameter_set("sky_tint", _v(Color(B.amb)) * 0.62); RenderingServer.global_shader_parameter_set("ground_tint", _v(Color(B.amb2)) * 0.42); RenderingServer.global_shader_parameter_set("night", float(o.get("night", "0")))
	var g := Kit.new(); g.paint(B.grass, 22).quad(Vector3(206, 0, 306), Vector3(306, 0, 306), Vector3(306, 0, 206), Vector3(206, 0, 206)); _show(g, Vector3.ZERO); view.focus = Vector3(256, 0.4, 256); t = float(o.get("t", "0.4"))
	var kits := []; var gap := 1.35; var only: String = o.get("only", "")
	match o.gallery:
		"props":
			for q in Catalog.SCENERY: if not Catalog.SCENERY[q].has("plant") and Catalog.SCENERY[q].set != "path" and (only == "" or only == q): kits.append(Props.make(q))
			for b in [1, 2, 4, 8, 16]: if only == "": kits.append(Props.furniture(b, false))
		"shops":
			for q in Catalog.SHOPS: var r := Ride.new().setup(q); kits.append(Shops.make(q, r.cols, int(o.get("level", "1"))))
			gap = 1.6
		"flat":
			var keys: Array = Array(only.split(",")) if only != "" else Catalog.RIDES.keys(); var n := ceili(sqrt(keys.size() * 1.0)); var i := 0
			for q in keys: _ride(q, Vector2i(256 + int((i % n - (n - 1) * 0.5) * 7), 256 + int((i / n - (n - 1) * 0.5) * 6))); i += 1
		"track":
			var r := Ride.new().setup(only); r.lay(Track.Head.new(int(o.get("sx", "500")), int(o.get("sz", "515")), 2, 0), Track.words(o.list), o.has("flip")); r.built = true; r.job = ""; r.id = 1; r.trains = int(o.get("trains", "2")); print(only, " closed ", r.line.closed, " ok ", r.result.get("ok"), " ", r.result.get("why", ""), " time ", r.result.get("time")); var ms := Time.get_ticks_msec(); var v := RideView.new(); v.fake = true; view.world.add_child(v); mats.ground_none = 1; v.setup(r, mats); rides.append(v); print("built in ", Time.get_ticks_msec() - ms, " ms, corners ", v.base.mesh.surface_get_array_len(0)); view.focus = Vector3(float(o.get("fx", "256")), 1, float(o.get("fz", "258")))
		"looks":
			var keys: Array = Array(only.split(",")) if only != "" else Catalog.TRACKS.keys(); var i := 0; var across := int(o.get("across", "4"))
			for q in keys:
				var r := Ride.new().setup(q); var way := int(o.get("way", "0")); r.lay(Track.Head.new((256 + (i % across - 2) * int(o.get("gx", "8"))) * 2, (256 + (i / across - 1) * int(o.get("gz", "7"))) * 2 + 1, int(o.get("y", "2")), way), Track.words(o.get("list", "stn stn stn u01+ u11+ u10+ l1 st d01 d11 d10 l1 brk st st")), false); r.built = true; r.job = ""; r.id = 1 + i; i += 1
				var v := RideView.new(); v.fake = true; view.world.add_child(v); v.setup(r, mats); rides.append(v)
		"cars":
			for q in Catalog.TRACKS:
				var r := Ride.new().setup(q); var c := Cars.make(r.def.car, r.cols)
				for m in ([c.lead, c.rest] if r.def.cars > 1 else [c.lead]): var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mats.solid; kits.append([mi, c.seats, m == c.lead and c.get("empty_lead", false)])
			var n := ceili(sqrt(kits.size() * 1.0)); var i := 0
			for q in kits:
				var p := Vector3(256 + (i % n - (n - 1) * 0.5) * 1.5, 0.1 if i != 11 and i != 12 else 0.8, 256 + (i / n - (n - 1) * 0.5) * 1.3); q[0].position = p; view.world.add_child(q[0]); i += 1
				if not q[2]:
					var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = Doll.mesh(); mm.instance_count = q[1].size(); var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats.rider; mi.position = p; view.world.add_child(mi)
					for j in q[1].size(): mm.set_instance_color(j, Color.WHITE); mm.set_instance_transform(j, q[1][j]); mm.set_instance_custom_data(j, Doll.dress((i * 31 + j) * 7919, float(j % 2)))
			kits = []
	var n := ceili(sqrt(maxi(1, kits.size()) * 1.0)); var i := 0
	for k in kits: _show(k, Vector3(256 + (i % n - (n - 1) * 0.5) * gap, 0, 256 + (i / n - (n - 1) * 0.5) * gap)); i += 1
static func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)
func _show(k: Kit, p: Vector3) -> MeshInstance3D: var m := MeshInstance3D.new(); m.mesh = k.mesh(); m.material_override = mats.solid; m.position = p; view.world.add_child(m); return m
func _ride(q: String, p: Vector2i) -> void:
	var r := Ride.new().setup(q); r.place(p.x - int(r.def.w) / 2, p.y - int(r.def.d) / 2, 0, 1); r.built = true; r.job = ""; var v := RideView.new(); v.fake = true
	if o.has("job"): r.job = "new"; r.from_t = 0; r.done_t = 1
	view.world.add_child(v); v.setup(r, mats); rides.append(v)
func _process(dt: float) -> void:
	view.step(dt); frame += 1
	for v in rides: v.frame(t * (float(v.r.def.run) if v.r.sort == "ride" else float(v.r.result.get("time", 1))), float(o.get("job", "0")))
	if frame == 8:
		var seq := int(o.get("seq", "1")); var shots: Array[Image] = []
		for i in seq:
			await RenderingServer.frame_post_draw; shots.append(get_viewport().get_texture().get_image()); t += 0.9 / maxi(1, seq); await get_tree().process_frame; await get_tree().process_frame
		var w := shots[0].get_width(); var h := shots[0].get_height(); var cols := 1 if seq == 1 else 2; var out := Image.create(w * cols, h * ceili(float(seq) / cols), false, shots[0].get_format())
		for i in seq: out.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i(i % cols * w, i / cols * h))
		out.save_png("res://../shots/%s.png" % o.shot); print("draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)); get_tree().quit()
