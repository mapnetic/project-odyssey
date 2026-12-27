extends Node3D
## Those in the car and what they can do: get out, walk, take, carry, pour, mend, enter the houses, search. Everything that
## changes the world goes through act(who, what, arg): plain words and numbers, so that a partner's can come over a network
## (solo now; Adrian, 25 Dec 2026: "note it down and go on", of playing it two in a car).

const Person := preload("res://scripts/person.gd")
const House := preload("res://scripts/house.gd")
const Station := preload("res://scripts/station.gd")
const Shape := preload("res://scripts/shape.gd")
const Motor := preload("res://scripts/motor.gd")
const TYRES := ["front left", "front right", "back left", "back right"]
const BOTTLE := 3.0                      # l of water
const CAN := 5.0                         # l of petrol
const NAMES := {"can": "the full can", "empty": "the empty can", "wheel": "the wheel", "bottle": "the water bottle"}
const NOTES := [
	"A note on the table: \"Gone on Nelu's bus. The key is under the flowerpot. Do not wait for us.\"",
	"A page from a notebook: \"They said three days. I took the photographs and left the rest.\"",
	"On the back of a calendar: \"Feed the hens if you pass. God bless you.\"",
	"A child's drawing: a car, a sun, and the sea in blue pencil.",
	"A shopping list: flour, oil, candles, candles, candles.",
	"A letter not sent: \"Mother, come down to Constanța. There is room. Do not be stubborn.\"",
	"A leaflet: \"EVACUATION. Assembly point: the school yard. One bag for each person.\"",
	"A road map with a line in red pencil, from Arad to the sea.",
]

var g: Node                              # drive.gd: the car, the place
var all := []
var me: Person                           # the one at this keyboard
var stops := {}
var houses := {}                         # those entered: index -> House
var near_home := -1                      # the house that is open in the picture
var open := 0.0
var station: Station = null
var bag := {"tape": 0, "kit": 0, "jar": 0, "note": 0}
var seed_ := 0
var person_mat: ShaderMaterial
var in_mat: ShaderMaterial               # things indoors: no sun on them
var blob: MeshInstance3D
var notes := []


func open_place(game: Node, dir: String, person_m: ShaderMaterial, in_m: ShaderMaterial) -> void:
	g = game
	person_mat = person_m
	in_mat = in_m
	in_mat.set_shader_parameter("indoor", 1.0)
	seed_ = g.motor.rng.randi() % 100000
	notes = range(NOTES.size())
	var js := FileAccess.get_file_as_string(dir + "/stops.json")
	stops = JSON.parse_string(js) if not js.is_empty() else {"houses": [], "station": null}
	me = join(Color(0.78, 0.60, 0.20))


func join(coat: Color) -> Person:
	var p := Person.new()
	p.seat = all.size()
	p.build(person_mat, coat)
	p.visible = false
	add_child(p)
	all.append(p)
	return p


func add_station(scan: Material) -> void:
	if not stops.station:
		return
	station = Station.new()
	station.open(stops.station, g.place, g._w, g.car_mat, scan, g.motor.rng)
	add_child(station)
	g.place.extra = station.boxes


func driver() -> Person:
	for p: Person in all:
		if p.seat == 0:
			return p
	return null


# --- where things are

func car_gap(p: Vector2) -> float:                           # m from the car's side
	var q: Vector2 = (p - g.pos).rotated(-g.yaw)
	var d := q.abs() - (g.half as Vector2) - Vector2(0.02, 0.02)
	return Vector2(maxf(d.x, 0), maxf(d.y, 0)).length() + minf(maxf(d.x, d.y), 0.0)


func at_door(p: Person) -> int:                              # the house whose door is before one
	if p.home >= 0:
		return p.home if p.pos.distance_to(houses[p.home].by_door()) < 0.95 else -1
	if not g.whole:                                          # (nobody goes in: Adrian, 27 Dec, "it is a pandemic")
		return -1
	var best := -1
	var least := 1.7
	for i in stops.houses.size():
		var d: float = p.pos.distance_to(Vector2(stops.houses[i].step[0], stops.houses[i].step[1]))
		if d < least:
			least = d
			best = i
	return best


