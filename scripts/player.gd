extends CharacterBody3D

@export var move_speed := 5.0
@export var mouse_sensitivity := 0.0025
var gravity := 18.0
var camera_pivot: Node3D
var camera: Camera3D
var move_input := Vector2.ZERO
var held_directions: Dictionary = {}
var health := 100.0
var hunger := 100.0
var thirst := 100.0
var stamina := 100.0
var inventory: Dictionary = {"wood": 0, "stone": 0, "fiber": 0, "berries": 0, "coconuts": 0, "meat": 0, "spears": 0, "thermal_goggles": 0}
var survival_clock := 0.0
var footstep_noise_clock := 0.0
var crouching := false
var sprinting := false
var hud_label: Label
var inventory_label: Label
var ray: RayCast3D
var slot_selector: OptionButton
var autosave_clock := 0.0
var campfire_positions: Array[Vector3] = []
var campfire_nodes: Array[Node3D] = []
var shelter_positions: Array[Vector3] = []
var shelter_nodes: Array[Node3D] = []
var character_model: Node3D
var character_animation: AnimationPlayer
var active_animation := ""
var attack_cooldown := 0.0
var player_attack_animation_time := 0.0
var death_label: Label
var thermal_button: Button
var thermal_overlay: ColorRect
var thermal_charge := 100.0
var thermal_vision_active := false
var has_thermal_goggles := false

func _ready() -> void:
	add_to_group("player")
	_make_character()
	_make_camera()
	_make_mobile_controls()
	_make_hud()
	_load_from_path("user://autosave.cfg")
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _make_character() -> void:
	var model_path := "res://assets/characters/survivor.glb"
	if ResourceLoader.exists(model_path):
		var model_scene := load(model_path) as PackedScene
		if model_scene != null:
			character_model = model_scene.instantiate()
			character_model.name = "SurvivorCharacter"
			character_model.rotation.y = PI
			add_child(character_model)
			character_animation = character_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			assert(character_animation != null, "Survivor GLB did not import an AnimationPlayer")
			for clip_name in ["Idle", "Walk", "Run"]:
				assert(character_animation.has_animation(clip_name), "Survivor animation missing: " + clip_name)
			_load_combat_animations()
			_play_character_animation("Idle")
	if character_model == null:
		# Keep the prototype playable in editor copies where the optional model is absent.
		var body_mesh := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.38
		capsule.height = 1.8
		body_mesh.mesh = capsule
		body_mesh.position.y = 0.9
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.19, 0.24, 0.27)
		body_mesh.material_override = material
		add_child(body_mesh)

	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.8
	collision.shape = shape
	collision.position.y = 0.9
	add_child(collision)

func _load_combat_animations() -> void:
	var animation_path := "res://assets/animations/weapon-combat.glb"
	if not ResourceLoader.exists(animation_path) or character_model == null or character_animation == null:
		return
	var source_scene := load(animation_path) as PackedScene
	if source_scene == null:
		return
	var source_root := source_scene.instantiate() as Node3D
	if source_root == null:
		return
	var source_player := source_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var source_skeletons := source_root.find_children("*", "Skeleton3D", true, false)
	var target_skeletons := character_model.find_children("*", "Skeleton3D", true, false)
	if source_player == null or source_skeletons.is_empty() or target_skeletons.is_empty():
		source_root.free()
		return
	var source_skeleton := source_skeletons[0] as Skeleton3D
	var target_skeleton := target_skeletons[0] as Skeleton3D
	if source_skeleton == null or target_skeleton == null:
		source_root.free()
		return
	if source_skeleton.get_bone_count() != target_skeleton.get_bone_count():
		source_root.free()
		return
	for bone_index in range(source_skeleton.get_bone_count()):
		if source_skeleton.get_bone_name(bone_index) != target_skeleton.get_bone_name(bone_index):
			source_root.free()
			return
	var target_library := character_animation.get_animation_library("")
	if target_library == null:
		target_library = AnimationLibrary.new()
		character_animation.add_animation_library("", target_library)
	for clip_pair in [["SpearThrust", "Sword Thrust"], ["SwordSlash", "Sword Slash"], ["SwordIdle", "Sword Idle"]]:
		var source_animation := source_player.get_animation(clip_pair[1])
		if source_animation != null:
			target_library.add_animation(clip_pair[0], source_animation.duplicate())
	assert(character_animation.has_animation("SpearThrust"), "Spear-thrust animation failed to load")
	source_root.free()

