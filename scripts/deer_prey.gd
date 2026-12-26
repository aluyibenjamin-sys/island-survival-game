extends CharacterBody3D

@export var deer_id := "island_deer"
@export var move_speed := 1.35
const DEER_RESPAWN_SECONDS := 2160.0
var animation_player: AnimationPlayer
var animation_names := {}
var patrol_rng := RandomNumberGenerator.new()
var patrol_origin := Vector3.ZERO
var patrol_target := Vector3.ZERO
var graze_timer := 0.0
var flee_timer := 0.0
var flee_origin := Vector3.ZERO
var health := 70.0
var dead := false
var death_timer := 0.0
var thermal_outline_material: ShaderMaterial
var thermal_vision_enabled := false
var thermal_outline_active := false
var gravity := 18.0

func _ready() -> void:
	add_to_group("prey_animals")
	collision_layer = 8
	collision_mask = 3
	_create_collision()
	var model_path := "res://assets/creatures/deer.glb"
	if ResourceLoader.exists(model_path):
		var model_scene := load(model_path) as PackedScene
		if model_scene != null:
			var visual := model_scene.instantiate() as Node3D
			if visual != null:
				visual.name = "DeerVisual"
				visual.scale = Vector3.ONE * 0.9
				visual.rotation.y = PI
				add_child(visual)
				animation_player = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
				assert(animation_player != null, "Deer GLB did not import an AnimationPlayer")
				for clip in animation_player.get_animation_list():
					var clip_name := str(clip)
					var lower := clip_name.to_lower()
					if lower.contains("idle"):
						animation_names["Idle"] = clip_name
					elif lower.contains("graze"):
						animation_names["Graze"] = clip_name
					elif lower.contains("walk"):
						animation_names["Walk"] = clip_name
					elif lower.contains("trot") or lower.contains("run"):
						animation_names["Trot"] = clip_name
				assert(animation_names.has("Idle") and animation_names.has("Walk") and animation_names.has("Trot"), "Deer needs Idle, Walk and Trot animations")
				_create_thermal_outline(visual)
	patrol_origin = global_position
	patrol_rng.randomize()
	_choose_patrol_target()
	_play_animation("Idle")

func _create_collision() -> void:
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.35
	collision.shape = shape
	collision.position.y = 0.68
	add_child(collision)

func _create_thermal_outline(visual: Node) -> void:
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded, cull_front; void vertex() { VERTEX += NORMAL * 0.055; } void fragment() { ALBEDO = vec3(1.0, 0.55, 0.06); EMISSION = vec3(1.0, 0.32, 0.015) * 1.5; }"
	thermal_outline_material = ShaderMaterial.new()
	thermal_outline_material.shader = shader

func set_thermal_vision(enabled: bool) -> void:
	thermal_vision_enabled = enabled
	_update_thermal_outline()

func _update_thermal_outline() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var in_range := thermal_vision_enabled and player != null and global_position.distance_to(player.global_position) <= 32.0
	if in_range == thermal_outline_active:
		return
	thermal_outline_active = in_range
	for mesh_node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface)
			if material is StandardMaterial3D:
				(material as StandardMaterial3D).next_pass = thermal_outline_material if in_range else null

func _physics_process(delta: float) -> void:
	if dead:
		death_timer -= delta
		if death_timer <= 0.0:
			queue_free()
		return
	_update_thermal_outline()
	graze_timer = maxf(0.0, graze_timer - delta)
	flee_timer = maxf(0.0, flee_timer - delta)
	var danger_position := _find_danger()
	if danger_position != null:
		var danger_distance := global_position.distance_to(danger_position.global_position)
		if danger_distance < 13.0:
			_flee_from(danger_position)
	var direction := Vector3.ZERO
	var speed := 0.0
	var animation := "Idle"
	if flee_timer > 0.0:
		direction = flee_origin.direction_to(global_position)
		direction.y = 0.0
		direction = direction.normalized()
		speed = 5.2
		animation = "Trot"
	elif patrol_target.distance_to(global_position) > 1.2:
		direction = global_position.direction_to(patrol_target)
		direction.y = 0.0
		direction = direction.normalized()
		speed = move_speed
		animation = "Walk"
	elif graze_timer > 0.0:
		animation = "Graze"
	else:
		_choose_patrol_target()
		graze_timer = patrol_rng.randf_range(2.5, 5.5)
		animation = "Graze"
	if direction.length() > 0.1:
		rotation.y = atan2(direction.x, direction.z)
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_play_animation(animation)

func _find_danger() -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		var player_range := 5.5 if bool(player.get("crouching")) else 11.0
		if global_position.distance_to(player.global_position) <= player_range:
			return player
	var closest: Node3D
	var closest_distance := 14.0
	for predator in get_tree().get_nodes_in_group("predators"):
		if not is_instance_valid(predator) or bool(predator.get("dead")):
			continue
		var distance := global_position.distance_to(predator.global_position)
		if distance < closest_distance:
			closest = predator as Node3D
			closest_distance = distance
	return closest

func _flee_from(danger: Node3D) -> void:
	if danger == null:
		return
	flee_origin = danger.global_position
	flee_timer = maxf(flee_timer, 4.0)
	graze_timer = 0.0

func hear_noise(noise_position: Vector3, loudness: float) -> void:
	if dead or global_position.distance_to(noise_position) > loudness * 0.7:
		return
	var away := noise_position.direction_to(global_position)
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3.RIGHT
	flee_origin = global_position - away.normalized() * 4.0
	flee_timer = maxf(flee_timer, 3.5)
	graze_timer = 0.0

func _choose_patrol_target() -> void:
	patrol_target = patrol_origin + Vector3(patrol_rng.randf_range(-7.0, 7.0), 0.0, patrol_rng.randf_range(-7.0, 7.0))

func _play_animation(name: String) -> void:
	if animation_player == null:
		return
	var clip := String(animation_names.get(name, animation_names.get("Idle", "")))
	if clip != "" and animation_player.current_animation != clip:
		animation_player.play(clip)

static func was_killed(id: String) -> bool:
	var state := ConfigFile.new()
	if state.load("user://world_state.cfg") != OK or not bool(state.get_value("killed_deer", id, false)):
		return false
	var respawn_at := float(state.get_value("deer_respawn_at", id, 0.0))
	var world_elapsed := float(state.get_value("world", "elapsed_seconds", 0.0))
	if world_elapsed >= respawn_at:
		state.set_value("killed_deer", id, false)
		state.erase_section_key("deer_respawn_at", id)
		state.save("user://world_state.cfg")
		return false
	return true

func _save_death() -> void:
	var state := ConfigFile.new()
	state.load("user://world_state.cfg")
	var island := get_parent()
	var world_elapsed := float(island.get("world_elapsed_seconds")) if island != null else 0.0
	state.set_value("killed_deer", deer_id, true)
	state.set_value("deer_respawn_at", deer_id, world_elapsed + DEER_RESPAWN_SECONDS)
	state.save("user://world_state.cfg")

func take_damage(amount: float) -> void:
	if dead:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		dead = true
		_save_death()
		collision_layer = 0
		collision_mask = 0
		velocity = Vector3.ZERO
		death_timer = 2.0
		for mesh_node in find_children("*", "MeshInstance3D", true, false):
			(mesh_node as MeshInstance3D).visible = false
		var island := get_parent()
		if island != null and island.has_method("spawn_deer_meat"):
			island.spawn_deer_meat(global_position, deer_id + "_meat")
