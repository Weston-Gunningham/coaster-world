class_name DevShot
extends Node
## Takes pictures of the demo park without the menus: ./shot.sh name run=130 zoom=3
var view := View.new(); var world := WorldView.new(); var co := Company.new(); var frame := 0; var opts := {}; var ran := 0.0
func setup(o: Dictionary) -> DevShot:
	opts = o
	return self
func _ready() -> void:
	co.begin("Demo", true, 7); Demo.run(co); var p := co.park()
	for i in int(float(opts.get("run", "120")) * 30): p.step(1.0 / 30.0)
	if opts.has("clock"): p.clock = float(opts.clock)
	add_child(view); add_child(view.screen); view.resize(get_window().size, int(opts.get("px", "2"))); view.world.add_child(world); world.setup(view); world.attach(p)
	view.zoom = int(opts.get("zoom", "3")); view.tile = View.ZOOMS[view.zoom]; view.quarter = int(opts.get("turn", "0")); view.yaw = 45 + 90 * view.quarter; view.focus += Vector3(float(opts.get("dx", "0")), 0, float(opts.get("dz", "-8")))
func _process(dt: float) -> void:
	Prof.start(); var t := Time.get_ticks_usec(); co.park().step(dt); var t1 := Time.get_ticks_usec(); Prof.lap("park"); world.frame(dt); view.step(dt); Prof.lap("camera"); ran += dt
	if world.ready_ >= 1.0: frame += 1
	if frame == 40 and opts.has("shot"): _shoot.call_deferred()
	if frame == 39: print("step ", t1 - t, " us, view ", Time.get_ticks_usec() - t1, " us, loaded after ", ran)
func _shoot() -> void:
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://../shots/%s.png" % opts.shot); print("draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " fps ", Engine.get_frames_per_second()); get_tree().quit()
