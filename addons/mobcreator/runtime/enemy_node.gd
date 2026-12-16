class_name enemy_node
extends CharacterBody2D

signal died(xp_value: int, coords: Vector2)

@export_category("Identity")
@export_enum("humanoid", "beast", "construct", "undead", "elite", "boss") var mob_type: String = ""

@export_category("Movement")
@export var speed: float = 100.0
@export var accel: float = 10.0
@export var wander_radius: float = 200.0
@export var detection_radius: float = 300.0
@export var attack_range: float = 50.0
@export var knockback_force: float = 100.0
@export var knockback_decay: float = 5.0
@export var knockback_duration: float = 0.18

@export_category("Nodes")
@export var sc: StateChart
@export var agent: NavigationAgent2D
@export var stats: Stats
@export var stats_data: StatsData
@export var health_bar: ProgressBar
@export var combat_hurtbox: CombatHurtbox2D
@export var melee_hitbox: CombatHitbox2D
@export var mob_animation_tree: AnimationTree
var sprite
@export var animation_player: AnimationPlayer
@export var status_effects: StatusEffect
@export var loot_table: Resource
@export var area: Area2D
@export var drop_sound: AudioStreamPlayer2D
@export var blackboard: Blackboard
@export var base_xp_drop: int = 0

@export_category("Stagger")
@export_range(0.0, 1.0, 0.05) var stagger_threshold_ratio: float = 0.15
@export_range(0.0, 2.0, 0.05) var stagger_duration: float = 0.25
@export_range(0.0, 2.0, 0.05) var stagger_immunity_window: float = 0.5

@export_enum("AnimationTree", "AnimatedSprite2D", "Layered") var animation_backend: int

var sm: AnimationNodeStateMachinePlayback
var player: Node2D
var wander_target: Vector2
var wander_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var knockback_tween: Tween
var last_combat_attacker: Node
var is_attacking: bool = false
var _short_staggered: bool = false
var _positional_recovery_until: float = -1.0

var is_moving: bool:
	get:
		return velocity.length() > 1.0
var is_idle: bool:
	get:
		return velocity.length() <= 1.0


func _ready() -> void:
	if agent:
		agent.debug_enabled = false
	if status_effects:
		status_effects.health_component = stats
		status_effects.target_node = self
		if not status_effects.effect_added.is_connected(_on_stagger_effect_added):
			status_effects.effect_added.connect(_on_stagger_effect_added)
		if not status_effects.effect_removed.is_connected(_on_stagger_effect_removed):
			status_effects.effect_removed.connect(_on_stagger_effect_removed)
	player = _resolve_player()
	if stats:
		if not stats.died.is_connected(_on_died):
			stats.died.connect(_on_died)
		if health_bar:
			if health_bar.has_method("bind_hp_to_stats"):
				health_bar.call("bind_hp_to_stats", stats)
			elif health_bar.has_method("update_health"):
				health_bar.call("update_health", stats.current_health, stats.max_health)
				var update_health := Callable(health_bar, "update_health")
				if not stats.health_changed.is_connected(update_health):
					stats.health_changed.connect(update_health)
	if area:
		if not area.mouse_entered.is_connected(_on_mouse_entered):
			area.mouse_entered.connect(_on_mouse_entered)
		if not area.mouse_exited.is_connected(_on_mouse_exited):
			area.mouse_exited.connect(_on_mouse_exited)
	_pick_new_wander_target()


func _exit_tree() -> void:
	if knockback_tween != null and knockback_tween.is_valid():
		knockback_tween.kill()
	if is_instance_valid(melee_hitbox):
		melee_hitbox.cancel_attack()


func _physics_process(_delta: float) -> void:
	if status_effects and status_effects.is_stunned():
		velocity = Vector2.ZERO
		return
	if not is_instance_valid(player):
		player = _resolve_player()
	if knockback_velocity.length() > 1.0:
		velocity = knockback_velocity
		move_and_slide()
		return
	knockback_velocity = Vector2.ZERO
	if _short_staggered:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var voluntary_velocity := velocity
	if status_effects:
		velocity *= status_effects.get_movement_multiplier()
	move_and_slide()
	velocity = voluntary_velocity


func _resolve_player() -> Node2D:
	var initializer := get_node_or_null("/root/PlayerInitializer")
	if initializer == null:
		return null
	return initializer.call("get_player") as Node2D


func _on_mouse_entered() -> void:
	var bus := get_node_or_null("/root/CombatEventBus")
	if bus != null and bus.has_signal("mouse_entered_area"):
		bus.emit_signal("mouse_entered_area", self)


