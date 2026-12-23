extends Node
## Starts the game. For development it can also show the model gallery, bake the catalogue pictures, or photograph the demo park.

func _ready() -> void:
	var opts := {}
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		opts[p[0]] = p[1] if p.size() > 1 else "1"
	Prof.on = opts.has("prof")
	if opts.has("gallery"): add_child(Gallery.new(opts))
	elif opts.has("bake"): add_child(Bake.new())
	elif opts.has("world"): add_child(DevShot.new().setup(opts))
	elif opts.has("see"): add_child(DevSee.new().setup(opts))
	else: add_child(Game.new().setup(opts))
