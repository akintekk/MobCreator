class_name PatrolEngageMove
extends PatrolMove

## Patrols normally, pursues the initialized player inside aggro range, and
## returns to the actor's original patrol area after losing aggro.
##
## Additional Blackboard keys read:
##   "aggro_range"               float — acquisition radius (default 200.0)
##   "aggro_release_multiplier"  float — release-radius scale (default 1.2)
##   "attack_range"              float — distance at which combat takes over
##
## Instance-scoped Blackboard keys written:
##   "patrol_origin"     Vector2 — actor position captured on first entry
##   "patrol_engaged"   bool    — whether the player currently owns aggro
##   "patrol_returning" bool    — whether the actor is returning to origin
##   "patrol_slot_ready" bool    — whether the actor is ready to hand off to combat
##
## Engaged actors claim one of SLOT_COUNT world-space engagement slots around
## the target (slot 0 = east, counter-clockwise) instead of all converging on
## the target's exact position. The static registry is keyed by target instance
## id and pruned lazily; claims are released on aggro loss, return start,
## interrupt, and tree exit.

const KEY_AGGRO_RANGE := "aggro_range"
const KEY_RELEASE_MULTIPLIER := "aggro_release_multiplier"
const KEY_ATTACK_RANGE := "attack_range"
const KEY_ORIGIN := "patrol_origin"
const KEY_ENGAGED := "patrol_engaged"
const KEY_RETURNING := "patrol_returning"
const KEY_SLOT_READY := "patrol_slot_ready"

const DEFAULT_AGGRO_RANGE := 200.0
const DEFAULT_RELEASE_MULTIPLIER := 1.2
const DEFAULT_ATTACK_RANGE := 40.0
const RETURN_ARRIVAL_DISTANCE := 12.0

const SLOT_COUNT := 8
const SLOT_RADIUS_SCALE := 0.8
const OVERFLOW_RADIUS_SCALE := 1.6
const SLOT_ARRIVAL_DISTANCE := 8.0

## {target_instance_id: {slot_index: actor_instance_id}} — runtime-only state.
static var _slot_registry: Dictionary = {}

var _missing_navigation_warned := false
var _exit_release_connected := false


func tick(actor: Node, blackboard: Blackboard) -> int:
	if actor != null and actor.has_method("is_in_positional_recovery") \
			and bool(actor.call("is_in_positional_recovery")):
		return FAILURE
	var id := str(actor.get_instance_id())
	if not actor is Node2D:
		_stop_actor(actor)
		return FAILURE

	_capture_origin(actor, blackboard, id)

	var initializer := actor.get_node_or_null("/root/PlayerInitializer")
	var target: Node = initializer.call("get_player") if initializer != null else null
	var target_node := target as Node2D
	var target_is_valid: bool = is_instance_valid(target_node)
	var engaged := bool(blackboard.get_value(KEY_ENGAGED, false, id))
	var returning := bool(blackboard.get_value(KEY_RETURNING, false, id))
	var aggro_range := maxf(float(blackboard.get_value(KEY_AGGRO_RANGE, DEFAULT_AGGRO_RANGE, id)), 0.0)
	var release_multiplier := maxf(
		float(blackboard.get_value(KEY_RELEASE_MULTIPLIER, DEFAULT_RELEASE_MULTIPLIER, id)),
		1.0
	)
	var release_range := aggro_range * release_multiplier

	if target_is_valid:
		var target_distance: float = actor.global_position.distance_to(target_node.global_position)
		var should_pursue: bool = target_distance <= (release_range if engaged else aggro_range)
		if should_pursue:
			blackboard.set_value(KEY_ENGAGED, true, id)
			blackboard.set_value(KEY_RETURNING, false, id)
			blackboard.set_value(KEY_WAIT_END, -1.0, id)
			_connect_exit_release(actor)
			var attack_range := maxf(
				float(blackboard.get_value(KEY_ATTACK_RANGE, DEFAULT_ATTACK_RANGE, id)),
				0.0
			)
			if _is_swarm_actor(actor):
				return _pursue_swarm(actor, blackboard, target_node, target_distance, attack_range, id)
			return _pursue_slot(actor, blackboard, target_node, target_distance, attack_range, id)

	if engaged:
		blackboard.set_value(KEY_ENGAGED, false, id)
		blackboard.set_value(KEY_RETURNING, true, id)
		blackboard.set_value(KEY_SLOT_READY, false, id)
		_release_actor_claims(actor.get_instance_id())
		returning = true

	if returning:
		var origin: Vector2 = blackboard.get_value(KEY_ORIGIN, actor.global_position, id)
		var arrival_distance := RETURN_ARRIVAL_DISTANCE
		if actor.global_position.distance_to(origin) <= arrival_distance:
			blackboard.set_value(KEY_RETURNING, false, id)
			blackboard.set_value(KEY_WAYPOINT, null, id)
			blackboard.set_value(KEY_WAIT_END, -1.0, id)
			_stop_actor(actor)
			return SUCCESS
		return _navigate_toward(actor, blackboard, origin, id)

	return super.tick(actor, blackboard)


