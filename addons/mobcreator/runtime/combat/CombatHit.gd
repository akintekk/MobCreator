class_name CombatHit
extends RefCounted
## Immutable-by-convention context for one hitbox/hurtbox interaction.

var attacker: Node
var source_hitbox: CombatHitbox2D
var source_kind: StringName
var source_id: StringName
var source_node: Node
var target_hurtbox: CombatHurtbox2D
var receiver: Node
var damage: float
## Receiver-authored outcome: actual health loss clamped to pre-hit health.
## Negative (default -1.0) means unreported, not zero.
var applied_damage: float = -1.0
var hit_position: Vector2
var direction: Vector2
var knockback: Vector2
var source_faction: int
var attack_id: StringName
var tags: Array[StringName]
var metadata: Dictionary