func hold(p: Person, to: Vector2) -> Vector2:                # where p may stand
	if p.home >= 0:
		return houses[p.home].hold(to)
	for i in 3:
		var f: float = g.place.free_at(to) - 0.25
		if f < 0.0:
			to += g.place.away_at(to) * -f
	var q: Vector2 = (to - g.pos).rotated(-g.yaw)
	var h := Vector2(2.2, 0.82) + Vector2.ONE * Person.R
	if absf(q.x) < h.x and absf(q.y) < h.y:
		if h.x - absf(q.x) < h.y - absf(q.y): q.x = h.x * (1.0 if q.x >= 0 else -1.0)
		else: q.y = h.y * (1.0 if q.y >= 0 else -1.0)
		to = g.pos + q.rotated(g.yaw)
	return to


# --- F: out, in, through a door

func use(p: Person) -> void:
	if not p.doing.is_empty():
		return
	if p.seat >= 0:
		if g.vel.length() < 0.6:
			act(p, "out", 0)
		return
	var h := at_door(p)
	if p.home >= 0:
		if h >= 0:
			act(p, "leave", h)
	elif h >= 0 and car_gap(p.pos) > 0.8:
		act(p, "enter", h)
	elif car_gap(p.pos) < 1.1:
		if p.hands == "":
			act(p, "in", 0)
		else:
			p.say("Hands full: %s goes in the boot first." % NAMES[p.hands])
	elif h >= 0:
		act(p, "enter", h)


# --- what can be done here: [text, seconds, what, arg]; and what one sees

func ways(p: Person) -> Dictionary:
	var c := []
	var see := []
	var title := ""
	var m: Motor = g.motor
	var has: Dictionary = g.has
	if p.home >= 0:
		var h: House = houses[p.home]
		var i := h.near(p.pos)
		if i >= 0:
			title = "The " + h.boxes[i].name
			if h.boxes[i].searched: see.append("Searched.")
			else: c.append(["Search it", 2.2, "search", i])
		return {"title": title, "see": see, "do": c}
	var t: int = g.things.near(p.pos, 1.9)
	if t >= 0:
		var k: String = g.things.all[t].kind
		if k == "well":
			title = "A well"
			if p.hands == "bottle":
				if has.bottle < BOTTLE - 0.1: c.append(["Fill the bottle", 3.0, "well", t])
				else: see.append("The bottle is full.")
			else:
				see.append("Cold water. The bottle is in the boot.")
		else:
			title = "A petrol can" if k == "can" else "A wheel"
			if p.hands == "": c.append(["Pick it up", 0.8, "take", t])
			else: see.append("Hands full.")
	if station:
		var n := station.pump(p.pos)
		if n >= 0:
			title = "The pump"
			see.append("No power. It has a hand crank.")
			if station.stock[n] <= 0.0:
				see.append("It sucks air: empty.")
			else:
				if p.hands == "empty": c.append(["Crank petrol into the can", 7.0, "fill", n])
				if car_gap(station.to_place(Station.PUMPS[n])) < 3.6:
					if m.fuel < Motor.TANK - CAN: c.append(["Crank petrol into the car, %d l" % int(CAN), 7.0, "crank", n])
				elif p.hands != "empty":
					see.append("The hose reaches a car by the pump, or bring an empty can.")
		elif station.shelf(p.pos):
			title = "The shelf by the kiosk"
			if station.searched: see.append("Searched.")
			else: c.append(["Search it", 2.2, "shelf", 0])
	if g.whole and title == "" and car_gap(p.pos) < 1.4:
		title = "The car"
		_car(p, c, see, m, has)
	return {"title": title, "see": see, "do": c}


