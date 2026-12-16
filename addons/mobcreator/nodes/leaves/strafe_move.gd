class_name StrafeMove
extends ActionLeaf

## Orbits the actor around its target at [strafe_radius], using perpendicular
## movement while correcting radial drift.
## Direction (CW / CCW) is chosen randomly on first entry and can randomly
## flip during the strafe.
##
## Blackboard keys read:
##   "target"          Node2D  — the entity to orbit
##   "strafe_radius"   float   — desired orbit distance   (default 120.0)
##   "strafe_speed"    float   — lateral movement speed   (default 80.0)
##
## Blackboard keys written:
##   "strafe_dir"      int     — current direction: +1 (CCW) or -1 (CW)

const KEY_TARGET  := "target"
const KEY_RADIUS  := "strafe_radius"
const KEY_SPEED   := "strafe_speed"
const KEY_DIR     := "strafe_dir"

## Probability per physics tick of flipping strafe direction.
const FLIP_CHANCE := 0.004   # ~once every ~4 s at 60 fps


func tick(actor: Node, blackboard: Blackboard) -> int:
	var id := str(actor.get_instance_id())

	var target: Node2D = blackboard.get_value(KEY_TARGET, null, id)
	if not is_instance_valid(target):
		return FAILURE

	var radius: float = blackboard.get_value(KEY_RADIUS, 120.0, id)
	var speed:  float = blackboard.get_value(KEY_SPEED,  80.0,  id)

	# ── Direction ────────────────────────────────────────────────────────────
	var dir: int = blackboard.get_value(KEY_DIR, 0, id)
	if dir == 0:
		dir = 1 if randf() > 0.5 else -1          # first entry: pick randomly
	elif randf() < FLIP_CHANCE:
		dir = -dir                                  # occasional mid-strafe flip
	blackboard.set_value(KEY_DIR, dir, id)

	# ── Vectors ──────────────────────────────────────────────────────────────
	var to_target: Vector2 = target.global_position - actor.global_position
	var dist:      float   = to_target.length()

	if dist < 0.001:
		return RUNNING   # on top of target, wait it out

	var radial:  Vector2 = to_target.normalized()
	var lateral: Vector2 = Vector2(-radial.y, radial.x) * dir   # 90° perpendicular

	# Blend: mostly lateral, with a radial correction to hug the orbit radius.
	var radial_error: float  = dist - radius
	var correction:   Vector2 = radial * clampf(radial_error * 0.1, -1.0, 1.0)
	var move_dir:     Vector2 = (lateral + correction).normalized()

	# ── Apply velocity ───────────────────────────────────────────────────────
	if actor is CharacterBody2D:
		actor.velocity = move_dir * speed
		actor.move_and_slide()

	return RUNNING


func before_run(actor: Node, blackboard: Blackboard) -> void:
	# Clear direction so a fresh random pick happens on entry.
	blackboard.set_value(KEY_DIR, 0, str(actor.get_instance_id()))


func interrupt(actor: Node, blackboard: Blackboard) -> void:
	blackboard.set_value(KEY_DIR, 0, str(actor.get_instance_id()))
	super(actor, blackboard)