func _play_character_animation(animation_name: String) -> void:
	if character_animation == null or not character_animation.has_animation(animation_name):
		return
	if active_animation == animation_name:
		return
	character_animation.play(animation_name)
	active_animation = animation_name

func _make_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position.y = 1.5
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 1.0, 4.8)
	camera.current = true
	camera_pivot.add_child(camera)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -4.0)
	ray.enabled = true
	ray.collide_with_areas = true
	ray.collide_with_bodies = true
	ray.collision_mask = 14
	camera.add_child(ray)

func _make_mobile_controls() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var toggle := Button.new()
	toggle.text = "1P / 3P"
	toggle.position = Vector2(24, 24)
	toggle.size = Vector2(120, 54)
	toggle.pressed.connect(_toggle_camera)
	layer.add_child(toggle)

	var crouch_button := Button.new()
	crouch_button.text = "CROUCH: OFF"
	crouch_button.position = Vector2(156, 24)
	crouch_button.size = Vector2(132, 54)
	crouch_button.pressed.connect(func():
		crouching = not crouching
		crouch_button.text = "CROUCH: ON" if crouching else "CROUCH: OFF"
	)
	layer.add_child(crouch_button)

	thermal_button = Button.new()
	thermal_button.text = "THERMAL: LOCKED"
	thermal_button.position = Vector2(300, 24)
	thermal_button.size = Vector2(150, 54)
	thermal_button.disabled = true
	thermal_button.pressed.connect(_toggle_thermal_vision)
	layer.add_child(thermal_button)

	var hint := Label.new()
	hint.text = "drag right side to look"
	hint.position = Vector2(24, 82)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	layer.add_child(hint)

	_add_move_button(layer, "▲", Vector2(112, -166), Vector2.UP)
	_add_move_button(layer, "▼", Vector2(112, -62), Vector2.DOWN)
	_add_move_button(layer, "◀", Vector2(58, -114), Vector2.LEFT)
	_add_move_button(layer, "▶", Vector2(166, -114), Vector2.RIGHT)

	var interact_button := Button.new()
	interact_button.text = "PICK UP"
	interact_button.anchor_left = 1.0
	interact_button.anchor_top = 1.0
	interact_button.anchor_right = 1.0
	interact_button.anchor_bottom = 1.0
	interact_button.position = Vector2(-156, -104)
	interact_button.size = Vector2(132, 64)
	interact_button.pressed.connect(_try_interact)
	layer.add_child(interact_button)

	var craft_button := Button.new()
	craft_button.text = "CRAFT FIRE"
	craft_button.anchor_left = 1.0
	craft_button.anchor_top = 1.0
	craft_button.anchor_right = 1.0
	craft_button.anchor_bottom = 1.0
	craft_button.position = Vector2(-156, -244)
	craft_button.size = Vector2(132, 58)
	craft_button.pressed.connect(_craft_campfire)
	layer.add_child(craft_button)

	var spear_button := Button.new()
	spear_button.text = "CRAFT SPEAR"
	spear_button.anchor_left = 1.0
	spear_button.anchor_top = 1.0
	spear_button.anchor_right = 1.0
	spear_button.anchor_bottom = 1.0
	spear_button.position = Vector2(-156, -314)
	spear_button.size = Vector2(132, 58)
	spear_button.pressed.connect(_craft_spear)
	layer.add_child(spear_button)

	var attack_button := Button.new()
	attack_button.text = "ATTACK"
	attack_button.anchor_left = 1.0
	attack_button.anchor_top = 1.0
	attack_button.anchor_right = 1.0
	attack_button.anchor_bottom = 1.0
	attack_button.position = Vector2(-156, -384)
	attack_button.size = Vector2(132, 58)
	attack_button.pressed.connect(_try_attack)
	layer.add_child(attack_button)

	var shelter_button := Button.new()
	shelter_button.text = "BUILD SHELTER"
	shelter_button.anchor_left = 1.0
	shelter_button.anchor_top = 1.0
	shelter_button.anchor_right = 1.0
	shelter_button.anchor_bottom = 1.0
	shelter_button.position = Vector2(-156, -454)
	shelter_button.size = Vector2(132, 58)
	shelter_button.pressed.connect(_craft_shelter)
	layer.add_child(shelter_button)

	var rest_button := Button.new()
	rest_button.text = "REST"
	rest_button.anchor_left = 1.0
	rest_button.anchor_top = 1.0
	rest_button.anchor_right = 1.0
	rest_button.anchor_bottom = 1.0
	rest_button.position = Vector2(-156, -524)
	rest_button.size = Vector2(132, 58)
	rest_button.pressed.connect(_rest_at_shelter)
	layer.add_child(rest_button)

	var sprint_button := Button.new()
	sprint_button.text = "SPRINT"
	sprint_button.anchor_left = 1.0
	sprint_button.anchor_top = 1.0
	sprint_button.anchor_right = 1.0
	sprint_button.anchor_bottom = 1.0
	sprint_button.position = Vector2(-156, -174)
	sprint_button.size = Vector2(132, 58)
	sprint_button.button_down.connect(func(): sprinting = true)
	sprint_button.button_up.connect(func(): sprinting = false)
	layer.add_child(sprint_button)

