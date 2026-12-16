class_name RangedAttack
extends ActionLeaf
## Fires the actor's MobProjectileProfile at the blackboard target while the
## target sits inside the fire window. The kite leaf owns approach, retreat,
## and strafe; this leaf only shoots, so a target that is too close or out of
## range falls through to the movement sequence.
##
## Blackboard keys read:
##   "target"                  Node2D              — resolved by has_target
##   "retreat_threshold"       float               — no-fire distance (default 80.0)
##   "fire_rate"               float               — shots per second (default 1.5)
##   "attack_cooldown"         float               — fallback seconds per shot
##   "attack_cd_ready"         int                 — msec deadline for the next shot
##   "projectile_profile"      MobProjectileProfile — optional override
##   "projectile_profile_path" String              — optional override path
##
## Blackboard keys written:
##   "attack_cd_ready"         int                 — next shot deadline

const KEY_TARGET := "target"
const KEY_RETREAT := "retreat_threshold"
const KEY_FIRE_RATE := "fire_rate"
const KEY_ATTACK_COOLDOWN := "attack_cooldown"
const KEY_CD_READY := "attack_cd_ready"
const KEY_PROFILE := "projectile_profile"
const KEY_PROFILE_PATH := "projectile_profile_path"

const DEFAULT_RETREAT := 80.0
const DEFAULT_FIRE_RATE := 1.5
const DEFAULT_ATTACK_COOLDOWN := 1.0
const DEFAULT_INTERVAL := 1.5

static var _warned: Dictionary = {}


func tick(actor: Node, blackboard: Blackboard) -> int:
	if not actor is Node2D:
		return FAILURE
	var id := str(actor.get_instance_id())

	var profile := _resolve_profile(actor, blackboard, id)
	if profile == null:
		_warn_once(actor, &"missing_profile", "ranged_attack: no MobProjectileProfile resolved")
		return FAILURE
	var validation: Dictionary = profile.validate()
	if not validation.get("ok", false):
		var code: StringName = validation.get("code", &"invalid_profile")
		_warn_once(actor, StringName("invalid_profile_%s" % code),
			"ranged_attack: projectile profile is invalid (%s)" % code)
		return FAILURE

	var target := _resolve_target(actor, blackboard, id)
	if not is_instance_valid(target):
		return FAILURE

	var origin_position := (actor as Node2D).global_position
	var direction := target.global_position - origin_position
	if not direction.is_finite() or direction.is_zero_approx():
		_warn_once(actor, &"invalid_direction", "ranged_attack: target direction is zero")
		return FAILURE
	direction = direction.normalized()

	var retreat: float = blackboard.get_value(KEY_RETREAT, DEFAULT_RETREAT, id)
	var distance := origin_position.distance_to(target.global_position)
	if distance <= retreat or distance > profile.resolved_max_range():
		return FAILURE

	var now := Time.get_ticks_msec()
	if now < int(blackboard.get_value(KEY_CD_READY, 0, id)):
		return FAILURE

	var origin := origin_position + direction * profile.spawn_offset
	var result: Dictionary = MobProjectileSpawn.spawn(actor, profile, origin, direction)
	if not bool(result.get("ok", false)):
		var code: StringName = result.get("code", &"spawn_rejected")
		_warn_once(actor, StringName("spawn_%s" % code),
			"ranged_attack: projectile spawn failed (%s)" % code)
		return FAILURE

	_play_attack_animation(actor)
	var interval := _fire_interval(blackboard, id)
	blackboard.set_value(KEY_CD_READY, now + int(interval * 1000.0), id)
	return SUCCESS


func _resolve_profile(actor: Node, blackboard: Blackboard, id: String) -> MobProjectileProfile:
	var direct = actor.get(KEY_PROFILE)
	if direct is MobProjectileProfile:
		return direct
	var board_profile = blackboard.get_value(KEY_PROFILE, null, id)
	if board_profile is MobProjectileProfile:
		return board_profile
	var path_value = blackboard.get_value(KEY_PROFILE_PATH, "", id)
	if path_value is String and not (path_value as String).is_empty():
		var loaded = ResourceLoader.load(path_value)
		if loaded is MobProjectileProfile:
			return loaded
	return null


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


func _fire_interval(blackboard: Blackboard, id: String) -> float:
	var fire_rate: float = blackboard.get_value(KEY_FIRE_RATE, DEFAULT_FIRE_RATE, id)
	if fire_rate > 0.0:
		return 1.0 / fire_rate
	var cooldown: float = blackboard.get_value(KEY_ATTACK_COOLDOWN, DEFAULT_ATTACK_COOLDOWN, id)
	if cooldown > 0.0:
		return cooldown
	return DEFAULT_INTERVAL


func _play_attack_animation(actor: Node) -> void:
	if not actor.has_method("_play_anim") or not actor.has_method("_has_animation_available"):
		return
	if bool(actor.call("_has_animation_available", &"shoot")):
		actor.call("_play_anim", &"shoot")
	elif bool(actor.call("_has_animation_available", &"attack")):
		actor.call("_play_anim", &"attack")


func _warn_once(actor: Node, code: StringName, message: String) -> void:
	var key := "%d:%s" % [actor.get_instance_id(), code]
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(message)
