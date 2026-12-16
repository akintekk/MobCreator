class_name MobProjectileProfile
extends Resource
## Per-mob projectile definition consumed by the MobCreator ranged leaves.
## The profile owns the spawn shape; the delivery paths (canonical
## ProjectileWorld or the lightweight fallback) consume the resolved values.
## A profile must validate before any spawn: an invalid profile never spawns
## and never falls back.

const HIT_POLICIES: Array[String] = ["destroy", "pierce", "explode"]
const DEFAULT_VISUAL_ID: StringName = &"pj4_energy_pellet_large_white_ee67c082f6"

@export var display_name := ""
@export var visual_id: StringName = &""
@export_range(1.0, 3000.0, 1.0) var speed := 420.0
@export_range(1.0, 64.0, 0.5) var radius := 5.0
@export_range(0.0, 4000.0, 1.0) var max_range := 420.0
@export_range(0.0, 20.0, 0.05) var lifetime := 0.0
@export_range(0.0, 100000.0, 0.1) var damage := 0.0
@export_range(0.0, 100.0, 0.05) var damage_multiplier := 1.0
@export_range(0.0, 10000.0, 1.0) var knockback_force := 40.0
@export_enum("destroy", "pierce", "explode") var hit_policy := "destroy"
@export_range(0, 32, 1) var pierces := 0
@export_range(0.0, 1024.0, 1.0) var explosion_radius := 0.0
@export var gameplay_element: StringName = &"physical"
@export var tags: Array[StringName] = []
@export var hit_metadata: Dictionary = {}
@export_range(0.0, 128.0, 1.0) var spawn_offset := 12.0
@export var fallback_color := Color(1.0, 0.85, 0.2)


func validate() -> Dictionary:
	if not is_finite(speed) or speed <= 0.0:
		return _failure(&"invalid_speed")
	if not is_finite(radius) or radius <= 0.0:
		return _failure(&"invalid_radius")
	if max_range <= 0.0 and lifetime <= 0.0:
		return _failure(&"invalid_range")
	if not is_finite(damage) or damage < 0.0:
		return _failure(&"invalid_damage")
	if not is_finite(damage_multiplier) or damage_multiplier < 0.0:
		return _failure(&"invalid_damage_multiplier")
	if not is_finite(knockback_force) or knockback_force < 0.0:
		return _failure(&"invalid_knockback")
	if not HIT_POLICIES.has(hit_policy):
		return _failure(&"invalid_hit_policy")
	if pierces < 0 or (hit_policy == "pierce" and pierces <= 0):
		return _failure(&"invalid_pierce_count")
	if hit_policy == "explode" and explosion_radius <= 0.0:
		return _failure(&"invalid_explosion_radius")
	if not is_finite(spawn_offset) or spawn_offset < 0.0:
		return _failure(&"invalid_spawn_offset")
	if tags.size() > 16 or hit_metadata.size() > 32:
		return _failure(&"payload_too_large")
	return {"ok": true, "code": &"ok"}


func resolved_damage(actor: Node) -> float:
	var base := damage
	if base <= 0.0:
		base = 0.0
		var stats = actor.get("stats") if is_instance_valid(actor) else null
		if stats is Object:
			var attack = stats.get("attack")
			if attack != null:
				base = float(attack)
		elif is_instance_valid(actor):
			var direct = actor.get("attack")
			if direct != null:
				base = float(direct)
	return maxf(base * damage_multiplier, 0.0)


func resolved_lifetime() -> float:
	if lifetime > 0.0:
		return lifetime
	if max_range > 0.0 and speed > 0.0 and is_finite(max_range) and is_finite(speed):
		return max_range / speed
	return 1.5


func resolved_max_range() -> float:
	if max_range > 0.0:
		return max_range
	if speed > 0.0 and lifetime > 0.0 and is_finite(speed) and is_finite(lifetime):
		return speed * lifetime
	return 600.0


func resolved_visual_id() -> StringName:
	return visual_id if visual_id != &"" else DEFAULT_VISUAL_ID


func _failure(code: StringName) -> Dictionary:
	return {"ok": false, "code": code}
