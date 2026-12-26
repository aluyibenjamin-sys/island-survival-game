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
	var trees: Array = island.get_tree().get_nodes_in_group("harvestable_trees")
	assert(not trees.is_empty(), "No harvestable trees were created")
	var tree: Node = trees[0]
	var wood_before: int = player.inventory.get("wood", 0)
	var fiber_before: int = player.inventory.get("fiber", 0)
	tree.interact(player)
	tree.interact(player)
	tree.interact(player)
	assert(player.inventory.get("wood", 0) == wood_before + 3, "Tree did not grant 3 wood")
	assert(player.inventory.get("fiber", 0) == fiber_before + 1, "Tree did not grant 1 fiber")
	assert(bool(tree.get("depleted")), "Tree did not enter depleted state")
	assert(load("res://scripts/harvestable_tree.gd").was_harvested(tree.get("tree_id")), "Harvested tree state was not persisted")
	var rocks: Array = island.get_tree().get_nodes_in_group("mineable_rocks")
	assert(not rocks.is_empty(), "No mineable rocks were created")
	var rock: Node = rocks[0]
	var stone_before: int = player.inventory.get("stone", 0)
	rock.interact(player)
	rock.interact(player)
	rock.interact(player)
	rock.interact(player)
	assert(player.inventory.get("stone", 0) == stone_before + 3, "Rock did not grant 3 stone")
	assert(bool(rock.get("depleted")), "Rock did not enter depleted state")
	assert(load("res://scripts/harvestable_rock.gd").was_mined(rock.get("rock_id")), "Mined rock state was not persisted")
	print("SHELTER, TREE HARVESTING AND ROCK MINING TEST PASSED")
	quit()
