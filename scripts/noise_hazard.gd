extends Area3D

@export var hazard_id := "branch_hazard"
var warning_range := 3.8
var triggered := false
var warning_player: Node3D
var branch_visual: Node3D
var warning_shape: CollisionShape3D
var tripwire: Area3D
var outline_material: ShaderMaterial
var outlined_sticks: Array[MeshInstance3D] = []
var outline_range := 1.6

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	_create_branch_visual()
	var warning := CollisionShape3D.new()
	var warning_sphere := SphereShape3D.new()
	warning_sphere.radius = warning_range
	warning.shape = warning_sphere
	add_child(warning)
	body_entered.connect(_on_warning_entered)
	body_exited.connect(_on_warning_exited)
	tripwire = Area3D.new()
	tripwire.name = "Tripwire"
	tripwire.collision_layer = 0
	tripwire.collision_mask = 1
	var trip_shape := CollisionShape3D.new()
	var trip_box := BoxShape3D.new()
	trip_box.size = Vector3(1.6, 0.65, 1.6)
	trip_shape.shape = trip_box
	trip_shape.position.y = 0.2
	tripwire.add_child(trip_shape)
	tripwire.body_entered.connect(_on_tripwire_entered)
	add_child(tripwire)

func _process(_delta: float) -> void:
	var show_outline := is_instance_valid(warning_player) and global_position.distance_to(warning_player.global_position) <= outline_range
	for stick in outlined_sticks:
		if is_instance_valid(stick) and stick.material_override is StandardMaterial3D:
			var wood_material := stick.material_override as StandardMaterial3D
			wood_material.next_pass = outline_material if show_outline else null

func _create_branch_visual() -> void:
	branch_visual = Node3D.new()
	branch_visual.name = "MarkedBranches"
	add_child(branch_visual)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.22, 0.105, 0.045)
	wood.roughness = 1.0
	var outline_shader := Shader.new()
	outline_shader.code = "shader_type spatial; render_mode unshaded, cull_front, depth_draw_never; void vertex() { VERTEX += NORMAL * 0.045; } void fragment() { ALBEDO = vec3(0.94, 0.98, 1.0); }"
	outline_material = ShaderMaterial.new()
	outline_material.shader = outline_shader
	for index in range(3):
		var stick := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.055
		mesh.height = 1.75
		stick.mesh = mesh
		stick.rotation.z = PI * 0.5
		stick.rotation.y = float(index) * 0.82
		stick.position.y = 0.06 + float(index) * 0.018
		stick.material_override = wood
		stick.material_override.next_pass = null
		outlined_sticks.append(stick)
		branch_visual.add_child(stick)

func _on_warning_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	warning_player = body
	if body.has_method("show_status") and not triggered:
		body.show_status("BRITTLE BRANCHES AHEAD — MOVE AROUND OR CROUCH")

func _on_warning_exited(body: Node3D) -> void:
	if body == warning_player:
		warning_player = null

func _on_tripwire_entered(body: Node3D) -> void:
	if triggered or not body.is_in_group("player"):
		return
	if bool(body.get("crouching")):
		if body.has_method("show_status"):
			body.show_status("YOU CAREFULLY STEPPED OVER THE BRANCHES")
			return
	triggered = true
	tripwire.monitoring = false
	if body.has_method("show_status"):
		body.show_status("CRACK! THE BRANCHES MADE A NOISE")
	var island := get_parent()
	if island != null and island.has_method("emit_noise"):
		island.emit_noise(global_position, 26.0)
	if branch_visual != null:
		branch_visual.rotation.x = 0.28
		branch_visual.position.y = -0.06
