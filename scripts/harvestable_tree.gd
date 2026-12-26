extends StaticBody3D

@export var tree_id := ""
var hits_remaining := 3
var trunk_visual: MeshInstance3D
var crown_visual: MeshInstance3D
var depleted := false

func interact(player: Node) -> void:
	if depleted or not is_instance_valid(player):
		return
	hits_remaining -= 1
	_hit_feedback()
	if hits_remaining > 0:
		if player.has_method("show_status"):
			player.show_status("CHOPPING TREE — %d MORE HITS" % hits_remaining)
		return
	depleted = true
	if player.has_method("add_resource"):
		player.add_resource("wood", 3)
		player.add_resource("fiber", 1)
	_mark_harvested()
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(trunk_visual):
		trunk_visual.visible = false
	if is_instance_valid(crown_visual):
		crown_visual.visible = false
	for child in get_children():
		if child is CollisionShape3D:
			child.disabled = true
	if player.has_method("show_status"):
		player.show_status("TREE FELLED — +3 WOOD, +1 FIBER")

func _mark_harvested() -> void:
	if tree_id.is_empty():
		return
	var state := ConfigFile.new()
	state.load("user://world_state.cfg")
	state.set_value("harvested_trees", tree_id, true)
	state.save("user://world_state.cfg")

static func was_harvested(id: String) -> bool:
	var state := ConfigFile.new()
	if state.load("user://world_state.cfg") != OK:
		return false
	return bool(state.get_value("harvested_trees", id, false))

func _hit_feedback() -> void:
	if not is_instance_valid(trunk_visual):
		return
	var tween := create_tween()
	tween.tween_property(trunk_visual, "rotation_degrees", Vector3(0, 0, 4.0), 0.045)
	tween.tween_property(trunk_visual, "rotation_degrees", Vector3.ZERO, 0.075)
