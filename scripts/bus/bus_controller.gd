class_name BusController
extends CharacterBody3D
## Physically-derived bus dynamics on CharacterBody3D.
## Handles engine torque curve, RPM, manual/automatic gearbox, traction limits,
## brake force + wet grip, speed-sensitive steering, body lean / suspension heave,
## lights, indicators, doors, wipers and packed network state.

signal collision_occurred(strength: float)
signal gear_changed(gear: int)
signal horn_changed(down: bool)
signal door_changed(open: bool)
signal indicator_changed()
signal impact_feedback(strength: float)
signal engine_toggled(on: bool)
signal refueled(litres: float)

const CAR_LAYER := 4
const WORLD_MASK := 3

var spec: Dictionary = {}
var custom: Dictionary = {}
var up: Dictionary = {}
var is_remote := false
var physics_active := true

# Chassis dimensions / parameters
var mass := 12500.0
var wheel_radius := 0.52
var wb_front := 3.65
var wb_rear := 3.35
var wheelbase := 7.0
var half_width := 1.26
var body_length := 11.2
var body_height := 3.22
var top_speed_kph := 88.0
var top_speed_ms := 24.4
var max_steer_rad := 0.61
var brake_force := 62000.0
var gear_ratios: Array = []
var reverse_ratio := 5.2
var final_drive := 4.4
var idle_rpm := 600.0
var peak_rpm := 1400.0
var redline_rpm := 2400.0
var max_torque := 1050.0
var engine_type := "diesel"
var gearbox := "manual"
var drag_area := 7.2
var seat_capacity := 52
var drive_efficiency := 0.88

# Visual nodes
var model: BusModel
var tilt_pivot: Node3D
var wheel_pivots: Array[Node3D] = []
var front_pivots: Array[Node3D] = []
var collision_shape: CollisionShape3D

# Driving state
var throttle_input := 0.0
var brake_input := 0.0
var steer_input := 0.0
var handbrake_input := false
var speed := 0.0
var speed_kph := 0.0
var steer_angle := 0.0
var engine_rpm := 600.0
var gear := 1
var reverse_mode := false
var shift_timer := 0.0
var shift_flash := 0.0
var wheel_spin := 0.0
var throttle_smooth := 0.0
var brake_smooth := 0.0
var grip_mult := 1.0
var surface_grip := 1.0
var surface_on_road := true
var drifting := false
var overspeed_time := 0.0
var long_accel := 0.0
var lat_accel := 0.0
var collision_cooldown := 0.0
var collision_count := 0
var total_distance := 0.0
var odo_km := 0.0

# Controls / accessories
var lights_on := false
var door_open := false
var door_amount := 0.0
var horn_down := false
var indicator_left := false
var indicator_right := false
var hazard_on := false
var wipers_on := false
var blink_timer := 0.0
var blink_phase := false
var engine_on := true
var fuel := 100.0
var condition := 100.0
var _refuel_cd := 0.0

func toggle_engine() -> bool:
	engine_on = not engine_on
	if not engine_on:
		throttle_input = 0.0
		throttle_smooth = 0.0
	engine_toggled.emit(engine_on)
	return engine_on

func refuel(amount: float = 100.0) -> void:
	fuel = clampf(fuel + amount, 0.0, 100.0)
	refueled.emit(amount)

# Visual dynamics
var roll_smooth := 0.0
var pitch_smooth := 0.0
var heave := 0.0
var heave_v := 0.0
var heave_k := 100.0
var heave_c := 11.0
var _bump_time := 0.0

# Remote interpolation
var _remote_target_pos := Vector3.ZERO
var _remote_target_quat := Quaternion.IDENTITY
var _remote_has_state := false
var _remote_speed := 0.0
var _remote_steer := 0.0
var _remote_rpm := 600.0
var _remote_flags := 0
var _remote_gear := 1
var _surface_timer := 0.0