func _car(p: Person, c: Array, see: Array, m: Motor, has: Dictionary) -> void:
	var f := m.flat()
	if f >= 0:
		see.append("The %s tyre is %s." % [TYRES[f], "flat" if m.air[f] < 0.3 else "going down"])
		if has.wheel > 0 or p.hands == "wheel": c.append(["Change the wheel", 7.0, "wheel", f])
		if bag.kit > 0: c.append(["Patch it with the kit", 8.0, "patch", f])
		if c.is_empty(): see.append("No spare in the boot.")
	if m.heat > Motor.BOILS - 3.0:
		see.append("Steam from under the bonnet.")
	if m.leak > 0.0:
		see.append("Water dripping from the radiator.")
	if m.water < Motor.WATER - 0.4:
		if m.heat > Motor.TOO_HOT:
			see.append("The radiator is too hot to open. Let it cool.")
		elif has.bottle > 0.05:
			c.append(["Pour water in the radiator (%.1f l in the bottle)" % has.bottle, 3.0, "water", 0])
		else:
			see.append("The radiator is low, the bottle is empty.")
	if m.leak > 0.0 and bag.tape > 0:
		c.append(["Bind the split hose with tape, for good", 6.0, "tape", 0])
	elif m.leak > 0.012:
		c.append(["Bind the split hose with a rag (it will drip less)", 6.0, "rag", 0])
	if p.hands == "can" or (p.hands == "" and has.can > 0):
		if m.fuel < Motor.TANK - 1.0: c.append(["Pour a can of petrol in", 4.0, "pour", 0])
	elif m.fuel < 0.7:
		see.append("The tank is empty, or nearly.")
	if p.hands != "":
		c.append(["Put %s in the boot" % NAMES[p.hands], 1.0, "stow", 0])
	else:
		if has.empty > 0: c.append(["Take the empty can", 0.8, "get", "empty"])
		if has.bottle < BOTTLE - 0.1: c.append(["Take the water bottle", 0.8, "get", "bottle"])
	if see.is_empty():
		see.append("Nothing wrong to be seen.")


func boot() -> String:
	var has: Dictionary = g.has
	var s := "In the boot: %d spare wheel%s, %d full can%s, %d empty, %.1f l of water." % [
		has.wheel, "" if has.wheel == 1 else "s", has.can, "" if has.can == 1 else "s", has.empty, has.bottle]
	var b := []
	if bag.tape > 0: b.append("%d tape" % bag.tape)
	if bag.kit > 0: b.append("%d patch kit" % bag.kit)
	if bag.jar > 0: b.append("%d jar%s of zacuscă" % [bag.jar, "" if bag.jar == 1 else "s"])
	return s + ("\nIn the pockets: " + ", ".join(b) + "." if b.size() else "")


func start(p: Person, w: Array) -> void:                     # [text, seconds, what, arg]
	if p.doing.is_empty():
		p.doing = {"say": w[0], "t": 0.0, "all": w[1], "what": w[2], "arg": w[3]}


