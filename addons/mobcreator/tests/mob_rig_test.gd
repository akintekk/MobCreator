extends SceneTree

# Headless coverage for the layered MobRig: one clock drives every part, the
# public AnimatedSprite2D surface behaves, and the union SpriteFrames excludes
# variation-only clips. Synthetic PlaceholderTexture2D frames, no art needed.

const PASS_MARKER := "MOB_RIG_TEST: PASS"
const FAIL_MARKER := "MOB_RIG_TEST: FAIL"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []

	_check_parts_stay_in_sync(failures)
	_check_play_is_idempotent(failures)
	_check_state_change_restarts(failures)
	_check_flip_mirrors_offsets(failures)
	_check_union_excludes_variations(failures)
	_check_missing_clip_freezes(failures)
	_check_cadence(failures)
	_check_jitter(failures)
	_check_disjoint_overlap(failures)
	_check_busy_part_is_skipped(failures)
	_check_state_change_cancels_variation(failures)
	_check_determinism(failures)

	if failures.is_empty():
		print(PASS_MARKER)
		quit(0)
		return
	for failure in failures:
		push_error(FAIL_MARKER + ": " + failure)
	print("%s (%d)" % [FAIL_MARKER, failures.size()])
	quit(1)


func _frames(clips: Dictionary) -> SpriteFrames:
	var frames := SpriteFrames.new()
	for clip in clips:
		var spec: Dictionary = clips[clip]
		var clip_name := StringName(clip)
		frames.add_animation(clip_name)
		for index in range(int(spec.get("count", 1))):
			frames.add_frame(clip_name, PlaceholderTexture2D.new())
		frames.set_animation_speed(clip_name, float(spec.get("fps", 10.0)))
		frames.set_animation_loop(clip_name, bool(spec.get("loop", true)))
	return frames


func _part(name: String, frames: SpriteFrames) -> AnimatedSprite2D:
	var part := AnimatedSprite2D.new()
	part.name = name
	part.sprite_frames = frames
	return part


func _make_rig(parts: Array, variations: Array, seed_value: int) -> MobRig:
	var rig := MobRig.new()
	rig.name = "Rig"
	for part in parts:
		rig.add_child(part)
	rig.variations.clear()
	for variation in variations:
		rig.variations.append(variation)
	rig.randomize_seed = false
	rig.variation_seed = seed_value
	rig.configure(parts)
	return rig


