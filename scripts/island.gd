extends Node3D

const ISLAND_RADIUS := 34.0
const TERRAIN_RESOLUTION := 72
var terrain_noise: FastNoiseLite
var sun: DirectionalLight3D
var world_environment: Environment
@export var day_cycle_seconds := 720.0
var day_phase := 0.22
var wolf_respawn_check_clock := 0.0
var world_elapsed_seconds := 0.0
var world_time_save_clock := 0.0

func _ready() -> void:
	var saved_world := ConfigFile.new()
	if saved_world.load("user://world_state.cfg") == OK:
		world_elapsed_seconds = float(saved_world.get_value("world", "elapsed_seconds", 0.0))
	await _build_world()

func _process(delta: float) -> void:
	world_elapsed_seconds += delta
	world_time_save_clock += delta
	if world_time_save_clock >= 10.0:
		world_time_save_clock = 0.0
		_save_world_elapsed_time()
	# World construction yields across frames on mobile; don't touch scene references until ready.
	if sun == null or world_environment == null:
		return
	day_phase = fposmod(day_phase + delta / day_cycle_seconds, 1.0)
	var sun_angle := day_phase * TAU
	var daylight := sin(sun_angle)
	sun.rotation_degrees = Vector3(-daylight * 58.0, -28.0, 0.0)
	sun.light_energy = clampf(0.12 + maxf(daylight, 0.0) * 1.05, 0.08, 1.17)
	var night_color := Color(0.045, 0.075, 0.13)
	var day_color := Color(0.48, 0.56, 0.58)
	world_environment.ambient_light_color = night_color.lerp(day_color, clampf(daylight * 0.85 + 0.2, 0.0, 1.0))
	wolf_respawn_check_clock += delta
	if wolf_respawn_check_clock >= 5.0:
		wolf_respawn_check_clock = 0.0
		_try_respawn_wolves()
		_try_respawn_deer()

func advance_to_morning() -> void:
	var time_skip := fposmod(0.22 - day_phase, 1.0) * day_cycle_seconds
	world_elapsed_seconds += time_skip
	day_phase = 0.22
	_save_world_elapsed_time()

