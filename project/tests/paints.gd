extends SceneTree
## Has the graphics chip compile every shader, which only happens when something is drawn with it. Needs a window: ./chk.sh paints
func _init() -> void:
	var all := []
	for dir: String in ["res://shaders/", "res://shaders/real/"]:
		for f in DirAccess.get_files_at(dir): if f.ends_with(".gdshader"): all.append(dir + f)
	var vp := SubViewport.new()
	vp.size = Vector2i(200, 120)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 6)
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	vp.add_child(sun)
	var show := TextureRect.new()
	show.texture = vp.get_texture()
	root.add_child(show)
	var mesh := QuadMesh.new()
	var i := 0
	for f: String in all:
		var m := ShaderMaterial.new()
		m.shader = load(f)
		if m.shader.get_mode() == Shader.MODE_CANVAS_ITEM:
			var c := ColorRect.new()
			c.size = Vector2(20, 20)
			c.position = Vector2(i * 20 % 200, 140)
			c.material = m
			root.add_child(c)
		else:
			var at := Vector3(i % 8 - 3.5, i / 8 - 1.5, 0) * 0.8
			var a := MeshInstance3D.new()
			a.mesh = mesh
			a.material_override = m
			a.position = at
			vp.add_child(a)
			var b := MultiMeshInstance3D.new()
			b.multimesh = MultiMesh.new()
			b.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			b.multimesh.use_colors = true
			b.multimesh.use_custom_data = true
			b.multimesh.mesh = mesh
			b.multimesh.instance_count = 2
			for q in 2: b.multimesh.set_instance_transform(q, Transform3D(Basis.IDENTITY, at + Vector3(0.3, 0.3 * q, 0.1)))
			b.material_override = m
			vp.add_child(b)
		i += 1
	for way: int in [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS]:
		sun.directional_shadow_mode = way
		for q in 4: await process_frame
	print("painted with %d shaders" % all.size())
	quit()
