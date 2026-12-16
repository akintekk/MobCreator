extends ConditionLeaf

const KEY_TARGET := "target"
const KEY_RANGE := "attack_range"

func tick(actor: Node, blackboard: Blackboard) -> int:
	var id := str(actor.get_instance_id())

	var target: Node2D = blackboard.get_value(KEY_TARGET, null, id)
	if not is_instance_valid(target):
		return FAILURE

	var attack_range: float = blackboard.get_value(KEY_RANGE, 40.0, id)
	var dist: float = actor.global_position.distance_to(target.global_position)

	return SUCCESS if dist < attack_range else FAILURE
