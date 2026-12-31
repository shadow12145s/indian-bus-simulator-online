class_name BusCamera
extends Camera3D
## Five game cameras: chase, cockpit, front, passenger, cinematic orbit.
## Includes smoothing and collision/brake camera shake.

const MODE_NAMES: Array[String] = ["Chase", "Cockpit", "Driver Seat", "Front", "Passenger", "Cinematic"]

var target: BusController
var mode_index := 0
var _pos_smooth := Vector3.ZERO
var _look_smooth := Vector3.ZERO
var _orbit_angle := 0.0
var _shake := 0.0
var _shake_time := 0.0
var _mode_just_changed := true
var _fov := 68.0

func _ready() -> void:
	current = true
	near = 0.08
	far = Settings.camera_far()
	fov = _fov
	Settings.quality_changed.connect(_on_quality_changed)

func _on_quality_changed() -> void:
	far = Settings.camera_far()

func attach(bus: BusController) -> void:
	target = bus
	_mode_just_changed = true
	_boot_snap()

func _boot_snap() -> void:
	if target == null:
		return
	var t := target.global_transform
	_pos_smooth = t * Vector3(0.0, 5.6, 13.0)
	_look_smooth = target.global_position + Vector3(0, 2.2, 0)
	_apply_chase(1.0)

func set_mode(index: int) -> void:
	mode_index = posmod(index, MODE_NAMES.size())
	_mode_just_changed = true
	if target != null:
		_shake = 0.0

func next_mode() -> int:
	set_mode(mode_index + 1)
	return mode_index

func mode_name() -> String:
	return MODE_NAMES[mode_index]

func add_shake(amount: float) -> void:
	_shake = clampf(_shake + amount, 0.0, 1.0)

func _apply_chase(alpha: float) -> void:
	if target == null:
		return
	var t := target.global_transform
	# Pull the chase camera in slightly at high speed for a sense of pace.
	var speed_frac: float = clampf(absf(target.speed) / 28.0, 0.0, 1.0)
	var offset := Vector3(0.0, 5.2 + speed_frac * 0.4, 12.4 - speed_frac * 1.4)
	var desired: Vector3 = t * offset
	var look: Vector3 = t * Vector3(0.0, 2.3, -4.5)
	_pos_smooth = _pos_smooth.lerp(desired, alpha)
	_look_smooth = _look_smooth.lerp(look, alpha)
	global_position = _pos_smooth
	if global_position.distance_to(_look_smooth) > 0.2:
		look_at(_look_smooth, Vector3.UP)
	_fov = lerpf(_fov, 66.0 + speed_frac * 8.0, alpha)
	fov = _fov

func _apply_cockpit() -> void:
	var m := target.model
	var local := Vector3(0.64, 2.6, -target.body_length * 0.5 + 1.02)
	if m != null:
		local = m.get_cockpit_camera_local()
		global_transform = m.global_transform * Transform3D(Basis.IDENTITY, local)
	else:
		global_transform = target.global_transform * Transform3D(Basis.IDENTITY, local)
	# Look a little downward like a real bus driver's eye line, and add engine vibration.
	rotate_object_local(Vector3.RIGHT, 0.045)
	fov = 74.0

func _apply_driver_seat() -> void:
	var m := target.model
	var local := Vector3(0.66, 2.42, -target.body_length * 0.5 + 1.38)
	if m != null:
		local = m.get_cockpit_camera_local() + Vector3(0.02, -0.14, 0.28)
		global_transform = m.global_transform * Transform3D(Basis.IDENTITY, local)
	else:
		global_transform = target.global_transform * Transform3D(Basis.IDENTITY, local)
	rotate_object_local(Vector3.RIGHT, 0.025)
	fov = 76.0

func _apply_front() -> void:
	var t := target.global_transform
	var local := Vector3(0.0, target.body_height + 0.42, -target.body_length * 0.5 + 0.25)
	global_transform = t * Transform3D(Basis.IDENTITY, local)
	rotate_object_local(Vector3.RIGHT, 0.075)
	fov = 70.0

func _apply_passenger() -> void:
	var t := target.global_transform
	var local := Vector3(-0.42, 2.62, 1.2)
	global_transform = t * Transform3D(Basis.IDENTITY, local)
	var look_point: Vector3 = t * Vector3(0.75, 2.15, -14.0)
	look_at(look_point, Vector3.UP)
	fov = 80.0

func _apply_cinematic(delta: float) -> void:
	var t := target.global_transform
	_orbit_angle += delta * 0.17
	var radius: float = target.body_length * 1.15 + 4.5
	var height: float = 3.2 + sin(_orbit_angle * 1.7) * 1.1
	var pos: Vector3 = target.global_position + Vector3(cos(_orbit_angle) * radius, height, sin(_orbit_angle) * radius)
	global_position = pos
	look_at(target.global_position + Vector3(0, 1.8, 0), Vector3.UP)
	fov = 58.0

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var alpha: float = 1.0 - exp(-delta * 5.2)
	_shake_time += delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.6)
	match mode_index:
		0:
			_apply_chase(alpha)
		1:
			_apply_cockpit()
		2:
			_apply_driver_seat()
		3:
			_apply_front()
		4:
			_apply_passenger()
		_:
			_apply_cinematic(delta)
	# Apply camera shake (position + tiny roll) in local space.
	if _shake > 0.001:
		var s: float = _shake * _shake
		var ox: float = sin(_shake_time * 61.0) * 0.16 * s
		var oy: float = cos(_shake_time * 47.0) * 0.12 * s
		global_position += global_transform.basis.x * ox + global_transform.basis.y * oy
		rotate_object_local(Vector3.FORWARD, sin(_shake_time * 39.0) * 0.018 * s)
	if _mode_just_changed:
		_mode_just_changed = false
