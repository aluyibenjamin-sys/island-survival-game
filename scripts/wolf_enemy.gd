extends CharacterBody3D

@export var target: Node3D
@export var wolf_id := "wolf"
@export var move_speed := 3.0
@export var detection_range := 16.0
@export var attack_range := 1.9
@export var attack_damage := 11.0
const WOLF_RESPAWN_SECONDS := 1440.0

var animation_player: AnimationPlayer
var active_animation := ""
var patrol_origin := Vector3.ZERO
var patrol_target := Vector3.ZERO
var patrol_rng := RandomNumberGenerator.new()
var attack_cooldown := 0.0
var attack_animation_time := 0.0
var health := 100.0
var dead := false
var death_timer := 0.0
var gravity := 18.0
var investigation_target := Vector3.ZERO
var investigation_timer := 0.0
var flee_target := Vector3.ZERO
var flee_timer := 0.0
var thermal_outline_material: ShaderMaterial
var thermal_vision_enabled := false
var thermal_outline_active := false

func _ready() -> void:
	add_to_group("predators")
	collision_layer = 4
	collision_mask = 3
	_create_collision()
	var model_path := "res://assets/creatures/wolf.glb"
	if ResourceLoader.exists(model_path):
		var model_scene := load(model_path) as PackedScene
		if model_scene != null:
			var visual := model_scene.instantiate() as Node3D
			if visual == null:
				return
			visual.name = "WolfVisual"
			visual.scale = Vector3.ONE * 0.82
			visual.rotation.y = PI
			add_child(visual)
			animation_player = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
			assert(animation_player != null, "Animated wolf GLB did not import an AnimationPlayer")
			for clip_name in ["Idle", "Walk", "Run", "Attack", "Die"]:
				assert(animation_player.has_animation(clip_name), "Wolf animation missing: " + clip_name)
			_tint_wolf(visual)
			_create_thermal_outline()
	patrol_origin = global_position
	patrol_rng.randomize()
	_choose_patrol_target()
	_play_animation("Idle")

func _create_collision() -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.72, 0.72, 1.42)
	collision.shape = shape
	collision.position.y = 0.38
	add_child(collision)

func _tint_wolf(visual: Node) -> void:
	for mesh_node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface)
			if source_material is StandardMaterial3D:
				var tinted := source_material.duplicate() as StandardMaterial3D
				tinted.albedo_color = tinted.albedo_color * Color(0.62, 0.42, 0.42)
				mesh_instance.set_surface_override_material(surface, tinted)

func _choose_patrol_target() -> void:
	patrol_target = patrol_origin + Vector3(
		patrol_rng.randf_range(-5.5, 5.5),
		0.0,
		patrol_rng.randf_range(-5.5, 5.5)
	)

func _physics_process(delta: float) -> void:
	if dead:
		death_timer -= delta
		if death_timer <= 0.0:
			queue_free()
		return

	var thermal_in_range := thermal_vision_enabled and target != null and global_position.distance_to(target.global_position) <= 32.0
	if thermal_in_range != thermal_outline_active:
		_apply_thermal_outline(thermal_in_range)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	investigation_timer = maxf(0.0, investigation_timer - delta)
	flee_timer = maxf(0.0, flee_timer - delta)
	attack_animation_time = maxf(0.0, attack_animation_time - delta)
	var active_target: Node3D = target
	var prey_target := _find_nearest_prey()
	if prey_target != null:
		var prey_distance := global_position.distance_to(prey_target.global_position)
		var player_distance := global_position.distance_to(target.global_position) if target != null and is_instance_valid(target) else INF
		if prey_distance <= 16.0 and (player_distance > detection_range or prey_distance + 2.0 < player_distance):
			active_target = prey_target
	var move_direction := Vector3.ZERO
	var current_speed := 1.15
	var animation_name := "Idle"

	if flee_timer > 0.0:
		var away := global_position.direction_to(flee_target)
		away.y = 0.0
		move_direction = away.normalized()
		current_speed = move_speed * 1.45
		animation_name = "Run"
	elif investigation_timer > 0.0:
		var to_noise := investigation_target - global_position
		to_noise.y = 0.0
		if to_noise.length() > 1.8:
			move_direction = to_noise.normalized()
			current_speed = move_speed * 0.8
			animation_name = "Walk"
		else:
			animation_name = "Idle"
	elif active_target != null and is_instance_valid(active_target):
		var to_target := active_target.global_position - global_position
		to_target.y = 0.0
		var distance := to_target.length()
		if distance <= detection_range:
			if distance > attack_range:
				move_direction = to_target.normalized()
				current_speed = move_speed * 1.9 if active_target.is_in_group("prey_animals") else (move_speed if distance > 7.0 else move_speed * 0.7)
				animation_name = "Run" if distance > 7.0 else "Walk"
			elif attack_animation_time > 0.0:
				animation_name = "Attack"
			else:
				if attack_cooldown <= 0.0:
					attack_cooldown = 1.55
					attack_animation_time = 1.1
					animation_name = "Attack"
					_play_animation("Attack", true)
					if active_target.has_method("take_damage"):
						active_target.take_damage(attack_damage)
				else:
					animation_name = "Idle"
		else:
			move_direction = _patrol_direction()
			animation_name = "Walk" if move_direction.length() > 0.1 else "Idle"
	else:
		move_direction = _patrol_direction()
		animation_name = "Walk" if move_direction.length() > 0.1 else "Idle"

	if move_direction.length() > 0.1:
		rotation.y = atan2(move_direction.x, move_direction.z)
		velocity.x = move_direction.x * current_speed
		velocity.z = move_direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, current_speed * 5.0 * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if animation_name != "Attack" or attack_animation_time > 0.0:
		_play_animation(animation_name)