func _advance_to(rig: MobRig, seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds - 0.0001:
		rig.advance(0.1)
		elapsed += 0.1


func _torso_and_arms() -> Array:
	return [
		_part("Group 1", _frames({"idle": {"count": 12, "fps": 10.0}, "run": {"count": 8, "fps": 10.0}})),
		_part("Arms", _frames({"idle": {"count": 12, "fps": 10.0}, "run": {"count": 8, "fps": 10.0}})),
	]


func _check_parts_stay_in_sync(failures: Array[String]) -> void:
	var parts := _torso_and_arms()
	var rig := _make_rig(parts, [], 1)
	var torso: AnimatedSprite2D = parts[0]
	var arms: AnimatedSprite2D = parts[1]

	if rig.animation != &"idle" or not rig.is_playing():
		failures.append("a fresh rig did not start on idle (animation=%s playing=%s)" % [rig.animation, rig.is_playing()])

	_advance_to(rig, 0.6)
	if torso.frame != arms.frame:
		failures.append("parts drifted out of sync: torso=%d arms=%d" % [torso.frame, arms.frame])
	if rig.frame != torso.frame:
		failures.append("rig.frame %d does not match the torso frame %d" % [rig.frame, torso.frame])

	var wrapped: int = rig.frame
	_advance_to(rig, 0.3)
	if rig.frame == wrapped:
		failures.append("a looping idle clip did not advance past frame %d" % wrapped)


func _check_play_is_idempotent(failures: Array[String]) -> void:
	var parts := _torso_and_arms()
	var rig := _make_rig(parts, [], 1)
	_advance_to(rig, 0.6)
	var frame_before := rig.frame
	rig.play(&"idle")
	if rig.frame != frame_before:
		failures.append("replaying the active clip reset the frame (%d -> %d)" % [frame_before, rig.frame])


func _check_state_change_restarts(failures: Array[String]) -> void:
	var parts := _torso_and_arms()
	var rig := _make_rig(parts, [], 1)
	_advance_to(rig, 2.4)
	rig.play(&"run")
	if rig.frame != 0:
		failures.append("play() did not restart the frame at 0 (got %d)" % rig.frame)
	if rig.animation != &"run":
		failures.append("play() did not switch the animation (got %s)" % rig.animation)
	if rig._last_loop != -1:
		failures.append("play() did not clear the loop counter (got %d)" % rig._last_loop)
	var torso: AnimatedSprite2D = parts[0]
	var arms: AnimatedSprite2D = parts[1]
	if torso.animation != &"run" or arms.animation != &"run":
		failures.append("parts did not follow play(run): torso=%s arms=%s" % [torso.animation, arms.animation])


func _check_flip_mirrors_offsets(failures: Array[String]) -> void:
	var parts := _torso_and_arms()
	parts[1].position = Vector2(6, 3)
	var rig := _make_rig(parts, [], 1)
	var torso: AnimatedSprite2D = parts[0]
	var arms: AnimatedSprite2D = parts[1]

	rig.flip_h = true
	if not arms.flip_h or not torso.flip_h:
		failures.append("flip_h did not reach every part")
	if arms.position.x != -6.0 or arms.position.y != 3.0:
		failures.append("flip_h did not mirror the offset (got %s)" % arms.position)
	rig.flip_h = false
	if arms.flip_h or torso.flip_h:
		failures.append("flip_h stayed on the parts after clearing")
	if arms.position.x != 6.0:
		failures.append("clearing flip_h did not restore the offset (got %s)" % arms.position)


func _check_union_excludes_variations(failures: Array[String]) -> void:
	var parts := [
		_part("Group 1", _frames({"idle": {"count": 12, "fps": 10.0}})),
		_part("Arms", _frames({"idle": {"count": 12, "fps": 10.0}, "idle_tuck": {"count": 12, "fps": 10.0}})),
	]
	var rig := _make_rig(parts, [
		{"name": "hair_tuck", "tracks": [{"part": "Arms", "clip": "idle_tuck"}], "every_loops": 5},
	], 1)

	if rig.sprite_frames == null or not rig.sprite_frames.has_animation(&"idle"):
		failures.append("the union SpriteFrames lost the idle clip")
	if rig.sprite_frames != null and rig.sprite_frames.has_animation(&"idle_tuck"):
		failures.append("the union SpriteFrames kept a variation-only clip")
	if rig.sprite_frames != null and rig.sprite_frames.has_animation(&"default"):
		failures.append("the union SpriteFrames kept the default animation")
	if not rig.has_clip(&"idle_tuck"):
		failures.append("has_clip() missed a clip that a part owns")


func _check_missing_clip_freezes(failures: Array[String]) -> void:
	var parts := [
		_part("Group 1", _frames({"idle": {"count": 12, "fps": 10.0}})),
		_part("Arms", _frames({"idle": {"count": 12, "fps": 10.0}, "run": {"count": 8, "fps": 10.0}})),
	]
	var rig := _make_rig(parts, [], 1)
	rig.play(&"run")
	_advance_to(rig, 0.5)
	var torso: AnimatedSprite2D = parts[0]
	if rig.frame != 0:
		failures.append("a part without the active clip did not report frame 0 (got %d)" % rig.frame)
	if torso.frame != 0:
		failures.append("the missing-clip part did not freeze on frame 0 (got %d)" % torso.frame)
	if not rig.is_playing():
		failures.append("a missing clip stopped playback instead of freezing")


func _pilot_parts() -> Array:
	return [
		_part("Group 1", _frames({"idle": {"count": 12, "fps": 10.0}, "hurt": {"count": 4, "fps": 10.0}})),
		_part("Arms", _frames({
			"idle": {"count": 12, "fps": 10.0},
			"hurt": {"count": 4, "fps": 10.0},
			"idle_tuck": {"count": 12, "fps": 10.0},
			"idle_scratch": {"count": 24, "fps": 10.0},
		})),
		_part("Wings", _frames({
			"idle": {"count": 12, "fps": 10.0},
			"hurt": {"count": 4, "fps": 10.0},
			"idle_flap": {"count": 12, "fps": 10.0},
		})),
	]


func _variation(name: String, part: String, clip: String, extra: Dictionary = {}) -> Dictionary:
	var variation := {
		"name": name,
		"tracks": [{"part": part, "clip": clip}],
		"every_loops": 5,
	}
	variation.merge(extra, true)
	return variation


func _firing_loops(rig: MobRig, part: AnimatedSprite2D, clip: StringName, seconds: float) -> Array[int]:
	var loops: Array[int] = []
	var was_active := false
	var elapsed := 0.0
	while elapsed < seconds - 0.0001:
		rig.advance(0.1)
		elapsed += 0.1
		var active := part.animation == clip
		if active and not was_active:
			loops.append(int(rig._clock / 1.2))
		was_active = active
	return loops


func _check_cadence(failures: Array[String]) -> void:
	var parts := _pilot_parts()
	var rig := _make_rig(parts, [_variation("hair_tuck", "Arms", "idle_tuck", {"every_loops": 5})], 1)
	var torso: AnimatedSprite2D = parts[0]
	var arms: AnimatedSprite2D = parts[1]

	var first := -1
	var second := -1
	var torso_left_idle := false
	var was_active := false
	var elapsed := 0.0
	while elapsed < 18.0:
		rig.advance(0.1)
		elapsed += 0.1
		if torso.animation != &"idle":
			torso_left_idle = true
		var active := arms.animation == &"idle_tuck"
		if active and not was_active:
			var loop := int(rig._clock / 1.2)
			if first < 0:
				first = loop
			elif second < 0:
				second = loop
		was_active = active

	if first < 0:
		failures.append("a five-loop cadence never fired")
		return
	if first > 9:
		failures.append("the first firing landed at loop %d, past the ten-loop bound" % first)
	if torso_left_idle:
		failures.append("the torso left idle while the arms played a variation")
	if second < 0:
		failures.append("the variation only fired once in eighteen seconds")
	elif second - first != 5:
		failures.append("strict cadence drifted: firings at loops %d and %d" % [first, second])


func _check_jitter(failures: Array[String]) -> void:
	var parts := _pilot_parts()
	var rig := _make_rig(parts, [
		_variation("hair_tuck", "Arms", "idle_tuck", {"every_loops": 5, "jitter_loops": 1}),
	], 1)
	var arms: AnimatedSprite2D = parts[1]
	var loops := _firing_loops(rig, arms, &"idle_tuck", 18.0)
	if loops.size() < 2:
		failures.append("a jittered cadence fired fewer than twice in eighteen seconds")
		return
	var gap: int = loops[1] - loops[0]
	if gap < 4 or gap > 6:
		failures.append("jitter_loops = 1 produced a gap of %d loops" % gap)


func _check_disjoint_overlap(failures: Array[String]) -> void:
	var parts := _pilot_parts()
	var rig := _make_rig(parts, [
		_variation("tuck", "Arms", "idle_tuck", {"every_loops": 1}),
		_variation("flap", "Wings", "idle_flap", {"every_loops": 1, "phase_frames": 6}),
	], 1)
	var arms: AnimatedSprite2D = parts[1]
	var wings: AnimatedSprite2D = parts[2]

	var overlapped_loop := -1
	var elapsed := 0.0
	while elapsed < 12.0:
		rig.advance(0.1)
		elapsed += 0.1
		if arms.animation == &"idle_tuck" and wings.animation == &"idle_flap":
			overlapped_loop = int(rig._clock / 1.2)
			break
	if overlapped_loop < 0:
		failures.append("two variations on disjoint parts never overlapped")


func _check_busy_part_is_skipped(failures: Array[String]) -> void:
	var parts := _pilot_parts()
	var rig := _make_rig(parts, [
		_variation("tuck", "Arms", "idle_scratch", {"every_loops": 1, "cooldown_loops": 999}),
		_variation("second", "Arms", "idle_tuck", {"every_loops": 1, "phase_frames": 6}),
	], 1)
	var arms: AnimatedSprite2D = parts[1]

	_advance_to(rig, 2.5)
	if arms.animation != &"idle_scratch":
		failures.append("the long variation did not stay active past the loop boundary (got %s)" % arms.animation)
	if rig._scheduler._next_due[1] != 1:
		failures.append("a busy part consumed the skipped cadence (next_due=%d)" % rig._scheduler._next_due[1])

	var fired := false
	var elapsed := 2.5
	while elapsed < 6.0:
		rig.advance(0.1)
		elapsed += 0.1
		if arms.animation == &"idle_tuck":
			fired = true
			break
	if not fired:
		failures.append("a variation skipped for a busy part never fired once the part freed")


func _check_state_change_cancels_variation(failures: Array[String]) -> void:
	var parts := _pilot_parts()
	var rig := _make_rig(parts, [_variation("hair_tuck", "Arms", "idle_tuck", {"every_loops": 5})], 1)
	var arms: AnimatedSprite2D = parts[1]

	var elapsed := 0.0
	while elapsed < 18.0:
		rig.advance(0.1)
		elapsed += 0.1
		if arms.animation == &"idle_tuck":
			break
	if arms.animation != &"idle_tuck":
		failures.append("no variation ran, so the cancel path could not be checked")
		return

	rig.play(&"hurt")
	if not rig._overrides.is_empty():
		failures.append("play() did not clear the active variation override")
	if arms.animation != &"hurt":
		failures.append("play(hurt) did not move the arms onto the new clip (got %s)" % arms.animation)

	rig.play(&"idle")
	if arms.animation != &"idle":
		failures.append("returning to idle did not restore the base clip (got %s)" % arms.animation)

	var rearmed := false
	elapsed = 0.0
	while elapsed < 18.0:
		rig.advance(0.1)
		elapsed += 0.1
		if arms.animation == &"idle_tuck":
			rearmed = true
			break
	if not rearmed:
		failures.append("the cadence did not re-arm after a state change")


func _check_determinism(failures: Array[String]) -> void:
	var first := _pilot_parts()
	var second := _pilot_parts()
	var third := _pilot_parts()
	var variations := [_variation("hair_tuck", "Arms", "idle_tuck", {"every_loops": 5, "jitter_loops": 1})]
	var rig_a := _make_rig(first, variations, 42)
	var rig_b := _make_rig(second, variations, 42)
	var rig_c := _make_rig(third, variations, 7)

	var loops_a := _firing_loops(rig_a, first[1], &"idle_tuck", 18.0)
	var loops_b := _firing_loops(rig_b, second[1], &"idle_tuck", 18.0)
	var loops_c := _firing_loops(rig_c, third[1], &"idle_tuck", 18.0)

	if loops_a.is_empty():
		failures.append("the determinism check never fired a variation")
		return
	if loops_a != loops_b:
		failures.append("the same seed produced different firings: %s vs %s" % [loops_a, loops_b])
	if loops_a == loops_c:
		failures.append("two seeds produced identical firings: %s" % loops_a)