func setup(p_spec: Dictionary, p_custom: Dictionary, p_remote: bool = false) -> void:
	spec = p_spec
	custom = p_custom
	is_remote = p_remote
	mass = float(spec.get("mass", 12500.0))
	wheel_radius = float(spec.get("wheel_radius", 0.52))
	wb_front = float(spec.get("wb_front", 3.65))
	wb_rear = float(spec.get("wb_rear", 3.35))
	wheelbase = wb_front + wb_rear
	half_width = float(spec.get("width", 2.52)) * 0.5
	body_length = float(spec.get("length", 11.2))
	body_height = float(spec.get("height", 3.22))
	top_speed_kph = float(spec.get("top_speed_kph", 88.0))
	top_speed_ms = top_speed_kph / 3.6
	max_steer_rad = deg_to_rad(float(spec.get("max_steer_deg", 35.0)))
	brake_force = float(spec.get("brake_force", 62000.0))
	gear_ratios = (spec.get("gears", [5.6, 3.2, 1.95, 1.3, 1.0]) as Array).duplicate()
	reverse_ratio = float(spec.get("reverse_ratio", 5.2))
	final_drive = float(spec.get("final_drive", 4.4))
	idle_rpm = float(spec.get("idle_rpm", 600.0))
	peak_rpm = float(spec.get("peak_rpm", 1400.0))
	redline_rpm = float(spec.get("redline_rpm", 2400.0))
	max_torque = float(spec.get("max_torque", 1050.0))
	engine_type = str(spec.get("engine_type", "diesel"))
	gearbox = str(spec.get("gearbox", "manual"))
	drag_area = float(spec.get("drag_area", 7.2))
	seat_capacity = int(spec.get("seats", 52))
	heave_k = 60.0 + float(spec.get("suspension_stiffness", 22.0)) * 2.0
	heave_c = 8.0 + float(spec.get("suspension_damping", 0.38)) * 7.5
	engine_rpm = idle_rpm
	_remote_rpm = idle_rpm
	collision_layer = CAR_LAYER if not is_remote else 0
	collision_mask = WORLD_MASK if not is_remote else 0
	_build_visuals()
	_build_collision()
	add_to_group("buses")
	if is_remote:
		set_physics_process(false)
		set_process(true)

