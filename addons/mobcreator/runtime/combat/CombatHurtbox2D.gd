@tool
class_name CombatHurtbox2D
extends Area2D
## Damage-receiving region. Health and defensive rules remain on the receiver.

@export var enabled: bool = true:
	set(value):
		enabled = value
		_apply_enabled_state()
@export_flags("PLAYER", "ENEMY", "NEUTRAL", "ENVIRONMENT") var faction: int = CombatFaction.Faction.NEUTRAL
@export var receiver_path: NodePath
@export_range(0.0, 100.0, 0.05, "or_greater") var damage_multiplier: float = 1.0
@export var debug_combat: bool = false

## Neutral observation of one resolved hit: emitted exactly once after the receiver
## returned a valid result, before that result is returned to the delivery path.
signal hit_resolved(hit: CombatHit, result: CombatHitResult.Result)

const ENABLED_COLOR := Color(0.12, 0.38, 1.0, 0.42)
const DISABLED_COLOR := Color(0.18, 0.22, 0.30, 0.22)


func _ready() -> void:
	_apply_enabled_state()
	_warn_runtime_configuration()
	call_deferred("_register_projectile_proxy")


func _exit_tree() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var world := tree.get_first_node_in_group("projectile_world")
	if world != null:
		world.spatial_index.unregister_hurtbox(self)


func _register_projectile_proxy() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var world := tree.get_first_node_in_group("projectile_world")
	if world != null:
		world.spatial_index.register_hurtbox(self, _proxy_bounds())


func _proxy_bounds() -> Rect2:
	var bounds := Rect2()
	for child in get_children():
		if child is CollisionShape2D and (child as CollisionShape2D).shape != null:
			var shape := (child as CollisionShape2D).shape
			if shape is CircleShape2D:
				var radius := (shape as CircleShape2D).radius
				bounds = Rect2(child.position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
			elif shape is RectangleShape2D:
				var size := (shape as RectangleShape2D).size
				bounds = Rect2(child.position - size * 0.5, size)
			elif shape is CapsuleShape2D:
				var size := Vector2((shape as CapsuleShape2D).radius * 2.0, (shape as CapsuleShape2D).height)
				bounds = Rect2(child.position - size * 0.5, size)
		elif child is CollisionPolygon2D and not (child as CollisionPolygon2D).polygon.is_empty():
			var polygon := (child as CollisionPolygon2D).polygon
			var minimum := polygon[0]
			var maximum := polygon[0]
			for point: Vector2 in polygon:
				minimum = minimum.min(point)
				maximum = maximum.max(point)
			bounds = Rect2(child.position + minimum, maximum - minimum)
	return bounds


func resolve_receiver() -> Node:
	if not receiver_path.is_empty():
		var explicit_receiver := get_node_or_null(receiver_path)
		if explicit_receiver != null and explicit_receiver.has_method("receive_combat_hit"):
			return explicit_receiver
	var parent_receiver := get_parent()
	if parent_receiver != null and parent_receiver.has_method("receive_combat_hit"):
		return parent_receiver
	return null


func receive_hit(hit: CombatHit) -> CombatHitResult.Result:
	if not enabled or hit == null:
		return CombatHitResult.Result.INVALID
	var receiver := resolve_receiver()
	if not is_instance_valid(receiver):
		push_warning("%s: combat hit rejected because no valid receiver implements receive_combat_hit()." % get_path())
		return CombatHitResult.Result.INVALID
	hit.target_hurtbox = self
	hit.receiver = receiver
	var raw_result: Variant = receiver.call("receive_combat_hit", hit)
	if not CombatHitResult.is_valid(raw_result):
		push_warning("%s: receiver returned invalid CombatHitResult value '%s'." % [get_path(), raw_result])
		return CombatHitResult.Result.INVALID
	if debug_combat:
		print("CombatHurtbox2D %s attack=%s damage=%.2f result=%s" % [
			get_path(), hit.attack_id, hit.damage, CombatHitResult.describe(raw_result)
		])
	hit_resolved.emit(hit, raw_result as CombatHitResult.Result)
	return raw_result as CombatHitResult.Result


func _apply_enabled_state() -> void:
	monitoring = false
	monitorable = enabled
	input_pickable = false
	_update_debug_color()


func _update_debug_color() -> void:
	var color := ENABLED_COLOR if enabled else DISABLED_COLOR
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
		warnings.append("CombatHurtbox2D requires a CollisionShape2D or CollisionPolygon2D.")
	if not Engine.is_editor_hint() and resolve_receiver() == null:
		warnings.append("No receiver implements receive_combat_hit(); set receiver_path or use an actor parent.")
	if collision_layer == 0:
		warnings.append("The hurtbox collision layer is empty, so hitboxes cannot detect it.")
	return warnings
