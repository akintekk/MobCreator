class_name Stats
extends Node

signal health_changed(current: float, maximum: float)
signal max_health_changed(new_max: float)
signal died()

@export var max_health: float = 1000.0
var current_health: float = 1000.0


func _ready() -> void:
	current_health = max_health
	health_changed.emit(current_health, max_health)


func take_damage(damage: float) -> void:
	var old_health := current_health
	current_health = clampf(current_health - damage, 0.0, max_health)
	if current_health != old_health:
		health_changed.emit(current_health, max_health)
		if current_health <= 0.0:
			died.emit()


func heal(amount: float) -> void:
	var old_health := current_health
	current_health = clampf(current_health + amount, 0.0, max_health)
	if current_health != old_health:
		health_changed.emit(current_health, max_health)


func set_max_health(new_max: float) -> void:
	max_health = new_max
	current_health = minf(current_health, max_health)
	max_health_changed.emit(max_health)
	health_changed.emit(current_health, max_health)


func get_current_health() -> float:
	return current_health


func get_max_health() -> float:
	return max_health


func get_health_percentage() -> float:
	if max_health == 0.0:
		return 0.0
	return (current_health / max_health) * 100.0
