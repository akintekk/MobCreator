class_name MobRig
extends Node2D

## One visual node for a layered mob: a set of paused [AnimatedSprite2D] parts
## driven from a single clock. The rig exposes the AnimatedSprite2D surface the
## generated mob scripts already read through the untyped `sprite` variable.
## See design_docs/mobcreator-layered-idle-variations.md.

signal frame_changed
signal animation_finished

@export var variations: Array[Dictionary] = []
@export var randomize_seed: bool = true
@export var variation_seed: int = 0
@export var idle_clip: StringName = &"idle"

var animation: StringName = &""
var frame: int = 0
var sprite_frames: SpriteFrames = null

var _parts: Array[AnimatedSprite2D] = []
var _offsets: Dictionary = {}
var _variation_clips: Array[StringName] = []
var _clip: StringName = &""
var _clock: float = 0.0
var _finished: bool = false
var _warned: Dictionary = {}
var _scheduler: MobVariationScheduler = null
var _idle_duration: float = 0.0
var _overrides: Dictionary = {}
var _last_loop: int = -1
var _phase_thresholds: Array[float] = []
var _phase_index: int = 0

var flip_h: bool = false:
	set(value):
		flip_h = value
		for part in _parts:
			part.flip_h = value
			var offset: Vector2 = _offsets.get(part, Vector2.ZERO)
			part.position.x = offset.x * (-1.0 if value else 1.0)


func _ready() -> void:
	configure(get_children())


func _process(delta: float) -> void:
	advance(delta)


func configure(parts: Array, config: Array[Dictionary] = []) -> void:
	_parts.clear()
	_offsets.clear()
	for part in parts:
		if part is AnimatedSprite2D:
			_parts.append(part)
	for part in _parts:
		part.pause()
		part.centered = true
		_offsets[part] = part.position

	if not config.is_empty():
		variations = config

	_variation_clips.clear()
	for variation in variations:
		for track in variation.get("tracks", []):
			var clip := StringName(str(track.get("clip", "")))
			if not clip.is_empty() and not _variation_clips.has(clip):
				_variation_clips.append(clip)

	sprite_frames = build_union_from_frames(_part_frames(), _variation_clips)
	_overrides.clear()
	_last_loop = -1
	_configure_scheduler()

	if _clip.is_empty() and has_clip(idle_clip):
		play(idle_clip)


func _configure_scheduler() -> void:
	_scheduler = null
	_idle_duration = 0.0
	if _parts.is_empty() or _parts[0].sprite_frames == null \
			or not _parts[0].sprite_frames.has_animation(idle_clip):
		push_warning("MobRig: no part has the idle clip '%s'; variations are disabled." % idle_clip)
		return
	var idle_count := _parts[0].sprite_frames.get_frame_count(idle_clip)
	var idle_fps := _parts[0].sprite_frames.get_animation_speed(idle_clip)
	if idle_count <= 0 or idle_fps <= 0.0:
		push_warning("MobRig: the idle clip '%s' has no usable frames or speed; variations are disabled." % idle_clip)
		return
	_idle_duration = idle_count / idle_fps

	_phase_thresholds.clear()
	for variation in variations:
		var phase_seconds := float(variation.get("phase_frames", 0)) / idle_fps
		if phase_seconds > 0.0 and phase_seconds < _idle_duration \
				and not _phase_thresholds.has(phase_seconds):
			_phase_thresholds.append(phase_seconds)
	_phase_thresholds.sort()
	_phase_index = 0

	var seed_value := variation_seed
	if randomize_seed and variation_seed == 0:
		seed_value = hash(get_instance_id())
	_scheduler = MobVariationScheduler.new()
	_scheduler.configure(variations, seed_value)
	_scheduler.set_idle(idle_count, idle_fps)
	_scheduler.reset()


func has_clip(clip: StringName) -> bool:
	for part in _parts:
		if part.sprite_frames != null and part.sprite_frames.has_animation(clip):
			return true
	return false


func is_playing() -> bool:
	return _clip != &"" and not _finished


func play(clip: StringName) -> void:
	if clip == animation and is_playing():
		return
	animation = clip
	_clip = clip
	_clock = 0.0
	_finished = false
	frame = 0
	_overrides.clear()
	_last_loop = -1
	if _scheduler != null:
		_scheduler.reset()
	_apply_parts()


func advance(delta: float) -> void:
	if _clip.is_empty():
		return
	_clock += delta
	var expired := _expire_overrides()
	var previous := frame
	frame = _frame_for(_parts[0] if not _parts.is_empty() else null, _clip, _clock, false)
	_apply_parts()
	if frame != previous:
		frame_changed.emit()
	if not _finished and _base_clip_finished():
		_finished = true
		animation_finished.emit()

	if _scheduler != null and _clip == idle_clip and _idle_duration > 0.0:
		var loop := int(_clock / _idle_duration)
		var clock_in_loop := _clock - loop * _idle_duration
		var should_poll := expired or loop != _last_loop
		if loop != _last_loop:
			_last_loop = loop
			_phase_index = 0
		while _phase_index < _phase_thresholds.size() \
				and clock_in_loop >= _phase_thresholds[_phase_index]:
			_phase_index += 1
			should_poll = true
		if should_poll:
			var index := _scheduler.poll(loop, clock_in_loop, _busy_part_names())
			if index >= 0:
				_start_variation(index, loop)


