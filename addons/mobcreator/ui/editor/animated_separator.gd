@tool
extends HSeparator

@export var sweep_duration: float = 0.6
@export var pause_between_sweeps: float = 5.0
@export var loop_forever: bool = true

@onready var _mat: ShaderMaterial = material as ShaderMaterial

var _tween: Tween


func _ready() -> void:
	if _mat and _mat.shader:
		_mat.set_shader_parameter("glow_pos", -0.25)
		_mat.set_shader_parameter("glow_active", 0.0)
	play_glow_sweep()


func play_glow_sweep() -> void:
	if not _mat or not _mat.shader:
		return

	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	if loop_forever:
		_tween.set_loops()

	_tween.tween_callback(func() -> void:
		_mat.set_shader_parameter("glow_pos", -0.25)
		_mat.set_shader_parameter("glow_active", 1.0)
	)

	_tween.tween_property(
		_mat,
		"shader_parameter/glow_pos",
		1.25,
		sweep_duration
	).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN_OUT)

	_tween.tween_property(
		_mat,
		"shader_parameter/glow_active",
		0.0,
		0.25
	)

	if pause_between_sweeps > 0.0:
		_tween.tween_interval(pause_between_sweeps)
