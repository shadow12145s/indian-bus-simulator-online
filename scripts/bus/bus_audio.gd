class_name BusAudio
extends Node
## RPM/load-dependent engine loop, gear shifts, air brakes, horn, indicators,
## doors, reverse beeper, road/wind noise and weather ambience for one bus.

var bus: BusController
var _engine: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _indicator: AudioStreamPlayer
var _brake: AudioStreamPlayer
var _door: AudioStreamPlayer
var _shift: AudioStreamPlayer
var _crash: AudioStreamPlayer
var _beep: AudioStreamPlayer
var _road: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _turbo: AudioStreamPlayer
var _start_sfx: AudioStreamPlayer
var _stop_sfx: AudioStreamPlayer
var _wiper_sfx: AudioStreamPlayer
var _announce_sfx: AudioStreamPlayer
var _wiper_timer := 0.0
var _rain_kind := ""
var _was_braking := false
var _was_gear := 1
var _indicator_timer := 0.0
var _beep_timer := 0.0
var _horn_playing := false
var _paused := false
var remote_gain := 1.0

func setup(p_bus: BusController) -> void:
	bus = p_bus
	_engine = _make("engine_diesel", "Engine", true)
	_horn = _make("horn_dual", "SFX", false)
	_indicator = _make("indicator", "SFX", false)
	_brake = _make("air_brake", "SFX", false)
	_door = _make("door", "SFX", false)
	_shift = _make("gear_shift", "SFX", false)
	_crash = _make("crash", "SFX", false)
	_beep = _make("reverse_beep", "SFX", false)
	_road = _make("road", "SFX", true)
	_wind = _make("wind", "SFX", true)
	_rain = _make("rain", "SFX", true)
	_turbo = _make("turbo_whine", "Engine", true)
	_start_sfx = _make("engine_start", "SFX", false)
	_stop_sfx = _make("engine_stop", "SFX", false)
	_wiper_sfx = _make("wiper_swish", "SFX", false)
	_announce_sfx = _make("stop_announce", "SFX", false)
	_set_stream_for_bus()
	_engine.play()
	_road.play()
	_wind.play()
	_rain.play()
	if _turbo != null and _turbo.stream != null:
		_turbo.play()
		_turbo.volume_db = -60.0
	_engine.volume_db = -40.0
	_road.volume_db = -40.0
	_wind.volume_db = -40.0
	_rain.volume_db = -40.0
	bus.horn_changed.connect(_on_horn_changed)
	bus.door_changed.connect(_on_door_changed)
	bus.gear_changed.connect(_on_gear_changed)
	bus.collision_occurred.connect(_on_collision)
	if bus.has_signal("engine_toggled"):
		bus.engine_toggled.connect(_on_engine_toggled)
	_horn.finished.connect(_on_horn_finished)

func _on_engine_toggled(on: bool) -> void:
	if _paused:
		return
	_play_sfx(_start_sfx if on else _stop_sfx, -6.0, 1.0)

func play_stop_announcement() -> void:
	if _paused or _announce_sfx == null:
		return
	_play_sfx(_announce_sfx, -5.0, 1.0)

func _make(stream_name: String, bus_name: String, looping: bool) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = AudioManager.get_stream(stream_name)
	p.bus = bus_name
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(p)
	if looping:
		p.autoplay = false
	return p

func _set_stream_for_bus() -> void:
	if bus == null:
		return
	var spec := bus.spec
	var custom := bus.custom
	var is_electric: bool = str(spec.get("engine_type", "diesel")) == "electric"
	_engine.stream = AudioManager.get_stream("engine_electric" if is_electric else "engine_diesel")
	var horn_id := str(custom.get("horn", spec.get("horn", "dual")))
	if not GameData.HORNS.has(horn_id):
		horn_id = "dual"
	_horn.stream = AudioManager.get_stream("horn_" + horn_id)

func set_weather(weather_id: String) -> void:
	_rain_kind = weather_id
	if _rain == null:
		return
	match weather_id:
		"rain":
			_rain.stream = AudioManager.get_stream("rain")
			_rain.volume_db = -12.0
		"heavy_rain":
			_rain.stream = AudioManager.get_stream("rain_heavy")
			_rain.volume_db = -6.0
		_:
			_rain.volume_db = -60.0

func _on_horn_changed(down: bool) -> void:
	if down:
		if not _horn_playing and _horn.stream != null:
			_horn.play()
			_horn_playing = true
	else:
		_horn_playing = false
		if _horn.playing and not _horn.finished.is_connected(_on_horn_finished):
			_horn.stop()

func _on_horn_finished() -> void:
	if _horn_playing and bus != null and bus.horn_down:
		_horn.play()
	else:
		_horn_playing = false

func _on_door_changed(_open: bool) -> void:
	if _paused or _door == null:
		return
	_door.volume_db = -8.0 if not bus.is_remote else -20.0
	_door.play()

func _on_gear_changed(_gear: int) -> void:
	if _paused or _shift == null or bus.is_remote:
		return
	_shift.volume_db = -9.0
	_shift.play()

func _on_collision(strength: float) -> void:
	if _paused or _crash == null:
		return
	_crash.volume_db = clampf(-18.0 + strength * 1.2, -12.0, 0.0)
	_crash.pitch_scale = clampf(1.15 - strength * 0.04, 0.75, 1.2)
	_crash.play()

func _play_sfx(player: AudioStreamPlayer, db: float, pitch: float = 1.0) -> void:
	if player == null or _paused or player.stream == null:
		return
	player.volume_db = db
	player.pitch_scale = pitch
	player.play()

