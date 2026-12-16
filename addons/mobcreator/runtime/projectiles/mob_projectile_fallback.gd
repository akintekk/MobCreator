class_name MobProjectileFallback
extends CombatArea2D
## Lightweight enemy projectile used only when no canonical ProjectileWorld is
## present. It flies in a straight line, expires on the profile lifetime, and
## delivers through the canonical CombatHurtbox2D path when it can, falling
## back to the legacy CombatArea2D damage path otherwise.

const ATTACK_ID: StringName = &"mob_projectile"
const TEAM := 2
const AREA_TYPE := 2

var source_actor: Node
var direction := Vector2.RIGHT
var speed := 420.0
var lifetime := 1.0
var radius := 5.0
var knockback_force := 0.0
var fallback_color := Color(1.0, 0.85, 0.2)
var hit_metadata: Dictionary = {}
var tags: Array[StringName] = []

var _age := 0.0
var _seen: Dictionary = {}


func configure(profile: MobProjectileProfile, flight_direction: Vector2, hit_damage: float, source: Node) -> void:
	if flight_direction.is_finite() and not flight_direction.is_zero_approx():
		direction = flight_direction.normalized()
	else:
		direction = Vector2.RIGHT
	speed = profile.speed
	lifetime = profile.resolved_lifetime()
	radius = profile.radius
	knockback_force = profile.knockback_force
	fallback_color = profile.fallback_color
	hit_metadata = profile.hit_metadata.duplicate(true)
	tags = profile.tags.duplicate()
	source_actor = source
	active = true
	area_type = AREA_TYPE
	team = TEAM
	destroy_on_collision = true
	damage = hit_damage
	potency = 1.0
	effect = ""
	knockback_dir = direction
	rotated_knockback = true
	_sync_shape()
	queue_redraw()


func _ready() -> void:
	_sync_shape()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not active:
		return
	global_position += direction * speed * delta
	_age += delta
	if _age >= lifetime:
		queue_free()


func collide(area: Area2D) -> void:
	if Engine.is_editor_hint() or not active or area == null:
		return
	var key := area.get_instance_id()
	if _seen.has(key):
		return
	_seen[key] = true

	if area is CombatHurtbox2D:
		var result: Dictionary = CombatHitDelivery.deliver(
			source_actor, null, &"projectile", ATTACK_ID, self, area as CombatHurtbox2D,
			damage, global_position, direction, direction * knockback_force,
			CombatFaction.Faction.ENEMY, ATTACK_ID, tags, hit_metadata)
		var outcome: int = result.get("result", CombatHitResult.Result.INVALID)
		if outcome == CombatHitResult.Result.ACCEPTED or outcome == CombatHitResult.Result.BLOCKED:
			queue_free()
	elif area is CombatArea2D:
		var legacy := area as CombatArea2D
		if legacy.active and legacy.team != team and legacy.is_in_group("combat_area_body"):
			legacy.damage_func(damage, potency, effect, knockback_dir, rotated_knockback)
			queue_free()


func _sync_shape() -> void:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		add_child(shape_node)
	var circle := shape_node.shape as CircleShape2D
	if circle == null:
		circle = CircleShape2D.new()
		shape_node.shape = circle
	circle.radius = maxf(radius, 0.5)


func _draw() -> void:
	draw_circle(Vector2.ZERO, maxf(radius, 1.0), fallback_color)
