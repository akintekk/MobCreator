class_name ChargeMove
extends ActionLeaf

## Charges the actor toward the player at (move_speed * charge_speed_multiplier).
## Runs until the actor reaches the player (within ARRIVAL_DISTANCE), then snaps
## velocity back to zero and returns SUCCESS. Respects a cooldown tracked on the
## blackboard so the mob cannot chain charges back-to-back.
##
## Blackboard keys read:
##   "move_speed"               float  — base walk speed (default 80.0)
##   "charge_speed_multiplier"  float  — speed scale during charge (default 2.5)
##   "charge_cooldown"          float  — seconds between charges (default 3.0)
##   "charge_cooldown_remaining" float — msec timestamp after which a charge is allowed
##
## Blackboard keys written:
##   "charge_cooldown_remaining" float — updated on charge completion

const KEY_SPEED       := "move_speed"
const KEY_MULTIPLIER  := "charge_speed_multiplier"
const KEY_COOLDOWN    := "charge_cooldown"
const KEY_CD_REM      := "charge_cooldown_remaining"

const NAV_AGENT_NAME  := "NavigationAgent2D"

## Pixels from player centre considered "arrived".
const ARRIVAL_DISTANCE := 12.0
var target: Node
var nav: NavigationAgent2D

func before_run(actor: Node, blackboard: Blackboard) -> void:
	if _is_positional_recovery_held(actor):
		return
	# ── Fetch player ──────────────────────────────────────────────────────────
	var initializer := get_node_or_null("/root/PlayerInitializer")
	target = initializer.call("get_player") if initializer != null else null
	if target == null or not target is Node2D:
		push_error(actor.name + ": ChargeMove: no player found.")
		return

	# ── Fetch NavigationAgent2D ───────────────────────────────────────────────
	nav = actor.get_node_or_null(NAV_AGENT_NAME)
	if nav == null:
		push_error("ChargeMove: actor '%s' has no NavigationAgent2D child named '%s'." \
				% [actor.name, NAV_AGENT_NAME])

	_play_actor_animation(
		actor,
		&"run",
		actor.global_position.direction_to(target.global_position)
	)


func tick(actor: Node, blackboard: Blackboard) -> int:
	if _is_positional_recovery_held(actor):
		return FAILURE
	var id := str(actor.get_instance_id())
	# No player (headless rooms, player teardown): the charge cannot resolve a target.
	if not is_instance_valid(target) or not target is Node2D or nav == null:
		return FAILURE

	# ── Cooldown gate ─────────────────────────────────────────────────────────
	var cd_ready: float = blackboard.get_value(KEY_CD_REM, 0.0, id)
	if Time.get_ticks_msec() < cd_ready:
		_play_actor_animation(actor, &"idle", Vector2.ZERO)
		return FAILURE

	# ── Arrival check ─────────────────────────────────────────────────────────
	var to_target: Vector2 = target.global_position - actor.global_position
	if to_target.length() <= ARRIVAL_DISTANCE:
		_end_charge(actor, blackboard, id)
		return SUCCESS

	# ── Navigate toward player ────────────────────────────────────────────────
	nav.target_position = target.global_position

	var base_speed:   float = blackboard.get_value(KEY_SPEED,      80.0, id)
	var multiplier:   float = blackboard.get_value(KEY_MULTIPLIER,  1.2, id)
	var charge_speed: float = base_speed * multiplier

	var next: Vector2 = nav.get_next_path_position()
	var dir:  Vector2 = (next - actor.global_position).normalized()

	_play_actor_animation(actor, &"run", dir)

	# If character isn't CharacterBody2D (-- freak --)
	if actor.has_method("set_velocity"):
		actor.set_velocity(dir * charge_speed)
		if actor.has_method("move_and_slide"):
			actor.move_and_slide()
	# If character is CharacterBody2D
	elif actor is CharacterBody2D:
		actor.velocity = dir * charge_speed
		actor.move_and_slide()

	return RUNNING


func interrupt(actor: Node, blackboard: Blackboard) -> void:
	# Snap velocity back to zero if the tree abandons the charge mid-run.
	if actor is CharacterBody2D:
		actor.velocity = Vector2.ZERO
	super(actor, blackboard)


# ── Helpers ───────────────────────────────────────────────────────────────────

## Enrolled enemies hold voluntary movement through their post-swing recovery.
func _is_positional_recovery_held(actor: Node) -> bool:
	return actor != null and actor.has_method("is_in_positional_recovery") \
			and bool(actor.call("is_in_positional_recovery"))


func _end_charge(actor: Node, blackboard: Blackboard, id: String) -> void:
	# Snap velocity back to zero.
	if actor is CharacterBody2D:
		actor.velocity = Vector2.ZERO

	# Write cooldown deadline to blackboard.
	var cooldown: float = blackboard.get_value(KEY_COOLDOWN, 3.0, id)
	blackboard.set_value(KEY_CD_REM, Time.get_ticks_msec() + cooldown * 1000.0, id)


func _play_actor_animation(actor: Node, animation_name: StringName, direction: Vector2) -> void:
	if actor.has_method("_play_directional"):
		actor.call("_play_directional", animation_name, direction)
	elif actor.has_method("_play_anim"):
		actor.call("_play_anim", animation_name)