func _make_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	thermal_overlay = ColorRect.new()
	thermal_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	thermal_overlay.color = Color(0.025, 0.13, 0.19, 0.22)
	thermal_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thermal_overlay.visible = false
	layer.add_child(thermal_overlay)
	hud_label = Label.new()
	hud_label.position = Vector2(24, 148)
	hud_label.add_theme_font_size_override("font_size", 19)
	hud_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.72))
	layer.add_child(hud_label)
	inventory_label = Label.new()
	inventory_label.position = Vector2(24, 178)
	inventory_label.add_theme_font_size_override("font_size", 17)
	inventory_label.add_theme_color_override("font_color", Color(0.88, 0.94, 0.9))
	layer.add_child(inventory_label)
	death_label = Label.new()
	death_label.text = "YOU DIED\nLOAD A SAVE TO CONTINUE"
	death_label.anchor_left = 0.5
	death_label.anchor_right = 0.5
	death_label.anchor_top = 0.5
	death_label.anchor_bottom = 0.5
	death_label.offset_left = -260
	death_label.offset_right = 260
	death_label.offset_top = -65
	death_label.offset_bottom = 65
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	death_label.add_theme_font_size_override("font_size", 32)
	death_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.2))
	death_label.visible = false
	layer.add_child(death_label)
	_make_save_controls(layer)
	_update_hud()

func _add_move_button(layer: CanvasLayer, caption: String, offset: Vector2, direction: Vector2) -> void:
	var button := Button.new()
	button.text = caption
	button.size = Vector2(52, 52)
	button.anchor_left = 0.0
	button.anchor_top = 1.0
	button.anchor_right = 0.0
	button.anchor_bottom = 1.0
	button.position = offset
	button.modulate = Color(1, 1, 1, 0.78)
	button.button_down.connect(func():
		held_directions[caption] = direction
		_refresh_move_input()
	)
	button.button_up.connect(func():
		held_directions.erase(caption)
		_refresh_move_input()
	)
	layer.add_child(button)

func _refresh_move_input() -> void:
	move_input = Vector2.ZERO
	for direction in held_directions.values():
		move_input += direction
	move_input = move_input.limit_length(1.0)

func _toggle_camera() -> void:
	var first_person := camera.position.z > 1.0
	camera.position = Vector3(0, 0.12, 0.08) if first_person else Vector3(0, 1.0, 4.8)
	if character_model != null:
		character_model.visible = not first_person

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 1.2)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F:
		_try_interact()
	elif event is InputEventScreenDrag:
		if event.position.x > get_viewport().get_visible_rect().size.x * 0.42:
			camera_pivot.rotate_y(-event.relative.x * 0.004)
			camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.004, -1.2, 1.2)

