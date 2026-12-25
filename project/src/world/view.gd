class_name View
extends Node
## The camera. The world is drawn flat-on from a fixed height into a small picture, then blown up in whole pixels.

const PITCH := deg_to_rad(30.0)
const ZOOMS := [10.0, 16.0, 24.0, 32.0, 48.0, 64.0, 96.0]   # width of one tile in small pixels
var vp := SubViewport.new()
var screen := TextureRect.new()
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var edge := MeshInstance3D.new()
var world := Node3D.new()
var px := 2                 # screen pixels for each small pixel
var win := Vector2(1280, 720)
var focus := Vector3(Land.N * 0.5, 4.0, Land.N * 0.5)
var zoom := 3
var tile := 32.0            # eases towards ZOOMS[zoom]
var quarter := 0            # which way we look, 0..3
var yaw := 45.0
var real: Real = null       # and see it all as if we were there
var scale := 0.0            # then so big is the picture, measured by the window
var shake := 0.0
var _edge_mat: ShaderMaterial
var _stood := []           # where the camera was when it was last put in its place

func _init() -> void:
	vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_DISABLED; vp.handle_input_locally = false; vp.positional_shadow_atlas_size = 0
	vp.gui_disable_input = true
	add_child(vp); vp.add_child(world); vp.add_child(cam); vp.add_child(sun)
	env.background_mode = Environment.BG_COLOR; env.background_color = Color("#9fdcee"); env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_HEIGHT; cam.current = true
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_fade_start = 1.0; sun.shadow_bias = 0.03; sun.shadow_normal_bias = 0.6; sun.shadow_blur = 0.0; sun.light_angular_distance = 0.0
	var q := QuadMesh.new(); q.size = Vector2(2, 2); q.flip_faces = true; edge.mesh = q; edge.extra_cull_margin = 16384.0; edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_edge_mat = ShaderMaterial.new(); _edge_mat.shader = Paints.of("edges"); _edge_mat.render_priority = 120; edge.material_override = _edge_mat
	cam.add_child(edge)
	screen.texture = vp.get_texture(); screen.stretch_mode = TextureRect.STRETCH_SCALE; screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; screen.mouse_filter = Control.MOUSE_FILTER_IGNORE; screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new(); m.shader = Paints.of("palette"); m.set_shader_parameter("lut", load("res://art/palette.png")); screen.material = m

func resize(size: Vector2, pixel: int) -> void:
	win = size; px = maxi(1, pixel)
	if scale > 0.0:
		vp.size = Vector2i((size * scale).ceil())
		screen.size = size
		screen.position = Vector2.ZERO
		return
	vp.size = Vector2i(ceili(size.x / px) + 2, ceili(size.y / px) + 2); screen.size = Vector2(vp.size) * px

func basis_now() -> Basis: return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -PITCH)

func step(dt: float) -> void:
	var want := 45.0 + quarter * 90.0; var d := wrapf(want - yaw, -180.0, 180.0)
	yaw = want if absf(d) < 0.4 else yaw + d * minf(1.0, dt * 12.0)
	var z: float = ZOOMS[zoom]; tile = z if absf(z - tile) < 0.25 else lerpf(tile, z, minf(1.0, dt * 14.0))
	RenderingServer.global_shader_parameter_set("clock", fmod(Time.get_ticks_msec() / 1000.0, 3600.0))
	if real:
		_stood = []
		real.aim(dt)
		return
	var at := [focus, tile, yaw, vp.size, win, px]
	if at == _stood and shake <= 0.0: return
	_stood = at if shake <= 0.0 else []
	var b := basis_now(); var ppu := tile / sqrt(2.0); var size := vp.size.y / ppu
	var deep := 0.866 * size; var dist := deep + 24.0
	var a := focus.dot(b.x) * ppu; var c := focus.dot(b.y) * ppu; var ra := roundf(a); var rc := roundf(c)
	if vp.size.x % 2: ra += 0.5
	if vp.size.y % 2: rc += 0.5
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = size; cam.near = 1.0; cam.far = dist + deep + 14.0
	cam.transform = Transform3D(b, b.x * (ra / ppu) + b.y * (rc / ppu) + b.z * (focus.dot(b.z) + dist))
	var off := Vector2(a - ra, -(c - rc)); if shake > 0.0: off += Vector2(randf() - 0.5, randf() - 0.5) * shake * 6.0; shake = maxf(0.0, shake - dt * 2.0)
	screen.position = ((Vector2(win) - screen.size) * 0.5 - off * px).round()
	_edge_mat.set_shader_parameter("span", cam.far - cam.near)
	sun.directional_shadow_max_distance = cam.far
	_aim_sun(deg_to_rad(yaw))

func _aim_sun(y: float) -> void:
	var back := Vector3(sin(y), 0, cos(y)); var right := Vector3(cos(y), 0, -sin(y)); var lf := (back - right).normalized(); var rf := (back + right).normalized()
	var l := (lf * 0.70 + rf * 0.12 + Vector3.UP * 0.86).normalized(); sun.transform = Transform3D(Basis.looking_at(-l, Vector3.UP), Vector3.ZERO)

func small(p: Vector2) -> Vector2: return (p - screen.position) / px
func ray(p: Vector2) -> Array: var s := small(p); return [cam.project_ray_origin(s), cam.project_ray_normal(s)]
func to_screen(p: Vector3) -> Vector2: return cam.unproject_position(p) * px + screen.position

## Slides the ground under the finger.
func pan(by: Vector2) -> void:
	var b := basis_now(); var ppu := tile / sqrt(2.0) * px; var fwd := Vector3(b.z.x, 0, b.z.z).normalized()
	focus -= b.x * (by.x / ppu) + fwd * (by.y / ppu / sin(PITCH)); _hold()

## Where to look so that p stands so many pixels above the middle of the window.
func above(p: Vector3, up: float) -> Vector3:
	var b := basis_now()
	return p + Vector3(b.z.x, 0, b.z.z).normalized() * (up / (tile / sqrt(2.0) * px) / sin(PITCH))
func _hold() -> void: focus.x = clampf(focus.x, 0, Land.N); focus.z = clampf(focus.z, 0, Land.N)
