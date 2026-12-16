extends ActionLeaf


const KEY_TARGET = "target"
const KEY_RETREAT_DISTANCE = "retreat_distance"

func tick(actor: Node, blackboard: Blackboard) -> int:
	var id := str(actor.get_instance_id())
	var target: Node2D = blackboard.get_value(KEY_TARGET, null, id)
	if not is_instance_valid(target):
		return FAILURE
	var retreat_distance: float = blackboard.get_value(KEY_RETREAT_DISTANCE, 100.0, id)
	var dist: float = actor.global_position.distance_to(target.global_position)
	if dist > retreat_distance:
		return FAILURE
	return RUNNING
