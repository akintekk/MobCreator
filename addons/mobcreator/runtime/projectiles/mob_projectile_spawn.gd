class_name MobProjectileSpawn
extends RefCounted
## Enemy-side bridge between a mob's MobProjectileProfile and the delivery
## paths. Player projectiles keep using ProjectileSpawnAdapter; this bridge
## never grows player branches.

const FALLBACK_SCENE_PATH := "res://addons/mobcreator/runtime/projectiles/mob_projectile_fallback.tscn"
const DEFAULT_ATTACK_ID: StringName = &"mob_projectile"


static func spawn(actor: Node, profile: MobProjectileProfile, origin: Vector2, direction: Vector2) -> Dictionary:
	if not is_instance_valid(actor):
		return _failure(&"invalid_actor")
	if not is_instance_valid(profile):
		return _failure(&"invalid_profile")
	if not direction.is_finite() or direction.is_zero_approx():
		return _failure(&"invalid_direction")
	var validation: Dictionary = profile.validate()
	if not validation.get("ok", false):
		return _failure(validation.get("code", &"invalid_profile"))
	var request := build_request(actor, profile, origin, direction)
	if request == null:
		return _failure(&"invalid_profile")

	var world := _find_world(actor)
	if world != null:
		var result: Dictionary = world.call("spawn", request)
		if bool(result.get("ok", false)):
			return {"ok": true, "code": &"ok", "mode": &"world", "projectile_id": result.get("projectile_id", &"")}
		return {"ok": false, "code": result.get("code", &"spawn_rejected"), "mode": &"none"}

	return _spawn_fallback(actor, profile, origin, direction)


static func _find_world(actor: Node) -> Node:
	if actor.is_inside_tree():
		var tree := actor.get_tree()
		if tree != null:
			return tree.get_first_node_in_group("projectile_world")
	return null


static func _spawn_fallback(actor: Node, profile: MobProjectileProfile, origin: Vector2, direction: Vector2) -> Dictionary:
	var scene := ResourceLoader.load(FALLBACK_SCENE_PATH) as PackedScene
	if scene == null:
		return _failure(&"fallback_scene_missing")
	var node = scene.instantiate()
	if node == null:
		return _failure(&"fallback_scene_missing")
	node.configure(profile, direction, profile.resolved_damage(actor), actor)
	var parent := actor.get_parent()
	if parent == null and actor.is_inside_tree():
		parent = actor.get_tree().current_scene
	if parent == null:
		node.free()
		return _failure(&"fallback_parent_missing")
	parent.add_child(node)
	node.global_position = origin
	return {"ok": true, "code": &"ok", "mode": &"fallback", "node": node}


static func _failure(code: StringName) -> Dictionary:
	return {"ok": false, "code": code, "mode": &"none"}


static func build_request(actor: Node, profile: MobProjectileProfile, origin: Vector2, direction: Vector2) -> ProjectileSpawnRequest:
	if not is_instance_valid(actor) or not is_instance_valid(profile):
		return null
	if not direction.is_finite() or direction.is_zero_approx():
		return null
	var request := ProjectileSpawnRequest.new()
	request.owner = actor
	request.owner_actor_id = _actor_id(actor)
	request.source_faction = CombatFaction.Faction.ENEMY
	request.target_factions = CombatFaction.Faction.PLAYER
	request.attack_id = DEFAULT_ATTACK_ID
	request.origin = origin
	request.direction = direction.normalized()
	request.speed = profile.speed
	request.radius = profile.radius
	request.lifetime = profile.resolved_lifetime()
	request.damage = profile.resolved_damage(actor)
	request.knockback_force = profile.knockback_force
	request.collision_policy = ProjectileSpawnRequest.CollisionPolicy.ACTORS_AND_WORLD
	request.hit_policy = _map_hit_policy(profile.hit_policy)
	request.deliver_combat_hit = true
	request.pierces = profile.pierces
	request.explosion_radius = profile.explosion_radius
	request.visual_id = profile.resolved_visual_id()
	request.gameplay_element = profile.gameplay_element
	request.tags = profile.tags.duplicate()
	request.hit_metadata = profile.hit_metadata.duplicate(true)
	request.spawn_tick = _host_tick(actor)
	return request


static func _actor_id(actor: Node) -> String:
	var value = actor.get("actor_id")
	if value is String and not (value as String).is_empty():
		return value
	return "%s:%d" % [actor.name, actor.get_instance_id()]


static func _map_hit_policy(policy: String) -> int:
	match policy:
		"pierce":
			return ProjectileSpawnRequest.HitPolicy.PIERCE
		"explode":
			return ProjectileSpawnRequest.HitPolicy.EXPLODE
		_:
			return ProjectileSpawnRequest.HitPolicy.DESTROY


static func _host_tick(actor: Node) -> int:
	if not is_instance_valid(actor) or not actor.is_inside_tree():
		return 0
	var session := actor.get_node_or_null("/root/MultiplayerSession")
	if session != null and session.has_method("get_host_tick"):
		return int(session.call("get_host_tick"))
	return 0
