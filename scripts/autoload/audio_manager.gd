extends Node
## Real-time audio manager. Every sound effect is synthesised procedurally into
## 16-bit PCM AudioStreamWAV resources at startup — no external audio files needed.

const RATE := 16000
const UI_VOICES := 6

var streams: Dictionary = {}
var _ui_players: Array[AudioStreamPlayer] = []
var _ui_index := 0
var _built := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	build_streams()
	Settings.changed.connect(_on_setting_changed)
	apply_volumes()

func _ensure_buses() -> void:
	for bus_name in ["Engine", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	for i in range(UI_VOICES):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.max_polyphony = 2
		add_child(p)
		_ui_players.append(p)

func _on_setting_changed(key: String) -> void:
	if key in ["master_volume", "engine_volume", "sfx_volume", ""]:
		apply_volumes()

func apply_volumes() -> void:
	var master: float = clampf(float(Settings.get_value("master_volume")), 0.0, 1.0)
	var engine: float = clampf(float(Settings.get_value("engine_volume")), 0.0, 1.0)
	var sfx: float = clampf(float(Settings.get_value("sfx_volume")), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master, 0.0001)))
	AudioServer.set_bus_mute(0, master <= 0.001)
	var ei := AudioServer.get_bus_index("Engine")
	if ei >= 0:
		AudioServer.set_bus_volume_db(ei, linear_to_db(maxf(engine, 0.0001)))
		AudioServer.set_bus_mute(ei, engine <= 0.001)
	var si := AudioServer.get_bus_index("SFX")
	if si >= 0:
		AudioServer.set_bus_volume_db(si, linear_to_db(maxf(sfx, 0.0001)))
		AudioServer.set_bus_mute(si, sfx <= 0.001)

func get_stream(stream_name: String) -> AudioStreamWAV:
	if not _built:
		build_streams()
	return streams.get(stream_name, null)

func play_ui(stream_name: String, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	var st: AudioStreamWAV = streams.get(stream_name, null)
	if st == null or _ui_players.is_empty():
		return
	var p := _ui_players[_ui_index]
	_ui_index = (_ui_index + 1) % _ui_players.size()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

# ---------------------------------------------------------------------------
# Synthesis helpers
# ---------------------------------------------------------------------------

func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: float = clampf(samples[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(round(v * 30000.0)))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = bytes
	if loop:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = samples.size()
	return st

func _engine_diesel() -> AudioStreamWAV:
	var n := RATE
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		var w := TAU * t
		var v := 0.0
		v += 0.42 * sin(w * 32.0)
		v += 0.26 * sin(w * 64.0 + 0.5)
		v += 0.18 * sin(w * 96.0 + 1.1)
		v += 0.10 * sin(w * 128.0 + 0.2)
		v += 0.06 * sin(w * 160.0 + 2.0)
		v += 0.035 * sin(w * 11.0)
		# Rattle / injector tick texture, periodic in 1 second.
		v += 0.05 * sin(w * 501.0) * (0.5 + 0.5 * sin(w * 16.0))
		s[i] = v * 0.62
	return _wav(s, true)

func _engine_electric() -> AudioStreamWAV:
	var n := RATE
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		var w := TAU * t
		var v := 0.34 * sin(w * 180.0) + 0.22 * sin(w * 360.0 + 0.5) + 0.12 * sin(w * 540.0 + 0.9)
		v += 0.05 * sin(w * 1080.0 + 1.3) * (0.5 + 0.5 * sin(w * 6.0))
		s[i] = v * 0.55
	return _wav(s, true)

func _horn(tones: Array, duration: float = 0.55) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		var v := 0.0
		for hz in tones:
			v += 0.5 * sin(TAU * float(hz) * t)
			v += 0.22 * sin(TAU * float(hz) * 2.0 * t + 0.4)
			v += 0.10 * sin(TAU * float(hz) * 3.0 * t + 0.9)
		v /= maxf(1.0, float(tones.size()) * 0.62)
		var env: float = minf(1.0, t / 0.015) * minf(1.0, (duration - t) / 0.06)
		s[i] = v * env * 0.8
	return _wav(s, false)

func _indicator_tick() -> AudioStreamWAV:
	var n := int(RATE * 0.09)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		var env := exp(-t * 38.0)
		s[i] = (0.5 * sin(TAU * 1050.0 * t) + 0.25 * sin(TAU * 2100.0 * t)) * env * 0.8
	return _wav(s, false)

func _air_brake() -> AudioStreamWAV:
	var n := int(RATE * 0.5)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var last := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		last = lerpf(last, noise, 0.35)
		var env := minf(1.0, t / 0.01) * exp(-t * 7.5)
		s[i] = (last * 0.65 + sin(TAU * 95.0 * t) * 0.22 * exp(-t * 9.0)) * env
	return _wav(s, false)

func _door_sound() -> AudioStreamWAV:
	var n := int(RATE * 0.75)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411
	var last := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		last = lerpf(last, noise, 0.5)
		var hiss_env: float = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.38, 0.62, t))
		var thunk := sin(TAU * 78.0 * t) * exp(-maxf(0.0, t - 0.52) * 24.0) * (1.0 if t >= 0.52 else 0.0)
		var hiss_amp: float = 1.0 - smoothstep(0.5, 0.72, t)
		s[i] = last * 0.5 * hiss_env * hiss_amp + thunk * 0.55
	return _wav(s, false)

