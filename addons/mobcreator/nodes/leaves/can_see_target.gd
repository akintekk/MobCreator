class_name CanSeeTarget
extends ConditionLeaf

## Returns SUCCESS if the actor has a clear line of sight to the player.
## Uses a raycast from the actor's position to the player's position,
## excluding collision layer 1 (walls). Returns FAILURE if the player
## cannot be found, is not a PhysicsBody2D, or is blocked by geometry.
##
## Blackboard keys read:   (none — player fetched via PlayerInitializer)
## Blackboard keys written: (none)


#func tick(actor: Node, blackboard: Blackboard) -> int:
#	var id := str(actor.get_instance_id())
#
#	var target: Node = PlayerInitializer.get_player()
#	if target == null:
#		return FAILURE
#
#	# Both actor and target must be in the scene tree with a position.
#	if not actor is Node2D or not target is Node2D:
#		return FAILURE
#
#	var space := actor.get_world_2d().direct_space_state
#	if space == null:
#		return FAILURE
#
#	var params := PhysicsRayQueryParameters2D.new()
#	params.from        = actor.global_position
#	params.to          = target.global_position
#	params.exclude     = [actor.get_rid()]
#	# Only test against layer 1 (walls). Ignore other physics bodies so
#	# NPCs, items, etc. don't falsely block the check.
#	params.collision_mask = 1
#
#	var result := space.intersect_ray(params)
#
#	# No hit means the ray reached the player unobstructed.
#	if result.is_empty():
#		return SUCCESS
#
#	return FAILURE
