extends SceneTree

func _initialize() -> void:
	call_deferred("_run_thermal_test")

func _run_thermal_test() -> void:
	if FileAccess.file_exists("user://world_state.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://world_state.cfg"))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for frame in range(8):
		await process_frame
	var player: Variant = scene.get_node("Player")
	assert(not player.has_thermal_goggles, "Thermal goggles should not be unlocked at the start")
	var cache_found := false
	for node in scene.get_children():
		if node is Area3D and node.get("resource_type") == "thermal_goggles":
			cache_found = true
			assert(node.get("pickup_id") == "thermal_goggles_cache", "Thermal cache needs a stable pickup ID")
			node.collect(player)
			break
	assert(cache_found, "Thermal goggles cache was not placed in the forest")
	assert(player.has_thermal_goggles, "Collecting the cache did not unlock thermal vision")
	assert(not player.thermal_button.disabled, "Thermal button should unlock after collection")
	player._toggle_thermal_vision()
	assert(player.thermal_vision_active, "Thermal vision did not switch on")
	var wolves := get_nodes_in_group("predators")
	assert(wolves.size() == 3, "Expected three living wolves in the predator group; found %d" % wolves.size())
	for node in wolves:
		assert(node.has_method("set_thermal_vision"), "Predator is missing thermal-vision support")
		assert(node.thermal_outline_material != null, "Wolf thermal outline material missing")
		assert(node.thermal_outline_active, "Wolf within thermal range should show its heat signature")
	player.thermal_charge = 1.0
	player._process(2.0)
	assert(not player.thermal_vision_active, "Thermal vision should shut off when its battery is empty")
	print("THERMAL GOGGLES UNLOCK, WOLF HEAT SIGNATURES AND BATTERY TEST PASSED")
	if FileAccess.file_exists("user://world_state.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://world_state.cfg"))
	quit()
