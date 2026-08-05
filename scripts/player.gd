extends CharacterBody3D

## ความเร็วเดินตอนสำรวจ
@export var move_speed: float = 5.0
## ความเร็วตอนเล็ง (ช้าลงนิดหน่อย)
@export var aim_move_speed: float = 3.0

@onready var _camera_rig: Node3D = get_node_or_null("../IsoCamera")

func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	# แปลง input ให้สัมพันธ์กับทิศทางกล้อง
	var direction := Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	if camera:
		direction = camera.global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
		direction.y = 0.0
		direction = direction.normalized()
	else:
		direction = Vector3(input_dir.x, 0.0, input_dir.y).normalized()

	var aiming: bool = false
	if _camera_rig != null and _camera_rig.has_method("is_aiming"):
		aiming = _camera_rig.call("is_aiming") as bool
	var speed: float = aim_move_speed if aiming else move_speed

	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = 0.0

	move_and_slide()

	# หันตัวละคร: ตอนเล็งหันตามกล้อง / ตอนเดินหันตามทิศเดิน
	var face := direction
	if aiming and _camera_rig:
		face = -_camera_rig.global_transform.basis.z
		face.y = 0.0
	if face.length_squared() > 0.001:
		var target_yaw := atan2(face.x, face.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-12.0 * delta))
