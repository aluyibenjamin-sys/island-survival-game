extends Node3D

var flame: MeshInstance3D
var fire_light: OmniLight3D
var elapsed := 0.0

func _ready() -> void:
	_build_fire()

func _build_fire() -> void:
	var stone_material := StandardMaterial3D.new()
	stone_material.albedo_color = Color(0.22, 0.24, 0.23)
	stone_material.roughness = 1.0
	for index in range(7):
		var angle := TAU * float(index) / 7.0
		var stone := MeshInstance3D.new()
		var stone_mesh := SphereMesh.new()
		stone_mesh.radius = 0.22
		stone_mesh.height = 0.28
		stone.mesh = stone_mesh
		stone.position = Vector3(cos(angle) * 0.62, 0.12, sin(angle) * 0.62)
		stone.scale = Vector3(1.0, 0.72, 1.0)
		stone.material_override = stone_material
		add_child(stone)

	var log_material := StandardMaterial3D.new()
	log_material.albedo_color = Color(0.19, 0.085, 0.035)
	log_material.roughness = 1.0
	for angle in [0.0, PI * 0.5]:
		var log := MeshInstance3D.new()
		var log_mesh := CylinderMesh.new()
		log_mesh.top_radius = 0.09
		log_mesh.bottom_radius = 0.09
		log_mesh.height = 1.15
		log.mesh = log_mesh
		log.position.y = 0.19
		log.rotation.z = PI * 0.5
		log.rotation.y = angle
		log.material_override = log_material
		add_child(log)

	flame = MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.34
	flame_mesh.height = 0.9
	flame.mesh = flame_mesh
	flame.position.y = 0.62
	flame.scale = Vector3(0.72, 1.35, 0.72)
	var flame_material := StandardMaterial3D.new()
	flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_material.albedo_color = Color(1.0, 0.31, 0.045)
	flame_material.emission_enabled = true
	flame_material.emission = Color(1.0, 0.16, 0.015)
	flame_material.emission_energy_multiplier = 2.2
	flame.material_override = flame_material
	add_child(flame)

	fire_light = OmniLight3D.new()
	fire_light.position.y = 1.0
	fire_light.light_color = Color(1.0, 0.43, 0.16)
	fire_light.light_energy = 1.7
	fire_light.omni_range = 9.0
	fire_light.shadow_enabled = false
	add_child(fire_light)

func _process(delta: float) -> void:
	elapsed += delta
	if flame != null:
		flame.scale.y = 1.25 + sin(elapsed * 8.0) * 0.12
		flame.scale.x = 0.72 + sin(elapsed * 11.0) * 0.055
	if fire_light != null:
		fire_light.light_energy = 1.55 + sin(elapsed * 13.0) * 0.22
