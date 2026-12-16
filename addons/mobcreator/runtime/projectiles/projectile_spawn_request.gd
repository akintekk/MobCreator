class_name ProjectileSpawnRequest
extends RefCounted

enum CollisionPolicy { NONE, ACTORS, WORLD, ACTORS_AND_WORLD }
enum HitPolicy { DESTROY, PIERCE, EXPLODE }

var owner: Node
var owner_actor_id := ""
var source_faction := 0
var target_factions := 0
var attack_id: StringName
var origin := Vector2.ZERO
var direction := Vector2.ZERO
var speed := 0.0
var radius := 0.0
var lifetime := 0.0
var damage := 0.0
var knockback_force := 0.0
var collision_policy := CollisionPolicy.NONE
var hit_policy := HitPolicy.DESTROY
## When false, actor contact is resolved without delivering a CombatHit; the spawner
## owns the consequence (e.g. ability effects). contact_filter(receiver) -> bool may
## reject ineligible receivers so the projectile keeps travelling.
var deliver_combat_hit := true
var contact_filter := Callable()
var pierces := 0
var explosion_radius := 0.0
var tags: Array[StringName] = []
var hit_metadata: Dictionary = {}
var visual_id: StringName
var gameplay_element: StringName
var spawn_tick := 0
var pattern_seed := 0


func validate(visual_exists: Callable = Callable()) -> Dictionary:
	if owner_actor_id.is_empty():
		return _failure(&"missing_owner_identity")
	if not origin.is_finite() or not direction.is_finite() or direction.is_zero_approx():
		return _failure(&"invalid_motion_vector")
	for value: float in [speed, radius, lifetime, damage, knockback_force, explosion_radius]:
		if not is_finite(value):
			return _failure(&"non_finite_value")
	if speed <= 0.0 or lifetime <= 0.0 or radius < 0.0 or damage < 0.0:
		return _failure(&"invalid_bounded_value")
	if source_faction == 0 or target_factions == 0:
		return _failure(&"invalid_faction_mask")
	if collision_policy < CollisionPolicy.NONE or collision_policy > CollisionPolicy.ACTORS_AND_WORLD:
		return _failure(&"invalid_collision_policy")
	if hit_policy < HitPolicy.DESTROY or hit_policy > HitPolicy.EXPLODE:
		return _failure(&"invalid_hit_policy")
	if hit_policy == HitPolicy.PIERCE and pierces < 0:
		return _failure(&"invalid_pierce_count")
	if hit_policy == HitPolicy.EXPLODE and explosion_radius <= 0.0:
		return _failure(&"invalid_explosion_radius")
	if visual_id == &"" or (visual_exists.is_valid() and not visual_exists.call(visual_id)):
		return _failure(&"unknown_visual_id")
	if hit_metadata.size() > 32 or tags.size() > 16:
		return _failure(&"damage_payload_too_large")
	return {"ok": true, "code": &"ok"}


func _failure(code: StringName) -> Dictionary:
	return {"ok": false, "code": code}
