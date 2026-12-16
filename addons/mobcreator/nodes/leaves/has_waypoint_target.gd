class_name HasWaypointTarget
extends ConditionLeaf

## Checks whether a valid patrol waypoint exists on the blackboard.
## If none exists (or it has been consumed), picks a new random point
## within [patrol_radius] of the actor's current position.
## Returns SUCCESS when a waypoint is ready, FAILURE if one cannot be placed
## (e.g. radius is zero or actor has no position).

const KEY_WAYPOINT := "patrol_waypoint"       # Vector2
const KEY_RADIUS   := "patrol_radius"          # float  (set by MobCreator preset)


func tick(actor: Node, blackboard: Blackboard) -> int:
	# Already have a waypoint waiting — nothing to do.
	if blackboard.get_value(KEY_WAYPOINT, null, str(actor.get_instance_id())) != null:
		return SUCCESS

	# Pull radius from blackboard (default matches MOVEMENT_PRESETS default).
	var radius: float = blackboard.get_value(KEY_RADIUS, 200.0, str(actor.get_instance_id()))
	if radius <= 0.0:
		return FAILURE

	var actor_pos: Vector2 = actor.global_position
	var angle  := randf() * TAU
	var dist   := randf_range(radius * 0.25, radius)   # avoid clustering at origin
	var target := actor_pos + Vector2(cos(angle), sin(angle)) * dist

	blackboard.set_value(KEY_WAYPOINT, target, str(actor.get_instance_id()))
	return SUCCESS
