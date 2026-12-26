extends StaticBody3D

@export var rock_id := ""
var hits_remaining := 4
var rock_visual: MeshInstance3D
var depleted := false

func interact(player: Node) -> void:
	if depleted or not is_instance_valid(player):
		return
	hits_remaining -= 1
	_hit_feedback()
	if hits_remaining > 0:
		if player.has_method("show_status"):
			player.show_status("MINING ROCK — %d MORE HITS" % hits_remaining)
		return
	depleted = true
	if player.has_method("add_resource"):
		player.add_resource("stone", 3)
	_mark_mined()
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(rock_visual):
		rock_visual.visible = false
	for child in get_children():
		if child is CollisionShape3D:
			child.disabled = true
	if player.has_method("show_status"):
		player.show_status("ROCK MINED — +3 STONE")

func _mark_mined() -> void:
	if rock_id.is_empty():
		return
	var state := ConfigFile.new()
	state.load("user://world_state.cfg")
	state.set_value("mined_rocks", rock_id, true)
	state.save("user://world_state.cfg")

static func was_mined(id: String) -> bool:
	var state := ConfigFile.new()
	if state.load("user://world_state.cfg") != OK:
		return false
	return bool(state.get_value("mined_rocks", id, false))

func _hit_feedback() -> void:
	if not is_instance_valid(rock_visual):
		return
	var original_scale := rock_visual.scale
	var tween := create_tween()
	tween.tween_property(rock_visual, "scale", original_scale * 0.94, 0.045)
	tween.tween_property(rock_visual, "scale", original_scale, 0.075)