## the one door through which the world is changed
func act(p: Person, what: String, arg: Variant) -> void:
	var m: Motor = g.motor
	var has: Dictionary = g.has
	match what:
		"out":
			var left := Vector2.from_angle(g.yaw + PI / 2)
			for off: Vector2 in [left * (1.25 if p.seat == 0 else -1.25), left * (-1.25 if p.seat == 0 else 1.25), Vector2.from_angle(g.yaw) * -2.8, Vector2.from_angle(g.yaw) * 2.8]:
				p.pos = g.pos + off
				if g.place.free_at(p.pos) > 0.25: break
			p.yaw = g.yaw
			p.nod = 0.0
			p.seat = -1
		"in":
			p.seat = 0 if driver() == null else 1
		"enter":
			_house(arg)
			p.home = arg
			p.pos = houses[arg].by_door()
			p.yaw = houses[arg].ang + PI / 2
		"leave":
			var s: Dictionary = stops.houses[arg]
			p.yaw = houses[arg].ang - PI / 2
			p.pos = Vector2(s.step[0], s.step[1])
			p.home = -1
		"take":
			if arg < g.things.all.size():
				p.hands = g.things.all[arg].kind
				g.things.take(arg)
		"get":
			if arg == "empty": has.empty -= 1
			p.hands = arg
		"stow":
			if p.hands != "bottle": has[p.hands] += 1
			p.hands = ""
		"well": has.bottle = BOTTLE
		"fill":
			station.stock[arg] -= CAN
			p.hands = "can"
		"crank":
			station.stock[arg] -= CAN
			m.fuel = minf(Motor.TANK, m.fuel + CAN)
		"wheel":
			m.air[arg] = 1.0
			m.holes[arg] = 0.0
			if p.hands == "wheel": p.hands = ""
			else: has.wheel -= 1
		"patch":
			m.air[arg] = 1.0
			m.holes[arg] = 0.0
			bag.kit -= 1
		"water":
			var w := minf(has.bottle, Motor.WATER - m.water)
			m.water += w
			has.bottle -= w
			m.heat = lerpf(m.heat, 45.0, w / Motor.WATER * 0.6)
		"rag": m.leak = 0.010
		"tape":
			m.leak = 0.0
			m.leaks_at = INF
			bag.tape -= 1
		"pour":
			m.fuel = minf(Motor.TANK, m.fuel + CAN)
			if p.hands == "can": p.hands = "empty"
			else:
				has.can -= 1
				has.empty += 1
		"search":
			var h: House = houses[p.home]
			_find(p, h.boxes[arg].loot)
			if h.boxes[arg].loot == "" or not (h.boxes[arg].loot in ["can", "empty"] and p.hands != h.boxes[arg].loot):
				h.spend(arg)
		"shelf":
			station.searched = true
			_find(p, "kit")


func _find(p: Person, what: String) -> void:
	match what:
		"": p.say(["Nothing.", "Empty.", "Only dust and an old newspaper.", "Clothes, folded. Nothing of use."][g.motor.rng.randi_range(0, 3)])
		"can", "empty":
			if p.hands != "":
				p.say("A petrol can%s. Your hands are full." % ("" if what == "can" else ", empty"))
			else:
				p.hands = what
				p.say("A petrol can, %s! You carry it." % ("full" if what == "can" else "empty"))
		"note":
			bag.note += 1
			p.say(NOTES[notes.pop_at(g.motor.rng.randi_range(0, notes.size() - 1))] if notes.size() else "An old letter.")
		"tape": bag.tape += 1; p.say("A roll of tape. Good for a hose.")
		"kit": bag.kit += 1; p.say("A tyre patch kit.")
		"jar": bag.jar += 1; p.say("A jar of zacuscă.")


func _loot(rng: RandomNumberGenerator, name_: String) -> String:
	var r := rng.randf()
	if not g.whole:                                              # (nothing to mend, nothing to carry: only what tells or tastes)
		return "jar" if name_ in ["sideboard", "cupboard"] and r < 0.45 else "note" if r < 0.35 else ""
	if name_ == "chest":
		return "can" if r < 0.25 else "empty" if r < 0.35 else "tape" if r < 0.55 else "kit" if r < 0.70 else ""
	if name_ == "sideboard":
		return "jar" if r < 0.55 else "note" if r < 0.70 else ""
	if name_ == "cupboard":
		return "tape" if r < 0.25 else "jar" if r < 0.5 else "kit" if r < 0.6 else ""
	return "note" if r < 0.40 else "tape" if r < 0.48 else ""


func _house(i: int) -> void:
	if not houses.has(i):
		var h := House.new()
		h.open(stops.houses[i], hash(Vector2i(seed_, i)), in_mat, g.lidar.scan if g.lidar else null, g.lidar.spent if g.lidar else null, _loot)
		h.position = g._w(h.mid, stops.houses[i].floor)
		add_child(h)
		houses[i] = h


# --- each frame

