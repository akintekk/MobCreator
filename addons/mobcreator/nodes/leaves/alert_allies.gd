class_name AlertAllies
extends ActionLeaf

## Broadcasts the current target to all allies in the actor's ally_group.
## Writes "target" directly onto each ally's Blackboard node.
## Returns SUCCESS immediately after broadcasting (fire-and-forget).
##
## Blackboard keys read:
##   "target"      Node2D                    — written by CanSeeTarget
##   "ally_group"  entity_groups.EntityGroup — set by MobCreator preset
##
## Ally requirement:
##   Each ally actor must have a child Blackboard node named "Blackboard".

const KEY_TARGET     := "target"
const KEY_ALLY_GROUP := "ally_group"
const BLACKBOARD_NODE_NAME := "Blackboard"


func tick(actor: Node, blackboard: Blackboard) -> int:
	var id := str(actor.get_instance_id())

	var target: Node2D = blackboard.get_value(KEY_TARGET, null, id)
	if not is_instance_valid(target):
		return FAILURE

	var ally_group = blackboard.get_value(KEY_ALLY_GROUP, null, id)
	if ally_group == null:
		push_warning("AlertAllies: no ally_group on blackboard for '%s'." % actor.name)
		return FAILURE

	var allies: Array = ally_group.list()
	for ally in allies:
		# Don't alert self.
		if ally == actor:
			continue

		if not is_instance_valid(ally):
			continue

		var ally_blackboard: Blackboard = ally.get_node_or_null(BLACKBOARD_NODE_NAME)
		if ally_blackboard == null:
			push_warning("AlertAllies: ally '%s' has no Blackboard node." % ally.name)
			continue

		ally_blackboard.set_value(KEY_TARGET, target, str(ally.get_instance_id()))

	return SUCCESS