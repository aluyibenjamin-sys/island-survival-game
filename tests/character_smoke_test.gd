extends SceneTree

func _initialize() -> void:
	call_deferred("_run_character_test")

func _run_character_test() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var player: Variant = scene.get_node("Player")
	assert(player.character_model != null, "Rigged survivor model was not loaded")
	var skeletons: Array = player.character_model.find_children("*", "Skeleton3D", true, false)
	assert(not skeletons.is_empty(), "Survivor has no humanoid skeleton")
	var skeleton: Skeleton3D = skeletons[0] as Skeleton3D
	assert(skeleton.get_bone_count() >= 60, "Survivor skeleton is not the expected full humanoid rig")
	var animation: AnimationPlayer = player.character_animation
	assert(animation != null, "Survivor AnimationPlayer was not loaded")
	for clip_name in ["Idle", "Walk", "Run", "SpearThrust", "SwordSlash", "SwordIdle"]:
		assert(animation.has_animation(clip_name), "Required survivor animation missing: " + clip_name)
	assert(animation.current_animation == "Idle", "Survivor did not start in idle")
	player._play_character_animation("Walk")
	assert(animation.current_animation == "Walk", "Walk animation did not play")
	player._toggle_camera()
	assert(not player.character_model.visible, "Survivor should be hidden in first-person view")
	player._toggle_camera()
	assert(player.character_model.visible, "Survivor should be visible in third-person view")
	print("RIGGED SURVIVOR, HUMANOID SKELETON, ANIMATIONS AND CAMERA TEST PASSED")
	quit()