func live(dt: float) -> void:
	for p: Person in all:
		if p.seat < 0:
			p.walk(dt, func(to: Vector2) -> Vector2: return hold(p, to))
		else:
			p.pos = g.pos
			p.home = -1
		p.z = stops.houses[p.home].floor if p.home >= 0 else g.place.z_at(p.pos)
		p.show_at(g._w(p.pos, p.z))
		p.said_t = maxf(0.0, p.said_t - dt)
		if not p.doing.is_empty():
			p.doing.t += dt
			if p.doing.t >= p.doing.all:
				var d := p.doing
				p.doing = {}
				act(p, d.what, d.arg)
		_carry(p)
	person_mat.set_shader_parameter("indoor", 1.0 if me.home >= 0 else 0.0)
	# the house one is in opens in the picture
	if me.home >= 0 and near_home != me.home:
		if near_home >= 0 and houses.has(near_home): houses[near_home].visible = false
		near_home = me.home
		open = 0.0
		houses[near_home].visible = true
	open = move_toward(open, 1.0 if me.home >= 0 else 0.0, dt * 2.2)
	if near_home >= 0:
		var h: House = houses[near_home]
		var home := Vector4(h.mid.x, h.mid.y, cos(h.ang), sin(h.ang))
		var half := Vector4(h.a + 1.0, h.b + 1.0, 1.6, smoothstep(0.0, 1.0, open))      # (z: more before its door, for a porch)
		for m: ShaderMaterial in g.mats + (g.lidar.mats if g.lidar else []):
			m.set_shader_parameter("home", home)
			m.set_shader_parameter("home_h", half)
		if open <= 0.0:
			h.visible = false
			near_home = -1


func _carry(p: Person) -> void:
	if p.get_meta("held", "") == p.hands:
		return
	p.set_meta("held", p.hands)
	for on: Node3D in [p.held] + ([g.lidar.held] if g.lidar and p == me else []):
		for c in on.get_children():
			c.queue_free()
		if p.hands != "":
			on.add_child(item(p.hands, person_mat, g.lidar.scan_plain if g.lidar else null, on != p.held))


static func item(kind: String, seen: Material, scan: Material, to_scan: bool) -> Node3D:
	var s := Shape.new()
	match kind:
		"can", "empty":
			s.box(-0.20, 0.20, -0.09, 0.09, -0.42, -0.04, Color(0.42, 0.05, 0.03) if kind == "can" else Color(0.20, 0.08, 0.05))
			s.box(-0.12, 0.10, -0.02, 0.02, -0.04, 0.02, Color(0.08, 0.02, 0.02))
		"bottle":
			s.block([-0.09, 0.09, 0.09, -0.34], [-0.09, 0.09, 0.09, -0.08], Color(0.16, 0.36, 0.46))
			s.block([-0.09, 0.09, 0.09, -0.08], [-0.03, 0.03, 0.03, 0.0], Color(0.16, 0.36, 0.46))
		"wheel":
			for i in 10:
				var a := Vector2.from_angle(TAU * i / 10) * 0.29
				var b := Vector2.from_angle(TAU * (i + 1) / 10) * 0.29
				var o := Vector3(0, 0.08, 0)
				var c := Vector3(0, 0, -0.27)
				s.quad(Vector3(a.x, 0, a.y) + c - o, Vector3(b.x, 0, b.y) + c - o, Vector3(b.x, 0, b.y) + c + o, Vector3(a.x, 0, a.y) + c + o, Color(0.035, 0.035, 0.04), 4, c)
				for k: float in [-1.0, 1.0]:
					s.quad(c + o * k, Vector3(a.x, 0, a.y) + c + o * k, Vector3(b.x, 0, b.y) + c + o * k, c + o * k, Color(0.05, 0.05, 0.055), 4, c)
					s.quad(c + o * k * 1.1, Vector3(a.x, 0, a.y) * 0.55 + c + o * k * 1.1, Vector3(b.x, 0, b.y) * 0.55 + c + o * k * 1.1, c + o * k * 1.1, Color(0.4, 0.41, 0.42), 4, c)
	return s.node(null if to_scan else seen, scan if to_scan else null)
