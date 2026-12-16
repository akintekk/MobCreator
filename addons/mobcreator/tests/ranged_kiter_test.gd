extends SceneTree

# Focused headless coverage for the MobCreator Ranged Kiter work.
# Each chunk appends its own checks; the runner prints the pass marker only
# when every accumulated check passes.

const PASS_MARKER := "MOBCREATOR_RANGED_KITER_PASS"
const FAIL_MARKER := "MOBCREATOR_RANGED_KITER_FAIL"

const ProfileScript := preload("res://addons/mobcreator/runtime/projectiles/mob_projectile_profile.gd")
const FallbackScript := preload("res://addons/mobcreator/runtime/projectiles/mob_projectile_fallback.gd")
const SpawnScript := preload("res://addons/mobcreator/runtime/projectiles/mob_projectile_spawn.gd")
const DEFAULT_PROFILE_PATH := "res://addons/mobcreator/runtime/projectiles/basic_bolt.tres"
const FALLBACK_SCENE_PATH := "res://addons/mobcreator/runtime/projectiles/mob_projectile_fallback.tscn"


class FakeStats extends RefCounted:
	var attack := 0.0


class FakeActor extends Node:
	var stats
	var attack
	var actor_id := ""


class FakeReceiver extends Node:
	var hits := 0

	func receive_combat_hit(_hit) -> int:
		hits += 1
		return CombatHitResult.Result.ACCEPTED


class FakeLegacy extends CombatArea2D:
	var hits := 0

	func damage_func(_damage, _potency, _effect, _knockback_dir, _rotated) -> void:
		hits += 1


class FakeWorld extends Node:
	var authoritative := false
	var reject := false
	var next_id: StringName = &"test:1"
	var requests: Array = []

	func spawn(request) -> Dictionary:
		requests.append(request)
		if reject:
			return {"ok": false, "code": &"capacity_exhausted"}
		return {"ok": true, "code": &"ok", "projectile_id": next_id}


class FakeMobActor extends Node2D:
	var projectile_profile: MobProjectileProfile
	var available_anims: Array[StringName] = []
	var played_anims: Array[StringName] = []
	var velocity := Vector2.ZERO
	var slides := 0

	func _has_animation_available(anim: StringName) -> bool:
		return available_anims.has(anim)

	func _play_anim(anim: StringName) -> void:
		played_anims.append(anim)

	func set_velocity(value: Vector2) -> void:
		velocity = value

	func move_and_slide() -> void:
		slides += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	_test_profile_defaults(failures)
	_test_profile_validation(failures)
	_test_profile_resolution(failures)
	_test_default_profile(failures)
	_test_fallback_configure(failures)
	_test_fallback_scene(failures)
	_test_spawn_request(failures)
	_test_spawn_routing(failures)
	_test_ranged_attack(failures)
	_test_kite_move(failures)
	_test_ranged_range_condition(failures)

	if failures.is_empty():
		print(PASS_MARKER)
		quit(0)
		return
	for failure in failures:
		push_error(FAIL_MARKER + ": " + failure)
	print("%s (%d)" % [FAIL_MARKER, failures.size()])
	quit(1)


