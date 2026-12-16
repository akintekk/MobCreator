class_name CombatFaction
extends RefCounted
## Gameplay faction bits used by CombatHitbox2D and CombatHurtbox2D.

enum Faction {
	PLAYER = 1 << 0,
	ENEMY = 1 << 1,
	NEUTRAL = 1 << 2,
	ENVIRONMENT = 1 << 3,
}

const ALL: int = Faction.PLAYER | Faction.ENEMY | Faction.NEUTRAL | Faction.ENVIRONMENT


static func describe(mask: int) -> String:
	var names: PackedStringArray = []
	if mask & Faction.PLAYER:
		names.append("PLAYER")
	if mask & Faction.ENEMY:
		names.append("ENEMY")
	if mask & Faction.NEUTRAL:
		names.append("NEUTRAL")
	if mask & Faction.ENVIRONMENT:
		names.append("ENVIRONMENT")
	return "NONE" if names.is_empty() else "|".join(names)
