class_name Save
extends RefCounted
## Parks kept on this device, and the player's settings. A park file is "CWLD", a version byte, then the packed company.

static var DIR := "user://parks"   # tests use a folder of their own
static var OPTIONS := "user://options.json"
const MARK := "CWLD"

static func to_bytes(co: Company) -> PackedByteArray:
	var b := MARK.to_ascii_buffer()
	b.append(1)
	b.append_array(var_to_bytes(co.pack()).compress(FileAccess.COMPRESSION_DEFLATE))
	return b
## Nothing when the bytes are not a park.
static func from_bytes(b: PackedByteArray) -> Dictionary:
	if b.size() < 20 or b.size() > 12000000 or b.slice(0, 4).get_string_from_ascii() != MARK: return {}
	var raw := b.slice(5).decompress_dynamic(120000000, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty(): return {}
	var v: Variant = bytes_to_var(raw)
	if not v is Dictionary or not v.has("parks") or not v.has("here") or not v.parks.has(v.here): return {}
	return v

static func about(co: Company, extra := {}) -> Dictionary:
	var a := { title = co.title, rank = co.rank, parks = co.parks.size(), cash = roundi(co.cash), free = co.free, saved = co.now(), guests = co.guests_all() }
	a.merge(extra, true)
	return a
static func put(id: String, b: PackedByteArray, info: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	# write beside the old one first, so a crash half way never costs a park
	var f := FileAccess.open("%s/%s.new" % [DIR, id], FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(b)
	f.close()
	var d := DirAccess.open(DIR)
	if d.file_exists(id + ".park"): d.rename(id + ".park", id + ".old")
	if d.rename(id + ".new", id + ".park") != OK: return false
	var l := _index()
	var was: Dictionary = l.get(id, {})
	was.merge(info, true)
	l[id] = was
	_keep(l)
	return true
static func read(id: String) -> Dictionary:
	for end in [".park", ".old", ".new"]:
		var p := "%s/%s%s" % [DIR, id, end]
		if not FileAccess.file_exists(p): continue
		var o := from_bytes(FileAccess.get_file_as_bytes(p))
		if not o.is_empty(): return o
	return {}
## What there is, newest first: [{ id, title, rank, parks, cash, saved, code }]
static func list() -> Array:
	var o := []
	var l := _index()
	for id in l:
		if FileAccess.file_exists("%s/%s.park" % [DIR, id]) or FileAccess.file_exists("%s/%s.old" % [DIR, id]):
			var q: Dictionary = l[id].duplicate()
			q.id = id
			o.append(q)
	o.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("saved", 0)) > float(b.get("saved", 0)))
	return o
static func info(id: String) -> Dictionary: return _index().get(id, {})
static func note(id: String, more: Dictionary) -> void:
	var l := _index()
	if not l.has(id): return
	l[id].merge(more, true)
	_keep(l)
static func drop(id: String) -> void:
	var d := DirAccess.open(DIR)
	if d == null: return
	for end in [".park", ".old", ".new"]: if d.file_exists(id + end): d.remove(id + end)
	var l := _index()
	l.erase(id)
	_keep(l)
static func fresh() -> String: return "%x%04x" % [int(Time.get_unix_time_from_system()), randi() % 65536]
static func _index() -> Dictionary:
	var p := DIR + "/index.json"
	if not FileAccess.file_exists(p): return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return v if v is Dictionary else {}
static func _keep(l: Dictionary) -> void:
	var f := FileAccess.open(DIR + "/index.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(l))

static func options() -> Dictionary:
	if not FileAccess.file_exists(OPTIONS): return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(OPTIONS))
	return v if v is Dictionary else {}
static func keep_options(o: Dictionary) -> void:
	var f := FileAccess.open(OPTIONS, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(o))
