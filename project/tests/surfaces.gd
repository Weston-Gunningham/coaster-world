extends SceneTree
## Packs what tools/surfaces.mjs has drawn small enough for the game: node tools/surfaces.mjs shots/surfaces && ./t.sh surfaces 60
const HOW := { heights = 0.72, leaves = 0.8, noises = 0.86 } # how much of the picture is kept
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var from := ProjectSettings.globalize_path("res://").path_join("../shots/surfaces" if args.is_empty() else args[0])
	for n: String in HOW:
		var im := Image.load_from_file(from.path_join(n + ".png"))
		if n == "heights": im.convert(Image.FORMAT_L8)
		var b := im.save_webp_to_buffer(true, HOW[n])
		var f := FileAccess.open("res://art/%s.pic" % n, FileAccess.WRITE)
		f.store_buffer(b)
		f.close()
		print("%s %d x %d, %d bytes" % [n, im.get_width(), im.get_height(), b.size()])
	quit()
