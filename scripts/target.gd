extends StaticBody3D

## เป้าทดสอบ — เปลี่ยนสีชั่วคราวเมื่อโดนยิง

@onready var _mesh: MeshInstance3D = $MeshInstance3D

var _flash_left: float = 0.0
var _base_color := Color(0.85, 0.25, 0.2)
var _flash_color := Color(1.0, 0.95, 0.4)
var _material: StandardMaterial3D

func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = _base_color
	_mesh.material_override = _material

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