func _noise_burst(seed_val: int, duration: float, gain: float, lowpass: float, decay: float, tone_hz: float = 0.0) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var last := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		last = lerpf(last, noise, lowpass)
		var env := minf(1.0, t / 0.006) * exp(-t * decay)
		var v := last * gain
		if tone_hz > 0.0:
			v += sin(TAU * tone_hz * t) * gain * 0.5 * exp(-t * decay * 1.4)
		s[i] = v * env
	return _wav(s, false)

func _ui_click() -> AudioStreamWAV:
	var n := int(RATE * 0.055)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		s[i] = (sin(TAU * 720.0 * t) * 0.45 + sin(TAU * 1440.0 * t) * 0.15) * exp(-t * 55.0)
	return _wav(s, false)

func _chime() -> AudioStreamWAV:
	var n := int(RATE * 0.65)
	var s := PackedFloat32Array()
	s.resize(n)
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for i in range(n):
		var t := float(i) / RATE
		var v := 0.0
		for k in range(notes.size()):
			var start := float(k) * 0.085
			if t >= start:
				var lt := t - start
				v += sin(TAU * float(notes[k]) * lt) * exp(-lt * 7.0) * 0.3
		s[i] = v
	return _wav(s, false)

func _ticket_sound() -> AudioStreamWAV:
	var n := int(RATE * 0.22)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 773
	var last := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		last = lerpf(last, noise, 0.65)
		var v := last * 0.25 * exp(-t * 24.0)
		if t > 0.08:
			v += sin(TAU * 1320.0 * t) * 0.28 * exp(-(t - 0.08) * 30.0)
		s[i] = v
	return _wav(s, false)

func _reverse_beep() -> AudioStreamWAV:
	var n := int(RATE * 0.42)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		var env: float = minf(1.0, t / 0.01) * minf(1.0, (0.42 - t) / 0.03)
		s[i] = sin(TAU * 900.0 * t) * 0.35 * env
	return _wav(s, false)

func _noise_loop(seed_val: int, duration: float, gain: float, smoothing: float, rumble_hz: float = 0.0) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var last := 0.0
	var last2 := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		last = lerpf(last, noise, smoothing)
		last2 = lerpf(last2, last, 0.02)
		var v := last * gain + last2 * gain * 1.8
		if rumble_hz > 0.0:
			v += sin(TAU * rumble_hz * t) * gain * 0.35
		s[i] = v
	# Cross-fade loop ends for a seamless texture.
	var fade := mini(400, n / 8)
	for i in range(fade):
		var a := float(i) / float(fade)
		s[i] = s[i] * a + s[n - fade + i] * (1.0 - a)
	return _wav(s, true)

func build_streams() -> void:
	if _built:
		return
	streams["engine_diesel"] = _engine_diesel()
	streams["engine_electric"] = _engine_electric()
	for horn_id in GameData.HORNS:
		streams["horn_" + horn_id] = _horn(GameData.HORNS[horn_id]["hz"])
	streams["indicator"] = _indicator_tick()
	streams["air_brake"] = _air_brake()
	streams["door"] = _door_sound()
	streams["gear_shift"] = _noise_burst(231, 0.16, 0.55, 0.18, 26.0, 85.0)
	streams["crash"] = _noise_burst(947, 0.38, 0.85, 0.25, 9.0, 62.0)
	streams["ui_click"] = _ui_click()
	streams["chime"] = _chime()
	streams["ticket"] = _ticket_sound()
	streams["reverse_beep"] = _reverse_beep()
	streams["rain"] = _noise_loop(1201, 2.0, 0.22, 0.45)
	streams["rain_heavy"] = _noise_loop(1702, 2.0, 0.38, 0.62, 78.0)
	streams["wind"] = _noise_loop(3303, 2.0, 0.16, 0.06)
	streams["road"] = _noise_loop(5104, 2.0, 0.2, 0.12, 52.0)
	_built = true