func _mat(color: Color, roughness: float, metallic: float, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func _build_visuals() -> void:
	tilt_pivot = Node3D.new()
	tilt_pivot.name = "TiltPivot"
	add_child(tilt_pivot)
	model = BusModel.new()
	model.name = "BusModel"
	model.setup(spec, custom, is_remote)
	tilt_pivot.add_child(model)
	# Wheels: left = -X (kerb side in left-hand-drive India), front = -Z.
	var tire_mat := _mat(Color("#121418"), 0.92, 0.0)
	var rim_mat := _mat(model.wheel_rim_color, 0.28, 0.86)
	var hub_mat := _mat(Color("#2B3038"), 0.5, 0.5)
	var positions := [
		Vector3(-(half_width - 0.16), wb_front, true),
		Vector3(half_width - 0.16, wb_front, true),
		Vector3(-(half_width - 0.16), -wb_rear, false),
		Vector3(half_width - 0.16, -wb_rear, false),
	]
	for data in positions:
		var px: float = data.x
		var zoff: float = data.y
		var is_front: bool = data.z
		var pivot := Node3D.new()
		pivot.name = "WheelFL" if (is_front and px < 0) else ("WheelFR" if is_front else ("WheelRL" if px < 0 else "WheelRR"))
		pivot.position = Vector3(px, wheel_radius, -zoff)
		tilt_pivot.add_child(pivot)
		var tire := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = wheel_radius
		tm.bottom_radius = wheel_radius
		tm.height = 0.32
		tm.radial_segments = 18
		tm.rings = 1
		tire.mesh = tm
		tire.material_override = tire_mat
		tire.rotation_degrees = Vector3(0, 0, 90)
		pivot.add_child(tire)
		var rim := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = wheel_radius * 0.58
		rm.bottom_radius = wheel_radius * 0.58
		rm.height = 0.335
		rm.radial_segments = 12
		rm.rings = 1
		rim.mesh = rm
		rim.material_override = rim_mat
		rim.rotation_degrees = Vector3(0, 0, 90)
		pivot.add_child(rim)
		# Lug-nut ring makes rotation visible.
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = wheel_radius * 0.2
		hm.bottom_radius = wheel_radius * 0.2
		hm.height = 0.35
		hm.radial_segments = 8
		hm.rings = 1
		hub.mesh = hm
		hub.material_override = hub_mat
		hub.rotation_degrees = Vector3(0, 0, 90)
		pivot.add_child(hub)
		wheel_pivots.append(pivot)
		if is_front:
			front_pivots.append(pivot)

func _build_collision() -> void:
	collision_shape = CollisionShape3D.new()
	collision_shape.name = "BodyShape"
	var box := BoxShape3D.new()
	box.size = Vector3(half_width * 2.0 - 0.14, body_height - 0.55, body_length - 0.35)
	collision_shape.shape = box
	# Wheels sit at y = 0 in bus-local space, so the collision box bottom must touch y = 0 too.
	collision_shape.position = Vector3(0, (body_height - 0.55) * 0.5, 0)
	add_child(collision_shape)

# ===========================================================================
# Inputs & controls API
# ===========================================================================

func set_inputs(throttle: float, brake: float, steer: float, handbrake: bool) -> void:
	if is_remote:
		return
	throttle_input = clampf(throttle, 0.0, 1.0)
	brake_input = clampf(brake, 0.0, 1.0)
	steer_input = clampf(steer, -1.0, 1.0)
	handbrake_input = handbrake

func shift_up() -> bool:
	if is_remote or gearbox != "manual":
		return false
	if reverse_mode:
		if absf(speed) > 1.6:
			return false
		reverse_mode = false
		gear = 1
		shift_timer = 0.3
		_emit_gear()
		return true
	if gear < gear_ratios.size():
		var next_gear := gear + 1
		if _rpm_for(absf(speed), next_gear) < redline_rpm * 1.05:
			gear = next_gear
			shift_timer = 0.32
			_emit_gear()
			return true
	return false

func shift_down() -> bool:
	if is_remote or gearbox != "manual":
		return false
	if reverse_mode:
		return false
	if gear > 1:
		var next_gear := gear - 1
		if _rpm_for(absf(speed), next_gear) > redline_rpm * 1.08:
			shift_flash = 0.4
			return false
		gear = next_gear
		shift_timer = 0.26
		_emit_gear()
		return true
	return false

func toggle_reverse() -> bool:
	if is_remote:
		return false
	if absf(speed) > 2.0:
		shift_flash = 0.4
		return false
	reverse_mode = not reverse_mode
	gear = -1 if reverse_mode else 1
	shift_timer = 0.3
	_emit_gear()
	return true

func _emit_gear() -> void:
	gear_changed.emit(gear)

func set_headlights(on: bool) -> void:
	lights_on = on
	if model != null:
		model.set_headlights(on)

func toggle_headlights() -> void:
	set_headlights(not lights_on)

func toggle_indicator_left() -> void:
	indicator_left = not indicator_left
	if indicator_left:
		indicator_right = false
		hazard_on = false
	blink_timer = 0.0
	blink_phase = true
	indicator_changed.emit()

func toggle_indicator_right() -> void:
	indicator_right = not indicator_right
	if indicator_right:
		indicator_left = false
		hazard_on = false
	blink_timer = 0.0
	blink_phase = true
	indicator_changed.emit()

func toggle_hazard() -> void:
	hazard_on = not hazard_on
	if hazard_on:
		indicator_left = false
		indicator_right = false
	blink_timer = 0.0
	blink_phase = true
	indicator_changed.emit()

func set_doors(open: bool) -> void:
	if is_remote:
		return
	if open == door_open:
		return
	door_open = open
	door_changed.emit(door_open)

func toggle_doors() -> void:
	set_doors(not door_open)

func set_wipers(on: bool) -> void:
	wipers_on = on

func set_horn(down: bool) -> void:
	if is_remote:
		return
	if down == horn_down:
		return
	horn_down = down
	horn_changed.emit(horn_down)

func is_braking() -> bool:
	return brake_input > 0.08 or handbrake_input

func current_gear_ratio() -> float:
	if gear < 0:
		return reverse_ratio
	return float(gear_ratios[clampi(gear - 1, 0, gear_ratios.size() - 1)])

func _rpm_for(speed_ms: float, g: int) -> float:
	var ratio := reverse_ratio if g < 0 else float(gear_ratios[clampi(g - 1, 0, gear_ratios.size() - 1)])
	var total := ratio * final_drive
	var wheel_omega := speed_ms / wheel_radius
	return maxf(idle_rpm, wheel_omega * total * 60.0 / TAU)

func _torque_factor(rpm: float) -> float:
	if engine_type == "electric":
		var hi := redline_rpm * 0.62
		if rpm <= hi:
			return 1.0
		return clampf(1.0 - 0.7 * (rpm - hi) / maxf(1.0, redline_rpm - hi), 0.22, 1.0)
	var peak := maxf(peak_rpm, idle_rpm + 100.0)
	if rpm <= peak:
		var lo := maxf(idle_rpm * 0.5, 100.0)
		return lerpf(0.72, 1.0, clampf((rpm - lo) / (peak - lo), 0.0, 1.0))
	return clampf(1.0 - 0.5 * (rpm - peak) / maxf(1.0, redline_rpm - peak), 0.28, 1.0)

func gear_label() -> String:
	if reverse_mode or gear < 0:
		return "R"
	return str(gear)

func display_name() -> String:
	return str(spec.get("name", "Bus"))

# ===========================================================================
# Placement / reset
# ===========================================================================

func external_impact(strength: float) -> void:
	## Called when traffic or another logic system registers a collision with this bus.
	if is_remote:
		return
	collision_count += 1
	speed *= 0.55
	velocity.x *= 0.55
	velocity.z *= 0.55
	heave_v -= clampf(strength * 0.1, 0.3, 1.6)
	collision_cooldown = 0.5
	collision_occurred.emit(strength)
	impact_feedback.emit(strength)

func place_at(pos: Vector3, yaw: float) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	rotation = Vector3(0, yaw, 0)
	velocity = Vector3.ZERO
	speed = 0.0
	speed_kph = 0.0
	steer_angle = 0.0
	steer_input = 0.0
	throttle_input = 0.0
	brake_input = 0.0
	handbrake_input = false
	reverse_mode = false
	gear = 1
	engine_rpm = idle_rpm
	shift_timer = 0.0
	roll_smooth = 0.0
	pitch_smooth = 0.0
	heave = 0.0
	heave_v = 0.0
	door_open = false
	if model != null:
		model.set_door_open(0.0)
	_apply_wheel_visuals()
	reset_physics_interpolation()

func get_forward() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.001:
		return Vector3(0, 0, -1)
	return f.normalized()

func get_speed_kph() -> float:
	return absf(speed) * 3.6

# ===========================================================================
# Physics
# ===========================================================================

func _physics_process(delta: float) -> void:
	if is_remote or not physics_active:
		return
	var dt: float = minf(delta, 0.05)
	collision_cooldown = maxf(0.0, collision_cooldown - dt)
	shift_flash = maxf(0.0, shift_flash - dt)
	shift_timer = maxf(0.0, shift_timer - dt)
	_bump_time += dt

	throttle_smooth = move_toward(throttle_smooth, throttle_input, dt * 4.0)
	brake_smooth = move_toward(brake_smooth, brake_input, dt * 6.0)

	# Surface check at ~6 Hz
	_surface_timer -= dt
	if _surface_timer <= 0.0:
		_surface_timer = 0.18
		var info := WorldData.nearest_road_info(global_position)
		surface_on_road = bool(info["on_road"])
		var kind := str(info["kind"])
		surface_grip = 1.0 if surface_on_road else 0.68
		if kind == "rural" or kind == "village" or kind == "forest":
			surface_grip = 0.93
	var grip: float = clampf(grip_mult * surface_grip, 0.3, 1.08)

	var fwd := get_forward()
	var spd := speed
	var abs_spd := absf(spd)

	# --- Steering angle -----------------------------------------------------
	var speed_ratio: float = clampf(abs_spd / maxf(top_speed_ms, 1.0), 0.0, 1.2)
	var steer_limit: float = max_steer_rad * lerpf(1.0, 0.30, pow(speed_ratio, 0.9))
	var steer_target: float = steer_input * steer_limit
	var steer_rate: float = 1.9 if absf(steer_target) > absf(steer_angle) or signf(steer_target) == signf(steer_angle) else 3.0
	steer_angle = move_toward(steer_angle, steer_target, steer_rate * dt)

	# --- Gearbox / RPM ------------------------------------------------------
	var wheel_rpm := abs_spd / wheel_radius * (current_gear_ratio() * final_drive) * 60.0 / TAU
	if gearbox == "automatic" and gear != -1 and shift_timer <= 0.0:
		var up_rpm: float = lerpf(0.70, 0.86, clampf(throttle_smooth, 0.0, 1.0)) * redline_rpm
		var down_rpm: float = 0.36 * redline_rpm
		if wheel_rpm > up_rpm and gear < gear_ratios.size() and abs_spd > 0.5:
			gear += 1
			shift_timer = 0.34 if engine_type != "electric" else 0.12
			_emit_gear()
		elif wheel_rpm < down_rpm and gear > 1:
			gear -= 1
			shift_timer = 0.22 if engine_type != "electric" else 0.08
			_emit_gear()
	elif gearbox == "manual" and gear > 1 and shift_timer <= 0.0 and abs_spd > 0.3:
		# Automatic clutch protection: drop a gear before the engine lugs to a stall.
		if wheel_rpm < idle_rpm * 1.02:
			gear -= 1
			_emit_gear()

	var launch_rpm: float = idle_rpm
	if throttle_smooth > 0.05 and engine_type != "electric":
		launch_rpm = lerpf(idle_rpm, peak_rpm * 0.95, clampf(throttle_smooth, 0.0, 1.0))
	var target_rpm: float = maxf(wheel_rpm, launch_rpm if abs_spd < top_speed_ms * 0.5 else wheel_rpm)
	if engine_type == "electric":
		target_rpm = maxf(wheel_rpm, 50.0)
	target_rpm = clampf(target_rpm, idle_rpm, redline_rpm * 1.04)
	engine_rpm = lerpf(engine_rpm, target_rpm, clampf(dt * 7.0, 0.0, 1.0))

	# --- Drive force --------------------------------------------------------
	var drive_dir: float = -1.0 if gear == -1 else 1.0
	var throttle_eff: float = throttle_smooth if (engine_on and fuel > 0.1) else 0.0
	if abs_spd >= top_speed_ms * 0.985 and drive_dir * spd >= 0.0:
		throttle_eff = 0.0
	if shift_timer > 0.0:
		throttle_eff = 0.0
	if gear == -1 and spd > 1.0:
		throttle_eff = 0.0
	# Realistic gradual fuel / battery consumption based on throttle & engine load
	if engine_on and fuel > 0.0:
		var burn: float = (0.004 + throttle_eff * 0.038) * (0.65 if engine_type == "electric" else 1.0)
		fuel = maxf(0.0, fuel - burn * dt)
	_refuel_cd = maxf(0.0, _refuel_cd - dt)
	if abs_spd < 1.2 and fuel < 99.5 and _refuel_cd <= 0.0:
		for fs in WorldData.FUEL_STATIONS:
			if global_position.distance_to(fs["pos"]) <= float(fs.get("radius", 13.0)):
				_refuel_cd = 1.0
				refuel(15.0)
				break
	var torque: float = max_torque * _torque_factor(engine_rpm)
	var total_ratio: float = current_gear_ratio() * final_drive
	if gear == -1:
		total_ratio = reverse_ratio * final_drive
	var drive_force: float = throttle_eff * drive_dir * torque * total_ratio * drive_efficiency / wheel_radius
	# Traction limit (rear-axle share of weight * friction coefficient)
	var traction_limit: float = grip * mass * 9.8 * 0.56
	var wheel_spin_active := absf(drive_force) > traction_limit
	if wheel_spin_active:
		drive_force = signf(drive_force) * traction_limit

	# --- Resistances / brakes ----------------------------------------------
	var drag_decel: float = 0.5 * 1.2 * drag_area * spd * abs_spd / mass
	var roll_coeff: float = 0.012 if surface_on_road else 0.045
	if not surface_on_road:
		roll_coeff += 0.02 * clampf(abs_spd / 12.0, 0.0, 1.0)
	var resist_decel: float = roll_coeff * 9.8
	var engine_brake: float = 0.0
	if throttle_eff < 0.02 and shift_timer <= 0.0:
		engine_brake = 0.34 if (gearbox == "manual" and engine_type == "diesel") else 0.14
	var max_brake_decel: float = minf(brake_force / mass, grip * 9.8 * 0.86)
	var brake_decel: float = brake_smooth * max_brake_decel
	if handbrake_input:
		brake_decel = maxf(brake_decel, grip * 9.8 * 0.58)

	# --- Integrate longitudinal speed --------------------------------------
	var prev_speed := spd
	var new_speed: float = spd + (drive_force / mass + drag_decel) * dt
	var decel_cap: float = (resist_decel + engine_brake + brake_decel) * dt
	if absf(new_speed) <= decel_cap:
		new_speed = 0.0
	else:
		new_speed -= signf(new_speed) * decel_cap
	# Hard speed governor (also protects the top-speed test).
	new_speed = clampf(new_speed, -top_speed_ms * 0.42, top_speed_ms)
	# Hold still when stationary with brake and no throttle.
	var app_accel: float = (new_speed - prev_speed) / maxf(dt, 0.001)
	long_accel = lerpf(long_accel, app_accel, clampf(dt * 6.0, 0.0, 1.0))

	# --- Yaw / lateral grip -------------------------------------------------
	var yaw_gain: float = 1.0
	if handbrake_input:
		yaw_gain = 1.15
	var yaw_rate: float = -(new_speed / wheelbase) * tan(steer_angle) * yaw_gain
	var max_lat: float = grip * 9.8 * (0.50 if handbrake_input else 0.80)
	var req_lat: float = absf(yaw_rate * new_speed)
	drifting = false
	if req_lat > max_lat and req_lat > 0.001:
		drifting = true
		yaw_rate *= max_lat / req_lat
		new_speed -= signf(new_speed) * minf(absf(new_speed), 1.8 * dt)
	lat_accel = lerpf(lat_accel, yaw_rate * new_speed, clampf(dt * 6.0, 0.0, 1.0))
	if absf(yaw_rate) > 0.0001:
		rotate_y(yaw_rate * dt)

	# --- Move & collide -----------------------------------------------------
	velocity.x = fwd.x * new_speed
	velocity.z = fwd.z * new_speed
	if is_on_floor():
		velocity.y = -0.6
	else:
		velocity.y -= 9.8 * dt
	move_and_slide()
	var post_fwd := get_forward()
	speed = velocity.dot(post_fwd)
	# Head-on collisions bleed extra energy; move_and_slide already clips the rest.
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var n := col.get_normal()
		var into: float = -(fwd * new_speed).dot(n)
		if into > 1.2 and collision_cooldown <= 0.0:
			collision_cooldown = 0.55
			collision_count += 1
			condition = maxf(10.0, condition - clampf(into * 0.85, 0.8, 7.5))
			speed *= 0.45
			velocity.x = post_fwd.x * speed
			velocity.z = post_fwd.z * speed
			heave_v -= clampf(into * 0.09, 0.2, 1.6)
			collision_occurred.emit(into)
			impact_feedback.emit(into)
	speed_kph = absf(speed) * 3.6
	total_distance += absf(speed) * dt
	odo_km = total_distance / 1000.0

	# --- Visual body dynamics ----------------------------------------------
	var roll_target: float = clampf(-lat_accel * 0.0135, -0.10, 0.10)
	var pitch_target: float = clampf(long_accel * 0.0075, -0.060, 0.040)
	roll_smooth = lerpf(roll_smooth, roll_target, clampf(dt * 5.5, 0.0, 1.0))
	pitch_smooth = lerpf(pitch_smooth, pitch_target, clampf(dt * 6.0, 0.0, 1.0))
	# Suspension heave with deterministic road buzz scaled by speed.
	var heave_acc: float = -heave_k * heave - heave_c * heave_v
	var buzz: float = (0.55 if surface_on_road else 1.5) * clampf(absf(speed) / top_speed_ms, 0.0, 1.0)
	heave_v += (sin(_bump_time * 17.3) * buzz * 0.05 + sin(_bump_time * 7.1 + 1.3) * buzz * 0.04) * dt
	if handbrake_input and absf(speed) > 1.0:
		heave_v += sin(_bump_time * 31.0) * 0.02 * dt
	heave_v += heave_acc * dt
	heave = clampf(heave + heave_v * dt, -0.14, 0.12)
	if tilt_pivot != null:
		tilt_pivot.rotation = Vector3(pitch_smooth, 0.0, roll_smooth)
		tilt_pivot.position = Vector3(0.0, heave, 0.0)

	# --- Accessories & visuals ---------------------------------------------
	_update_accessories(dt)
	if model != null and model.has_method("set_steering_angle"):
		model.set_steering_angle(steer_angle)
	_apply_wheel_visuals()
	wheel_spin += (speed / wheel_radius) * dt
	if absf(speed) > 0.2:
		wheel_spin = fposmod(wheel_spin, TAU)

func _update_accessories(dt: float) -> void:
	if model == null:
		return
	if door_amount != (1.0 if door_open else 0.0):
		door_amount = move_toward(door_amount, 1.0 if door_open else 0.0, dt * 1.1)
		model.set_door_open(door_amount)
	model.set_brake_lights(brake_input > 0.06 or handbrake_input)
	model.set_reverse_light(gear == -1)
	# Indicator blinking
	var any_signal: bool = indicator_left or indicator_right or hazard_on
	if any_signal:
		blink_timer += dt
		if blink_timer >= 0.42:
			blink_timer = 0.0
			blink_phase = not blink_phase
		var left_on: bool = blink_phase and (indicator_left or hazard_on)
		var right_on: bool = blink_phase and (indicator_right or hazard_on)
		model.set_indicator_blink(left_on, right_on)
	else:
		blink_timer = 0.0
		blink_phase = false
		model.set_indicator_blink(false, false)
	# Wipers
	if wipers_on:
		model.animate_wipers(1.0, dt)
	elif model.wiper_pivots.size() > 0:
		for p in model.wiper_pivots:
			p.rotation.z = lerp_angle(p.rotation.z, -0.55, clampf(dt * 8.0, 0.0, 1.0))

func _apply_wheel_visuals() -> void:
	for i in range(wheel_pivots.size()):
		var p := wheel_pivots[i]
		var steer_vis: float = -steer_angle if front_pivots.has(p) else 0.0
		p.rotation = Vector3(wheel_spin, steer_vis, 0.0)

# ===========================================================================
# Networking
# ===========================================================================

func net_flags() -> int:
	var f := 0
	if door_amount > 0.5 or door_open:
		f |= NetRules.FLAG_DOORS
	if lights_on:
		f |= NetRules.FLAG_HEADLIGHTS
	if indicator_left:
		f |= NetRules.FLAG_IND_LEFT
	if indicator_right:
		f |= NetRules.FLAG_IND_RIGHT
	if is_braking():
		f |= NetRules.FLAG_BRAKING
	if horn_down:
		f |= NetRules.FLAG_HORN
	if gear == -1:
		f |= NetRules.FLAG_REVERSE
	if hazard_on:
		f |= NetRules.FLAG_HAZARD
	if wipers_on:
		f |= NetRules.FLAG_WIPERS
	return f

func get_net_state() -> PackedFloat32Array:
	var q := global_transform.basis.get_rotation_quaternion().normalized()
	return NetRules.pack_state(global_position, q, speed, steer_angle, engine_rpm, net_flags(), wheel_spin, gear)

func apply_remote_state(state: PackedFloat32Array, delta: float) -> void:
	if state.size() < NetRules.STATE_SIZE:
		return
	_remote_target_pos = NetRules.unpack_position(state)
	_remote_target_quat = NetRules.unpack_quat(state)
	_remote_speed = state[NetRules.STATE_SPEED]
	_remote_steer = state[NetRules.STATE_STEER]
	_remote_rpm = state[NetRules.STATE_RPM]
	_remote_flags = int(state[NetRules.STATE_FLAGS])
	_remote_gear = int(state[NetRules.STATE_GEAR])
	var first_state: bool = not _remote_has_state
	_remote_has_state = true
	if first_state:
		global_position = _remote_target_pos
		global_transform.basis = Basis(_remote_target_quat)
	speed = _remote_speed
	engine_rpm = _remote_rpm
	steer_angle = _remote_steer
	gear = _remote_gear
	_update_remote_visuals(delta, 0.0)

func _process(delta: float) -> void:
	if not is_remote or not _remote_has_state:
		return
	var dt: float = minf(delta, 0.1)
	# Smooth interpolation between 10 Hz state packets.
	var k: float = 1.0 - exp(-dt * 14.0)
	global_position = global_position.lerp(_remote_target_pos, k)
	var cur_q := global_transform.basis.get_rotation_quaternion()
	var q := cur_q.slerp(_remote_target_quat, k)
	global_transform.basis = Basis(q)
	_update_remote_visuals(dt, k)
	_update_remote_accessories()

func _update_remote_visuals(dt: float, _k: float) -> void:
	wheel_spin += (speed / wheel_radius) * dt
	if absf(speed) > 0.2:
		wheel_spin = fposmod(wheel_spin, TAU)
	if tilt_pivot != null:
		var target_roll: float = -_remote_steer * clampf(absf(speed) / top_speed_ms, 0.0, 1.0) * 0.06
		roll_smooth = lerpf(roll_smooth, target_roll, clampf(dt * 5.0, 0.0, 1.0))
		tilt_pivot.rotation = Vector3(0.0, 0.0, roll_smooth)
	_apply_wheel_visuals()

func _update_remote_accessories() -> void:
	if model == null:
		return
	var f := _remote_flags
	model.set_headlights((f & NetRules.FLAG_HEADLIGHTS) != 0)
	model.set_brake_lights((f & NetRules.FLAG_BRAKING) != 0)
	model.set_reverse_light((f & NetRules.FLAG_REVERSE) != 0)
	var any_sig: bool = (f & (NetRules.FLAG_IND_LEFT | NetRules.FLAG_IND_RIGHT | NetRules.FLAG_HAZARD)) != 0
	blink_timer += get_process_delta_time()
	if blink_timer >= 0.42:
		blink_timer = 0.0
		blink_phase = not blink_phase
	var left_on: bool = any_sig and blink_phase and ((f & (NetRules.FLAG_IND_LEFT | NetRules.FLAG_HAZARD)) != 0)
	var right_on: bool = any_sig and blink_phase and ((f & (NetRules.FLAG_IND_RIGHT | NetRules.FLAG_HAZARD)) != 0)
	model.set_indicator_blink(left_on, right_on)
	var doors_open: bool = (f & NetRules.FLAG_DOORS) != 0
	if door_open != doors_open:
		door_open = doors_open
		door_amount = move_toward(door_amount, 1.0 if doors_open else 0.0, 0.08)
		model.set_door_open(door_amount)
	elif absf(door_amount - (1.0 if doors_open else 0.0)) > 0.01:
		door_amount = move_toward(door_amount, 1.0 if doors_open else 0.0, 0.08)
		model.set_door_open(door_amount)
	wipers_on = (f & NetRules.FLAG_WIPERS) != 0
	if wipers_on:
		model.animate_wipers(1.0, get_process_delta_time())
	var horn_now: bool = (f & NetRules.FLAG_HORN) != 0
	if horn_now != horn_down:
		horn_down = horn_now
		horn_changed.emit(horn_down)
