class_name CombatHitResult
extends RefCounted
## Authoritative outcomes returned by combat damage receivers.

enum Result {
	ACCEPTED,
	BLOCKED,
	PARRIED,
	INVULNERABLE,
	INVALID,
}


static func is_valid(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value >= Result.ACCEPTED and value <= Result.INVALID


static func describe(value: Variant) -> String:
	if not is_valid(value):
		return "MALFORMED"
	return Result.keys()[int(value)]