func _process(delta: float) -> void:
	if bus == null or not is_instance_valid(bus):
		return
	if not _engine.playing:
		_engine.play()
	if not _road.playing:
		_road.play()
	if not _wind.playing:
		_wind.play()
	if _rain.stream != null and _rain.volume_db > -55.0 and not _rain.playing:
		_rain.play()
	_paused = false
	if bus.is_remote:
		_update_remote(delta)
		return
	var spd_frac: float = clampf(absf(bus.speed) / maxf(bus.top_speed_ms, 1.0), 0.0, 1.2)
	var rpm_frac: float = clampf(bus.engine_rpm / maxf(bus.redline_rpm, 1.0), 0.0, 1.1)
	# Engine: pitch rises with RPM, volume with throttle/load.
	var electric: bool = bus.engine_type == "electric"
	var pitch: float = 0.62 + rpm_frac * 1.55 + bus.throttle_smooth * 0.12
	if electric:
		pitch = 0.55 + rpm_frac * 1.9 + bus.throttle_smooth * 0.25
	_engine.pitch_scale = clampf(pitch, 0.5, 2.9)
	var eng_db: float = -21.0 + bus.throttle_smooth * 10.0 + rpm_frac * 5.0
	if electric:
		eng_db -= 4.0
	if not bus.engine_on:
		eng_db = -60.0
	elif absf(bus.speed) < 0.05 and bus.throttle_smooth < 0.03 and not bus.is_braking():
		eng_db -= 3.0
	_engine.volume_db = clampf(eng_db, -60.0, -3.0)
	if _turbo != null:
		if not electric and bus.engine_on and rpm_frac > 0.58 and bus.throttle_smooth > 0.25:
			_turbo.volume_db = lerpf(-38.0, -19.0, clampf((rpm_frac - 0.58) / 0.42, 0.0, 1.0))
			_turbo.pitch_scale = 0.78 + rpm_frac * 0.68
		else:
			_turbo.volume_db = -60.0
	if bus.wipers_on:
		_wiper_timer += delta
		if _wiper_timer >= 0.72:
			_wiper_timer = 0.0
			_play_sfx(_wiper_sfx, -20.0, randf_range(0.95, 1.05))
	else:
		_wiper_timer = 0.5
	# Road & wind loops
	_road.volume_db = lerpf(-42.0, -8.0, spd_frac) if bus.surface_on_road else lerpf(-34.0, -5.0, spd_frac)
	_road.pitch_scale = 0.75 + spd_frac * 0.7
	_wind.volume_db = lerpf(-46.0, -12.0, clampf(spd_frac * spd_frac * 1.15, 0.0, 1.0))
	_wind.pitch_scale = 0.8 + spd_frac * 0.6
	_rain.volume_db = _rain_target_db()
	# Brake hiss when releasing a moving brake or coming to rest.
	var braking := bus.is_braking()
	if _was_braking and not braking and absf(bus.speed) > 0.5:
		_play_sfx(_brake, -9.0, 1.0)
	if braking and not _was_braking and absf(bus.speed) < 1.5:
		_play_sfx(_brake, -14.0, 0.9)
	_was_braking = braking
	# Gear-shift clunk for automatics too.
	if bus.gear != _was_gear:
		if absf(bus.speed) > 0.5:
			_play_sfx(_shift, -12.0, 1.0 + spd_frac * 0.2)
		_was_gear = bus.gear
	# Indicator tick
	var any_sig: bool = bus.indicator_left or bus.indicator_right or bus.hazard_on
	_indicator_timer += delta
	if any_sig and _indicator_timer >= 0.42:
		_indicator_timer = 0.0
		_play_sfx(_indicator, -15.0, 1.0)
	elif not any_sig:
		_indicator_timer = 0.0
	# Reverse beeper
	if bus.gear == -1:
		_beep_timer += delta
		if _beep_timer >= 0.85:
			_beep_timer = 0.0
			_play_sfx(_beep, -10.0, 1.0)
	else:
		_beep_timer = 0.85
	if bus.horn_down and not _horn_playing and _horn.stream != null:
		_horn.play()
		_horn_playing = true
	elif not bus.horn_down and _horn_playing:
		_horn_playing = false
		_horn.stop()

func _rain_target_db() -> float:
	if _rain_kind == "" or _rain_kind == "sunny" or _rain_kind == "fog":
		return -60.0
	if bus != null and bus.is_remote:
		return -60.0
	# Rain is louder if you are outside the bus (never really outside, but slightly when moving slowly).
	return -16.0 if _rain_kind == "rain" else -9.0

func _update_remote(delta: float) -> void:
	# Remote buses only make horn / indicator / brake / door noises, attenuated by distance.
	_engine.volume_db = -60.0
	_road.volume_db = -60.0
	_wind.volume_db = -60.0
	_rain.volume_db = -60.0
	var any_sig: bool = bus.indicator_left or bus.indicator_right or bus.hazard_on
	_indicator_timer += delta
	if any_sig and _indicator_timer >= 0.42:
		_indicator_timer = 0.0
		_play_sfx(_indicator, -24.0, 1.0)
	if bus.horn_down and not _horn_playing and _horn.stream != null:
		_horn.volume_db = -12.0
		_horn.play()
		_horn_playing = true
	elif not bus.horn_down and _horn_playing:
		_horn_playing = false
		_horn.stop()
	if _horn_playing:
		_horn.volume_db = -12.0

func _notification(what: int) -> void:
	# Pause every looping player with the tree.
	if what == NOTIFICATION_PAUSED:
		_paused = true
		for p in [_engine, _road, _wind, _rain, _horn]:
			if p != null:
				p.stream_paused = true
	elif what == NOTIFICATION_UNPAUSED:
		_paused = false
		for p in [_engine, _road, _wind, _rain, _horn]:
			if p != null:
				p.stream_paused = false
