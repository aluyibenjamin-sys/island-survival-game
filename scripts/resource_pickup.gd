extends Area3D

@export var resource_type := "wood"
@export var amount := 1
@export var pickup_id := ""

func collect(player: Node) -> void:
	if player.has_method("add_resource"):
		player.add_resource(resource_type, amount)
	_mark_collected()
	queue_free()

func _mark_collected() -> void:
	if pickup_id.is_empty():
		return
	var state := ConfigFile.new()
	state.load("user://world_state.cfg")
	state.set_value("collected", pickup_id, true)
	state.save("user://world_state.cfg")

static func was_collected(id: String) -> bool:
	var state := ConfigFile.new()
	if state.load("user://world_state.cfg") != OK:
		return false
	return bool(state.get_value("collected", id, false))