func _on_mouse_exited() -> void:
	var bus := get_node_or_null("/root/CombatEventBus")
	if bus != null and bus.has_signal("mouse_exited_area"):
		bus.emit_signal("mouse_exited_area", self)


func _on_stagger_effect_added(effect_type: String, _duration: float, _potency: float) -> void:
	if effect_type.to_lower() != StatusEffect.STAGGER_EFFECT or _short_staggered:
		return
	if stats == null or stats.current_health <= 0.0:
		return
	_short_staggered = true
	if is_instance_valid(melee_hitbox):
		melee_hitbox.cancel_attack()
	velocity = Vector2.ZERO


func _on_stagger_effect_removed(effect_type: String) -> void:
	if effect_type.to_lower() == StatusEffect.STAGGER_EFFECT:
		_short_staggered = false


func _try_apply_short_stagger(damage: float, force: bool = false) -> bool:
	if status_effects == null or stats == null or _short_staggered:
		return false
	if stats.current_health <= 0.0 or status_effects.is_stunned() or status_effects.is_staggered():
		return false
	if not force and damage < stats.get_max_health() * maxf(stagger_threshold_ratio, 0.0):
		return false
	status_effects.add_effect(StatusEffect.STAGGER_EFFECT, maxf(stagger_duration, 0.0), 1.0)
	return true


func receive_combat_hit(hit: CombatHit) -> CombatHitResult.Result:
	if hit == null or hit.damage <= 0.0 or stats == null or stats.current_health <= 0.0:
		return CombatHitResult.Result.INVALID
	last_combat_attacker = hit.attacker if is_instance_valid(hit.attacker) else null
	var health_before := stats.current_health
	stats.take_damage(hit.damage)
	hit.applied_damage = clampf(health_before - stats.current_health, 0.0, health_before)
	apply_knockback_impulse(hit.knockback)
	if hit.tags.has(&"bow_control") or bool(hit.metadata.get("bow_control", false)):
		apply_bow_control()
	_try_apply_short_stagger(hit.damage, bool(hit.metadata.get("force_stagger", false)))
	return CombatHitResult.Result.ACCEPTED


func apply_bow_control() -> Dictionary:
	if status_effects == null:
		return {"applied": false}
	var result: Dictionary = status_effects.apply_bow_control()
	result["applied"] = true
	return result


func apply_knockback_impulse(impulse: Vector2, duration: float = -1.0) -> void:
	if impulse.is_zero_approx():
		return
	if knockback_tween != null and knockback_tween.is_valid():
		knockback_tween.kill()
	knockback_velocity = impulse
	knockback_tween = create_tween()
	knockback_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	knockback_tween.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	var window := duration if duration > 0.0 else knockback_duration
	knockback_tween.tween_property(self, "knockback_velocity", Vector2.ZERO, maxf(window, 0.001))


func record_combat_attacker(attacker: Node) -> void:
	last_combat_attacker = attacker if is_instance_valid(attacker) else null


func _arm_positional_recovery(_token: int, _facing: Vector2) -> void:
	pass


func _enter_positional_recovery(_token: int, recovery_seconds: float) -> void:
	if is_finite(recovery_seconds) and recovery_seconds > 0.0:
		_positional_recovery_until = Time.get_ticks_msec() / 1000.0 + recovery_seconds


func _clear_positional_recovery(_token: int = -1) -> void:
	_positional_recovery_until = -1.0


func is_in_positional_recovery() -> bool:
	return _positional_recovery_until > 0.0 \
		and Time.get_ticks_msec() / 1000.0 < _positional_recovery_until


func _pick_new_wander_target() -> void:
	var random_dir := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	wander_target = global_position + random_dir * wander_radius
	if agent:
		agent.target_position = wander_target


func _on_damage_taken(damage: float, potency: float, effect: String, knockback_dir: Vector2, _rotated_knockback: bool) -> void:
	if stats:
		stats.take_damage(damage)
	if status_effects and not effect.is_empty():
		status_effects.add_effect(effect, 5.0, potency if potency > 0.0 else 1.0)
	if not knockback_dir.is_zero_approx():
		apply_knockback_impulse(knockback_dir * knockback_force)
	var bus := get_node_or_null("/root/CombatEventBus")
	if bus != null:
		if bus.has_method("create_floating_text"):
			bus.call("create_floating_text", damage, global_position)
		if sprite and bus.has_method("apply_hit_flash"):
			bus.call("apply_hit_flash", sprite)


func _on_died() -> void:
	died.emit(base_xp_drop, position)
	if drop_sound and drop_sound.stream:
		drop_sound.play(0.0)
	queue_free()
