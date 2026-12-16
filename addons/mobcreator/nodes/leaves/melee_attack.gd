class_name MeleeAttack
extends ActionLeaf

## Attacks the player when within attack range.
## Takes precedence over ChargeMove — if the Selector runs this leaf
## first and it returns SUCCESS or RUNNING, ChargeMove never ticks.
##
## Blackboard keys read:
##   "attack_range"      float  — pixels within which the attack triggers (default 40.0)
##   "attack_cooldown"   float  — seconds between attacks (default 1.0)
##   "attack_cd_ready"   int    — msec timestamp after which an attack is allowed
##   "attack_start_delay_max" float — max random delay (seconds) before the first
##                             swing after freshly entering attack range (default 0.5)
##
## Blackboard keys written:
##   "attack_cd_ready"       int — jitter/cooldown deadline
##   "attack_last_tick_msec" int — previous tick timestamp for re-entry detection

const KEY_RANGE    := "attack_range"
const KEY_COOLDOWN := "attack_cooldown"
const KEY_CD_READY := "attack_cd_ready"
const KEY_START_DELAY_MAX := "attack_start_delay_max"
const KEY_LAST_TICK_MSEC := "attack_last_tick_msec"

const ATTACK_REENTRY_GAP_MSEC := 250
const DEFAULT_ATTACK_START_DELAY_MAX := 0.5

func tick(actor: Node, blackboard: Blackboard) -> int:
	var id := str(actor.get_instance_id())

	# ── Tick bookkeeping — detect a fresh entry into attack range ────────────
	var now := Time.get_ticks_msec()
	var last_tick: int = blackboard.get_value(KEY_LAST_TICK_MSEC, -1, id)
	blackboard.set_value(KEY_LAST_TICK_MSEC, now, id)
	var fresh_range_entry := last_tick < 0 or now - last_tick > ATTACK_REENTRY_GAP_MSEC

	# ── Fetch player ──────────────────────────────────────────────────────────
	var initializer := actor.get_node_or_null("/root/PlayerInitializer")
	var target: Node = initializer.call("get_player") if initializer != null else null
	if target == null or not target is Node2D:
		_reset_actor_combo(actor)
		return FAILURE

	# ── In-flight attack — let it complete even if the player leaves range ────
	if actor.has_method("is_attack_recovering") and bool(actor.call("is_attack_recovering")):
		return RUNNING

	# ── Range check — FAILURE lets the Selector fall through to ChargeMove ────
	var attack_range: float = blackboard.get_value(KEY_RANGE, 40.0, id)
	var dist: float = actor.global_position.distance_to((target as Node2D).global_position)
	if dist > attack_range:
		_reset_actor_combo(actor)
		return FAILURE

	# ── Fresh range entry — jitter the first swing so co-arriving enemies ─────
	# do not start their windup on the same frame.
	if fresh_range_entry:
		var delay_max := maxf(
			float(blackboard.get_value(KEY_START_DELAY_MAX, DEFAULT_ATTACK_START_DELAY_MAX, id)),
			0.0
		)
		blackboard.set_value(KEY_CD_READY, now + int(randf() * delay_max * 1000.0), id)
		return RUNNING

	# ── Cooldown gate ─────────────────────────────────────────────────────────
	var cd_ready: float = blackboard.get_value(KEY_CD_READY, 0.0, id)
	if Time.get_ticks_msec() < cd_ready:
		return RUNNING  # Still in range, but cooling down — block ChargeMove

	# ── Perform the attack ────────────────────────────────────────────────────
	if actor.has_method("_perform_attack"):
		actor._perform_attack()
	else:
		print("melee_attack: _perform_attack method not found")
	# ── Write next cooldown deadline ──────────────────────────────────────────
	var cooldown: float = blackboard.get_value(KEY_COOLDOWN, 1.0, id)

	blackboard.set_value(KEY_CD_READY, Time.get_ticks_msec() + cooldown * 1000.0, id)

	return SUCCESS


func _reset_actor_combo(actor: Node) -> void:
	if actor.has_method("_reset_melee_combo"):
		actor.call("_reset_melee_combo")
