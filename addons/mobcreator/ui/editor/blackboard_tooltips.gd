@tool
extends RefCounted

const TEXT := {
	"waypoint_count": "Number of patrol points generated around the mob's spawn point.\n\nExample: 4 makes the mob walk a loop of four points before repeating.",
	"charge_speed_multiplier": "Speed multiplier used while charging.\n\nExample: 2.0 makes the charge twice as fast as the mob's normal movement.",
	"charge_cooldown": "Seconds the mob waits after a charge before it can charge again.\n\nExample: 3.0 means a charge at most every three seconds.",
	"strafe_radius": "Distance in pixels the mob keeps while circling its target.\n\nExample: 120 keeps the mob roughly 120 px from the player while strafing.",
	"strafe_speed": "Movement speed in pixels per second while strafing.\n\nExample: 80 is a slow sidestep that still dodges incoming attacks.",
	"flee_distance": "Distance in pixels the mob tries to put between itself and its target when fleeing.\n\nExample: 250 makes the mob run until the player is about 250 px away.",
	"flee_speed_multiplier": "Speed multiplier used while fleeing.\n\nExample: 1.5 makes the escape 50% faster than normal movement.",
	"aggro_range": "Distance in pixels at which the mob notices a target and leaves idle or patrol for combat.\n\nExample: 200 means the player is safe until they come within 200 px.",
	"patrol_radius": "Radius in pixels around the spawn point that patrol points are generated within.\n\nExample: 200 keeps a patrol route inside a 400 px-wide area around the spawn.",
	"target": "NodePath to a fixed target, such as the player node. Leave empty to find the player at runtime.\n\nExample: leave empty for most mobs; set a path only for scripted encounters.",
	"attack_range": "Distance in pixels at which the mob can start an attack.\n\nExample: 40 is melee range; 250 lets a turret fire across a room.",
	"attack_cooldown": "Seconds between attacks.\n\nExample: 1.0 allows one attack per second.",
	"melee_combo_length": "Number of hits in one melee combo before the mob recovers.\n\nExample: 2 means a two-hit combo; 1 is a single swing.",
	"melee_combo_window": "Seconds after a hit in which the next combo hit can be chained.\n\nExample: 1.25 gives the player time to react between combo hits.",
	"melee_windup": "Seconds before a melee hit lands.\n\nExample: 0.18 is a fast, hard-to-read swing; 0.5 is a slow, clearly readable heavy attack.",
	"melee_hit_window": "Seconds the melee hitbox stays active during the swing.\n\nExample: 0.15 is a short active window; larger values make the hit easier to land.",
	"melee_recovery": "Seconds the mob cannot act after a swing.\n\nExample: 0.28 is a short recovery; a longer value gives the player a bigger punish window.",
	"preferred_distance": "Distance in pixels a ranged mob tries to keep from its target.\n\nExample: 180 keeps a kiter outside melee range while still in shooting range.",
	"retreat_threshold": "Distance in pixels below which the mob backs away from its target.\n\nExample: 80 makes the mob retreat when the player closes inside 80 px.",
	"projectile_id": "ID of the projectile profile this mob fires. It must match a profile in the projectile library.\n\nExample: 'basic_bolt' fires the standard bolt; leave empty for mobs that do not shoot.",
	"fire_rate": "Shots per second while the mob has a target in range.\n\nExample: 1.5 fires three shots every two seconds.",
	"burst_count": "Number of projectiles fired in one burst.\n\nExample: 3 fires a three-shot burst, then the mob retreats.",
	"burst_interval": "Seconds between shots inside a burst.\n\nExample: 0.2 spaces a three-shot burst over 0.4 seconds.",
	"retreat_duration": "Seconds the mob retreats after finishing a burst.\n\nExample: 1.5 gives the player a window to close in after the burst.",
	"berserk_threshold_pct": "Health fraction (0-1) below which the mob becomes berserk.\n\nExample: 0.3 triggers berserk at 30% health.",
	"berserk_damage_multiplier": "Damage multiplier applied while berserk.\n\nExample: 2.0 doubles the mob's damage in its final phase.",
	"alert_range": "Radius in pixels in which allies are alerted when this mob spots a target.\n\nExample: 300 wakes nearby pack members within 300 px.",
	"ally_group": "Group name used to find allies to alert. Leave empty to use the mob's own group.\n\nExample: 'wolf_pack' alerts every mob in that group within alert_range."
}

static func text_for(key: String) -> String:
	return String(TEXT.get(key, ""))
