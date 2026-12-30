extends SceneTree

func _initialize() -> void:
	call_deferred("_run_wildlife_test")

func _run_wildlife_test() -> void:
	if FileAccess.file_exists("user://world_state.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://world_state.cfg"))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for frame in range(8):
		await process_frame
	var deer: Array = []
	var wolves: Array = []
	for node in scene.get_children():
		if node.is_in_group("prey_animals"):
			deer.append(node)
		elif node.is_in_group("predators"):
			wolves.append(node)
	assert(deer.size() == 3, "Expected three deer in separate forest clearings")
	assert(wolves.size() == 3, "Expected the starting wolf pack")
	for animal in deer:
		assert(animal.get_node_or_null("DeerVisual") != null, "Animated deer model missing")
		assert(animal.animation_player != null, "Deer AnimationPlayer missing")
		assert(animal.animation_names.has("Idle"), "Deer idle clip missing")
		assert(animal.animation_names.has("Walk"), "Deer walk clip missing")
		assert(animal.animation_names.has("Trot"), "Deer trot clip missing")
	deer[0].set_thermal_vision(true)
	assert(deer[0].thermal_outline_active, "Nearby deer should appear in thermal vision")
	deer[0].hear_noise(deer[0].global_position + Vector3(0.0, 0.0, 1.0), 12.0)
	assert(deer[0].flee_timer > 0.0, "Deer did not flee from nearby noise")
	var hunted_prey: Variant = wolves[0]._find_nearest_prey()
	assert(hunted_prey != null, "Wolves should detect nearby deer as prey")
	var deer_health := float(hunted_prey.get("health"))
	wolves[0].global_position = hunted_prey.global_position + Vector3(0.0, 0.0, 1.0)
	wolves[0].attack_cooldown = 0.0
	wolves[0].attack_animation_time = 0.0
	wolves[0].investigation_timer = 0.0
	wolves[0].flee_timer = 0.0
	wolves[0]._physics_process(0.016)
	assert(float(hunted_prey.get("health")) < deer_health, "Wolf did not attack nearby deer")
	var wolf_id := str(wolves[0].get("wolf_id"))
	var wolf_script = load("res://scripts/wolf_enemy.gd")
	wolves[0].take_damage(100.0)
	assert(wolf_script.was_killed(wolf_id), "Wolf death should start its recovery timer")
	wolves[0].queue_free()
	await process_frame
	var state := ConfigFile.new()
	assert(state.load("user://world_state.cfg") == OK, "Wolf recovery state was not saved")
	var respawn_at := float(state.get_value("wolf_respawn_at", wolf_id, 0.0))
	state.set_value("world", "elapsed_seconds", respawn_at + 1.0)
	state.save("user://world_state.cfg")
	assert(not wolf_script.was_killed(wolf_id), "Wolf should be eligible after its two-day recovery period")
	scene._try_respawn_wolves()
	assert(scene.get_node_or_null(wolf_id) != null, "Wolf pack member did not return after recovery")
	var deer_id := str(deer[0].get("deer_id"))
	var deer_script = load("res://scripts/deer_prey.gd")
	deer[0].take_damage(100.0)
	assert(deer_script.was_killed(deer_id), "Deer death should start its recovery timer")
	deer[0].queue_free()
	await process_frame
	assert(state.load("user://world_state.cfg") == OK, "Deer recovery state was not saved")
	var deer_respawn_at := float(state.get_value("deer_respawn_at", deer_id, 0.0))
	state.set_value("world", "elapsed_seconds", deer_respawn_at + 1.0)
	state.save("user://world_state.cfg")
	assert(not deer_script.was_killed(deer_id), "Deer should return after its three-day recovery period")
	scene._try_respawn_deer()
	assert(scene.get_node_or_null(deer_id) != null, "Deer did not return to its clearing after recovery")
	if FileAccess.file_exists("user://world_state.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://world_state.cfg"))
	print("WILDLIFE TEST PASSED: DEER ANIMATIONS, NOISE FLIGHT, THERMAL DETECTION, PREDATOR HUNTING AND BOTH POPULATION RECOVERY CYCLES")
	quit()