func _save_world_elapsed_time() -> void:
	var state := ConfigFile.new()
	state.load("user://world_state.cfg")
	state.set_value("world", "elapsed_seconds", world_elapsed_seconds)
	state.save("user://world_state.cfg")

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	world_environment = environment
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

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.light_energy = 1.05
	sun.shadow_enabled = not OS.has_feature("mobile")
	add_child(sun)

	_create_terrain()
	# Let the mobile renderer finish terrain and collision setup before loading animated creatures.
	await get_tree().process_frame

	var ocean := MeshInstance3D.new()
	var ocean_mesh := PlaneMesh.new()
	ocean_mesh.size = Vector2(240, 240)
	ocean.mesh = ocean_mesh
	ocean.position.y = -1.45
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.018, 0.105, 0.14)
	water.roughness = 0.2
	ocean.material_override = water
	add_child(ocean)

	_add_rock(Vector3(-7, 0.4, -4), Vector3(2.2, 1.6, 1.7))
	_add_rock(Vector3(8, 0.0, -8), Vector3(2.8, 1.1, 2.0))
	_add_rock(Vector3(5, 0.4, 6), Vector3(1.7, 1.4, 1.6))
	_add_tree(Vector3(-10, 0.2, 5))
	_add_tree(Vector3(10, 0.0, 2))
	_add_tree(Vector3(-4, 0.0, -11))
	_add_tree(Vector3(12, 0.0, -12))
	_add_tree(Vector3(-17, -0.4, -4))
	_add_tree(Vector3(18, -0.4, 9))
	_add_tree(Vector3(2, 0.0, -20))
	_add_noise_hazard(Vector3(-12.0, 0.0, -8.0), "forest_branch_01")
	_add_noise_hazard(Vector3(-21.0, 0.0, -15.0), "forest_branch_02")
	_add_noise_hazard(Vector3(7.0, 0.0, -15.0), "forest_branch_03")
	_add_noise_hazard(Vector3(15.0, 0.0, 6.0), "forest_branch_04")
	_add_noise_hazard(Vector3(-5.0, 0.0, 18.0), "forest_branch_05")
	_add_pickup(Vector3(-25.0, 0.0, -4.0), "thermal_goggles", 1, "thermal_goggles_cache")
	_add_pickup(Vector3(-1.5, 0.0, 5.0), "wood", 2, "beach_wood")
	_add_pickup(Vector3(1.0, 0.0, 3.0), "stone", 2, "beach_stone")
	_add_pickup(Vector3(2.8, 0.0, 6.0), "fiber", 3, "beach_fiber")
	_add_pickup(Vector3(-3.0, 0.0, 1.0), "berries", 1, "beach_berries")
	_add_pickup(Vector3(3.8, 0.0, 2.0), "coconuts", 1, "beach_coconuts")
	var forest_rng := RandomNumberGenerator.new()
	forest_rng.seed = 481516
	for index in range(24):
		var angle := forest_rng.randf_range(0.0, TAU)
		var radius := forest_rng.randf_range(11.0, 27.0)
		var tree_position := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		_add_tree(tree_position)

	# Extra gathering spots pull the player inland before the first craft.
	for index in range(14):
		var angle := forest_rng.randf_range(0.0, TAU)
		var radius := forest_rng.randf_range(12.0, 25.0)
		var resource_position := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		_add_pickup(resource_position, "wood", 1, "forest_wood_%02d" % index)
	for index in range(8):
		var angle := forest_rng.randf_range(0.0, TAU)
		var radius := forest_rng.randf_range(12.0, 25.0)
		var resource_position := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		_add_pickup(resource_position, "stone", 1, "forest_stone_%02d" % index)
	for index in range(8):
		var angle := forest_rng.randf_range(0.0, TAU)
		var radius := forest_rng.randf_range(12.0, 25.0)
		var resource_position := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		_add_pickup(resource_position, "fiber", 1, "forest_fiber_%02d" % index)
	for index in range(6):
		var angle := forest_rng.randf_range(0.0, TAU)
		var radius := forest_rng.randf_range(13.0, 26.0)
		var resource_position := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		_add_pickup(resource_position, "berries", 1, "forest_berries_%02d" % index)
	for index in range(6):
		var angle := forest_rng.randf_range(0.0, TAU)
		var radius := forest_rng.randf_range(13.0, 26.0)
		var resource_position := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		_add_pickup(resource_position, "coconuts", 1, "forest_coconuts_%02d" % index)

	var player_target := get_node_or_null("Player") as Node3D
	_add_wolf(Vector3(-16.0, 0.0, -13.0), player_target, "forest_wolf_01")
	await get_tree().process_frame
	_add_wolf(Vector3(-19.0, 0.0, -10.0), player_target, "forest_wolf_02")
	await get_tree().process_frame
	_add_wolf(Vector3(-13.0, 0.0, -17.0), player_target, "forest_wolf_03")
	await get_tree().process_frame
	_add_deer(Vector3(-23.0, 0.0, -3.0), "forest_deer_01")
	await get_tree().process_frame
	_add_deer(Vector3(20.0, 0.0, -17.0), "forest_deer_02")
	await get_tree().process_frame
	_add_deer(Vector3(23.0, 0.0, 12.0), "forest_deer_03")

func _add_noise_hazard(pos: Vector3, hazard_id: String) -> void:
	var hazard_script = load("res://scripts/noise_hazard.gd")
	var hazard := Area3D.new()
	hazard.set_script(hazard_script)
	hazard.name = hazard_id
	hazard.position = Vector3(pos.x, _height_at(pos.x, pos.z, terrain_noise) + 0.12, pos.z)
	hazard.set("hazard_id", hazard_id)
	add_child(hazard)

func _add_wolf(pos: Vector3, target_node: Node3D, wolf_id: String) -> void:
	var wolf_script = load("res://scripts/wolf_enemy.gd")
	if wolf_script.was_killed(wolf_id):
		return
	var wolf := CharacterBody3D.new()
	wolf.set_script(wolf_script)
	wolf.name = wolf_id
	wolf.set("target", target_node)
	wolf.set("wolf_id", wolf_id)
	wolf.position = Vector3(pos.x, _height_at(pos.x, pos.z, terrain_noise), pos.z)
	add_child(wolf)

func _try_respawn_wolves() -> void:
	var target_node := get_node_or_null("Player") as Node3D
	var wolf_spawns := [
		{"id": "forest_wolf_01", "position": Vector3(-16.0, 0.0, -13.0)},
		{"id": "forest_wolf_02", "position": Vector3(-19.0, 0.0, -10.0)},
		{"id": "forest_wolf_03", "position": Vector3(-13.0, 0.0, -17.0)}
	]
	for spawn in wolf_spawns:
		if get_node_or_null(spawn["id"]) == null:
			_add_wolf(spawn["position"], target_node, spawn["id"])

func _add_deer(pos: Vector3, deer_id: String) -> void:
	var deer_script = load("res://scripts/deer_prey.gd")
	if deer_script.was_killed(deer_id):
		return
	var deer := CharacterBody3D.new()
	deer.set_script(deer_script)
	deer.name = deer_id
	deer.set("deer_id", deer_id)
	deer.position = Vector3(pos.x, _height_at(pos.x, pos.z, terrain_noise), pos.z)
	add_child(deer)

