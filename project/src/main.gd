extends Node
## Starts the game. For development it can also show the model gallery, bake the catalogue pictures, or photograph the demo park.

func _ready() -> void:
	var opts := {}
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		opts[p[0]] = p[1] if p.size() > 1 else "1"
	Prof.on = opts.has("prof")
	if opts.has("gallery"): add_child(_tool("gallery").new(opts))
	elif opts.has("bake"): add_child(_tool("bake").new())
	elif opts.has("world"): add_child(_tool("shot").new().setup(opts))
	elif opts.has("see"): add_child(_tool("see").new().setup(opts))
	else: add_child(Game.new().setup(opts))
func _tool(k: String) -> GDScript: return load("res://src/dev_%s.gd" % k) # by name, so that nobody who only plays has to wait until they are read
