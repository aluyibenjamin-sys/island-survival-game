extends Node3D

func _ready() -> void:
	_build_shelter()

func _build_shelter() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.19, 0.105, 0.055)
	wood.roughness = 0.94
	var tarp := StandardMaterial3D.new()
	tarp.albedo_color = Color(0.105, 0.16, 0.105)
	tarp.roughness = 1.0
	tarp.cull_mode = BaseMaterial3D.CULL_DISABLED
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.25, 0.19, 0.105)
	leaf_mat.roughness = 1.0

	_add_box("Raised floor", Vector3(3.8, 0.18, 3.1), Vector3(0, 0.12, 0), wood, Vector3.ZERO, false)
	for x in [-1.58, 1.58]:
		for z in [-1.22, 1.22]:
			_add_box("Support post", Vector3(0.18, 2.45, 0.18), Vector3(x, 1.35, z), wood)
	_add_box("Rear wall", Vector3(3.35, 2.0, 0.14), Vector3(0, 1.2, -1.28), wood)
	_add_box("Roof tarp", Vector3(4.05, 0.13, 3.55), Vector3(0, 2.55, -0.05), tarp, Vector3(deg_to_rad(-9.0), 0, 0))
	_add_box("Sleeping mat", Vector3(1.55, 0.1, 1.95), Vector3(0, 0.28, -0.35), leaf_mat, Vector3.ZERO, false)
	_add_box("Front crossbar", Vector3(3.5, 0.16, 0.16), Vector3(0, 2.35, 1.2), wood)

func _add_box(part_name: String, dimensions: Vector3, part_position: Vector3, material: Material, part_rotation: Vector3 = Vector3.ZERO, collidable: bool = true) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	part.mesh = mesh
	part.material_override = material
	if collidable:
		var body := StaticBody3D.new()
		body.position = part_position
		body.rotation = part_rotation
		add_child(body)
		body.add_child(part)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collision.shape = shape
		body.add_child(collision)
	else:
		part.position = part_position
		part.rotation = part_rotation
		add_child(part)