func _try_respawn_deer() -> void:
	var deer_spawns := [
		{"id": "forest_deer_01", "position": Vector3(-23.0, 0.0, -3.0)},
		{"id": "forest_deer_02", "position": Vector3(20.0, 0.0, -17.0)},
		{"id": "forest_deer_03", "position": Vector3(23.0, 0.0, 12.0)}
	]
	for spawn in deer_spawns:
		if get_node_or_null(spawn["id"]) == null:
			_add_deer(spawn["position"], spawn["id"])

func emit_noise(noise_position: Vector3, loudness: float) -> void:
	for node in get_children():
		if node.has_method("hear_noise"):
			node.hear_noise(noise_position, loudness)

func alert_pack_flee(death_position: Vector3, dead_wolf: Node) -> void:
	for node in get_children():
		if node != dead_wolf and node.has_method("flee_from_pack_death"):
			node.flee_from_pack_death(death_position)

func spawn_wolf_meat(pos: Vector3, stable_id: String) -> void:
	var generation := floori(world_elapsed_seconds / 1440.0)
	_add_pickup(pos, "meat", 1, stable_id + "_%d" % generation)

func spawn_deer_meat(pos: Vector3, stable_id: String) -> void:
	var generation := floori(world_elapsed_seconds / 2160.0)
	_add_pickup(pos, "meat", 2, stable_id + "_%d" % generation)

func _create_terrain() -> void:
	terrain_noise = FastNoiseLite.new()
	terrain_noise.seed = 8241
	terrain_noise.frequency = 0.055
	terrain_noise.fractal_octaves = 4
	terrain_noise.fractal_gain = 0.48

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := (ISLAND_RADIUS * 2.0) / float(TERRAIN_RESOLUTION)
	for z in range(TERRAIN_RESOLUTION):
		for x in range(TERRAIN_RESOLUTION):
			var x0 := -ISLAND_RADIUS + float(x) * step
			var z0 := -ISLAND_RADIUS + float(z) * step
			var x1 := x0 + step
			var z1 := z0 + step
			var p00 := Vector3(x0, _height_at(x0, z0, terrain_noise), z0)
			var p10 := Vector3(x1, _height_at(x1, z0, terrain_noise), z0)
			var p01 := Vector3(x0, _height_at(x0, z1, terrain_noise), z1)
			var p11 := Vector3(x1, _height_at(x1, z1, terrain_noise), z1)
			_add_triangle(surface, p00, p01, p10)
			_add_triangle(surface, p10, p01, p11)
	surface.generate_normals()
	var terrain_mesh := surface.commit()

	var terrain_material := StandardMaterial3D.new()
	terrain_material.albedo_color = Color(0.105, 0.16, 0.085)
	terrain_material.roughness = 1.0
	terrain_mesh.surface_set_material(0, terrain_material)

	var terrain := MeshInstance3D.new()
	terrain.mesh = terrain_mesh
	add_child(terrain)

	var terrain_body := StaticBody3D.new()
	var terrain_collision := CollisionShape3D.new()
	terrain_collision.shape = terrain_mesh.create_trimesh_shape()
	terrain_body.add_child(terrain_collision)
	add_child(terrain_body)

func _height_at(x: float, z: float, noise: FastNoiseLite) -> float:
	var distance := Vector2(x, z).length()
	var edge := clampf(1.0 - distance / ISLAND_RADIUS, 0.0, 1.0)
	var broad_hill: float = pow(edge, 0.72) * 8.0 - 1.55
	var detail := noise.get_noise_2d(x, z) * 1.05
	var ridges := absf(noise.get_noise_2d(x * 1.8 + 120.0, z * 1.8)) * 0.45
	return broad_hill + detail + ridges

func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

func _add_rock(pos: Vector3, scale_value: Vector3) -> void:
	var rock_id := "rock_%.1f_%.1f" % [pos.x, pos.z]
	var rock_script = load("res://scripts/harvestable_rock.gd")
	if rock_script.was_mined(rock_id):
		return
	var rock := MeshInstance3D.new()
	var mesh: Mesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 1.8
	rock.mesh = mesh
	rock.position = Vector3(pos.x, _height_at(pos.x, pos.z, terrain_noise) + pos.y, pos.z)
	rock.scale = scale_value
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.18, 0.18)
	material.roughness = 1.0
	rock.material_override = material
	add_child(rock)

	var rock_body := StaticBody3D.new()
	rock_body.position = rock.position
	var rock_collision := CollisionShape3D.new()
	var rock_shape := SphereShape3D.new()
	rock_shape.radius = maxf(scale_value.x, maxf(scale_value.y, scale_value.z)) * 0.82
	rock_collision.shape = rock_shape
	rock_body.add_child(rock_collision)
	rock_body.set_script(rock_script)
	rock_body.collision_layer = 2
	rock_body.add_to_group("mineable_rocks")
	rock_body.set("rock_id", rock_id)
	rock_body.set("rock_visual", rock)
	add_child(rock_body)