func _find_nearest_prey() -> Node3D:
	var nearest: Node3D
	var nearest_distance := 16.0
	for animal in get_tree().get_nodes_in_group("prey_animals"):
		if not is_instance_valid(animal) or bool(animal.get("dead")):
			continue
		var distance := global_position.distance_to(animal.global_position)
		if distance < nearest_distance:
			nearest = animal as Node3D
			nearest_distance = distance
	return nearest

func _patrol_direction() -> Vector3:
	var to_patrol := patrol_target - global_position
	to_patrol.y = 0.0
	if to_patrol.length() < 1.2:
		_choose_patrol_target()
		return Vector3.ZERO
	return to_patrol.normalized()

func _play_animation(animation_name: String, restart: bool = false) -> void:
	if animation_player == null or not animation_player.has_animation(animation_name):
		return
	if active_animation == animation_name and not restart:
		return
	animation_player.play(animation_name)
	active_animation = animation_name

func hear_noise(noise_position: Vector3, loudness: float) -> void:
	if dead or global_position.distance_to(noise_position) > loudness:
		return
	investigation_target = noise_position
	investigation_timer = 5.5
	if target != null and is_instance_valid(target):
		if global_position.distance_to(target.global_position) > detection_range:
			if target.has_method("show_status"):
				target.show_status("A WOLF HEARD SOMETHING NEARBY")

func flee_from_pack_death(death_position: Vector3) -> void:
	if dead:
		return
	var distance := global_position.distance_to(death_position)
	if distance > 22.0:
		return
	var away := global_position - death_position
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	flee_target = global_position + away.normalized() * 14.0
	flee_timer = 6.0
	investigation_timer = 0.0

static func was_killed(id: String) -> bool:
	var state := ConfigFile.new()
	if state.load("user://world_state.cfg") != OK or not bool(state.get_value("killed_wolves", id, false)):
		return false
	var respawn_at := float(state.get_value("wolf_respawn_at", id, 0.0))
	var world_elapsed := float(state.get_value("world", "elapsed_seconds", 0.0))
	if world_elapsed >= respawn_at:
		state.set_value("killed_wolves", id, false)
		state.erase_section_key("wolf_respawn_at", id)
		state.save("user://world_state.cfg")
		return false
	return true

func _save_death() -> void:
	var state := ConfigFile.new()
	state.load("user://world_state.cfg")
	state.set_value("killed_wolves", wolf_id, true)
	var island := get_parent()
	var world_elapsed := float(island.get("world_elapsed_seconds")) if island != null else 0.0
	state.set_value("wolf_respawn_at", wolf_id, world_elapsed + WOLF_RESPAWN_SECONDS)
	state.save("user://world_state.cfg")

func take_damage(amount: float) -> void:
	if dead:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		dead = true
		_save_death()
		var island := get_parent()
		if island != null and island.has_method("alert_pack_flee"):
			island.alert_pack_flee(global_position, self)
		collision_layer = 0
		collision_mask = 0
		velocity = Vector3.ZERO
		death_timer = 2.2
		_play_animation("Die", true)
		if island != null and island.has_method("spawn_wolf_meat"):
			island.spawn_wolf_meat(global_position, wolf_id + "_meat")

func _create_thermal_outline() -> void:
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded, cull_front; void vertex() { VERTEX += NORMAL * 0.055; } void fragment() { ALBEDO = vec3(1.0, 0.16, 0.025); EMISSION = vec3(1.0, 0.12, 0.01) * 1.6; }"
	thermal_outline_material = ShaderMaterial.new()
	thermal_outline_material.shader = shader

func set_thermal_vision(enabled: bool) -> void:
	thermal_vision_enabled = enabled
	var in_range := enabled and target != null and global_position.distance_to(target.global_position) <= 32.0
	_apply_thermal_outline(in_range)

func _apply_thermal_outline(enabled: bool) -> void:
	if thermal_outline_material == null:
		_create_thermal_outline()
	thermal_outline_active = enabled
	for mesh_node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface)
			if material is StandardMaterial3D:
				(material as StandardMaterial3D).next_pass = thermal_outline_material if enabled else null