func _physics_process(delta: float) -> void:
	if health <= 0.0:
		velocity = Vector3.ZERO
		return
	player_attack_animation_time = maxf(0.0, player_attack_animation_time - delta)
	var input_vector := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	if input_vector.length() < 0.1:
		input_vector = move_input
	input_vector = input_vector.limit_length(1.0)
	var direction := camera_pivot.global_transform.basis * Vector3(input_vector.x, 0, input_vector.y)
	direction.y = 0
	direction = direction.normalized()
	var current_speed := move_speed * (0.48 if crouching else 1.0)
	var sprint_active := not crouching and (sprinting or Input.is_key_pressed(KEY_SHIFT))
	if sprint_active and input_vector.length() > 0.1:
		footstep_noise_clock += delta
		if footstep_noise_clock >= 1.8:
			footstep_noise_clock = 0.0
			var island := get_parent()
			if island != null and island.has_method("emit_noise"):
				island.emit_noise(global_position, 13.0)
	else:
		footstep_noise_clock = 0.0
	if sprint_active and input_vector.length() > 0.1 and stamina > 0.0:
		current_speed *= 1.65
		stamina = maxf(0.0, stamina - 20.0 * delta)
	else:
		stamina = minf(100.0, stamina + 12.0 * delta)
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0
	move_and_slide()
	if character_model != null:
		if direction.length() > 0.1:
			character_model.rotation.y = atan2(direction.x, direction.z)
		if player_attack_animation_time <= 0.0:
			if Vector2(velocity.x, velocity.z).length() > 0.25:
				_play_character_animation("Run" if sprint_active else "Walk")
			else:
				_play_character_animation("Idle")

func _process(delta: float) -> void:
	if health <= 0.0:
		death_label.visible = true
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	if thermal_vision_active:
		thermal_charge = maxf(0.0, thermal_charge - delta * 1.0)
		if thermal_charge <= 0.0:
			_set_thermal_vision(false)
	elif has_thermal_goggles and _is_near_campfire():
		thermal_charge = minf(100.0, thermal_charge + delta * 0.45)
	survival_clock += delta
	autosave_clock += delta
	if autosave_clock >= 60.0:
		autosave_clock = 0.0
		_save_to_path("user://autosave.cfg")
	if survival_clock >= 1.0:
		survival_clock = 0.0
		hunger = maxf(0.0, hunger - 0.12)
		thirst = maxf(0.0, thirst - 0.2)
		if hunger <= 0.0 or thirst <= 0.0:
			health = maxf(0.0, health - 0.8)
		elif _is_near_campfire():
			health = minf(100.0, health + 1.0)
			stamina = minf(100.0, stamina + 8.0)
		_update_hud()

func _craft_spear() -> void:
	if inventory.get("spears", 0) > 0:
		hud_label.text = "YOU ALREADY HAVE A SPEAR"
		return
	if inventory.get("wood", 0) < 3 or inventory.get("fiber", 0) < 2:
		hud_label.text = "NEED 3 WOOD + 2 FIBER"
		return
	inventory["wood"] -= 3
	inventory["fiber"] -= 2
	inventory["spears"] = 1
	_update_hud()

func _craft_campfire() -> void:
	if inventory.get("wood", 0) < 4 or inventory.get("stone", 0) < 3:
		hud_label.text = "NEED 4 WOOD + 3 STONE"
		return
	inventory["wood"] -= 4
	inventory["stone"] -= 3
	var forward := -camera_pivot.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var place_position := global_position + forward * 2.4
	place_position.y = global_position.y - 0.05
	campfire_positions.append(place_position)
	_spawn_campfire(place_position)
	_update_hud()

func _craft_shelter() -> void:
	if inventory.get("wood", 0) < 8 or inventory.get("fiber", 0) < 5:
		hud_label.text = "SHELTER NEEDS 8 WOOD + 5 FIBER"
		return
	var forward := -camera_pivot.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var place_position := global_position + forward * 3.2
	place_position.y = global_position.y - 0.05
	for existing in shelter_positions:
		if existing.distance_to(place_position) < 8.0:
			hud_label.text = "TOO CLOSE TO ANOTHER SHELTER"
			return
	inventory["wood"] -= 8
	inventory["fiber"] -= 5
	shelter_positions.append(place_position)
	_spawn_shelter(place_position)
	hud_label.text = "LEAN-TO BUILT — REST INSIDE TO RECOVER"
	_update_hud()

func _spawn_shelter(place_position: Vector3) -> void:
	var shelter_script = load("res://scripts/shelter.gd")
	var shelter := Node3D.new()
	shelter.set_script(shelter_script)
	shelter.position = place_position
	get_parent().add_child(shelter)
	shelter_nodes.append(shelter)

func _clear_shelters() -> void:
	for shelter in shelter_nodes:
		if is_instance_valid(shelter):
			shelter.queue_free()
	shelter_nodes.clear()

