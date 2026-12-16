class_name IsInRangedAttackRange
extends ConditionLeaf

## Returns SUCCESS while the target sits inside the ranged fire window:
## farther than [retreat_threshold] and no farther than the resolved max range.
## Inside the retreat threshold the kite leaf takes over; beyond the max range
## the movement sequence closes the gap.
##
## Blackboard keys read:
##   "target"             Node2D — resolved by has_target
##   "retreat_threshold"  float  — no-fire distance              (default 80.0)
##   "attack_range"       float  — fallback max range            (default 0.0)
##   "aggro_range"        float  — second fallback max range     (default 200.0)

const KEY_TARGET := "target"
const KEY_RETREAT := "retreat_threshold"
const KEY_ATTACK_RANGE := "attack_range"
const KEY_AGGRO_RANGE := "aggro_range"
const KEY_PROFILE := "projectile_profile"

const DEFAULT_RETREAT := 80.0
const DEFAULT_ATTACK_RANGE := 0.0
const DEFAULT_AGGRO_RANGE := 200.0
const DEFAULT_MAX_RANGE := 600.0

static var _warned: Dictionary = {}


func tick(actor: Node, blackboard: Blackboard) -> int:
	if not actor is Node2D:
		return FAILURE
	var id := str(actor.get_instance_id())

	var target := _resolve_target(actor, blackboard, id)
	if not is_instance_valid(target):
		return FAILURE

	var retreat: float = blackboard.get_value(KEY_RETREAT, DEFAULT_RETREAT, id)
	var max_range := _resolve_max_range(actor, blackboard, id)
	if retreat >= max_range:
		_warn_once(actor, &"retreat_beyond_range",
			"is_in_ranged_attack_range: retreat_threshold %.1f >= max range %.1f"
				% [retreat, max_range])
		return FAILURE

	var distance := (actor as Node2D).global_position.distance_to(target.global_position)
	if distance <= retreat or distance > max_range:
		return FAILURE
	return SUCCESS


func _resolve_max_range(actor: Node, blackboard: Blackboard, id: String) -> float:
	var profile = actor.get(KEY_PROFILE)
	if profile is MobProjectileProfile:
		return (profile as MobProjectileProfile).resolved_max_range()
	var attack_range: float = blackboard.get_value(KEY_ATTACK_RANGE, DEFAULT_ATTACK_RANGE, id)
	if attack_range > 0.0:
		return attack_range
	var aggro_range: float = blackboard.get_value(KEY_AGGRO_RANGE, DEFAULT_AGGRO_RANGE, id)
	if aggro_range > 0.0:
		return aggro_range
	return DEFAULT_MAX_RANGE


func _resolve_target(actor: Node, blackboard: Blackboard, id: String) -> Node2D:
	var target = blackboard.get_value(KEY_TARGET, null, id)
	if target is Node2D and is_instance_valid(target):
		return target
	var initializer := actor.get_node_or_null("/root/PlayerInitializer")
	if initializer != null:
		var player = initializer.call("get_player")
		if player is Node2D and is_instance_valid(player):
			return player
	return null


func _warn_once(actor: Node, code: StringName, message: String) -> void:
	var key := "%d:%s" % [actor.get_instance_id(), code]
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(message)
