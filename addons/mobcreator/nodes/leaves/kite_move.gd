class_name KiteMove
extends ActionLeaf

## Holds a ranged actor at its preferred distance from the target.
## Retreats directly away when the target closes inside [retreat_threshold],
## approaches when the target is farther than [preferred_distance], and strafes
## perpendicular between the two so the mob keeps circling while it fires.
## Direction is chosen on entry and can randomly flip during the strafe.
##
## Blackboard keys read:
##   "target"             Node2D — the entity to kite
##   "preferred_distance" float  — hold-distance target      (default 180.0)
##   "retreat_threshold"  float  — back-off distance          (default 80.0)
##   "move_speed"         float  — approach/retreat speed     (default 80.0)
##   "speed"              float  — alias for move_speed
##   "kite_strafe_speed"  float  — strafe speed override
##   "strafe_speed"       float  — strafe speed fallback
##
## Blackboard keys written:
##   "kite_strafe_dir"    int    — current direction: +1 or -1

const KEY_TARGET        := "target"
const KEY_PREFERRED     := "preferred_distance"
const KEY_RETREAT       := "retreat_threshold"
const KEY_MOVE_SPEED    := "move_speed"
const KEY_SPEED         := "speed"
const KEY_STRAFE_SPEED  := "kite_strafe_speed"
const KEY_STRAFE_ALIAS  := "strafe_speed"
const KEY_DIR           := "kite_strafe_dir"

const DEFAULT_PREFERRED := 180.0
const DEFAULT_RETREAT   := 80.0
const DEFAULT_SPEED     := 80.0

const NAV_AGENT_NAME := "NavigationAgent2D"

## Probability per physics tick of flipping strafe direction.
const FLIP_CHANCE := 0.004   # ~once every ~4 s at 60 fps


func tick(actor: Node, blackboard: Blackboard) -> int:
	if not actor is Node2D:
		return FAILURE
	var id := str(actor.get_instance_id())

	var target: Node2D = blackboard.get_value(KEY_TARGET, null, id)
	if not is_instance_valid(target):
		return FAILURE

	var body := actor as Node2D
	var to_target: Vector2 = target.global_position - body.global_position
	var distance: float = to_target.length()
	var move_speed := _move_speed(blackboard, id)
	if distance < 0.001:
		# Exactly on the target (the special dive can land on a stationary
		# player): any direction creates the separation the retreat needs.
		_apply_velocity(actor, Vector2.RIGHT * move_speed)
		return RUNNING

	var radial: Vector2 = to_target / distance
	var retreat: float = blackboard.get_value(KEY_RETREAT, DEFAULT_RETREAT, id)
	var preferred: float = blackboard.get_value(KEY_PREFERRED, DEFAULT_PREFERRED, id)

	# ── Retreat ──────────────────────────────────────────────────────────────
	if distance < retreat:
		_apply_velocity(actor, -radial * move_speed)
		return RUNNING

	# ── Approach ─────────────────────────────────────────────────────────────
	if distance > preferred:
		_apply_velocity(actor, _approach_dir(actor, target, radial) * move_speed)
		return RUNNING

	# ── Strafe ───────────────────────────────────────────────────────────────
	var dir: int = blackboard.get_value(KEY_DIR, 0, id)
	if dir == 0:
		dir = 1 if randf() > 0.5 else -1          # first entry: pick randomly
	elif randf() < FLIP_CHANCE:
		dir = -dir                                  # occasional mid-strafe flip
	blackboard.set_value(KEY_DIR, dir, id)

	var lateral: Vector2 = Vector2(-radial.y, radial.x) * dir   # 90° perpendicular
	var correction: Vector2 = radial * clampf((distance - preferred) * 0.1, -1.0, 1.0)
	var move_dir: Vector2 = (lateral + correction).normalized()

	_apply_velocity(actor, move_dir * _strafe_speed(blackboard, id, move_speed))
	return RUNNING


func before_run(actor: Node, blackboard: Blackboard) -> void:
	# Clear direction so a fresh random pick happens on entry.
	blackboard.set_value(KEY_DIR, 0, str(actor.get_instance_id()))


func interrupt(actor: Node, blackboard: Blackboard) -> void:
	blackboard.set_value(KEY_DIR, 0, str(actor.get_instance_id()))
	_apply_velocity(actor, Vector2.ZERO)
	super(actor, blackboard)


# ── Helpers ───────────────────────────────────────────────────────────────────

func _move_speed(blackboard: Blackboard, id: String) -> float:
	var speed: float = blackboard.get_value(
			KEY_MOVE_SPEED, blackboard.get_value(KEY_SPEED, DEFAULT_SPEED, id), id)
	return speed


func _strafe_speed(blackboard: Blackboard, id: String, move_speed: float) -> float:
	var speed: float = blackboard.get_value(
			KEY_STRAFE_SPEED,
			blackboard.get_value(KEY_STRAFE_ALIAS, move_speed, id),
			id)
	return speed


func _approach_dir(actor: Node, target: Node2D, radial: Vector2) -> Vector2:
	var nav := actor.get_node_or_null(NAV_AGENT_NAME) as NavigationAgent2D
	if nav == null:
		return radial
	nav.target_position = target.global_position
	var next: Vector2 = nav.get_next_path_position()
	var direction: Vector2 = next - (actor as Node2D).global_position
	if not direction.is_finite() or direction.is_zero_approx():
		return radial
	return direction.normalized()


func _apply_velocity(actor: Node, velocity: Vector2) -> void:
	if actor is CharacterBody2D:
		actor.velocity = velocity
		actor.move_and_slide()
	elif actor.has_method("set_velocity"):
		actor.call("set_velocity", velocity)
		if actor.has_method("move_and_slide"):
			actor.call("move_and_slide")
