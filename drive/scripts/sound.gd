extends Node
## The car heard: tools/sounds.py's loops, the engine's four speeds blended, the rest as loud as what makes them.

const AT := [900.0, 1700.0, 2900.0, 4500.0]

var p := {}
var hits := 0.0


func _ready() -> void:
	AudioServer.set_bus_mute(0, true)                        # (off until M is pressed: Adrian, 25 Dec 2026)
	for n: String in ["engine_900", "engine_1700", "engine_2900", "engine_4500", "starter", "road", "gravel", "skid", "steam", "flat", "bump", "hum", "whine", "wind"]:
		var w := AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes("res://sounds/%s.wav" % n))
		if n != "bump":
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = w.data.size() / 2
		var a := AudioStreamPlayer.new()
		a.stream = w
		a.volume_db = -80.0
		add_child(a)
		if n != "bump":
			a.play()
		p[n] = a


func _loop(n: String, loud: float, pitch := 1.0) -> void:
	var a: AudioStreamPlayer = p[n]
	a.volume_db = linear_to_db(maxf(loud, 0.0001))
	a.pitch_scale = clampf(pitch, 0.2, 4.0)
	a.stream_paused = loud < 0.001


func hear(m: RefCounted, speed: float, surface: int, sliding: float) -> void:
	if m.electric: return _electric(m, speed, surface, sliding)
	var r: float = m.rpm
	var on: float = 0.0 if not m.running else (0.30 + 0.45 * m.load_) * (0.35 if m.cough > 0.0 and m.fuel < 0.7 else 1.0)
	for i in 4:
		var a: float = AT[i]
		var w := 0.0
		if i > 0 and r < a: w = clampf((r - AT[i - 1]) / (a - AT[i - 1]), 0.0, 1.0)
		elif i < 3 and r >= a: w = clampf(1.0 - (r - a) / (AT[i + 1] - a), 0.0, 1.0)
		else: w = 1.0
		_loop("engine_%d" % int(a), on * sqrt(w), r / a)
	_loop("starter", 0.5 if m.cranking > 0.0 else 0.0, 1.0 if m.fuel > 0.0 else 1.06)
	var s := clampf(speed / 22.0, 0.0, 1.0)
	_loop("road", (0.45 if surface == 1 else 0.25) * s, 0.7 + 0.5 * s)
	_loop("gravel", (0.0 if surface == 1 else 0.40) * s, 0.8 + 0.4 * s)
	_loop("skid", 0.35 * sliding * (1.0 if surface == 1 else 0.15) * minf(1.0, speed / 6.0))
	_loop("steam", clampf((m.heat - m.BOILS + 3.0) / 8.0, 0.0, 1.0) * 0.5 * (1.0 if m.water > 0.05 else 0.4))
	var low := 0.0
	for a: float in m.air:
		low = maxf(low, 1.0 - a)
	_loop("flat", 0.5 * smoothstep(0.35, 0.9, low) * minf(1.0, speed / 3.0), speed / (TAU * 0.30) / 4.0)


## the electric car, as a small microphone on its roof hears it: a hum at walking pace (so that one hears it come), the
## motor's whine with the speed, the tyres, the wind on the microphone
var small := false
func _electric(m: RefCounted, speed: float, surface: int, sliding: float) -> void:
	if not small:
		small = true
		var lo := AudioEffectHighPassFilter.new()
		lo.cutoff_hz = 180.0
		var hi := AudioEffectLowPassFilter.new()
		hi.cutoff_hz = 5200.0
		AudioServer.add_bus_effect(0, lo)
		AudioServer.add_bus_effect(0, hi)
	var s := clampf(speed / 22.0, 0.0, 1.0)
	var on := smoothstep(0.1, 0.8, speed)
	_loop("hum", (0.22 * on * (1.0 - 0.8 * smoothstep(5.0, 11.0, speed)) + (0.10 if m.charging else 0.0)) * 1.0, 0.75 + speed * 0.045)
	_loop("whine", (0.05 + 0.26 * m.load_ + 0.12 * clampf(-m.power / 30.0, 0.0, 1.0)) * on * (1.0 - 0.4 * s), maxf(speed, 1.0) / 10.0)
	_loop("wind", 0.03 + 0.30 * s * s, 0.8 + 0.4 * s)
	_loop("road", (0.50 if surface == 1 else 0.28) * s, 0.7 + 0.5 * s)
	_loop("gravel", (0.0 if surface == 1 else 0.45) * s, 0.8 + 0.4 * s)
	_loop("skid", 0.35 * sliding * (1.0 if surface == 1 else 0.15) * minf(1.0, speed / 6.0))
	for n: String in ["engine_900", "engine_1700", "engine_2900", "engine_4500", "starter", "steam", "flat"]: _loop(n, 0.0)


func bump(hard: float) -> void:
	var a: AudioStreamPlayer = p.bump
	a.volume_db = linear_to_db(clampf(hard / 8.0, 0.08, 0.9))
	a.pitch_scale = randf_range(0.85, 1.15)
	a.play()
