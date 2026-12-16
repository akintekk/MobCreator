class_name IdleAction
extends ActionLeaf

## Default idle behavior for generated mobs. Reached as the lowest-priority
## fallback when neither combat nor the movement preset applies: the actor
## stands still and plays its idle animation once.
##
## Returns SUCCESS (never RUNNING). SelectorComposite caches its execution
## index across ticks and only resets it in after_run, which BeehaveTree calls
## when the tree status is not RUNNING. A RUNNING idle would therefore freeze
## combat/movement re-evaluation. Because the leaf succeeds every tick, entry
## presentation is guarded so the idle clip is not restarted every frame;
## leaving idle is detected in interrupt, which the selector calls on this
## child when a higher-priority branch takes over.

var _idling: bool = false


func before_run(actor: Node, blackboard: Blackboard) -> void:
	if _idling:
		return
	_idling = true
	_enter_idle(actor)


func tick(actor: Node, blackboard: Blackboard) -> int:
	_hold_still(actor)
	return SUCCESS


func interrupt(actor: Node, blackboard: Blackboard) -> void:
	_idling = false
	super.interrupt(actor, blackboard)


func _enter_idle(actor: Node) -> void:
	_hold_still(actor)
	if actor.has_method("_set_tree_move_state"):
		actor.call("_set_tree_move_state", false)
	if actor.has_method("_play_anim"):
		actor.call("_play_anim", &"idle")


func _hold_still(actor: Node) -> void:
	if actor is CharacterBody2D:
		(actor as CharacterBody2D).velocity = Vector2.ZERO