func _apply_parts() -> void:
	if _clip.is_empty():
		return
	for part in _parts:
		var frames := part.sprite_frames
		if frames == null:
			continue
		var clip := _clip
		var elapsed := _clock
		var force_once := false
		var override: Dictionary = _overrides.get(String(part.name), {})
		if not override.is_empty():
			clip = override.get("clip", _clip)
			elapsed = _clock - float(override.get("start", 0.0))
			force_once = true
		if frames.has_animation(clip) and part.animation != clip:
			part.animation = clip
		var part_frame := _frame_for(part, clip, elapsed, force_once)
		if frames.has_animation(part.animation):
			part.frame = part_frame


func _start_variation(index: int, loop: int) -> void:
	if _scheduler == null:
		return
	var variation := _scheduler.variation(index)
	if variation.is_empty():
		return
	var tracks: Array = variation.get("tracks", [])
	var duration := 0.0
	for track in tracks:
		var part := _part_by_name(str(track.get("part", "")))
		if part == null or part.sprite_frames == null:
			continue
		var clip := StringName(str(track.get("clip", "")))
		if not part.sprite_frames.has_animation(clip):
			continue
		var fps := part.sprite_frames.get_animation_speed(clip)
		if fps > 0.0:
			duration = maxf(duration, part.sprite_frames.get_frame_count(clip) / fps)
	if duration <= 0.0:
		duration = _idle_duration
	for track in tracks:
		_overrides[str(track.get("part", ""))] = {
			"clip": StringName(str(track.get("clip", ""))),
			"start": _clock,
			"duration": duration,
		}
	_scheduler.mark_fired(index, loop)


func _expire_overrides() -> bool:
	if _overrides.is_empty():
		return false
	var expired := false
	for key in _overrides.keys():
		var override: Dictionary = _overrides[key]
		if _clock - float(override.get("start", 0.0)) >= float(override.get("duration", 0.0)):
			_overrides.erase(key)
			expired = true
	return expired


func _busy_part_names() -> Dictionary:
	var busy := {}
	for key in _overrides.keys():
		busy[key] = true
	return busy


func _part_by_name(part_name: String) -> AnimatedSprite2D:
	for part in _parts:
		if String(part.name) == part_name:
			return part
	return null


func _frame_for(part: AnimatedSprite2D, clip: StringName, elapsed: float, force_once: bool) -> int:
	if part == null or part.sprite_frames == null or not part.sprite_frames.has_animation(clip):
		_warn_once(part, clip)
		return 0
	var frames := part.sprite_frames
	var count := frames.get_frame_count(clip)
	if count <= 0:
		return 0
	var index := int(elapsed * frames.get_animation_speed(clip))
	if not force_once and frames.get_animation_loop(clip):
		return index % count
	return mini(index, count - 1)


func _base_clip_finished() -> bool:
	if _parts.is_empty() or _clip.is_empty():
		return false
	var frames := _parts[0].sprite_frames
	if frames == null or not frames.has_animation(_clip) or frames.get_animation_loop(_clip):
		return false
	var count := frames.get_frame_count(_clip)
	if count <= 0:
		return false
	return int(_clock * frames.get_animation_speed(_clip)) >= count - 1


func _warn_once(part: AnimatedSprite2D, clip: StringName) -> void:
	var part_name := String(part.name) if part != null else "<none>"
	var key := "%s:%s" % [part_name, clip]
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning("MobRig: part '%s' has no clip '%s'; freezing on frame 0." % [part_name, clip])


func _part_frames() -> Array[SpriteFrames]:
	var frames: Array[SpriteFrames] = []
	for part in _parts:
		if part.sprite_frames != null:
			frames.append(part.sprite_frames)
	return frames


static func build_union_from_frames(sources: Array[SpriteFrames], excluded: Array[StringName]) -> SpriteFrames:
	var union := SpriteFrames.new()
	var has_real_clip := false
	for source in sources:
		if source == null:
			continue
		for anim_name in source.get_animation_names():
			if StringName(anim_name) != &"default":
				has_real_clip = true
				break
		if has_real_clip:
			break
	if has_real_clip and union.has_animation(&"default"):
		union.remove_animation(&"default")

	for source in sources:
		if source == null:
			continue
		for anim_name in source.get_animation_names():
			var clip := StringName(anim_name)
			if clip == &"default" or excluded.has(clip) or union.has_animation(clip):
				continue
			union.add_animation(clip)
			for index in range(source.get_frame_count(clip)):
				union.add_frame(clip, source.get_frame_texture(clip, index))
			union.set_animation_speed(clip, source.get_animation_speed(clip))
			union.set_animation_loop(clip, source.get_animation_loop(clip))
	return union
