class_name CombatHitDelivery
extends RefCounted


static func deliver(attacker: Node, source_hitbox: CombatHitbox2D, source_kind: StringName,
		source_id: StringName, source_node: Node, hurtbox: CombatHurtbox2D, damage: float,
		hit_position: Vector2, direction: Vector2, knockback: Vector2, source_faction: int,
		attack_id: StringName, tags: Array[StringName], metadata: Dictionary) -> Dictionary:
	if not is_instance_valid(hurtbox) or not hurtbox.enabled:
		return {"result": CombatHitResult.Result.INVALID, "hit": null, "receiver_id": 0}
	var receiver := hurtbox.resolve_receiver()
	if not is_instance_valid(receiver):
		return {"result": CombatHitResult.Result.INVALID, "hit": null, "receiver_id": 0}
	var hit := CombatHit.new()
	hit.attacker = attacker if is_instance_valid(attacker) else null
	hit.source_hitbox = source_hitbox if is_instance_valid(source_hitbox) else null
	hit.source_kind = source_kind
	hit.source_id = source_id
	hit.source_node = source_node if is_instance_valid(source_node) else null
	hit.target_hurtbox = hurtbox
	hit.receiver = receiver
	hit.damage = damage * hurtbox.damage_multiplier
	hit.hit_position = hit_position
	hit.direction = direction.normalized()
	hit.knockback = knockback
	hit.source_faction = source_faction
	hit.attack_id = attack_id
	hit.tags.assign(tags)
	hit.metadata = metadata.duplicate(true)
	return {"result": hurtbox.receive_hit(hit), "hit": hit, "receiver_id": receiver.get_instance_id()}
