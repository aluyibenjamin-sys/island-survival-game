extends CharacterBody3D

@export var move_speed := 5.0
@export var mouse_sensitivity := 0.0025
var gravity := 18.0
var camera_pivot: Node3D
var camera: Camera3D
var move_input := Vector2.ZERO
var health := 100.0
var hunger := 100.0
var thirst := 100.0
var stamina := 100.0
var inventory: Dictionary = {"wood": 0, "stone": 0, "fiber": 0}
var survival_clock := 0.0
var hud_label: Label
var inventory_label: Label
var ray: RayCast3D

func _ready() -> void:
	_make_character()
	_make_camera()
	_make_mobile_controls()
	_make_hud()
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _make_character() -> void:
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

func _make_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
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
	button.button_down.connect(func(): move_input = direction)
	button.button_up.connect(func():
		if move_input == direction:
			move_input = Vector2.ZERO
	)
	layer.add_child(button)

func _toggle_camera() -> void:
	var first_person := camera.position.z > 1.0
	camera.position = Vector3(0, 0.12, 0.08) if first_person else Vector3(0, 1.0, 4.8)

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
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0
	move_and_slide()

func _process(delta: float) -> void:
	survival_clock += delta
	if survival_clock >= 1.0:
		survival_clock = 0.0
		hunger = maxf(0.0, hunger - 0.12)
		thirst = maxf(0.0, thirst - 0.2)
		if hunger <= 0.0 or thirst <= 0.0:
			health = maxf(0.0, health - 0.8)
		stamina = minf(100.0, stamina + 3.0)
		_update_hud()

func _try_interact() -> void:
	ray.force_raycast_update()
	if ray.is_colliding():
		var target := ray.get_collider()
		if target != null and target.has_method("collect"):
			target.collect(self)

func add_resource(resource_type: String, amount: int) -> void:
	if not inventory.has(resource_type):
		inventory[resource_type] = 0
	inventory[resource_type] += amount
	_update_hud()

func _update_hud() -> void:
	if hud_label == null:
		return
	hud_label.text = "HEALTH %d   FOOD %d   WATER %d" % [roundi(health), roundi(hunger), roundi(thirst)]
	inventory_label.text = "WOOD %d   STONE %d   FIBER %d" % [inventory.get("wood", 0), inventory.get("stone", 0), inventory.get("fiber", 0)]
