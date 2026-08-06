extends Node3D

## Node ที่กล้องต้องตาม (ปกติคือ Player)
@export var target: Node3D

## ความเร็วตามตัวละคร
@export var follow_speed: float = 10.0

## --- Explore (isometric) ---
@export var rotate_speed: float = 2.4
@export var rotate_smoothing: float = 12.0
@export var explore_offset: Vector3 = Vector3(0.0, 10.0, 10.0)
@export var explore_fov: float = 40.0
## ความไวตอนลาก Middle Mouse เพื่อหมุน isometric
@export var orbit_sensitivity: float = 0.005

## --- Aim (over-the-shoulder) ---
@export var aim_offset: Vector3 = Vector3(0.65, 1.55, 1.8)
@export var aim_fov: float = 65.0
@export var mouse_sensitivity: float = 0.003
@export var min_pitch: float = -0.55
@export var max_pitch: float = 0.4
## ความเร็วผสมระหว่าง explore ↔ aim (ยิ่งสูงยิ่งตัดไว)
@export var aim_blend_speed: float = 7.0

@onready var camera: Camera3D = $Camera3D

# Q/E: -1 = ขวา, 1 = ซ้าย
var _desired_dir: float = 0.0
var _current_dir: float = 0.0

var _explore_yaw: float = 0.0
var _aim_yaw: float = 0.0
var _aim_pitch: float = 0.0

## true = อยู่ในโหมด TPS (toggle ด้วยคลิกขวา)
var _aim_active: bool = false
## กด Middle Mouse ค้างเพื่อลากหมุน isometric
var _orbit_dragging: bool = false
## 0 = explore เต็ม, 1 = aim เต็ม
var _aim_blend: float = 0.0

# มุมกล้อง explore เดิม (~45 องศา มองลง)
var _explore_cam_basis: Basis = Basis(
	Vector3(1.0, 0.0, 0.0),
	Vector3(0.0, 0.707107, -0.707107),
	Vector3(0.0, 0.707107, 0.707107)
)

func _ready() -> void:
	camera.current = true
	if target == null:
		target = get_node_or_null("../Player") as Node3D
	_explore_yaw = rotation.y
	_aim_yaw = rotation.y
	_apply_camera_frame(0.0)

func is_aiming() -> bool:
	return _aim_blend > 0.5

func get_aim_blend() -> float:
	return _aim_blend

func _unhandled_input(event: InputEvent) -> void:
	# คลิกขวา = สลับเข้า/ออกโหมด TPS
	if event.is_action_pressed("aim"):
		if _aim_active:
			_exit_aim()
		else:
			_enter_aim()
		get_viewport().set_input_as_handled()
		return

	# ตอนเล็ง: เมาส์หมุนมุมมอง
	if _aim_active and event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_aim_yaw -= motion.relative.x * mouse_sensitivity
		_aim_pitch -= motion.relative.y * mouse_sensitivity
		_aim_pitch = clampf(_aim_pitch, min_pitch, max_pitch)
		get_viewport().set_input_as_handled()
		return

	# ตอนสำรวจ: Middle Mouse ค้าง + ลาก เพื่อหมุนกล้อง
	if not _aim_active:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_MIDDLE:
				_orbit_dragging = mb.pressed
				get_viewport().set_input_as_handled()
				return

		if _orbit_dragging and event is InputEventMouseMotion:
			var orbit_motion := event as InputEventMouseMotion
			_explore_yaw -= orbit_motion.relative.x * orbit_sensitivity
			get_viewport().set_input_as_handled()
			return

	# ตอนสำรวจ: Q / E หมุนกล้อง (ทางเลือกคีย์บอร์ด)
	if _aim_active:
		return

	if event.is_action_pressed("camera_left"):
		_desired_dir = -1.0
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_right"):
		_desired_dir = 1.0
		get_viewport().set_input_as_handled()
	elif event.is_action_released("camera_left"):
		_desired_dir = 1.0 if Input.is_action_pressed("camera_right") else 0.0
		get_viewport().set_input_as_handled()
	elif event.is_action_released("camera_right"):
		_desired_dir = -1.0 if Input.is_action_pressed("camera_left") else 0.0
		get_viewport().set_input_as_handled()

func _enter_aim() -> void:
	_aim_active = true
	_orbit_dragging = false
	# เริ่มมุม aim จากมุม explore ปัจจุบัน เพื่อไม่กระตุก
	_aim_yaw = _explore_yaw
	_desired_dir = 0.0
	_current_dir = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_aim() -> void:
	_aim_active = false
	# คืนมุม explore จากมุมที่เล็งไว้
	_explore_yaw = _aim_yaw
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	var target_blend := 1.0 if _aim_active else 0.0
	_aim_blend = lerpf(_aim_blend, target_blend, 1.0 - exp(-aim_blend_speed * delta))

	# หมุนแบบ explore เฉพาะตอนยังไม่เข้า aim (Q/E)
	if not _aim_active:
		_current_dir = lerpf(_current_dir, _desired_dir, 1.0 - exp(-rotate_smoothing * delta))
		if absf(_current_dir) > 0.001:
			_explore_yaw += _current_dir * rotate_speed * delta

	# ผสม yaw ระหว่างสองโหมด
	rotation.y = lerp_angle(_explore_yaw, _aim_yaw, _aim_blend)
	_apply_camera_frame(_aim_blend)

	if target == null:
		return

	# ตาม Player — ตอน aim ยกลูกศรไปประมาณอกเล็กน้อย
	var follow_point := target.global_position + Vector3(0.0, lerpf(0.0, 1.2, _aim_blend), 0.0)
	global_position = global_position.lerp(follow_point, follow_speed * delta)

func _apply_camera_frame(blend: float) -> void:
	camera.position = explore_offset.lerp(aim_offset, blend)
	camera.fov = lerpf(explore_fov, aim_fov, blend)

	# หมุนกล้องท้องถิ่น: explore มองลง / aim ก้มเงยตามเมาส์
	var aim_basis := Basis.from_euler(Vector3(_aim_pitch, 0.0, 0.0))
	var from_q := _explore_cam_basis.get_rotation_quaternion()
	var to_q := aim_basis.get_rotation_quaternion()
	camera.quaternion = from_q.slerp(to_q, blend)