func _is_near_shelter() -> bool:
	for shelter in shelter_nodes:
		if is_instance_valid(shelter) and global_position.distance_to(shelter.global_position) <= 5.0:
			return true
	return false

func _rest_at_shelter() -> void:
	if not _is_near_shelter():
		hud_label.text = "BUILD A SHELTER AND STAND NEAR IT TO REST"
		return
	if hunger < 8.0 or thirst < 12.0:
		hud_label.text = "TOO HUNGRY OR THIRSTY TO REST — EAT AND DRINK FIRST"
		return
	health = minf(100.0, health + 35.0)
	stamina = 100.0
	hunger = maxf(0.0, hunger - 8.0)
	thirst = maxf(0.0, thirst - 12.0)
	var island := get_parent()
	if island != null and island.has_method("advance_to_morning"):
		island.advance_to_morning()
	hud_label.text = "YOU RESTED — HEALTH AND STAMINA RESTORED"
	_update_hud()

func _spawn_campfire(place_position: Vector3) -> void:
	var fire_script = load("res://scripts/campfire.gd")
	var fire := Node3D.new()
	fire.set_script(fire_script)
	fire.position = place_position
	get_parent().add_child(fire)
	campfire_nodes.append(fire)

func _clear_campfires() -> void:
	for fire in campfire_nodes:
		if is_instance_valid(fire):
			fire.queue_free()
	campfire_nodes.clear()

func _is_near_campfire() -> bool:
	for fire in campfire_nodes:
		if is_instance_valid(fire) and global_position.distance_to(fire.global_position) <= 5.5:
			return true
	return false

func _try_attack() -> void:
	if inventory.get("spears", 0) <= 0:
		hud_label.text = "CRAFT A SPEAR FIRST"
		return
	if attack_cooldown > 0.0:
		return
	attack_cooldown = 0.55
	player_attack_animation_time = 1.2
	var island := get_parent()
	if island != null and island.has_method("emit_noise"):
		island.emit_noise(global_position, 23.0)
	_play_character_animation("SpearThrust")
	ray.force_raycast_update()
	if ray.is_colliding():
		var target_node := ray.get_collider()
		if target_node != null and target_node.has_method("take_damage"):
			target_node.take_damage(34.0)
			hud_label.text = "WOLF HIT"

func _try_interact() -> void:
	ray.force_raycast_update()
	if ray.is_colliding():
		var target := ray.get_collider()
		if target != null and target.has_method("collect"):
			target.collect(self)
		elif target != null and target.has_method("interact"):
			target.interact(self)

func _toggle_thermal_vision() -> void:
	if not has_thermal_goggles:
		show_status("THERMAL GOGGLES NOT FOUND")
		return
	if thermal_vision_active:
		_set_thermal_vision(false)
	elif thermal_charge >= 5.0:
		_set_thermal_vision(true)
	else:
		show_status("THERMAL BATTERY EMPTY — RECHARGE AT A CAMPFIRE")

func _set_thermal_vision(enabled: bool) -> void:
	thermal_vision_active = enabled and has_thermal_goggles and thermal_charge > 0.0
	if thermal_overlay != null:
		thermal_overlay.visible = thermal_vision_active
	if thermal_button != null:
		thermal_button.text = "THERMAL: ON" if thermal_vision_active else "THERMAL: OFF"
		thermal_button.disabled = not has_thermal_goggles
	# Use the predator group so thermal vision reaches every wolf, even if
	# the island scene later nests wildlife under region/streaming containers.
	for node in get_tree().get_nodes_in_group("predators"):
		if node.has_method("set_thermal_vision"):
			node.set_thermal_vision(thermal_vision_active)

func show_status(message: String) -> void:
	if hud_label != null:
		hud_label.text = message

func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_update_hud()

func add_resource(resource_type: String, amount: int) -> void:
	if not inventory.has(resource_type):
		inventory[resource_type] = 0
	inventory[resource_type] += amount
	if resource_type == "thermal_goggles":
		has_thermal_goggles = true
		thermal_charge = 100.0
		if thermal_button != null:
			thermal_button.disabled = false
			thermal_button.text = "THERMAL: OFF"
		show_status("THERMAL GOGGLES RECOVERED — USE THEM TO SCOUT AT NIGHT")
	elif resource_type == "berries":
		hunger = minf(100.0, hunger + 22.0 * amount)
	elif resource_type == "coconuts":
		thirst = minf(100.0, thirst + 25.0 * amount)
	elif resource_type == "meat":
		hunger = minf(100.0, hunger + 35.0 * amount)
	_update_hud()

