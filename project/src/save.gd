class_name Save
extends RefCounted
## Parks kept on this device, and the player's settings. A park file is "CWLD", a version byte, then the packed company.

static var DIR := "user://parks"   # tests use a folder of their own
static var OPTIONS := "user://options.json"
const MARK := "CWLD"

static func to_bytes(co: Company) -> PackedByteArray: return seal(co.pack())
static func seal(o: Dictionary) -> PackedByteArray:
	var b := MARK.to_ascii_buffer()
	b.append(1)
	b.append_array(var_to_bytes(o).compress(FileAccess.COMPRESSION_DEFLATE))
	return b
## Nothing when the bytes are not a park.
static func from_bytes(b: PackedByteArray) -> Dictionary:
	if b.size() < 20 or b.size() > 12000000 or b.slice(0, 4).get_string_from_ascii() != MARK: return {}
	var raw := b.slice(5).decompress_dynamic(120000000, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty(): return {}
	var v: Variant = bytes_to_var(raw)
	if not v is Dictionary or not v.has("parks") or not v.has("here") or not v.parks.has(v.here): return {}
	return v

## What the list says about a park: from the company that is open, or from a packed one.
static func entry(o: Dictionary) -> Dictionary: return { title = str(o.title), rank = int(o.rank), parks = o.parks.size(), cash = roundi(float(o.cash)), free = bool(o.free), saved = float(o.saved) }
static func about(co: Company, extra := {}) -> Dictionary:
	var a := { title = co.title, rank = co.rank, parks = co.parks.size(), cash = roundi(co.cash), free = co.free, saved = co.now(), guests = co.guests_all() }
	a.merge(extra, true)
	return a
## False when the disk did not take it. The park is then as it was before.
static func put(id: String, b: PackedByteArray, info: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	# write beside the old one first, so neither a crash half way nor a full disk ever costs a park
	var p := "%s/%s" % [DIR, id]
	var f := FileAccess.open(p + ".new", FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(b)
	f.close()
	if FileAccess.get_file_as_bytes(p + ".new") != b: return false
	if FileAccess.file_exists(p + ".park"): _move(p + ".park", p + ".old")
	_move(p + ".new", p + ".park")
	var l := _index()
	var was: Dictionary = l.get(id, {})
	was.merge(info, true)
	l[id] = was
	_keep(l)
	return true
## On Windows another program may hold a file for a moment, for example to look for viruses in it. If it does so for longer, the new file keeps its name and still counts: read() looks there first.
static func _move(from: String, to: String) -> void:
	for ms in [10, 20, 0]:
		if DirAccess.rename_absolute(from, to) == OK: return
		OS.delay_msec(ms)
static func read(id: String) -> Dictionary: return from_bytes(file(id))
## The newest file of a park that can be read, as it is.
static func file(id: String) -> PackedByteArray:
	for end in [".new", ".park", ".old"]:
		var p := "%s/%s%s" % [DIR, id, end]
		var b := FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else PackedByteArray()
		if not from_bytes(b).is_empty(): return b
	return PackedByteArray()
## What there is, newest first: [{ id, title, rank, parks, cash, saved, code }]
static func list() -> Array:
	var o := []
	var l := _index()
	for id in l:
		if [".park", ".old", ".new"].any(func(end: String) -> bool: return FileAccess.file_exists("%s/%s%s" % [DIR, id, end])):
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
	var w := _page()
	if w: w.cwKeep(id, "") # or it would be back at the next start
	var d := DirAccess.open(DIR)
	if d == null: return
	for end in [".park", ".old", ".new", ".did"]: if d.file_exists(id + end): d.remove(id + end)
	var l := _index()
	l.erase(id)
	_keep(l)
## A second park beside the others, which belongs to nobody but this device. Returns its name, or "" when the disk is full.
static func aside(o: Dictionary, word := "copy", id := fresh(), more := {}) -> String:
	var used := list().filter(func(q: Dictionary) -> bool: return q.id != id).map(func(q: Dictionary) -> String: return str(q.title))
	var end := " (%s)" % word
	var i := 2
	while UiText.clean(str(o.title), 28 - end.length()) + end in used:
		end = " (%s %d)" % [word, i]
		i += 1
	o.title = UiText.clean(str(o.title), 28 - end.length()) + end
	var b := seal(o)
	var about_ := entry(o)
	about_.merge(more, true)
	if not put(id, b, about_): return ""
	leave(id, b, about_)
	return o.title
## What this device has done lately in a shared park, in case a copy turns up that lacks it. See Net._redo().
static func keep_deeds(id: String, b: PackedByteArray) -> void:
	var f := FileAccess.open("%s/%s.did" % [DIR, id], FileAccess.WRITE)
	if f: f.store_buffer(b)
static func deeds(id: String) -> Array:
	var p := "%s/%s.did" % [DIR, id]
	var raw := FileAccess.get_file_as_bytes(p).decompress_dynamic(20000000, FileAccess.COMPRESSION_DEFLATE) if FileAccess.file_exists(p) else PackedByteArray()
	var v: Variant = bytes_to_var(raw) if not raw.is_empty() else null
	return v if v is Array else []
static func fresh() -> String: return "%x%04x" % [int(Time.get_unix_time_from_system()), randi() % 65536]
## The list of all parks. If it is missing or damaged, the parks themselves tell what they are. Only their links are forgotten then.
static func _index() -> Dictionary:
	for n in ["/index.new", "/index.json"]:
		var j := JSON.new()
		if FileAccess.file_exists(DIR + n) and j.parse(FileAccess.get_file_as_string(DIR + n)) == OK and j.data is Dictionary: return j.data
	var l := {}
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			var id := f.get_basename()
			var o := read(id) if f.get_extension() in ["park", "old", "new"] and not l.has(id) else {}
			if not o.is_empty(): l[id] = entry(o)
	if not l.is_empty(): _keep(l)
	return l
static func _keep(l: Dictionary) -> void: # like a park: neither a crash half way nor a full disk ever costs the list
	var t := JSON.stringify(l)
	var f := FileAccess.open(DIR + "/index.new", FileAccess.WRITE)
	if f == null: return
	f.store_string(t)
	f.close()
	if FileAccess.get_file_as_string(DIR + "/index.new") == t: _move(DIR + "/index.new", DIR + "/index.json")

# ---- the last moment
# A browser writes the game's files away only after its next picture. A page that is closed or loaded again has none, and a phone throws away pages that nobody looks at. So whoever
# leaves also puts the park into the page's own small store, which keeps it at once. What is newer there than the files, or missing among them, goes into them at the next start.
static func leave(id: String, b: PackedByteArray, about_: Dictionary, did := PackedByteArray()) -> void:
	var w := _page()
	if w: w.cwKeep(id, JSON.stringify({ id = id, info = about_, data = _words(b), did = _words(did) }))
static func _words(b: PackedByteArray) -> String: return "" if b.is_empty() else Marshalls.raw_to_base64(b) # the engine complains about nothing
static var both := PackedStringArray() # what second versions are called that pick_up() had to keep. The first screen tells
static func pick_up_all() -> void:
	var w := _page()
	var l: Variant = JSON.parse_string(str(w.cwKept())) if w else []
	for t in l if l is Array else []:
		var j := JSON.new()
		if j.parse(str(t)) == OK and j.data is Dictionary: pick_up(j.data)
## True when there was something newer.
static func pick_up(q: Dictionary) -> bool:
	if not q.get("info") is Dictionary or not str(q.get("id", "")).is_valid_filename(): return false
	var was := info(q.id)
	var by := "turn" if was.has("turn") else "saved" # the clock of a device can be set back, so every save has a number. Parks from before that have none
	var early: bool = not was.is_empty() and not was.has("turn") and q.info.has("turn") # the files are from before the numbers, and the copy is not
	if not early and float(q.info.get(by, 0)) <= float(was.get(by, 0)): return false
	var b := Marshalls.base64_to_raw(str(q.get("data", "")))
	var o := from_bytes(b)
	if o.is_empty(): return false
	if early and absf(float(q.info.get("first", 0)) - float(was.get("saved", 0))) > 0.01: # and it did not begin with these files
		var place := _apart(q, o, float(was.get("saved", 0)))
		if place != "free": return place == "kept"
	if not put(q.id, b, q.info): return false
	if str(q.get("did", "")) != "": keep_deeds(q.id, Marshalls.base64_to_raw(str(q.did)))
	return true
## A page that was opened before saves had numbers knows nothing of other tabs. It went on from an older park and has saved that over this one. Neither holds the other, so both stay, and
## the one that was played longer gets the place of the park. Such a page may do it again: then its version takes the place of the one that it left the last time.
## "free" when the copy may go to its place, "kept" when it stands beside the park, "full" when there was no room for a second one.
static func _apart(q: Dictionary, o: Dictionary, saved: float) -> String:
	var old := read(q.id)
	if old.is_empty(): return "free"
	var beside := str(q.id) + "b"
	if info(beside).has("turn"): beside = fresh() # somebody has gone on with that one
	var longer := float(old.get("played", 0)) > float(o.get("played", 0))
	var second := o if longer else old
	var name_ := aside(second, "other tab", beside, { saved = minf(float(second.saved), (saved if longer else float(q.info.get("saved", 0))) - 1.0) }) # "Continue" takes the newest
	if name_ == "": return "full"
	both.append(name_)
	if longer: note(q.id, { turn = int(q.info.turn) + 1, first = saved })
	return "kept" if longer else "free"
## False in a browser's tab after the game was opened in another one. That one may be further on by now, so nothing may be written here any more. See shell.html.
static func mine() -> bool:
	var w := _page()
	return w == null or bool(w.cwMine())
static func _page() -> JavaScriptObject: return JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null

static func options() -> Dictionary:
	if not FileAccess.file_exists(OPTIONS): return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(OPTIONS))
	return v if v is Dictionary else {}
static func keep_options(o: Dictionary) -> void:
	var f := FileAccess.open(OPTIONS, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(o))