func _add_tree(pos: Vector3) -> void:
	var tree_id := "tree_%.1f_%.1f" % [pos.x, pos.z]
	var harvest_script = load("res://scripts/harvestable_tree.gd")
	if harvest_script.was_harvested(tree_id):
		return
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.38
	trunk_mesh.height = 4.2
	trunk.mesh = trunk_mesh
	var ground_y := _height_at(pos.x, pos.z, terrain_noise) + pos.y
	trunk.position = Vector3(pos.x, ground_y + 2.1, pos.z)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.18, 0.095, 0.055)
	trunk.material_override = bark
	add_child(trunk)

	var tree_body := StaticBody3D.new()
	tree_body.position = Vector3(pos.x, ground_y, pos.z)
	var trunk_collision := CollisionShape3D.new()
	var trunk_shape := CapsuleShape3D.new()
	trunk_shape.radius = 0.52
	trunk_shape.height = 4.2
	trunk_collision.shape = trunk_shape
	trunk_collision.position.y = 2.1
	tree_body.add_child(trunk_collision)
	tree_body.set_script(harvest_script)
	tree_body.collision_layer = 2
	tree_body.add_to_group("harvestable_trees")
	tree_body.set("tree_id", tree_id)
	tree_body.set("trunk_visual", trunk)
	add_child(tree_body)

	var crown := MeshInstance3D.new()
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.0
	crown_mesh.height = 2.3
	crown.mesh = crown_mesh
	crown.position = Vector3(pos.x, ground_y + 4.3, pos.z)
	var leaves := StandardMaterial3D.new()
	leaves.albedo_color = Color(0.045, 0.105, 0.055)
	leaves.roughness = 1.0
	crown.material_override = leaves
	tree_body.set("crown_visual", crown)
	add_child(crown)

func _add_pickup(pos: Vector3, kind: String, quantity: int, stable_id: String) -> void:
	var pickup_script = load("res://scripts/resource_pickup.gd")
	if pickup_script.was_collected(stable_id):
		return
	var pickup := Area3D.new()
	pickup.set_script(pickup_script)
	pickup.resource_type = kind
	pickup.amount = quantity
	pickup.pickup_id = stable_id
	pickup.position = Vector3(pos.x, _height_at(pos.x, pos.z, terrain_noise) + 0.65, pos.z)
	pickup.collision_layer = 2
	pickup.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.9
	shape_node.shape = shape
	pickup.add_child(shape_node)
	var visual := MeshInstance3D.new()
	var mesh: Mesh = SphereMesh.new()
	(mesh as SphereMesh).radius = 0.48
	mesh.height = 0.85
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.roughness = 0.72
	match kind:
		"wood":
			material.albedo_color = Color(0.48, 0.23, 0.09)
			visual.scale = Vector3(1.3, 0.55, 0.55)
		"stone":
			material.albedo_color = Color(0.34, 0.39, 0.4)
			visual.scale = Vector3(0.9, 0.75, 0.9)
		"fiber":
			material.albedo_color = Color(0.28, 0.48, 0.19)
			visual.scale = Vector3(0.55, 1.2, 0.55)
		"berries":
			material.albedo_color = Color(0.68, 0.055, 0.075)
			visual.scale = Vector3(0.72, 0.72, 0.72)
		"coconuts":
			material.albedo_color = Color(0.43, 0.25, 0.12)
			visual.scale = Vector3(0.82, 0.7, 0.82)
		"meat":
			material.albedo_color = Color(0.43, 0.12, 0.085)
			visual.scale = Vector3(1.0, 0.45, 0.72)
		"thermal_goggles":
			var equipment_case := BoxMesh.new()
			equipment_case.size = Vector3(0.9, 0.42, 0.58)
			mesh = equipment_case
			material.albedo_color = Color(0.035, 0.09, 0.12)
			material.emission_enabled = true
			material.emission = Color(0.02, 0.34, 0.48)
			material.emission_energy_multiplier = 0.65
			visual.scale = Vector3.ONE
	visual.material_override = material
	pickup.add_child(visual)
	add_child(pickup)
