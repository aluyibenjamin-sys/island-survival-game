extends SceneTree

func _initialize() -> void:
	call_deferred("_run_enemy_test")

func _run_enemy_test() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for frame in range(8):
		await process_frame
	var wolves: Array[Node] = []
	for node in scene.get_children():
		if node.get_script() != null and node.get_script().resource_path == "res://scripts/wolf_enemy.gd":
			wolves.append(node)
	assert(wolves.size() >= 3, "Expected three island wolves")
	for wolf in wolves:
		var visual: Node = wolf.get_node_or_null("WolfVisual")
		assert(visual != null, "Wolf GLB visual was not attached")
		var animation: AnimationPlayer = wolf.animation_player
		assert(animation != null, "Wolf AnimationPlayer missing")
		for clip_name in ["Idle", "Walk", "Run", "Attack", "Die"]:
			assert(animation.has_animation(clip_name), "Wolf animation missing: " + clip_name)
		assert(animation.current_animation == "Idle", "Wolf did not start in idle")
	await process_frame
	scene.emit_noise(Vector3(-16.0, 0.0, -13.0), 30.0)
	for wolf in wolves:
		assert(wolf.investigation_timer > 0.0, "Nearby wolf did not investigate a loud noise")
	wolves[0].take_damage(100.0)
	for index in range(1, wolves.size()):
		assert(wolves[index].flee_timer > 0.0, "Surviving pack member did not flee after a pack death")
	for index in range(1, wolves.size()):
		wolves[index].take_damage(100.0)
	for wolf in wolves:
		assert(wolf.dead, "Wolf death state did not activate")
		assert(wolf.get_script().was_killed(wolf.wolf_id), "Wolf defeat was not saved")
		assert(wolf.animation_player.current_animation == "Die", "Wolf death animation did not play")
	var restored: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(restored)
	await process_frame
	for node in restored.get_children():
		assert(node.get_script() == null or node.get_script().resource_path != "res://scripts/wolf_enemy.gd", "Defeated wolf respawned after reload")
	print("ANIMATED WOLF MODEL, NOISE INVESTIGATION, PACK RETREAT, DEATH AND PERSISTENCE TEST PASSED")
	quit()