func _update_hud() -> void:
	if hud_label == null:
		return
	var warmth_status := "   WARM" if _is_near_campfire() else ("   SHELTER" if _is_near_shelter() else "")
	var thermal_status := "   THERMAL %d%%" % roundi(thermal_charge) if has_thermal_goggles else ""
	hud_label.text = "HEALTH %d   FOOD %d   WATER %d%s%s" % [roundi(health), roundi(hunger), roundi(thirst), warmth_status, thermal_status]
	inventory_label.text = "WOOD %d   STONE %d   FIBER %d   BERRIES %d\\nCOCONUTS %d   MEAT %d   SPEAR %d" % [inventory.get("wood", 0), inventory.get("stone", 0), inventory.get("fiber", 0), inventory.get("berries", 0), inventory.get("coconuts", 0), inventory.get("meat", 0), inventory.get("spears", 0)]

func _make_save_controls(layer: CanvasLayer) -> void:
	slot_selector = OptionButton.new()
	slot_selector.anchor_left = 1.0
	slot_selector.anchor_right = 1.0
	slot_selector.position = Vector2(-174, 22)
	slot_selector.size = Vector2(150, 42)
	for slot in range(1, 4):
		slot_selector.add_item("SAVE SLOT %d" % slot)
	layer.add_child(slot_selector)
	var save_button := Button.new()
	save_button.text = "SAVE"
	save_button.anchor_left = 1.0
	save_button.anchor_right = 1.0
	save_button.position = Vector2(-174, 70)
	save_button.size = Vector2(70, 42)
	save_button.pressed.connect(func(): _save_to_path("user://slot_%d.cfg" % (slot_selector.selected + 1)))
	layer.add_child(save_button)
	var load_button := Button.new()
	load_button.text = "LOAD"
	load_button.anchor_left = 1.0
	load_button.anchor_right = 1.0
	load_button.position = Vector2(-98, 70)
	load_button.size = Vector2(74, 42)
	load_button.pressed.connect(func(): _load_from_path("user://slot_%d.cfg" % (slot_selector.selected + 1)))
	layer.add_child(load_button)

func _save_to_path(path: String) -> void:
	if health <= 0.0:
		hud_label.text = "CANNOT SAVE AFTER DEATH — LOAD A PREVIOUS SAVE"
		return
	var data := ConfigFile.new()
	data.set_value("player", "position", global_position)
	data.set_value("player", "camera_yaw", camera_pivot.rotation.y)
	data.set_value("player", "camera_pitch", camera.rotation.x)
	data.set_value("player", "health", health)
	data.set_value("player", "hunger", hunger)
	data.set_value("player", "thirst", thirst)
	data.set_value("player", "stamina", stamina)
	data.set_value("player", "inventory", inventory)
	data.set_value("player", "thermal_charge", thermal_charge)
	data.set_value("world", "campfires", campfire_positions)
	data.set_value("world", "shelters", shelter_positions)
	data.save(path)

func _load_from_path(path: String) -> void:
	var data := ConfigFile.new()
	if data.load(path) != OK:
		return
	global_position = data.get_value("player", "position", global_position)
	camera_pivot.rotation.y = data.get_value("player", "camera_yaw", 0.0)
	camera.rotation.x = data.get_value("player", "camera_pitch", 0.0)
	health = data.get_value("player", "health", 100.0)
	death_label.visible = health <= 0.0
	hunger = data.get_value("player", "hunger", 100.0)
	thirst = data.get_value("player", "thirst", 100.0)
	stamina = data.get_value("player", "stamina", 100.0)
	inventory = data.get_value("player", "inventory", inventory)
	has_thermal_goggles = inventory.get("thermal_goggles", 0) > 0
	thermal_charge = data.get_value("player", "thermal_charge", 100.0)
	_set_thermal_vision(false)
	_clear_campfires()
	campfire_positions.clear()
	for fire_position in data.get_value("world", "campfires", []):
		campfire_positions.append(fire_position)
		_spawn_campfire(fire_position)
	_clear_shelters()
	shelter_positions.clear()
	for shelter_position in data.get_value("world", "shelters", []):
		shelter_positions.append(shelter_position)
		_spawn_shelter(shelter_position)
	_update_hud()
