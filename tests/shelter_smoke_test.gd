extends SceneTree

func _initialize() -> void:
	call_deferred("_run_shelter_test")

func _run_shelter_test() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(scene)
	await process_frame
	var player: Variant = scene.get_node("Player")
	var island: Variant = scene
	player.inventory["wood"] = 8
	player.inventory["fiber"] = 5
	player._craft_shelter()
	assert(player.shelter_positions.size() == 1, "Shelter position was not recorded")
	assert(player.shelter_nodes.size() == 1, "Shelter scene was not created")
	player.health = 50.0
	player.hunger = 80.0
	player.thirst = 80.0
	player.stamina = 20.0
	island.day_phase = 0.8
	player._rest_at_shelter()
	assert(is_equal_approx(player.health, 85.0), "Shelter rest did not restore health")
	assert(is_equal_approx(player.stamina, 100.0), "Shelter rest did not restore stamina")
	assert(is_equal_approx(player.hunger, 72.0), "Shelter rest hunger cost is wrong")
	assert(is_equal_approx(player.thirst, 68.0), "Shelter rest thirst cost is wrong")
	assert(is_equal_approx(island.day_phase, 0.22), "Shelter rest did not advance time to morning")
	var save_path := "user://shelter_smoke_test.cfg"
	player._save_to_path(save_path)
	player._clear_shelters()
	player.shelter_positions.clear()
	player._load_from_path(save_path)
	assert(player.shelter_positions.size() == 1, "Shelter was not saved in the slot")
	assert(player.shelter_nodes.size() == 1, "Shelter was not restored from the slot")
	print("SHELTER SMOKE TEST PASSED")
	quit()
