class_name HasTarget
extends ConditionLeaf

## Returns SUCCESS if the actor has an active combat target: the player is
## within the blackboard "aggro_range", or the actor has a valid
## last_combat_attacker (so a ranged hit cannot be silently ignored).
##
## Used by newly generated MobCreator trees. The legacy `can_see_target.gd`
## leaf is left untouched so existing mob scenes that reference it by path keep
## their current runtime behavior.
##
## Blackboard keys read:
##   "aggro_range"  float   — set by the MobCreator movement preset (default 200.0)
## Blackboard keys written:
##   "target"       Node2D  — the resolved player, when found

const KEY_AGGRO_RANGE := "aggro_range"
const KEY_TARGET := "target"


func tick(actor: Node, blackboard: Blackboard) -> int:
	if not actor is Node2D:
		return FAILURE

	if _has_valid_attacker(actor):
		return SUCCESS

	var target := _resolve_player(actor)
	if target == null:
		return FAILURE

	var id := str(actor.get_instance_id())
	blackboard.set_value(KEY_TARGET, target, id)
	var aggro_range: float = blackboard.get_value(KEY_AGGRO_RANGE, 200.0, id)
	if (actor as Node2D).global_position.distance_to(target.global_position) <= aggro_range:
		return SUCCESS
	return FAILURE


func _resolve_player(actor: Node) -> Node2D:
	var player = actor.get("player")
	if player is Node2D:
		return player
	var initializer := actor.get_node_or_null("/root/PlayerInitializer")
	if initializer != null:
		var resolved = initializer.call("get_player")
		if resolved is Node2D:
			return resolved
	return null


func _has_valid_attacker(actor: Node) -> bool:
	var attacker = actor.get("last_combat_attacker")
	return attacker is Node2D and is_instance_valid(attacker)