func _expect(failures: Array[String], condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _new_profile():
	return ProfileScript.new()


func _test_profile_defaults(failures: Array[String]) -> void:
	var profile = _new_profile()
	_expect(failures, profile != null, "profile script did not instantiate")
	if profile == null:
		return
	_expect(failures, profile.speed == 420.0, "default speed should be 420.0, got %s" % profile.speed)
	_expect(failures, profile.radius == 5.0, "default radius should be 5.0, got %s" % profile.radius)
	_expect(failures, profile.max_range == 420.0, "default max_range should be 420.0, got %s" % profile.max_range)
	_expect(failures, profile.lifetime == 0.0, "default lifetime should be 0.0, got %s" % profile.lifetime)
	_expect(failures, profile.damage == 0.0, "default damage should be 0.0, got %s" % profile.damage)
	_expect(failures, profile.damage_multiplier == 1.0, "default damage_multiplier should be 1.0")
	_expect(failures, profile.knockback_force == 40.0, "default knockback_force should be 40.0")
	_expect(failures, profile.hit_policy == "destroy", "default hit_policy should be destroy")
	_expect(failures, profile.pierces == 0, "default pierces should be 0")
	_expect(failures, profile.explosion_radius == 0.0, "default explosion_radius should be 0.0")
	_expect(failures, profile.gameplay_element == &"physical", "default element should be physical")
	_expect(failures, profile.spawn_offset == 12.0, "default spawn_offset should be 12.0")
	_expect(failures, profile.visual_id == &"", "default visual_id should be empty")
	_expect(failures, profile.fallback_color.is_equal_approx(Color(1.0, 0.85, 0.2)),
		"default fallback_color should be the warm yellow")
	_expect(failures, profile.validate()["ok"], "a fresh profile should validate")
	_expect(failures, profile.validate()["code"] == &"ok", "a fresh profile should return ok code")


func _test_profile_validation(failures: Array[String]) -> void:
	var profile = _new_profile()
	profile.speed = 0.0
	_expect(failures, profile.validate()["code"] == &"invalid_speed", "zero speed should be invalid_speed")

	profile = _new_profile()
	profile.radius = 0.0
	_expect(failures, profile.validate()["code"] == &"invalid_radius", "zero radius should be invalid_radius")

	profile = _new_profile()
	profile.max_range = 0.0
	profile.lifetime = 0.0
	_expect(failures, profile.validate()["code"] == &"invalid_range", "no range and no lifetime should be invalid_range")

	profile = _new_profile()
	profile.damage = -1.0
	_expect(failures, profile.validate()["code"] == &"invalid_damage", "negative damage should be invalid_damage")

	profile = _new_profile()
	profile.damage_multiplier = -1.0
	_expect(failures, profile.validate()["code"] == &"invalid_damage_multiplier",
		"negative multiplier should be invalid_damage_multiplier")

	profile = _new_profile()
	profile.knockback_force = -1.0
	_expect(failures, profile.validate()["code"] == &"invalid_knockback",
		"negative knockback should be invalid_knockback")

	profile = _new_profile()
	profile.hit_policy = "bogus"
	_expect(failures, profile.validate()["code"] == &"invalid_hit_policy",
		"unknown policy should be invalid_hit_policy")

	profile = _new_profile()
	profile.hit_policy = "pierce"
	profile.pierces = 0
	_expect(failures, profile.validate()["code"] == &"invalid_pierce_count",
		"pierce policy without pierces should be invalid_pierce_count")

	profile = _new_profile()
	profile.hit_policy = "explode"
	profile.explosion_radius = 0.0
	_expect(failures, profile.validate()["code"] == &"invalid_explosion_radius",
		"explode policy without radius should be invalid_explosion_radius")

	profile = _new_profile()
	profile.spawn_offset = -1.0
	_expect(failures, profile.validate()["code"] == &"invalid_spawn_offset",
		"negative spawn offset should be invalid_spawn_offset")

	profile = _new_profile()
	for index in range(17):
		profile.tags.append(StringName("tag_%d" % index))
	_expect(failures, profile.validate()["code"] == &"payload_too_large",
		"more than 16 tags should be payload_too_large")

	profile = _new_profile()
	for index in range(33):
		profile.hit_metadata["key_%d" % index] = index
	_expect(failures, profile.validate()["code"] == &"payload_too_large",
		"more than 32 metadata keys should be payload_too_large")

	profile = _new_profile()
	profile.speed = 0.0
	profile.radius = 0.0
	_expect(failures, profile.validate()["code"] == &"invalid_speed",
		"validation should report the first failure in order")

	profile = _new_profile()
	profile.hit_policy = "pierce"
	profile.pierces = 2
	_expect(failures, profile.validate()["ok"], "pierce with a positive count should validate")

	profile = _new_profile()
	profile.hit_policy = "explode"
	profile.explosion_radius = 24.0
	_expect(failures, profile.validate()["ok"], "explode with a positive radius should validate")


func _test_profile_resolution(failures: Array[String]) -> void:
	var profile = _new_profile()
	_expect(failures, profile.resolved_visual_id() == &"pj4_energy_pellet_large_white_ee67c082f6",
		"empty visual_id should resolve to the default pellet")
	profile.visual_id = &"custom_bolt"
	_expect(failures, profile.resolved_visual_id() == &"custom_bolt",
		"an explicit visual_id should win over the default")

	profile = _new_profile()
	_expect(failures, is_equal_approx(profile.resolved_lifetime(), 1.0),
		"420 range at 420 speed should resolve to a 1.0 s lifetime")
	profile.lifetime = 2.5
	_expect(failures, is_equal_approx(profile.resolved_lifetime(), 2.5),
		"an explicit lifetime should win")
	profile = _new_profile()
	profile.max_range = 0.0
	profile.speed = 0.0
	_expect(failures, is_equal_approx(profile.resolved_lifetime(), 1.5),
		"invalid range and speed should fall back to a 1.5 s lifetime")

	profile = _new_profile()
	_expect(failures, is_equal_approx(profile.resolved_max_range(), 420.0),
		"an explicit max_range should be returned")
	profile.max_range = 0.0
	profile.lifetime = 2.0
	profile.speed = 420.0
	_expect(failures, is_equal_approx(profile.resolved_max_range(), 840.0),
		"speed times lifetime should resolve the max range")
	profile.max_range = 0.0
	profile.lifetime = 0.0
	_expect(failures, is_equal_approx(profile.resolved_max_range(), 600.0),
		"invalid range and lifetime should fall back to 600.0")

	var actor := FakeActor.new()
	profile = _new_profile()
	profile.damage = 10.0
	profile.damage_multiplier = 1.5
	_expect(failures, is_equal_approx(profile.resolved_damage(actor), 15.0),
		"explicit damage should be multiplied")
	profile.damage = 0.0
	profile.damage_multiplier = 2.0
	var stats := FakeStats.new()
	stats.attack = 8.0
	actor.stats = stats
	_expect(failures, is_equal_approx(profile.resolved_damage(actor), 16.0),
		"zero damage should read stats.attack and multiply it")
	actor.stats = null
	actor.attack = 5.0
	_expect(failures, is_equal_approx(profile.resolved_damage(actor), 10.0),
		"zero damage without stats should read actor.attack")
	actor.attack = null
	_expect(failures, is_equal_approx(profile.resolved_damage(actor), 0.0),
		"no damage source should resolve to zero")
	profile.damage_multiplier = -1.0
	_expect(failures, is_equal_approx(profile.resolved_damage(actor), 0.0),
		"resolution should clamp negative results to zero")
	actor.free()


func _test_default_profile(failures: Array[String]) -> void:
	var profile = ResourceLoader.load(DEFAULT_PROFILE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	_expect(failures, profile != null, "basic_bolt.tres did not load")
	if profile == null:
		return
	_expect(failures, profile is MobProjectileProfile, "basic_bolt.tres should use the MobProjectileProfile script")
	_expect(failures, profile.display_name == "Basic Bolt", "basic_bolt display_name should be Basic Bolt")
	_expect(failures, profile.validate()["ok"], "basic_bolt should validate")
	_expect(failures, profile.resolved_visual_id() == &"pj4_energy_pellet_large_white_ee67c082f6",
		"basic_bolt should resolve the default pellet visual")
	_expect(failures, is_equal_approx(profile.resolved_max_range(), 420.0),
		"basic_bolt should resolve a 420 max range")


func _test_fallback_configure(failures: Array[String]) -> void:
	var profile = _new_profile()
	profile.speed = 300.0
	profile.radius = 7.0
	profile.max_range = 900.0
	profile.fallback_color = Color(0.2, 0.4, 0.8)

	var fallback = FallbackScript.new()
	_expect(failures, fallback != null, "fallback script did not instantiate")
	if fallback == null:
		return
	var source := FakeActor.new()
	fallback.configure(profile, Vector2(0.0, 1.0), 12.0, source)

	_expect(failures, fallback.damage == 12.0, "configure should set damage")
	_expect(failures, fallback.team == 2, "configure should set team 2")
	_expect(failures, fallback.area_type == 2, "configure should set area_type 2")
	_expect(failures, fallback.speed == 300.0, "configure should set speed from the profile")
	_expect(failures, is_equal_approx(fallback.lifetime, 3.0), "configure should resolve lifetime")
	_expect(failures, fallback.source_actor == source, "configure should set source_actor")
	_expect(failures, fallback.destroy_on_collision, "configure should destroy on collision")
	_expect(failures, fallback.direction.is_equal_approx(Vector2.DOWN), "configure should normalize the direction")
	_expect(failures, fallback.fallback_color.is_equal_approx(Color(0.2, 0.4, 0.8)),
		"configure should copy the fallback color")
	var shape := fallback.get_node_or_null("CollisionShape2D") as CollisionShape2D
	_expect(failures, shape != null, "configure should create the collision shape")
	if shape != null:
		_expect(failures, shape.shape is CircleShape2D, "the fallback shape should be a circle")
		if shape.shape is CircleShape2D:
			_expect(failures, is_equal_approx((shape.shape as CircleShape2D).radius, 7.0),
				"the fallback circle should use the profile radius")

	var receiver := FakeReceiver.new()
	var hurtbox := CombatHurtbox2D.new()
	receiver.add_child(hurtbox)
	fallback.collide(hurtbox)
	_expect(failures, receiver.hits == 1, "a hurtbox contact should call the receiver once")
	fallback.collide(hurtbox)
	_expect(failures, receiver.hits == 1, "the fallback should dedupe by hurtbox instance id")

	var legacy := FakeLegacy.new()
	legacy.active = true
	legacy.team = 1
	legacy.add_to_group("combat_area_body")
	var legacy_fallback = FallbackScript.new()
	legacy_fallback.configure(profile, Vector2.RIGHT, 9.0, source)
	legacy_fallback.collide(legacy)
	_expect(failures, legacy.hits == 1, "a legacy body contact should call damage_func once")
	legacy_fallback.collide(legacy)
	_expect(failures, legacy.hits == 1, "the fallback should dedupe by legacy instance id")

	var same_team := FakeLegacy.new()
	same_team.active = true
	same_team.team = 2
	same_team.add_to_group("combat_area_body")
	var team_fallback = FallbackScript.new()
	team_fallback.configure(profile, Vector2.RIGHT, 9.0, source)
	team_fallback.collide(same_team)
	_expect(failures, same_team.hits == 0, "the legacy branch should ignore the same team")

	fallback.free()
	legacy_fallback.free()
	team_fallback.free()
	receiver.free()
	legacy.free()
	same_team.free()
	source.free()


func _test_fallback_scene(failures: Array[String]) -> void:
	var packed := load(FALLBACK_SCENE_PATH) as PackedScene
	_expect(failures, packed != null, "mob_projectile_fallback.tscn did not load")
	if packed == null:
		return
	var node = packed.instantiate()
	_expect(failures, node != null, "the fallback scene did not instantiate")
	if node == null:
		return
	_expect(failures, node.name == "MobProjectileFallback", "the fallback root should be named MobProjectileFallback")
	_expect(failures, node.get_script() == FallbackScript, "the fallback root should use MobProjectileFallback")
	_expect(failures, node.collision_layer == 64, "the fallback layer should be 64")
	_expect(failures, node.collision_mask == 128, "the fallback mask should be 128")

	root.add_child(node)
	var profile = _new_profile()
	node.configure(profile, Vector2.RIGHT, 12.0, null)
	_expect(failures, node.damage == 12.0, "the scene should accept a configured damage")
	_expect(failures, node.team == 2, "the scene should accept team 2")
	_expect(failures, node.area_type == 2, "the scene should accept area_type 2")
	_expect(failures, node.destroy_on_collision == true, "the scene should destroy on collision")
	node.free()


func _test_spawn_request(failures: Array[String]) -> void:
	var profile = _new_profile()
	profile.speed = 500.0
	profile.radius = 4.0
	profile.max_range = 1000.0
	profile.damage = 7.0
	profile.damage_multiplier = 2.0
	profile.knockback_force = 33.0
	profile.hit_policy = "pierce"
	profile.pierces = 2
	profile.visual_id = &"custom_bolt"
	profile.gameplay_element = &"fire"
	profile.tags.append(&"burn")
	profile.hit_metadata = {"ignite": true}

	var actor := FakeActor.new()
	actor.name = "Kiter"
	actor.actor_id = "mob:42"
	var request = SpawnScript.build_request(actor, profile, Vector2(10.0, 20.0), Vector2(0.0, 3.0))
	_expect(failures, request != null, "build_request should return a request for valid inputs")
	if request == null:
		actor.free()
		return
	_expect(failures, request.owner == actor, "the request owner should be the actor")
	_expect(failures, request.owner_actor_id == "mob:42", "the request should use the actor_id when present")
	_expect(failures, request.source_faction == CombatFaction.Faction.ENEMY, "the source faction should be ENEMY")
	_expect(failures, request.target_factions == CombatFaction.Faction.PLAYER, "the target faction should be PLAYER")
	_expect(failures, request.attack_id == &"mob_projectile", "the attack id should be mob_projectile")
	_expect(failures, request.origin == Vector2(10.0, 20.0), "the request should carry the origin")
	_expect(failures, request.direction.is_equal_approx(Vector2.DOWN), "the request direction should be normalized")
	_expect(failures, request.speed == 500.0, "the request should carry the profile speed")
	_expect(failures, request.radius == 4.0, "the request should carry the profile radius")
	_expect(failures, is_equal_approx(request.lifetime, 2.0), "the request should carry the resolved lifetime")
	_expect(failures, is_equal_approx(request.damage, 14.0), "the request should carry the resolved damage")
	_expect(failures, request.knockback_force == 33.0, "the request should carry the knockback")
	_expect(failures, request.collision_policy == ProjectileSpawnRequest.CollisionPolicy.ACTORS_AND_WORLD,
		"the request should collide with actors and world")
	_expect(failures, request.hit_policy == ProjectileSpawnRequest.HitPolicy.PIERCE,
		"the request should map the pierce policy")
	_expect(failures, request.deliver_combat_hit, "the request should deliver combat hits")
	_expect(failures, request.pierces == 2, "the request should carry the pierce count")
	_expect(failures, request.visual_id == &"custom_bolt", "the request should carry the resolved visual")
	_expect(failures, request.gameplay_element == &"fire", "the request should carry the element")
	_expect(failures, request.tags.size() == 1 and request.tags[0] == &"burn", "the request should copy tags")
	_expect(failures, request.hit_metadata.get("ignite", false) == true, "the request should copy hit metadata")
	_expect(failures, request.spawn_tick == 0, "an off-tree actor should not produce a host tick")

	actor.actor_id = ""
	var fallback_request = SpawnScript.build_request(actor, profile, Vector2.ZERO, Vector2.RIGHT)
	_expect(failures, fallback_request.owner_actor_id == "%s:%d" % [actor.name, actor.get_instance_id()],
		"an empty actor_id should fall back to name and instance id")

	_expect(failures, SpawnScript._map_hit_policy("destroy") == ProjectileSpawnRequest.HitPolicy.DESTROY,
		"destroy should map to DESTROY")
	_expect(failures, SpawnScript._map_hit_policy("pierce") == ProjectileSpawnRequest.HitPolicy.PIERCE,
		"pierce should map to PIERCE")
	_expect(failures, SpawnScript._map_hit_policy("explode") == ProjectileSpawnRequest.HitPolicy.EXPLODE,
		"explode should map to EXPLODE")

	_expect(failures, SpawnScript.build_request(null, profile, Vector2.ZERO, Vector2.RIGHT) == null,
		"a missing actor should not build a request")
	_expect(failures, SpawnScript.build_request(actor, null, Vector2.ZERO, Vector2.RIGHT) == null,
		"a missing profile should not build a request")
	_expect(failures, SpawnScript.build_request(actor, profile, Vector2.ZERO, Vector2.ZERO) == null,
		"a zero direction should not build a request")
	_expect(failures, SpawnScript.build_request(actor, profile, Vector2.ZERO, Vector2(INF, 0.0)) == null,
		"a non-finite direction should not build a request")
	actor.free()


func _test_spawn_routing(failures: Array[String]) -> void:
	var profile = _new_profile()
	profile.damage = 6.0
	profile.max_range = 400.0
	var actor := FakeActor.new()
	actor.name = "RoutingActor"
	root.add_child(actor)
	var origin := Vector2(5.0, 6.0)

	var world := FakeWorld.new()
	world.name = "FakeProjectileWorld"
	root.add_child(world)
	world.add_to_group("projectile_world")

	var result: Dictionary = SpawnScript.spawn(actor, profile, origin, Vector2.RIGHT)
	_expect(failures, result.get("ok", false), "a world spawn should succeed")
	_expect(failures, result.get("mode", &"") == &"world", "a world spawn should report world mode")
	_expect(failures, result.get("projectile_id", &"") == &"test:1", "the world id should pass through")
	_expect(failures, world.requests.size() == 1, "the world should receive one request")
	if world.requests.size() == 1:
		var request = world.requests[0]
		_expect(failures, request.source_faction == CombatFaction.Faction.ENEMY,
			"the routed request should be enemy sourced")
		_expect(failures, request.target_factions == CombatFaction.Faction.PLAYER,
			"the routed request should target the player")
		_expect(failures, is_equal_approx(request.damage, 6.0), "the routed request should carry the damage")
		_expect(failures, request.owner == actor, "the routed request should own the actor")

	world.reject = true
	var fallback_count_before := _count_fallback_children()
	var rejected: Dictionary = SpawnScript.spawn(actor, profile, origin, Vector2.RIGHT)
	_expect(failures, not rejected.get("ok", true), "a world rejection should fail")
	_expect(failures, rejected.get("mode", &"") == &"none", "a world rejection should not use fallback mode")
	_expect(failures, rejected.get("code", &"") == &"capacity_exhausted", "the world code should pass through")
	_expect(failures, _count_fallback_children() == fallback_count_before,
		"a world rejection must not add a fallback")

	world.reject = false
	world.authoritative = false
	var group_only: Dictionary = SpawnScript.spawn(actor, profile, origin, Vector2.RIGHT)
	_expect(failures, group_only.get("mode", &"") == &"world",
		"the projectile world should be discovered by group lookup")
	world.free()

	var session := root.get_node_or_null("MultiplayerSession")
	var created_session := false
	if session == null:
		session = Node.new()
		session.name = "MultiplayerSession"
		root.add_child(session)
		created_session = true

	var fallback: Dictionary = SpawnScript.spawn(actor, profile, origin, Vector2.RIGHT)
	_expect(failures, fallback.get("ok", false), "no world should fall back")
	_expect(failures, fallback.get("mode", &"") == &"fallback", "the fallback should report fallback mode")
	var fallback_node = fallback.get("node", null)
	_expect(failures, fallback_node != null, "the fallback should return its node")
	if fallback_node != null:
		_expect(failures, fallback_node.get_script() == FallbackScript, "the fallback node should use the fallback script")
		_expect(failures, fallback_node.get_parent() == actor.get_parent(), "the fallback should parent to the actor parent")
		_expect(failures, fallback_node.global_position.is_equal_approx(origin), "the fallback should start at the origin")
		fallback_node.free()

	if created_session:
		session.free()
	actor.free()


func _count_fallback_children() -> int:
	var count := 0
	for child in root.get_children():
		if child.get_script() == FallbackScript:
			count += 1
	return count


func _add_fake_world() -> FakeWorld:
	var world := FakeWorld.new()
	world.name = "FakeProjectileWorld"
	root.add_child(world)
	world.add_to_group("projectile_world")
	return world


func _make_attack_fixture(target_distance: float) -> Dictionary:
	var actor := FakeMobActor.new()
	root.add_child(actor)
	var target := Node2D.new()
	target.global_position = Vector2(target_distance, 0.0)
	root.add_child(target)
	var board := Blackboard.new()
	board.set_value("target", target, str(actor.get_instance_id()))
	return {"actor": actor, "target": target, "board": board}


func _free_attack_fixture(fixture: Dictionary) -> void:
	(fixture["board"] as Blackboard).free()
	(fixture["target"] as Node).free()
	(fixture["actor"] as Node).free()


func _test_ranged_attack(failures: Array[String]) -> void:
	var world := _add_fake_world()
	var leaf := RangedAttack.new()
	_expect(failures, leaf != null, "ranged_attack.gd did not instantiate")
	if leaf == null:
		world.free()
		return

	var profile = _new_profile()
	profile.damage = 10.0
	profile.spawn_offset = 12.0

	# ── Successful shot ──────────────────────────────────────────────────────
	var fixture := _make_attack_fixture(200.0)
	var actor: FakeMobActor = fixture["actor"]
	var board: Blackboard = fixture["board"]
	actor.projectile_profile = profile
	actor.available_anims.append(&"shoot")
	_expect(failures, leaf.tick(actor, board) == BeehaveNode.SUCCESS, "an in-window target should fire")
	_expect(failures, world.requests.size() == 1, "a successful shot should spawn one request")
	if world.requests.size() == 1:
		var request = world.requests[0]
		_expect(failures, request.origin.is_equal_approx(Vector2(12.0, 0.0)),
			"the shot should start at the muzzle offset")
		_expect(failures, request.direction.is_equal_approx(Vector2.RIGHT), "the shot should aim at the target")
		_expect(failures, is_equal_approx(request.damage, 10.0), "the shot should carry the profile damage")
	_expect(failures, actor.played_anims.size() == 1 and actor.played_anims[0] == &"shoot",
		"a shot should play the shoot animation when available")
	var id := str(actor.get_instance_id())
	var ready_at := int(board.get_value("attack_cd_ready", 0, id))
	_expect(failures, ready_at > Time.get_ticks_msec(), "a successful shot should write a cooldown deadline")
	_expect(failures, absf(float(ready_at - Time.get_ticks_msec()) - 666.0) <= 50.0,
		"the default 1.5 shots per second should resolve to a 666 ms interval")

	# ── Cooldown blocks without resetting ────────────────────────────────────
	var requests_before := world.requests.size()
	_expect(failures, leaf.tick(actor, board) == BeehaveNode.FAILURE, "an active cooldown should block")
	_expect(failures, world.requests.size() == requests_before, "a blocked shot should not spawn")
	_expect(failures, int(board.get_value("attack_cd_ready", 0, id)) == ready_at,
		"a blocked shot should not move the deadline")
	_free_attack_fixture(fixture)

	# ── Attack animation fallback and no-animation skip ──────────────────────
	var fallback_fixture := _make_attack_fixture(200.0)
	var fallback_actor: FakeMobActor = fallback_fixture["actor"]
	fallback_actor.projectile_profile = profile
	fallback_actor.available_anims.append(&"attack")
	_expect(failures, leaf.tick(fallback_actor, fallback_fixture["board"]) == BeehaveNode.SUCCESS,
		"an actor with only an attack clip should still fire")
	_expect(failures, fallback_actor.played_anims.size() == 1 and fallback_actor.played_anims[0] == &"attack",
		"the leaf should fall back to the attack clip")
	_free_attack_fixture(fallback_fixture)

	var silent_fixture := _make_attack_fixture(200.0)
	var silent_actor: FakeMobActor = silent_fixture["actor"]
	silent_actor.projectile_profile = profile
	_expect(failures, leaf.tick(silent_actor, silent_fixture["board"]) == BeehaveNode.SUCCESS,
		"an actor without a shoot clip should still fire")
	_expect(failures, silent_actor.played_anims.is_empty(), "an actor without clips should skip animation")
	_free_attack_fixture(silent_fixture)

	# ── Fire window rejections ───────────────────────────────────────────────
	var near_fixture := _make_attack_fixture(50.0)
	(near_fixture["actor"] as FakeMobActor).projectile_profile = profile
	requests_before = world.requests.size()
	_expect(failures, leaf.tick(near_fixture["actor"], near_fixture["board"]) == BeehaveNode.FAILURE,
		"a target inside the retreat threshold should not fire")
	_expect(failures, world.requests.size() == requests_before, "a near target should not spawn")
	_free_attack_fixture(near_fixture)

	var edge_fixture := _make_attack_fixture(80.0)
	(edge_fixture["actor"] as FakeMobActor).projectile_profile = profile
	_expect(failures, leaf.tick(edge_fixture["actor"], edge_fixture["board"]) == BeehaveNode.FAILURE,
		"the retreat threshold should be exclusive")
	_free_attack_fixture(edge_fixture)

	var far_fixture := _make_attack_fixture(500.0)
	(far_fixture["actor"] as FakeMobActor).projectile_profile = profile
	_expect(failures, leaf.tick(far_fixture["actor"], far_fixture["board"]) == BeehaveNode.FAILURE,
		"a target beyond the max range should not fire")
	_free_attack_fixture(far_fixture)

	# ── Profile resolution failures ──────────────────────────────────────────
	var empty_fixture := _make_attack_fixture(200.0)
	_expect(failures, leaf.tick(empty_fixture["actor"], empty_fixture["board"]) == BeehaveNode.FAILURE,
		"a missing profile should fail")
	_free_attack_fixture(empty_fixture)

	var invalid_fixture := _make_attack_fixture(200.0)
	var invalid_profile = _new_profile()
	invalid_profile.speed = 0.0
	(invalid_fixture["actor"] as FakeMobActor).projectile_profile = invalid_profile
	_expect(failures, leaf.tick(invalid_fixture["actor"], invalid_fixture["board"]) == BeehaveNode.FAILURE,
		"an invalid profile should fail without spawning")
	_free_attack_fixture(invalid_fixture)

	# ── Blackboard profile and path overrides ────────────────────────────────
	var board_fixture := _make_attack_fixture(200.0)
	var board_profile = _new_profile()
	board_profile.damage = 21.0
	(board_fixture["board"] as Blackboard).set_value("projectile_profile", board_profile,
		str((board_fixture["actor"] as Node).get_instance_id()))
	_expect(failures, leaf.tick(board_fixture["actor"], board_fixture["board"]) == BeehaveNode.SUCCESS,
		"a blackboard profile should fire")
	if not world.requests.is_empty():
		_expect(failures, is_equal_approx(world.requests.back().damage, 21.0),
			"the blackboard profile should supply the damage")
	_free_attack_fixture(board_fixture)

	var path_fixture := _make_attack_fixture(200.0)
	(path_fixture["board"] as Blackboard).set_value("projectile_profile_path", DEFAULT_PROFILE_PATH,
		str((path_fixture["actor"] as Node).get_instance_id()))
	_expect(failures, leaf.tick(path_fixture["actor"], path_fixture["board"]) == BeehaveNode.SUCCESS,
		"a blackboard profile path should load and fire")
	_free_attack_fixture(path_fixture)

	# ── Actor profile wins over the blackboard profile ───────────────────────
	var precedence_fixture := _make_attack_fixture(200.0)
	var actor_profile = _new_profile()
	actor_profile.damage = 10.0
	var board_override = _new_profile()
	board_override.damage = 99.0
	(precedence_fixture["actor"] as FakeMobActor).projectile_profile = actor_profile
	(precedence_fixture["board"] as Blackboard).set_value("projectile_profile", board_override,
		str((precedence_fixture["actor"] as Node).get_instance_id()))
	_expect(failures, leaf.tick(precedence_fixture["actor"], precedence_fixture["board"]) == BeehaveNode.SUCCESS,
		"the actor profile should fire")
	if not world.requests.is_empty():
		_expect(failures, is_equal_approx(world.requests.back().damage, 10.0),
			"the actor profile should win over the blackboard profile")
	_free_attack_fixture(precedence_fixture)

	world.free()


func _make_kite_fixture(distance: float) -> Dictionary:
	var actor := FakeMobActor.new()
	root.add_child(actor)
	var target := Node2D.new()
	target.global_position = Vector2(distance, 0.0)
	root.add_child(target)
	var board := Blackboard.new()
	board.set_value("target", target, str(actor.get_instance_id()))
	return {"actor": actor, "target": target, "board": board}


func _test_kite_move(failures: Array[String]) -> void:
	var leaf := KiteMove.new()
	_expect(failures, leaf != null, "kite_move.gd did not instantiate")
	if leaf == null:
		return

	# ── Retreat inside the threshold ─────────────────────────────────────────
	var retreat_fixture := _make_kite_fixture(50.0)
	var retreat_actor: FakeMobActor = retreat_fixture["actor"]
	_expect(failures, leaf.tick(retreat_actor, retreat_fixture["board"]) == BeehaveNode.RUNNING,
		"kite_move should run while retreating")
	_expect(failures, retreat_actor.velocity.x < -0.5, "a close target should push the actor away")
	_expect(failures, retreat_actor.velocity.y == 0.0, "a straight retreat should not strafe")
	_expect(failures, is_equal_approx(retreat_actor.velocity.length(), 80.0),
		"the default move speed should be 80")
	_expect(failures, retreat_actor.slides == 1, "kite_move should call move_and_slide")
	_free_attack_fixture(retreat_fixture)

	# ── Approach beyond the preferred distance ───────────────────────────────
	var approach_fixture := _make_kite_fixture(300.0)
	var approach_actor: FakeMobActor = approach_fixture["actor"]
	_expect(failures, leaf.tick(approach_actor, approach_fixture["board"]) == BeehaveNode.RUNNING,
		"kite_move should run while approaching")
	_expect(failures, approach_actor.velocity.x > 0.5, "a far target should pull the actor closer")
	_expect(failures, is_equal_approx(approach_actor.velocity.length(), 80.0),
		"approach should use the move speed")
	_free_attack_fixture(approach_fixture)

	# ── Strafe at the preferred distance ─────────────────────────────────────
	var strafe_fixture := _make_kite_fixture(180.0)
	var strafe_actor: FakeMobActor = strafe_fixture["actor"]
	var strafe_board: Blackboard = strafe_fixture["board"]
	var strafe_id := str(strafe_actor.get_instance_id())
	_expect(failures, leaf.tick(strafe_actor, strafe_board) == BeehaveNode.RUNNING,
		"kite_move should run while strafing")
	_expect(failures, absf(strafe_actor.velocity.x) < 0.5, "a held distance should strafe perpendicular")
	_expect(failures, absf(strafe_actor.velocity.y) > 0.5, "the strafe should move sideways")
	var strafe_dir := int(strafe_board.get_value("kite_strafe_dir", 0, strafe_id))
	_expect(failures, strafe_dir == 1 or strafe_dir == -1,
		"the strafe direction should be written as +1 or -1")
	_expect(failures, signf(strafe_actor.velocity.y) == float(strafe_dir),
		"the strafe should follow its written direction")
	_expect(failures, is_equal_approx(strafe_actor.velocity.length(), 80.0),
		"the strafe should default to the move speed")
	_free_attack_fixture(strafe_fixture)

	# ── Radial correction between the distances ──────────────────────────────
	var hold_fixture := _make_kite_fixture(175.0)
	var hold_actor: FakeMobActor = hold_fixture["actor"]
	_expect(failures, leaf.tick(hold_actor, hold_fixture["board"]) == BeehaveNode.RUNNING,
		"kite_move should run between the two distances")
	_expect(failures, absf(hold_actor.velocity.y) > absf(hold_actor.velocity.x),
		"between the distances the strafe should dominate the radial correction")
	_expect(failures, hold_actor.velocity.x < 0.0,
		"inside the preferred distance the correction should drift outward")
	_free_attack_fixture(hold_fixture)

	# ── Speed overrides ──────────────────────────────────────────────────────
	var move_speed_fixture := _make_kite_fixture(50.0)
	var move_speed_actor: FakeMobActor = move_speed_fixture["actor"]
	(move_speed_fixture["board"] as Blackboard).set_value("move_speed", 50.0,
		str(move_speed_actor.get_instance_id()))
	leaf.tick(move_speed_actor, move_speed_fixture["board"])
	_expect(failures, is_equal_approx(move_speed_actor.velocity.length(), 50.0),
		"move_speed should override the retreat speed")
	_free_attack_fixture(move_speed_fixture)

	var strafe_speed_fixture := _make_kite_fixture(180.0)
	var strafe_speed_actor: FakeMobActor = strafe_speed_fixture["actor"]
	(strafe_speed_fixture["board"] as Blackboard).set_value("kite_strafe_speed", 40.0,
		str(strafe_speed_actor.get_instance_id()))
	leaf.tick(strafe_speed_actor, strafe_speed_fixture["board"])
	_expect(failures, is_equal_approx(strafe_speed_actor.velocity.length(), 40.0),
		"kite_strafe_speed should override the strafe speed")
	_free_attack_fixture(strafe_speed_fixture)

	# ── Missing target ───────────────────────────────────────────────────────
	var empty_board := Blackboard.new()
	var empty_actor := FakeMobActor.new()
	root.add_child(empty_actor)
	_expect(failures, leaf.tick(empty_actor, empty_board) == BeehaveNode.FAILURE,
		"kite_move should fail without a target")
	empty_board.free()
	empty_actor.free()

	# ── Entry and interruption ───────────────────────────────────────────────
	var entry_fixture := _make_kite_fixture(180.0)
	var entry_board: Blackboard = entry_fixture["board"]
	var entry_id := str((entry_fixture["actor"] as Node).get_instance_id())
	entry_board.set_value("kite_strafe_dir", 1, entry_id)
	leaf.before_run(entry_fixture["actor"], entry_board)
	_expect(failures, int(entry_board.get_value("kite_strafe_dir", -99, entry_id)) == 0,
		"before_run should clear the strafe direction")
	_free_attack_fixture(entry_fixture)

	var exit_fixture := _make_kite_fixture(50.0)
	var exit_actor: FakeMobActor = exit_fixture["actor"]
	var exit_board: Blackboard = exit_fixture["board"]
	var exit_id := str(exit_actor.get_instance_id())
	leaf.tick(exit_actor, exit_board)
	_expect(failures, not exit_actor.velocity.is_zero_approx(), "the retreat should set a velocity")
	leaf.interrupt(exit_actor, exit_board)
	_expect(failures, exit_actor.velocity.is_zero_approx(), "interrupt should zero the velocity")
	_expect(failures, int(exit_board.get_value("kite_strafe_dir", -99, exit_id)) == 0,
		"interrupt should clear the strafe direction")
	_free_attack_fixture(exit_fixture)


func _make_range_fixture(distance: float) -> Dictionary:
	var fixture := _make_kite_fixture(distance)
	(fixture["actor"] as FakeMobActor).projectile_profile = _new_profile()
	return fixture


func _test_ranged_range_condition(failures: Array[String]) -> void:
	var leaf := IsInRangedAttackRange.new()
	_expect(failures, leaf != null, "is_in_ranged_attack_range.gd did not instantiate")
	if leaf == null:
		return

	# ── Inside the fire window ───────────────────────────────────────────────
	var inside := _make_range_fixture(200.0)
	_expect(failures, leaf.tick(inside["actor"], inside["board"]) == BeehaveNode.SUCCESS,
		"a target inside the window should be in range")
	_free_attack_fixture(inside)

	# ── Retreat threshold is exclusive ───────────────────────────────────────
	var at_retreat := _make_range_fixture(80.0)
	_expect(failures, leaf.tick(at_retreat["actor"], at_retreat["board"]) == BeehaveNode.FAILURE,
		"the retreat threshold should be exclusive")
	_free_attack_fixture(at_retreat)

	var past_retreat := _make_range_fixture(81.0)
	_expect(failures, leaf.tick(past_retreat["actor"], past_retreat["board"]) == BeehaveNode.SUCCESS,
		"just beyond the retreat threshold should be in range")
	_free_attack_fixture(past_retreat)

	# ── Max range is inclusive ───────────────────────────────────────────────
	var at_max := _make_range_fixture(420.0)
	_expect(failures, leaf.tick(at_max["actor"], at_max["board"]) == BeehaveNode.SUCCESS,
		"a target exactly at the max range should be in range")
	_free_attack_fixture(at_max)

	var beyond_max := _make_range_fixture(421.0)
	_expect(failures, leaf.tick(beyond_max["actor"], beyond_max["board"]) == BeehaveNode.FAILURE,
		"a target beyond the max range should not be in range")
	_free_attack_fixture(beyond_max)

	# ── Profile range wins over attack_range ─────────────────────────────────
	var profile_wins := _make_range_fixture(400.0)
	var profile_actor: FakeMobActor = profile_wins["actor"]
	profile_actor.projectile_profile.max_range = 300.0
	(profile_wins["board"] as Blackboard).set_value("attack_range", 500.0,
		str(profile_actor.get_instance_id()))
	_expect(failures, leaf.tick(profile_actor, profile_wins["board"]) == BeehaveNode.FAILURE,
		"the profile range should win over attack_range")
	_free_attack_fixture(profile_wins)

	# ── attack_range fallback without a profile ──────────────────────────────
	var attack_fallback := _make_kite_fixture(400.0)
	var attack_actor: FakeMobActor = attack_fallback["actor"]
	(attack_fallback["board"] as Blackboard).set_value("attack_range", 500.0,
		str(attack_actor.get_instance_id()))
	_expect(failures, leaf.tick(attack_actor, attack_fallback["board"]) == BeehaveNode.SUCCESS,
		"attack_range should supply the max range without a profile")
	_free_attack_fixture(attack_fallback)

	# ── aggro_range fallback, then the 600 default ───────────────────────────
	var aggro_fallback := _make_kite_fixture(250.0)
	var aggro_actor: FakeMobActor = aggro_fallback["actor"]
	var aggro_board: Blackboard = aggro_fallback["board"]
	aggro_board.set_value("aggro_range", 300.0, str(aggro_actor.get_instance_id()))
	_expect(failures, leaf.tick(aggro_actor, aggro_board) == BeehaveNode.SUCCESS,
		"aggro_range should supply the max range")
	aggro_board.set_value("aggro_range", 200.0, str(aggro_actor.get_instance_id()))
	_expect(failures, leaf.tick(aggro_actor, aggro_board) == BeehaveNode.FAILURE,
		"a target beyond aggro_range should be out of range")
	_free_attack_fixture(aggro_fallback)

	var default_fallback := _make_kite_fixture(500.0)
	var default_actor: FakeMobActor = default_fallback["actor"]
	var default_board: Blackboard = default_fallback["board"]
	default_board.set_value("aggro_range", 0.0, str(default_actor.get_instance_id()))
	_expect(failures, leaf.tick(default_actor, default_board) == BeehaveNode.SUCCESS,
		"the 600 default range should apply when no range source is set")
	_free_attack_fixture(default_fallback)

	# ── Inverted window ──────────────────────────────────────────────────────
	var inverted := _make_range_fixture(50.0)
	var inverted_actor: FakeMobActor = inverted["actor"]
	inverted_actor.projectile_profile.max_range = 60.0
	_expect(failures, leaf.tick(inverted_actor, inverted["board"]) == BeehaveNode.FAILURE,
		"a retreat threshold beyond the max range should fail")
	_free_attack_fixture(inverted)

	# ── Missing target ───────────────────────────────────────────────────────
	var empty_board := Blackboard.new()
	var empty_actor := FakeMobActor.new()
	root.add_child(empty_actor)
	_expect(failures, leaf.tick(empty_actor, empty_board) == BeehaveNode.FAILURE,
		"the range condition should fail without a target")
	empty_board.free()
	empty_actor.free()
