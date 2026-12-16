class_name PatrolMove
extends ActionLeaf

## Navigates the actor to the current patrol_waypoint using NavigationAgent2D.
## On arrival, waits a random duration (5–15 s) then clears the waypoint
## so HasWaypointTarget will pick a fresh one on the next tick.
##
## Blackboard keys read:
##   "patrol_waypoint"   Vector2   — set by HasWaypointTarget
##   "move_speed"        float     — actor's walk speed (default 80.0)
##
## Blackboard keys written:
##   "patrol_waypoint"   cleared (set to null) after arrival + wait
##   "patrol_wait_end"   float     — Time.get_ticks_msec() deadline for idle wait

const KEY_WAYPOINT  := "patrol_waypoint"
const KEY_WAIT_END  := "patrol_wait_end"
const KEY_SPEED     := "move_speed"

const WAIT_MIN      := 5.0
const WAIT_MAX      := 15.0

## Name of the NavigationAgent2D child on the actor.
const NAV_AGENT_NAME := "NavigationAgent2D"


func tick(actor: Node, blackboard: Blackboard) -> int:
	if actor != null and actor.has_method("is_in_positional_recovery") \
			and bool(actor.call("is_in_positional_recovery")):
		return FAILURE
	var id      := str(actor.get_instance_id())
	var waypoint = blackboard.get_value(KEY_WAYPOINT, null, id)

	if waypoint == null:
		return FAILURE

	var nav: NavigationAgent2D = actor.get_node_or_null(NAV_AGENT_NAME)
	if nav == null:
		push_error("PatrolMove: actor '%s' has no NavigationAgent2D child named '%s'." \
				% [actor.name, NAV_AGENT_NAME])
		return FAILURE

	# ── Waiting phase ────────────────────────────────────────────────────────
	var wait_end: float = blackboard.get_value(KEY_WAIT_END, -1.0, id)
	if wait_end >= 0.0:
		if Time.get_ticks_msec() < wait_end:
			return RUNNING                          # still waiting
		# Wait finished — clear waypoint so next condition picks a new one.
		blackboard.set_value(KEY_WAYPOINT, null, id)
		blackboard.set_value(KEY_WAIT_END, -1.0, id)
		return SUCCESS

	# ── Navigation phase ─────────────────────────────────────────────────────
	nav.target_position = waypoint

	if nav.is_navigation_finished():
		# Arrived — start random wait.
		var wait_ms := randf_range(WAIT_MIN, WAIT_MAX) * 1000.0
		blackboard.set_value(KEY_WAIT_END, Time.get_ticks_msec() + wait_ms, id)
		return RUNNING

	# Move toward next path point.
	var speed: float  = blackboard.get_value(KEY_SPEED, 80.0, id)
	var next: Vector2 = nav.get_next_path_position()
	var dir:  Vector2 = (next - actor.global_position).normalized()

	# enemy_node bodies move themselves in _physics_process (applying status
	# movement multipliers); the leaf only sets velocity to avoid a double
	# move_and_slide() per physics frame.
	var leaf_moves: bool = not actor is enemy_node
	if actor.has_method("set_velocity"):
		actor.set_velocity(dir * speed)
		if leaf_moves and actor.has_method("move_and_slide"):
			actor.move_and_slide()
	elif actor is CharacterBody2D:
		actor.velocity = dir * speed
		if leaf_moves:
			actor.move_and_slide()

	return RUNNING


func before_run(actor: Node, blackboard: Blackboard) -> void:
	# Reset wait state whenever this action is freshly entered.
	blackboard.set_value(KEY_WAIT_END, -1.0, str(actor.get_instance_id()))


func interrupt(actor: Node, blackboard: Blackboard) -> void:
	# Clean up wait state if the tree switches branches mid-wait.
	blackboard.set_value(KEY_WAIT_END, -1.0, str(actor.get_instance_id()))
	super(actor, blackboard)
