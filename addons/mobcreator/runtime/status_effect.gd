class_name StatusEffect
extends Node

signal effect_added(type: String, duration: float, potency: float)
signal effect_removed(type: String)
signal effect_updated(type: String, duration: float, potency: float)

const BOW_SLOW_EFFECT := "bow_slow"
const SNARE_EFFECT := "snare"
const STAGGER_EFFECT := "stagger"
const BRITTLENESS_EFFECT := "brittleness"
const BRITTLENESS_MAX_STACKS := 3
const BRITTLENESS_DURATION := 4.0
const BRITTLENESS_DAMAGE_PER_STACK := 0.25
const GUARD_BROKEN_EFFECT := "guard_broken"
const BOW_SLOW_DURATION := 1.5
const BOW_SNARE_DURATION := 5.0
const BOW_SLOW_PER_STACK := 0.1
const BOW_SNARE_THRESHOLD := 5

@export var health_component: Node
@export var target_node: Node2D

var active_effects: Dictionary = {}


func _process(delta: float) -> void:
	var expired: Array[String] = []
	for type: String in active_effects:
		var effect: Dictionary = active_effects[type]
		effect.duration -= delta
		if effect.duration <= 0.0:
			expired.append(type)
	for type: String in expired:
		active_effects.erase(type)
		effect_removed.emit(type)


func add_effect(type: String, duration: float, potency: float) -> void:
	type = type.to_lower()
	if active_effects.has(type):
		active_effects[type].duration = duration
		active_effects[type].potency += potency
		effect_updated.emit(type, active_effects[type].duration, active_effects[type].potency)
		return
	active_effects[type] = {"duration": duration, "potency": potency, "stacks": 1}
	effect_added.emit(type, duration, potency)


func set_effect(type: String, duration: float, potency: float, stacks: int = 1) -> void:
	type = type.to_lower()
	var membership_changed := not active_effects.has(type)
	active_effects[type] = {
		"duration": maxf(duration, 0.0),
		"potency": maxf(potency, 0.0),
		"stacks": maxi(stacks, 0),
	}
	if membership_changed:
		effect_added.emit(type, duration, potency)
	else:
		effect_updated.emit(type, duration, potency)


func remove_effect(type: String) -> void:
	type = type.to_lower()
	if active_effects.erase(type):
		effect_removed.emit(type)

func has_effect(type: String) -> bool:
	return active_effects.has(type.to_lower())


func get_potency(type: String) -> float:
	return float(active_effects.get(type.to_lower(), {}).get("potency", 0.0))


func get_effect_stacks(type: String) -> int:
	return int(active_effects.get(type.to_lower(), {}).get("stacks", 0))


func get_remaining_duration(type: String) -> float:
	return float(active_effects.get(type.to_lower(), {}).get("duration", 0.0))


func get_movement_multiplier() -> float:
	if active_effects.has(SNARE_EFFECT):
		return 0.0
	return clampf(1.0 - get_potency(BOW_SLOW_EFFECT), 0.0, 1.0)


func apply_bow_control(_is_mythical: bool = false) -> Dictionary:
	var stacks := 1
	if active_effects.has(BOW_SLOW_EFFECT):
		stacks = mini(get_effect_stacks(BOW_SLOW_EFFECT) + 1, BOW_SNARE_THRESHOLD)
	if stacks >= BOW_SNARE_THRESHOLD:
		remove_effect(BOW_SLOW_EFFECT)
		set_effect(SNARE_EFFECT, BOW_SNARE_DURATION, 1.0)
		return {"snared": true, "stacks": 0, "movement_multiplier": 0.0}
	set_effect(BOW_SLOW_EFFECT, BOW_SLOW_DURATION, BOW_SLOW_PER_STACK * stacks, stacks)
	return {"snared": false, "stacks": stacks, "movement_multiplier": get_movement_multiplier()}


func apply_brittleness() -> int:
	var stacks := mini(get_effect_stacks(BRITTLENESS_EFFECT) + 1, BRITTLENESS_MAX_STACKS)
	set_effect(BRITTLENESS_EFFECT, BRITTLENESS_DURATION, stacks * BRITTLENESS_DAMAGE_PER_STACK, stacks)
	return stacks


func consume_brittleness() -> int:
	var stacks := get_effect_stacks(BRITTLENESS_EFFECT)
	remove_effect(BRITTLENESS_EFFECT)
	return stacks


func is_stunned() -> bool:
	return active_effects.has("stun")


func is_staggered() -> bool:
	return active_effects.has(STAGGER_EFFECT)