func before_run(actor: Node, blackboard: Blackboard) -> void:
	super.before_run(actor, blackboard)
	_capture_origin(actor, blackboard, str(actor.get_instance_id()))


func interrupt(actor: Node, blackboard: Blackboard) -> void:
	blackboard.set_value(KEY_SLOT_READY, false, str(actor.get_instance_id()))
	_release_actor_claims(actor.get_instance_id())
	_stop_actor(actor)
	super.interrupt(actor, blackboard)


## Pursues the target via its engagement slot. Outside attack_range (or in
## overflow) the ready gate stays false and the actor navigates toward its
## slot point. Inside attack_range the gate latches true once the actor
## reaches its slot point (or navigation finishes), then the leaf stops and
## yields to combat.
func _pursue_slot(
	actor: Node,
	blackboard: Blackboard,
	target: Node2D,
	target_distance: float,
	attack_range: float,
	id: String
) -> int:
	var nav := actor.get_node_or_null(NAV_AGENT_NAME) as NavigationAgent2D
	if nav == null:
		blackboard.set_value(KEY_SLOT_READY, false, id)
		_release_actor_claims(actor.get_instance_id())
		_stop_actor(actor)
		if not _missing_navigation_warned:
			_missing_navigation_warned = true
			push_warning("PatrolEngageMove: actor '%s' has no NavigationAgent2D child named '%s'." % [actor.name, NAV_AGENT_NAME])
		return FAILURE

	# Bearing of the actor as seen from the target: (actor - target).angle().
	var bearing: float = target.global_position.angle_to_point(actor.global_position)
	var slot_index := _claim_slot(target.get_instance_id(), actor.get_instance_id(), bearing)
	var overflow := slot_index < 0
	var slot_point := target.global_position + (
			_slot_offset(slot_index, attack_range) if not overflow
			else Vector2.from_angle(bearing) * attack_range * OVERFLOW_RADIUS_SCALE
	)

	var ready: bool = not overflow and bool(blackboard.get_value(KEY_SLOT_READY, false, id))
	if target_distance > attack_range or overflow:
		ready = false
	elif not ready:
		var arrival_distance := SLOT_ARRIVAL_DISTANCE
		ready = actor.global_position.distance_to(slot_point) <= arrival_distance \
				or nav.is_navigation_finished()
	blackboard.set_value(KEY_SLOT_READY, ready, id)

	if ready:
		_stop_actor(actor)
		return SUCCESS
	return _navigate_toward(actor, blackboard, slot_point, id)


## Opted-in swarmers (enemy_node.swarm_pressure_enabled) skip the slot ring:
## any stale claim is released, the leaf paths straight at the target, and the
## readiness gate is purely distance-based — true inside attack_range.
## Missing navigation fails exactly like the slot path.
func _pursue_swarm(
	actor: Node,
	blackboard: Blackboard,
	target: Node2D,
	target_distance: float,
	attack_range: float,
	id: String
) -> int:
	_release_actor_claims(actor.get_instance_id())
	var nav := actor.get_node_or_null(NAV_AGENT_NAME) as NavigationAgent2D
	if nav == null:
		blackboard.set_value(KEY_SLOT_READY, false, id)
		_stop_actor(actor)
		if not _missing_navigation_warned:
			_missing_navigation_warned = true
			push_warning("PatrolEngageMove: actor '%s' has no NavigationAgent2D child named '%s'." % [actor.name, NAV_AGENT_NAME])
		return FAILURE

	var ready := target_distance <= attack_range
	blackboard.set_value(KEY_SLOT_READY, ready, id)
	if ready:
		_stop_actor(actor)
		return SUCCESS
	return _navigate_toward(actor, blackboard, target.global_position, id)


