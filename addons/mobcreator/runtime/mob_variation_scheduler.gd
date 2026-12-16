class_name MobVariationScheduler
extends RefCounted

## Cadence and randomness for layered idle variations. The rig owns playback;
## this object only decides which variation is due and when the next one lands.
## See design_docs/mobcreator-layered-idle-variations.md.

var _variations: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _start_offset: Array[int] = []
var _next_due: Array[int] = []
var _last_fired: Array[int] = []
var _phase_seconds: Array[float] = []
var _idle_count: int = 0
var _idle_fps: float = 10.0


func configure(config: Array, seed_value: int) -> void:
	_rng.seed = seed_value
	_variations.clear()
	_start_offset.clear()
	_next_due.clear()
	_last_fired.clear()
	_phase_seconds.clear()

	for entry in config:
		if not entry is Dictionary:
			continue
		var normalized := _normalize(entry)
		if not normalized.is_empty():
			_variations.append(normalized)

	for variation in _variations:
		var every := int(variation.get("every_loops", 1))
		_start_offset.append(_rng.randi_range(0, maxi(0, every - 1)))
		_next_due.append(0)
		_last_fired.append(-1)
		_phase_seconds.append(0.0)


func set_idle(frame_count: int, fps: float) -> void:
	_idle_count = frame_count
	_idle_fps = fps
	for index in range(_variations.size()):
		var phase_frames := float(_variations[index].get("phase_frames", 0))
		_phase_seconds[index] = phase_frames / fps if fps > 0.0 else 0.0


func reset() -> void:
	for index in range(_variations.size()):
		_next_due[index] = _start_offset[index] + int(_variations[index].get("every_loops", 1))
		_last_fired[index] = -1


func poll(loop: int, clock_in_loop: float, busy: Dictionary) -> int:
	var eligible: Array[int] = []
	for index in range(_variations.size()):
		if loop < _next_due[index] or clock_in_loop < _phase_seconds[index]:
			continue
		var busy_track := false
		for track in _variations[index].get("tracks", []):
			if busy.has(str(track.get("part", ""))):
				busy_track = true
				break
		if not busy_track:
			eligible.append(index)

	if eligible.is_empty():
		return -1

	var total_weight := 0.0
	for index in eligible:
		total_weight += float(_variations[index].get("weight", 1.0))
	if total_weight <= 0.0:
		return eligible[0]

	var pick := _rng.randf() * total_weight
	for index in eligible:
		pick -= float(_variations[index].get("weight", 1.0))
		if pick <= 0.0:
			return index
	return eligible[eligible.size() - 1]


func mark_fired(index: int, loop: int) -> void:
	if index < 0 or index >= _variations.size():
		return
	var variation := _variations[index]
	_last_fired[index] = loop
	var every := int(variation.get("every_loops", 1))
	var jitter := int(variation.get("jitter_loops", 0))
	var cooldown := int(variation.get("cooldown_loops", 0))
	_next_due[index] = loop + maxi(every + _rng.randi_range(-jitter, jitter), cooldown + 1)


func track_clips() -> Array[StringName]:
	var clips: Array[StringName] = []
	for variation in _variations:
		for track in variation.get("tracks", []):
			var clip := StringName(str(track.get("clip", "")))
			if not clip.is_empty() and not clips.has(clip):
				clips.append(clip)
	return clips


func variation(index: int) -> Dictionary:
	if index < 0 or index >= _variations.size():
		return {}
	return _variations[index]


func _normalize(entry: Dictionary) -> Dictionary:
	var tracks: Array = entry.get("tracks", []) if entry.get("tracks") is Array else []
	var every := int(entry.get("every_loops", 0))
	if tracks.is_empty() or every < 1:
		return {}
	return {
		"name": str(entry.get("name", "")),
		"tracks": tracks.duplicate(true),
		"every_loops": every,
		"jitter_loops": maxi(0, int(entry.get("jitter_loops", 0))),
		"phase_frames": maxi(0, int(entry.get("phase_frames", 0))),
		"weight": maxf(0.0, float(entry.get("weight", 1.0))),
		"cooldown_loops": maxi(0, int(entry.get("cooldown_loops", 0))),
	}
