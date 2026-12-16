@tool
class_name CombatHitbox2D
extends Area2D
## Damage-delivery region that functions only inside an explicit activation.

signal hit_delivered(hit: CombatHit)
signal hit_blocked(hit: CombatHit)
signal hit_rejected(hit: CombatHit, result: CombatHitResult.Result)
signal attack_activated(attacker: Node, attack_id: StringName)
signal attack_deactivated(attack_id: StringName, cancelled: bool)
signal destroyed(hit: CombatHit)

const HitDelivery := preload("res://addons/mobcreator/runtime/combat/CombatHitDelivery.gd")

@export_range(0.0, 1000000.0, 0.1, "or_greater") var damage: float = 1.0
@export_range(0.0, 1000000.0, 0.1, "or_greater") var knockback_force: float = 0.0
@export_flags("PLAYER", "ENEMY", "NEUTRAL", "ENVIRONMENT") var source_faction: int = CombatFaction.Faction.PLAYER
@export_flags("PLAYER", "ENEMY", "NEUTRAL", "ENVIRONMENT") var target_factions: int = CombatFaction.Faction.ENEMY
@export var destroy_on_hit: bool = false
@export var tags: Array[StringName] = []
@export var hit_metadata: Dictionary = {}
@export var continuous_damage: bool = false
@export var active_on_ready: bool = false
@export var debug_combat: bool = false

var is_active: bool = false
var current_attacker: Node
var current_attack_id: StringName
var current_direction: Vector2 = Vector2.RIGHT
var _accepted_receiver_ids: Dictionary = {}
var _activation_token: int = 0

const ACTIVE_COLOR := Color(1.0, 0.08, 0.08, 0.42)
const INACTIVE_COLOR := Color(0.08, 0.08, 0.08, 0.24)


func _ready() -> void:
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)
	_set_active_state(false)
	_warn_runtime_configuration()
	if active_on_ready:
		if continuous_damage:
			begin_attack(get_parent(), &"continuous", Vector2.ZERO)
		else:
			push_warning("%s: active_on_ready is ignored unless continuous_damage is enabled." % get_path())


func _exit_tree() -> void:
	cancel_attack()


func begin_attack(attacker: Node, attack_id: StringName, direction: Vector2) -> bool:
	var token := _begin_activation(attacker, attack_id, direction, "begin_attack()")
	if token == 0:
		return false
	call_deferred("_scan_existing_overlaps", token)
	return true


## One synchronous activation that delivers to the caller's hurtbox order
## without overlap monitoring or a deferred scan. Returns false only when the
## activation itself is invalid, even when the snapshot has no targets.
func deliver_attack_snapshot(attacker: Node, attack_id: StringName, direction: Vector2,
		origin: Vector2, hurtboxes: Array[CombatHurtbox2D]) -> bool:
	var token := _begin_activation(attacker, attack_id, direction, "deliver_attack_snapshot()")
	if token == 0:
		return false
	if not _activation_matches(token):
		return true
	var outward := direction.normalized()
	if outward == Vector2.ZERO:
		outward = Vector2.RIGHT
	var attempted: Dictionary = {}
	for hurtbox: CombatHurtbox2D in hurtboxes:
		if not _activation_matches(token):
			return true
		if not is_instance_valid(hurtbox) or hurtbox.is_queued_for_deletion() or not hurtbox.enabled:
			continue
		if target_factions & hurtbox.faction == 0:
			continue
		var receiver := hurtbox.resolve_receiver()
		if not is_instance_valid(receiver):
			continue
		var receiver_id := receiver.get_instance_id()
		if attempted.has(receiver_id):
			continue
		attempted[receiver_id] = true
		var hit_direction := outward
		if receiver is Node2D:
			var offset := (receiver as Node2D).global_position - origin
			if not offset.is_zero_approx():
				hit_direction = offset.normalized()
		_try_deliver_to_hurtbox(hurtbox, hit_direction)
	if _activation_matches(token):
		end_attack()
	return true