static func _is_swarm_actor(actor: Node) -> bool:
	var enabled: Variant = actor.get("swarm_pressure_enabled")
	return enabled is bool and enabled


## World-space offset of an engagement slot from the target.
static func _slot_offset(slot_index: int, attack_range: float) -> Vector2:
	var angle := -float(slot_index) * TAU / float(SLOT_COUNT)
	return Vector2.RIGHT.rotated(angle) * attack_range * SLOT_RADIUS_SCALE


## Claims the free slot whose angle is closest to the actor's bearing from the
## target (ties resolve to the lowest slot index). Returns the claimed index,
## the actor's existing claim, or -1 when all slots are taken (overflow).
static func _claim_slot(target_id: int, actor_id: int, bearing: float) -> int:
	_prune_registry()
	var claims: Dictionary = _slot_registry.get_or_add(target_id, {})
	for slot_index: int in claims:
		if claims[slot_index] == actor_id:
			return slot_index
	var best_index := -1
	var best_delta := INF
	for slot_index in SLOT_COUNT:
		if claims.has(slot_index):
			continue
		var delta := absf(angle_difference(bearing, -float(slot_index) * TAU / float(SLOT_COUNT)))
		if delta < best_delta:
			best_delta = delta
			best_index = slot_index
	if best_index >= 0:
		claims[best_index] = actor_id
	return best_index


## Releases every claim held by the actor across all targets.
static func _release_actor_claims(actor_id: int) -> void:
	for target_id: int in _slot_registry.keys():
		var claims: Dictionary = _slot_registry[target_id]
		for slot_index: int in claims.keys():
			if claims[slot_index] == actor_id:
				claims.erase(slot_index)
		if claims.is_empty():
			_slot_registry.erase(target_id)


## Drops registry entries whose target or claimant instances are gone.
static func _prune_registry() -> void:
	for target_id: int in _slot_registry.keys():
		if not is_instance_valid(instance_from_id(target_id)):
			_slot_registry.erase(target_id)
			continue
		var claims: Dictionary = _slot_registry[target_id]
		for slot_index: int in claims.keys():
			if not is_instance_valid(instance_from_id(int(claims[slot_index]))):
				claims.erase(slot_index)
		if claims.is_empty():
			_slot_registry.erase(target_id)


func _connect_exit_release(actor: Node) -> void:
	if _exit_release_connected:
		return
	_exit_release_connected = true
	actor.tree_exiting.connect(_release_actor_claims.bind(actor.get_instance_id()))


func _capture_origin(actor: Node, blackboard: Blackboard, id: String) -> void:
	if actor is Node2D and not blackboard.has_value(KEY_ORIGIN, id):
		blackboard.set_value(KEY_ORIGIN, actor.global_position, id)


func _navigate_toward(
	actor: Node,
	blackboard: Blackboard,
	destination: Vector2,
	id: String
) -> int:
	var nav := actor.get_node_or_null(NAV_AGENT_NAME) as NavigationAgent2D
	if nav == null:
		_stop_actor(actor)
		if not _missing_navigation_warned:
			_missing_navigation_warned = true
			push_warning("PatrolEngageMove: actor '%s' has no NavigationAgent2D child named '%s'." % [actor.name, NAV_AGENT_NAME])
		return FAILURE

	nav.target_position = destination
	var next_path_position := nav.get_next_path_position()
	var direction: Vector2 = actor.global_position.direction_to(next_path_position)
	if direction == Vector2.ZERO:
		direction = actor.global_position.direction_to(destination)
	var speed := maxf(float(blackboard.get_value(KEY_SPEED, 80.0, id)), 0.0)
	_set_actor_velocity(actor, direction * speed)
	# enemy_node bodies move themselves in _physics_process (applying status
	# movement multipliers); the leaf only sets velocity to avoid a double
	# move_and_slide() per physics frame.
	if not actor is enemy_node and actor.has_method("move_and_slide"):
		actor.call("move_and_slide")
	return RUNNING


func _set_actor_velocity(actor: Node, new_velocity: Vector2) -> void:
	if actor is CharacterBody2D:
		actor.velocity = new_velocity
	elif actor.has_method("set_velocity"):
		actor.call("set_velocity", new_velocity)


func _stop_actor(actor: Node) -> void:
	_set_actor_velocity(actor, Vector2.ZERO)
