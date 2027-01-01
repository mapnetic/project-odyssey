extends RefCounted
## The houses that are built again (Adrian: "the ruined house is demolished, then built from nothing... when they are done the map must look exactly as it does
## now"; and before that: "should they not be more eaten by the vegetation, woods grown over the houses?"): tools/houses.py's patches, laid into a square's picture as it is read. Nothing more is drawn for it. key I: the nearest one's next stage;
## the woods over a ruin are cleared by the two round drones (balls.gd), and leave timber.

const STAGES := ["under the woods", "a ruin", "cleared, its foundation laid", "its walls and roof up", "finished"]
const HIGH := [1.3, 0.7, 0.12, 1.0, 1.0]      # how high it stands then, of its whole height (for the walking machine)
const NEAR := 32.0                       # m from the machine to a house it can build
const NEEDS := [0.0, 1.0, 1.25, 0.75, 0.0]      # t of materials from each stage to the next: a container builds a house

var wide: RefCounted                     # wide.gd
var all := []                            # [{name, at, homes, stage, wood}]
var patches := {}                        # Vector2i: a square's [{of, stage, at, file}]
var turned := {}                         # Vector2i: how often its picture has changed
var whole := {}                          # a house of spider.gd: its whole height
var timber := 0.0                        # m3, of all that was cleared
var spider: RefCounted
const DONE := 4


func _init(w: RefCounted, dir: String) -> void:
	wide = w
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "/h/houses.json")) if FileAccess.file_exists(dir + "/h/houses.json") else null
	if js == null: return
	for h: Dictionary in js.houses: all.append({"name": h.name, "at": Vector2(h.at[0], h.at[1]), "homes": h.homes, "stage": DONE, "got": 0.0, "wood": float(h.get("wood", 0.0))})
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
	all[i].got = 0.0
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
	timber = 0.0
	wide.fell.done()
	if spider: spider.balls.leave()
	for i in all.size(): put(i, 0 if on else DONE)


func cleared(i: int) -> void:            # (balls.gd: the woods over it are gone)
	wide.fell.done()
	if all[i].stage == 0: put(i, 1)      # (without its pictures: at once)
	if all[i].stage != 1: return
	timber += all[i].wood
	spider.rolls.tell("The woods are gone from it: %d m3 of timber, %d in all" % [roundi(all[i].wood), roundi(timber)])


## how much more it needs until it is finished, t
func needs(i: int) -> float:
	var t: float = -all[i].got
	for k in range(all[i].stage, DONE): t += NEEDS[k]
	return maxf(t, 0.0)


func give(i: int, t: float) -> void:     # (balls.gd: so much brought to it)
	all[i].got += t
	while all[i].stage in [1, 2, 3] and all[i].got >= NEEDS[all[i].stage] - 0.001:
		var more: float = all[i].got - NEEDS[all[i].stage]
		put(i, all[i].stage + 1)
		all[i].got = maxf(more, 0.0)
		spider.rolls.tell("This house: " + STAGES[all[i].stage])


## the nearest house not yet finished: its woods cleared, or built out of the container near it; what to tell of it
func build(p: Vector2) -> String:
	var best := -1
	var near := false
	for i in all.size():
		if p.distance_to(all[i].at) > NEAR: continue
		near = true
		if all[i].stage < DONE and (best < 0 or p.distance_to(all[i].at) < p.distance_to(all[best].at)): best = i
	if not wide.fell.now.is_empty() or not spider.balls.job.is_empty(): return "The drones are still at a house"
	if best < 0: return "The houses here are finished" if near else "No house to build here"
	if all[best].stage == 0: return spider.balls.cut(best)
	var box: Dictionary = spider.crates.near(all[best].at, spider.crates.SERVES)
	if box.is_empty(): return "It needs materials: set a container down near it (B)" if spider.crates.aboard().any(func(b: Dictionary) -> bool: return b.has > 0.0) else "It needs materials: a full container"
	spider.balls.build(best, box)
	return "The drones build this house: %.1f t more" % needs(best)