func _begin_activation(attacker: Node, attack_id: StringName, direction: Vector2,
		caller: String) -> int:
	if not is_instance_valid(attacker):
		_reject_activation(caller, "attacker is missing or freed")
		return 0
	if damage <= 0.0:
		_reject_activation(caller, "damage must be positive")
		return 0
	if target_factions == 0:
		_reject_activation(caller, "target_factions is empty")
		return 0
	if is_active:
		push_warning("%s: nested %s replaced activation '%s'." % [get_path(), caller, current_attack_id])
		_deactivate(true)
	_activation_token += 1
	var token := _activation_token
	_accepted_receiver_ids.clear()
	current_attacker = attacker
	current_attack_id = attack_id
	current_direction = direction.normalized()
	if current_direction == Vector2.ZERO:
		current_direction = Vector2.RIGHT
	_set_active_state(true)
	attack_activated.emit(current_attacker, current_attack_id)
	if debug_combat:
		print("CombatHitbox2D %s begin attack=%s damage=%.2f source=%s targets=%s" % [
			get_path(), current_attack_id, damage, CombatFaction.describe(source_faction),
			CombatFaction.describe(target_factions)
		])
	return token


func _activation_matches(token: int) -> bool:
	return is_active and _activation_token == token


func end_attack() -> void:
	_deactivate(false)


func cancel_attack() -> void:
	_deactivate(true)


func accepted_target_count() -> int:
	return _accepted_receiver_ids.size()


func _deactivate(cancelled: bool) -> void:
	if not is_active:
		_set_active_state(false)
		return
	var ended_attack_id := current_attack_id
	_activation_token += 1
	_set_active_state(false)
	current_attacker = null
	current_attack_id = &""
	current_direction = Vector2.RIGHT
	attack_deactivated.emit(ended_attack_id, cancelled)


func _set_active_state(value: bool) -> void:
	is_active = value
	monitoring = value
	set_deferred("monitorable", false)
	input_pickable = false
	_update_debug_color()


func _on_area_entered(area: Area2D) -> void:
	if area is CombatHurtbox2D:
		_try_deliver_to_hurtbox(area as CombatHurtbox2D)


func _scan_existing_overlaps(token: int) -> void:
	if token != _activation_token or not is_active:
		return
	for area in get_overlapping_areas():
		if area is CombatHurtbox2D:
			_try_deliver_to_hurtbox(area as CombatHurtbox2D)
			if not is_instance_valid(self) or not is_active:
				return


func _try_deliver_to_hurtbox(hurtbox: CombatHurtbox2D,
		direction_override: Vector2 = Vector2.ZERO) -> CombatHitResult.Result:
	if not is_active or not is_instance_valid(hurtbox) or not hurtbox.enabled:
		return _reject(null, CombatHitResult.Result.INVALID, "inactive or invalid combat area")
	if not is_instance_valid(current_attacker):
		cancel_attack()
		return _reject(null, CombatHitResult.Result.INVALID, "attacker was freed")
	if target_factions & hurtbox.faction == 0:
		return _reject(null, CombatHitResult.Result.INVALID, "hurtbox faction is not targeted")
	var receiver := hurtbox.resolve_receiver()
	if not is_instance_valid(receiver):
		return _reject(null, CombatHitResult.Result.INVALID, "hurtbox receiver is invalid")
	var receiver_id := receiver.get_instance_id()
	if _accepted_receiver_ids.has(receiver_id):
		return _reject(null, CombatHitResult.Result.INVALID, "receiver already accepted this activation")

	var activation_token := _activation_token
	var hit_direction := direction_override if not direction_override.is_zero_approx() else current_direction
	var delivery: Dictionary = HitDelivery.deliver(current_attacker, self, &"hitbox", current_attack_id,
		self, hurtbox, damage, hurtbox.global_position, hit_direction,
		hit_direction * knockback_force, source_faction, current_attack_id, tags, hit_metadata)
	var hit: CombatHit = delivery["hit"]
	var result: CombatHitResult.Result = delivery["result"]
	match result:
		CombatHitResult.Result.ACCEPTED:
			if _activation_token == activation_token:
				_accepted_receiver_ids[receiver_id] = true
			_print_delivery_debug(hit, result)
			hit_delivered.emit(hit)
			if _activation_token == activation_token:
				_destroy_after_delivered_hit(hit)
		CombatHitResult.Result.BLOCKED, CombatHitResult.Result.PARRIED:
			_accept_blocked_delivery(hit, receiver_id, activation_token, result)
		_:
			_reject(hit, result, "receiver returned %s" % CombatHitResult.describe(result))
	return result


