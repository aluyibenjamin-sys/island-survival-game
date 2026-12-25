extends Area3D

@export var resource_type := "wood"
@export var amount := 1

func collect(player: Node) -> void:
	if player.has_method("add_resource"):
		player.add_resource(resource_type, amount)
	queue_free()
