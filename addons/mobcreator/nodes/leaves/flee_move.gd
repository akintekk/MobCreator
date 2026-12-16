class_name FleeMove
extends ActionLeaf

## Moves the actor directly away from its target using raw velocity (no nav).
## Returns SUCCESS once the actor is at least [flee_distance] away.
## Returns FAILURE if the target reference is invalid.
##
## Blackboard keys read:
##   "target"                Node2D  — entity to flee from
##   "flee_distance"         float   — distance at which fleeing is done (default 250.0)
##   "flee_speed_multiplier" float   — multiplied against "move_speed"   (default 1.5)
##   "move_speed"            float   — base movement speed                (default 80.0)

const KEY_TARGET     := "target"
const KEY_DISTANCE   := "flee_distance"
const KEY_MULTIPLIER := "flee_speed_multiplier"
const KEY_SPEED      := "move_speed"


func tick(actor: Node, blackboard: Blackboard) -> int:
	if actor != null and actor.has_method("is_in_positional_recovery") \
			and bool(actor.call("is_in_positional_recovery")):
		return FAILURE
	var id := str(actor.get_instance_id())

	var target: Node2D = blackboard.get_value(KEY_TARGET, null, id)
	if not is_instance_valid(target):
		return FAILURE

	var flee_dist: float = blackboard.get_value(KEY_DISTANCE,   250.0, id)
	var multiplier: float = blackboard.get_value(KEY_MULTIPLIER, 1.5,  id)
	var base_speed: float = blackboard.get_value(KEY_SPEED,      80.0, id)

	var to_target: Vector2 = target.global_position - actor.global_position
	var dist:      float   = to_target.length()

	# Already far enough — done.
	if dist >= flee_dist:
		return SUCCESS

	if dist < 0.001:
		# Exactly on top of target: pick a random escape direction.
		var angle := randf() * TAU
		to_target  = Vector2(cos(angle), sin(angle))
		dist       = 1.0

	var flee_dir: Vector2 = -(to_target / dist)   # directly away, normalized
	var speed:    float   = base_speed * multiplier

	if actor is CharacterBody2D:
		actor.velocity = flee_dir * speed
		actor.move_and_slide()

	return RUNNING
