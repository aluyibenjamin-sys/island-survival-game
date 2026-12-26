extends SceneTree

func _initialize() -> void:
	call_deferred("_run_hazard_test")

func _run_hazard_test() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var player := scene.get_node("Player")
	assert(player.is_in_group("player"), "Player group missing")
	var hazards: Array[Node] = []
	for node in scene.get_children():
		if node is Area3D and node.name.begins_with("forest_branch_"):
			hazards.append(node)
	assert(hazards.size() == 5, "Expected five clearly marked branch hazards")
	var hazard := hazards[0]
	hazard.body_entered.emit(player)
	assert(player.hud_label.text.contains("BRITTLE BRANCHES"), "Approach warning was not shown")
	player.crouching = true
	hazard.tripwire.body_entered.emit(player)
	assert(not hazard.triggered, "Crouching player should avoid triggering the branch hazard")
	player.crouching = false
	hazard.tripwire.body_entered.emit(player)
	assert(hazard.triggered, "Standing player should trigger the branch hazard")
	print("BRANCH HAZARD WARNING, CROUCH AVOIDANCE AND NOISE TRIPWIRE TEST PASSED")
	quit()
