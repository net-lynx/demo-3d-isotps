extends CharacterBody3D

## ความเร็วเดินตอนสำรวจ
@export var move_speed: float = 5.0
## ความเร็วตอนเล็ง (ช้าลงนิดหน่อย)
@export var aim_move_speed: float = 3.0

@onready var _camera_rig: Node3D = get_node_or_null("../IsoCamera")
@onready var _crosshair: Control = get_node_or_null("../HUD/Crosshair")
@onready var _arm: MeshInstance3D = $Arm
@onready var _hand: MeshInstance3D = $Hand
@onready var _weapons: Array[Node3D] = [
	$Hand/WeaponSocket/Baton,
	$Hand/WeaponSocket/Pistol,
	$Hand/WeaponSocket/Shotgun,
]

## 0 = Baton, 1 = Pistol, 2 = Shotgun
var _weapon_index: int = 0
## เวลารอคูลดาวน์ก่อนยิงนัดถัดไป
var _fire_cooldown: float = 0.0

## ข้อมูลอาวุธแบบง่าย: ระยะ / จำนวนลำแสง / การกระจาย / คูลดาวน์
const WEAPON_STATS := [
	{"range": 2.0, "pellets": 1, "spread": 0.0, "cooldown": 0.45},
	{"range": 40.0, "pellets": 1, "spread": 0.0, "cooldown": 0.28},
	{"range": 18.0, "pellets": 6, "spread": 0.09, "cooldown": 0.85},
]

# Idle (isometric) — ถืออาวุธต่ำข้างลำตัว
var _arm_idle := Transform3D(
	Basis.from_euler(Vector3(deg_to_rad(50.0), deg_to_rad(8.0), deg_to_rad(-12.0))),
	Vector3(0.42, 0.88, 0.18)
)
var _hand_idle := Transform3D(
	Basis.from_euler(Vector3(deg_to_rad(45.0), deg_to_rad(5.0), deg_to_rad(-8.0))),
	Vector3(0.5, 0.58, 0.32)
)

# Aim / Shoot (TPS) — ยกอาวุธประทับบ่า ชี้ไปข้างหน้า
var _arm_aim := Transform3D(
	Basis.from_euler(Vector3(deg_to_rad(-8.0), deg_to_rad(6.0), deg_to_rad(4.0))),
	Vector3(0.3, 1.38, 0.32)
)
var _hand_aim := Transform3D(
	Basis.from_euler(Vector3(deg_to_rad(-10.0), deg_to_rad(2.0), 0.0)),
	Vector3(0.26, 1.45, 0.72)
)

func _ready() -> void:
	_equip_weapon(_weapon_index)
	_apply_weapon_pose(0.0)

func _unhandled_input(event: InputEvent) -> void:
	# กด 1 / 2 / 3 เพื่อสลับอาวุธ
	if event.is_action_pressed("weapon_1"):
		_equip_weapon(0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("weapon_2"):
		_equip_weapon(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("weapon_3"):
		_equip_weapon(2)
		get_viewport().set_input_as_handled()
	# คลิกซ้ายยิงได้เฉพาะตอนเล็ง (TPS)
	elif event.is_action_pressed("fire"):
		if _try_fire():
			get_viewport().set_input_as_handled()

func _equip_weapon(index: int) -> void:
	_weapon_index = clampi(index, 0, _weapons.size() - 1)
	for i in _weapons.size():
		_weapons[i].visible = (i == _weapon_index)

func _is_aiming() -> bool:
	if _camera_rig != null and _camera_rig.has_method("is_aiming"):
		return _camera_rig.call("is_aiming") as bool
	return false

func _try_fire() -> bool:
	if not _is_aiming():
		return false
	if _fire_cooldown > 0.0:
		return false

	var stats: Dictionary = WEAPON_STATS[_weapon_index]
	_fire_cooldown = stats["cooldown"]
	_fire_weapon(stats)
	return true

func _fire_weapon(stats: Dictionary) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return

	var origin := camera.global_position
	# ทิศหน้ากล้อง (Camera3D มองไปทาง -Z ของ basis)
	var forward := -camera.global_transform.basis.z
	var right := camera.global_transform.basis.x
	var up := camera.global_transform.basis.y
	var max_range: float = stats["range"]
	var pellets: int = stats["pellets"]
	var spread: float = stats["spread"]

	for _i in pellets:
		var dir := forward
		# Shotgun: กระจายทิศเล็กน้อยรอบศูนย์กลาง
		if spread > 0.0:
			dir = (forward
				+ right * randf_range(-spread, spread)
				+ up * randf_range(-spread, spread)).normalized()
		_raycast_shot(origin, dir, max_range)

func _raycast_shot(origin: Vector3, direction: Vector3, max_range: float) -> void:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		origin,
		origin + direction * max_range
	)
	# ไม่ให้ยิงโดนตัวเอง
	query.exclude = [self]

	var result := space.intersect_ray(query)
	if result.is_empty():
		# ไม่โดนอะไร — แสดงจุดปลายระยะเพื่อดูทิศยิง
		_spawn_hit_marker(origin + direction * max_range, false)
		return

	var hit_pos: Vector3 = result["position"]
	_spawn_hit_marker(hit_pos, true)

	var collider: Object = result["collider"]
	if collider != null and collider.has_method("take_hit"):
		collider.call("take_hit", 1)

func _spawn_hit_marker(pos: Vector3, hit_something: bool) -> void:
	var marker := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.08 if hit_something else 0.05
	sphere.height = sphere.radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.35, 0.1) if hit_something else Color(0.7, 0.7, 0.7)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = mat
	marker.mesh = sphere
	get_tree().current_scene.add_child(marker)
	marker.global_position = pos

	# ลบจุดมาร์คหลังสั้น ๆ
	var timer := get_tree().create_timer(0.35)
	timer.timeout.connect(marker.queue_free)

func _get_aim_blend() -> float:
	if _camera_rig != null and _camera_rig.has_method("get_aim_blend"):
		return _camera_rig.call("get_aim_blend") as float
	return 1.0 if _is_aiming() else 0.0

func _apply_weapon_pose(blend: float) -> void:
	# ผสมท่า idle ↔ ประทับบ่า ตามกล้อง explore/TPS
	_arm.transform = _arm_idle.interpolate_with(_arm_aim, blend)
	_hand.transform = _hand_idle.interpolate_with(_hand_aim, blend)

func _physics_process(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	var aiming := _is_aiming()
	_apply_weapon_pose(_get_aim_blend())
	if _crosshair:
		_crosshair.visible = aiming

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
