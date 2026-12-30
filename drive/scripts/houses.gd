extends RefCounted
## The houses that are built again (Adrian: "the ruined house is demolished, then built from nothing... when they are done the map must look exactly as it does
## now"): tools/houses.py's patches, laid into a square's picture as it is read. Nothing more is drawn for it. key I: the nearest one's next stage.

const STAGES := ["a ruin", "cleared, its foundation laid", "its walls and roof up", "finished"]
const HIGH := [0.7, 0.12, 1.0, 1.0]      # how high it stands then, of its whole height (for the walking machine)
const NEAR := 32.0                       # m from the machine to a house it can build

var wide: RefCounted                     # wide.gd
var all := []                            # [{name, at, homes, stage}]
var patches := {}                        # Vector2i: a square's [{of, stage, at, file}]
var turned := {}                         # Vector2i: how often its picture has changed
var whole := {}                          # a house of spider.gd: its whole height
var spider: RefCounted


func _init(w: RefCounted, dir: String) -> void:
	wide = w
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "/h/houses.json")) if FileAccess.file_exists(dir + "/h/houses.json") else null
	if js == null: return
	for h: Dictionary in js.houses: all.append({"name": h.name, "at": Vector2(h.at[0], h.at[1]), "homes": h.homes, "stage": 3})
	for p: Dictionary in js.patches:
		var k := Vector2i(int(p.square[0]), int(p.square[1]))
		if not patches.has(k): patches[k] = []
		patches[k].append({"of": p.of, "stage": int(p.stage), "at": Vector2i(int(p.at[0]), int(p.at[1])), "file": "%s/h/%s" % [dir, p.file]})


## the patches laid into a square just read (on another thread): its picture, what stands in it
func lay(k: Vector2i, pic: Image, hide: Image) -> void:
	for p: Dictionary in patches.get(k, []):
		var s := 0                                           # (between two: as the one further on; a fence stands with the first of them finished)
		for h in p.of: s = maxi(s, all[int(h)].stage)
		if p.stage != s: continue
		var im := Image.new()
		im.load_webp_from_buffer(FileAccess.get_file_as_bytes(p.file + ".webp"))
		im.convert(Image.FORMAT_RGBA8)
		var f := pic.get_width() / 768.0
		if f != 1.0: im.resize(int(im.get_width() * f), int(im.get_height() * f), Image.INTERPOLATE_CUBIC)
		pic.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(Vector2(p.at) * f))
		if hide == null: continue
		var h2 := Image.new()
		h2.load_png_from_buffer(FileAccess.get_file_as_bytes(p.file + ".png"))
		h2.convert(Image.FORMAT_RGBA8)
		var f2 := hide.get_width() / 384.0
		if f2 != 1.0: h2.resize(int(h2.get_width() * f2), int(h2.get_height() * f2), Image.INTERPOLATE_NEAREST)
		var only := h2.duplicate() as Image
		only.convert(Image.FORMAT_R8)
		hide.blit_rect_mask(only, h2, Rect2i(Vector2i.ZERO, h2.get_size()), Vector2i(Vector2(p.at) / 2.0 * f2))


func put(i: int, stage: int) -> void:
	if all[i].stage == stage: return
	all[i].stage = stage
	if spider: _height(i)
	for k: Vector2i in patches:
		if patches[k].any(func(p: Dictionary) -> bool: return p.of.any(func(h: Variant) -> bool: return int(h) == i)):
			turned[k] = turned.get(k, 0) + 1
	wide.again()


func meet(s: RefCounted) -> void:        # the walking machine: how high they stand for it
	spider = s
	for i in all.size(): _height(i)


func _height(i: int) -> void:
	for h in all[i].homes:
		if not whole.has(h): whole[h] = spider.homes[int(h) * 6 + 5]
		spider.homes[int(h) * 6 + 5] = whole[h] * HIGH[all[i].stage]
	spider.need_at = -1.0


func ruin(on: bool) -> void:             # (G, with the roads)
	for i in all.size(): put(i, 0 if on else 3)


## the nearest house not yet finished, one stage on; what to tell of it
func build(p: Vector2) -> String:
	var best := -1
	var near := false
	for i in all.size():
		if p.distance_to(all[i].at) > NEAR: continue
		near = true
		if all[i].stage < 3 and (best < 0 or p.distance_to(all[i].at) < p.distance_to(all[best].at)): best = i
	if best < 0: return "The houses here are finished" if near else "No house to build here"
	put(best, all[best].stage + 1)
	return "This house: " + STAGES[all[best].stage]
