extends Node3D

func _ready() -> void:
	_build_world()

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.34, 0.43, 0.48)
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.43, 0.52, 0.55)
	environment.fog_density = 0.006
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	add_child(sun)

	# Temporary terrain blockout: the final terrain will use authored meshes/materials.
	var island := MeshInstance3D.new()
	var island_mesh := SphereMesh.new()
	island_mesh.radius = 24.0
	island_mesh.height = 12.0
	island.mesh = island_mesh
	island.position.y = -5.0
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.38, 0.30, 0.20)
	sand.roughness = 1.0
	island.material_override = sand
	add_child(island)

	var ocean := MeshInstance3D.new()
	var ocean_mesh := PlaneMesh.new()
	ocean_mesh.size = Vector2(220, 220)
	ocean.mesh = ocean_mesh
	ocean.position.y = -1.1
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.018, 0.105, 0.14)
	water.roughness = 0.2
	ocean.material_override = water
	add_child(ocean)

	var hill := MeshInstance3D.new()
	var hill_mesh := SphereMesh.new()
	hill_mesh.radius = 16.0
	hill_mesh.height = 13.0
	hill.mesh = hill_mesh
	hill.position = Vector3(0, 1.0, 0)
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.075, 0.14, 0.075)
	grass.roughness = 1.0
	hill.material_override = grass
	add_child(hill)

	var ground := StaticBody3D.new()
	ground.position.y = -0.35
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(48, 1, 48)
	ground_shape.shape = ground_box
	ground.add_child(ground_shape)
	add_child(ground)

	_add_rock(Vector3(-7, 1.0, -4), Vector3(2.2, 1.6, 1.7))
	_add_rock(Vector3(8, 0.4, -8), Vector3(2.8, 1.1, 2.0))
	_add_rock(Vector3(5, 0.8, 6), Vector3(1.7, 1.4, 1.6))
	_add_tree(Vector3(-10, 1.0, 5))
	_add_tree(Vector3(10, 1.0, 2))
	_add_tree(Vector3(-4, 1.0, -11))
	_add_tree(Vector3(12, 1.0, -12))

func _add_rock(pos: Vector3, scale_value: Vector3) -> void:
	var rock := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 1.8
	rock.mesh = mesh
	rock.position = pos
	rock.scale = scale_value
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.18, 0.18)
	material.roughness = 1.0
	rock.material_override = material
	add_child(rock)

func _add_tree(pos: Vector3) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.38
	trunk_mesh.height = 4.2
	trunk.mesh = trunk_mesh
	trunk.position = pos + Vector3(0, 2.1, 0)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.18, 0.095, 0.055)
	trunk.material_override = bark
	add_child(trunk)

	var crown := MeshInstance3D.new()
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.0
	crown_mesh.height = 2.3
	crown.mesh = crown_mesh
	crown.position = pos + Vector3(0, 4.3, 0)
	var leaves := StandardMaterial3D.new()
	leaves.albedo_color = Color(0.045, 0.105, 0.055)
	leaves.roughness = 1.0
	crown.material_override = leaves
	add_child(crown)
