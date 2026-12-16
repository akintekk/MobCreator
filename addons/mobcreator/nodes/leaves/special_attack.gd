class_name SpecialAttack
extends ActionLeaf

## Starts the actor's authored in-mob special attack when a target sits inside
## the tuned distance band and the per-actor cooldown has expired. It resolves
## its own target instead of relying on has_target, whose aggro_range would cap
## the band. While a special is already active it returns RUNNING so the
## selector does not fall through to the ranged/kite branches mid-attack.
##
## Blackboard keys read:
##   "target"             Node2D — optional resolved target
##   "special_cooldown"   float  — seconds between specials     (default 8.0)
##   "special_min_range"  float  — nearest start distance       (default 120.0)
##   "special_max_range"  float  — farthest start distance      (default 400.0)
##   "special_cd_ready"   int    — msec deadline for the next start
##
## Blackboard keys written:
##   "special_cd_ready"   int    — next start deadline

const KEY_TARGET := "target"
const KEY_COOLDOWN := "special_cooldown"
const KEY_MIN_RANGE := "special_min_range"
const KEY_MAX_RANGE := "special_max_range"
const KEY_CD_READY := "special_cd_ready"

const DEFAULT_COOLDOWN := 8.0
const DEFAULT_MIN_RANGE := 120.0
const DEFAULT_MAX_RANGE := 400.0


func tick(actor: Node, blackboard: Blackboard) -> int:
	if not actor is Node2D:
		return FAILURE
	var id := str(actor.get_instance_id())

	if actor.has_method("is_special_attack_active") and bool(actor.call("is_special_attack_active")):
		return RUNNING

	var target := _resolve_target(actor, blackboard, id)
	if not is_instance_valid(target):
		return FAILURE

	if not actor.has_method("start_special_attack"):
		return FAILURE

	var now := Time.get_ticks_msec()
	if now < int(blackboard.get_value(KEY_CD_READY, 0, id)):
		return FAILURE

	var min_range: float = blackboard.get_value(KEY_MIN_RANGE, DEFAULT_MIN_RANGE, id)
	var max_range: float = blackboard.get_value(KEY_MAX_RANGE, DEFAULT_MAX_RANGE, id)
	var distance := (actor as Node2D).global_position.distance_to(target.global_position)
	if distance < min_range or distance > max_range:
		return FAILURE

	if not bool(actor.call("start_special_attack", target.global_position)):
		return FAILURE

	var cooldown: float = blackboard.get_value(KEY_COOLDOWN, DEFAULT_COOLDOWN, id)
	blackboard.set_value(KEY_CD_READY, now + int(cooldown * 1000.0), id)
	return RUNNING


func _resolve_target(actor: Node, blackboard: Blackboard, id: String) -> Node2D:
	var target = blackboard.get_value(KEY_TARGET, null, id)
	if target is Node2D and is_instance_valid(target):
		return target
	var player = actor.get("player")
	if player is Node2D and is_instance_valid(player):
		return player
	var initializer := actor.get_node_or_null("/root/PlayerInitializer")
	if initializer != null:
		var resolved = initializer.call("get_player")
		if resolved is Node2D and is_instance_valid(resolved):
			return resolved
	return null
