extends StaticBody3D

## เป้าทดสอบ — เปลี่ยนสีชั่วคราวเมื่อโดนยิง
## และ sync hit box ให้เท่ากับขนาด mesh

@onready var _mesh: MeshInstance3D = $MeshInstance3D
@onready var _collision: CollisionShape3D = $CollisionShape3D

var _flash_left: float = 0.0
var _base_color := Color(0.85, 0.25, 0.2)
var _flash_color := Color(1.0, 0.95, 0.4)
var _material: StandardMaterial3D

func _ready() -> void:
	_sync_hitbox_to_mesh()

	_material = StandardMaterial3D.new()
	_material.albedo_color = _base_color
	_mesh.material_override = _material

## ทำให้ CollisionShape เท่าขนาด + ตำแหน่งของ Mesh
func _sync_hitbox_to_mesh() -> void:
	var box_mesh := _mesh.mesh as BoxMesh
	if box_mesh == null:
		push_warning("Target: mesh ไม่ใช่ BoxMesh จึง sync hit box ไม่ได้")
		return

	# duplicate เพื่อไม่ไปแก้ resource ร่วมกับ scene อื่นโดยไม่ตั้งใจ
	var box_shape := BoxShape3D.new()
	box_shape.size = box_mesh.size
	_collision.shape = box_shape
	# ตำแหน่ง/สเกลเดียวกับ mesh
	_collision.transform = _mesh.transform

func take_hit(_damage: int) -> void:
	_flash_left = 0.2
	_material.albedo_color = _flash_color
	print("Target โดนยิง!")

func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left -= delta
	if _flash_left <= 0.0:
		_material.albedo_color = _base_color
