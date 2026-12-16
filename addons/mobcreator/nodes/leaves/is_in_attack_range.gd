class_name IsInAttackRange

extends ConditionLeaf
## Returns SUCCESS if the current target is within attack_range.
## Reads both keys from the blackboard — CanSeeTarget is expected to have
## already validated and written "target" before this runs.
##
## Blackboard keys read:
##   "target"        Node2D  — written by CanSeeTarget
##   "attack_range"  float   — set by MobCreator preset (default 40.0)

const KEY_TARGET := "target"
const KEY_RANGE  := "attack_range"
const KEY_SLOT_READY := "patrol_slot_ready"
#var anim_tree: AnimationTree
#var sm_root: AnimationNodeStateMachinePlayback

func tick(actor: Node, blackboard: Blackboard) -> int:
	var id := str(actor.get_instance_id())

	# ── Fetch player ─────────────────────────────────────────────────────────
	var initializer := actor.get_node_or_null("/root/PlayerInitializer")
	var target: Node = initializer.call("get_player") if initializer != null else null
	if target == null or not target is Node2D:
		_reset_actor_combo(actor)
		_play_actor_animation(actor, &"run", Vector2.ZERO)
		return FAILURE

	var target_direction: Vector2 = actor.global_position.direction_to((target as Node2D).global_position)

	# ── Engagement-slot readiness gate ───────────────────────────────────────
	# Actors using PatrolEngageMove must reach their engagement slot before
	# combat starts. An already-started swing is committed and never gated.
	if blackboard.has_value(KEY_SLOT_READY, id) \
			and not bool(blackboard.get_value(KEY_SLOT_READY, true, id)) \
			and not _is_committed(actor):
		_reset_actor_combo(actor)
		_play_actor_animation(actor, &"run", target_direction)
		return FAILURE

	# ── Range check ───────────────────────────────────────────────────────────
	var attack_range: float = blackboard.get_value(KEY_RANGE, 40.0, id)
	var dist: float = actor.global_position.distance_to((target as Node2D).global_position)
	if dist > attack_range:
		# An already-started swing is committed: a player rolling out of reach
		# must not cancel it, so the enemy whiffs instead of resetting its attack.
		if actor.has_method("is_attack_recovering") and bool(actor.call("is_attack_recovering")):
			return SUCCESS
		_reset_actor_combo(actor)
		_play_actor_animation(actor, &"run", target_direction)
		return FAILURE
	else:
		return SUCCESS


func _play_actor_animation(actor: Node, animation_name: StringName, direction: Vector2) -> void:
	if actor.has_method("_play_directional"):
		actor.call("_play_directional", animation_name, direction)
	elif actor.has_method("_play_anim"):
		actor.call("_play_anim", animation_name)


func _is_committed(actor: Node) -> bool:
	return actor.has_method("is_attack_recovering") and bool(actor.call("is_attack_recovering"))


func _reset_actor_combo(actor: Node) -> void:
	if actor.has_method("_reset_melee_combo"):
		actor.call("_reset_melee_combo")