## Registers a blocked/parried receiver only against the delivered activation
## (or one cancelled during delivery), never one a callback began to replace it.
func _accept_blocked_delivery(hit: CombatHit, receiver_id: int, activation_token: int,
		result: CombatHitResult.Result) -> void:
	var same_or_cancelled := _activation_token == activation_token or not is_active
	if same_or_cancelled:
		_accepted_receiver_ids[receiver_id] = true
	_print_delivery_debug(hit, result)
	hit_blocked.emit(hit)
	if same_or_cancelled and (_activation_token == activation_token or not is_active):
		_destroy_after_delivered_hit(hit)


func _print_delivery_debug(hit: CombatHit, result: CombatHitResult.Result) -> void:
	if not debug_combat:
		return
	print("CombatHitbox2D %s delivered attack=%s receiver=%s result=%s accepted_targets=%d" % [
		get_path(), hit.attack_id, hit.receiver.name, CombatHitResult.describe(result),
		_accepted_receiver_ids.size()
	])


func _destroy_after_delivered_hit(hit: CombatHit) -> void:
	if not destroy_on_hit:
		return
	end_attack()
	destroyed.emit(hit)
	queue_free()


func _reject(hit: CombatHit, result: CombatHitResult.Result, reason: String) -> CombatHitResult.Result:
	if debug_combat:
		print("CombatHitbox2D %s rejected attack=%s: %s" % [get_path(), current_attack_id, reason])
	hit_rejected.emit(hit, result)
	return result


func _reject_activation(caller: String, reason: String) -> void:
	push_warning("%s: %s rejected because %s." % [get_path(), caller, reason])


func _update_debug_color() -> void:
	var color := ACTIVE_COLOR if is_active else INACTIVE_COLOR
	for child in get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).debug_color = color
		elif child is CollisionPolygon2D:
			(child as CollisionPolygon2D).modulate = color


func _has_collision_shape() -> bool:
	for child in get_children():
		if child is CollisionShape2D and (child as CollisionShape2D).shape != null:
			return true
		if child is CollisionPolygon2D and not (child as CollisionPolygon2D).polygon.is_empty():
			return true
	return false


func _warn_runtime_configuration() -> void:
	for warning in _get_configuration_warnings():
		push_warning("%s: %s" % [get_path(), warning])


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if not _has_collision_shape():
		warnings.append("CombatHitbox2D requires a CollisionShape2D or CollisionPolygon2D.")
	if damage <= 0.0:
		warnings.append("Damage must be positive.")
	if target_factions == 0:
		warnings.append("Target factions cannot be empty.")
	if source_faction == 0:
		warnings.append("Source faction cannot be empty.")
	if collision_mask == 0:
		warnings.append("The collision mask is empty, so no hurtbox can be detected.")
	elif collision_layer & collision_mask:
		warnings.append("Collision layer and mask overlap; hitboxes may monitor other hitboxes unnecessarily.")
	if active_on_ready and not continuous_damage:
		warnings.append("Startup-active hitboxes require continuous_damage; melee hitboxes must start inactive.")
	return warnings
