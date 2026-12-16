extends SceneTree

# Verifies the MobCreator "Layered parts" backend from the editor side: a layered
# spec round-trips through the part/variation row collectors, visibility follows
# the animation mode, and the pure frame-validation rules reject bad part sets.
# It deliberately stops before create_scene() so the test never writes mob
# output into res://. See design_docs/mobcreator-layered-idle-variations.md.

const EDITOR_SCENE_PATH := "res://addons/mobcreator/ui/editor/editor.tscn"
const PANEL_PATH := "."
const PASS_MARKER := "MOBCREATOR_LAYERED_IDLE_PASS"
const FAIL_MARKER := "MOBCREATOR_LAYERED_IDLE_FAIL"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	var packed := load(EDITOR_SCENE_PATH) as PackedScene
	if packed == null:
		failures.append("MobCreator editor scene did not load")
		_finish(failures)
		return

	var base_control := EditorInterface.get_base_control()
	var editor_ui := packed.instantiate()
	base_control.add_child(editor_ui)
	await base_control.get_tree().process_frame
	await base_control.get_tree().process_frame

	var panel := editor_ui.get_node_or_null(PANEL_PATH)
	if panel == null:
		failures.append("MobCreator controller panel is missing at " + PANEL_PATH)
		_finish(failures)
		return

	_check_layered_spec_round_trip(panel, failures)
	_check_validation_rules(panel, failures)

	_finish(failures)


func _check_layered_spec_round_trip(panel: Node, failures: Array[String]) -> void:
	var spec := {
		"name": "Layered Spec Goblin",
		"visual_mode": "layered",
		"parts": [
			{
				"name": "Group 1",
				"sprite_path": "res://parts/group_1.png",
				"json_path": "res://parts/group_1.json",
				"offset": [0, 0]
			},
			{
				"name": "Arms",
				"sprite_path": "res://parts/arms.png",
				"json_path": "res://parts/arms.json",
				"offset": [4, -2]
			}
		],
		"variations": [
			{
				"name": "hair_tuck",
				"tracks": [{"part": "Arms", "clip": "idle_tuck"}],
				"every_loops": 5,
				"jitter_loops": 1,
				"phase_frames": 2,
				"weight": 2.5,
				"cooldown_loops": 3
			}
		]
	}

	var apply_error: String = panel.call("apply_mob_spec", spec)
	if not apply_error.is_empty():
		failures.append("Valid layered spec was rejected: " + apply_error)
		return

	var parts: Array = panel.call("_collect_layered_parts")
	if parts.size() != 2:
		failures.append("Layered spec applied %d parts instead of 2" % parts.size())
		return
	if parts[0].get("name", "") != "Group 1" or parts[1].get("name", "") != "Arms":
		failures.append("Layered part names did not round-trip: %s" % str(parts))
	if parts[0].get("sprite_path", "") != "res://parts/group_1.png":
		failures.append("Layered part sprite path did not round-trip: %s" % parts[0].get("sprite_path"))
	if parts[0].get("json_path", "") != "res://parts/group_1.json":
		failures.append("Layered part JSON path did not round-trip: %s" % parts[0].get("json_path"))
	var offset: Array = parts[1].get("offset", [])
	if offset.size() != 2 or int(offset[0]) != 4 or int(offset[1]) != -2:
		failures.append("Layered part offset did not round-trip: %s" % str(offset))

	var variations: Array = panel.call("_collect_layered_variations")
	if variations.size() != 1:
		failures.append("Layered spec applied %d variations instead of 1" % variations.size())
		return
	var variation: Dictionary = variations[0]
	if variation.get("name", "") != "hair_tuck":
		failures.append("Variation name did not round-trip: %s" % variation.get("name"))
	var tracks: Array = variation.get("tracks", [])
	if tracks.size() != 1 or tracks[0].get("part", "") != "Arms" or tracks[0].get("clip", "") != "idle_tuck":
		failures.append("Variation tracks did not round-trip: %s" % str(tracks))
	if int(variation.get("every_loops", 0)) != 5:
		failures.append("Variation every_loops did not round-trip: %s" % variation.get("every_loops"))
	if int(variation.get("jitter_loops", -1)) != 1:
		failures.append("Variation jitter_loops did not round-trip: %s" % variation.get("jitter_loops"))
	if int(variation.get("phase_frames", -1)) != 2:
		failures.append("Variation phase_frames did not round-trip: %s" % variation.get("phase_frames"))
	if not is_equal_approx(float(variation.get("weight", 0.0)), 2.5):
		failures.append("Variation weight did not round-trip: %s" % variation.get("weight"))
	if int(variation.get("cooldown_loops", -1)) != 3:
		failures.append("Variation cooldown_loops did not round-trip: %s" % variation.get("cooldown_loops"))

	var layered_container := panel.get("layered_container") as VBoxContainer
	if layered_container == null:
		failures.append("Layered container was not created")
	elif not layered_container.visible:
		failures.append("Layered container is hidden for a layered spec")

	for row_name in ["SpritePathHBox", "SpriteJsonHBox", "DirectionModeHBox"]:
		var row := panel.get_node_or_null("%" + row_name) as Control
		if row == null:
			failures.append("Single-sprite row %s is missing" % row_name)
		elif row.visible:
			failures.append("Single-sprite row %s stayed visible in layered mode" % row_name)


func _check_validation_rules(panel: Node, failures: Array[String]) -> void:
	var frames_by_part := {
		"Group 1": _frames({"idle": {"count": 12, "fps": 10.0}, "run": {"count": 8, "fps": 10.0}}),
		"Arms": _frames({"idle": {"count": 12, "fps": 10.0}, "idle_tuck": {"count": 12, "fps": 10.0}}),
	}
	var parts: Array[Dictionary] = [
		{"name": "Group 1", "sprite_path": "", "json_path": "", "offset": [0, 0]},
		{"name": "Arms", "sprite_path": "", "json_path": "", "offset": [0, 0]},
	]
	var variations: Array[Dictionary] = [
		{
			"name": "hair_tuck",
			"tracks": [{"part": "Arms", "clip": "idle_tuck"}],
			"every_loops": 5,
			"jitter_loops": 0,
			"phase_frames": 0,
			"weight": 1.0,
			"cooldown_loops": 0
		}
	]

	var valid_result := _validate(panel, parts, variations, frames_by_part)
	if not valid_result.is_empty():
		failures.append("Valid layered frames were rejected: " + valid_result)

	var mismatched := frames_by_part.duplicate()
	mismatched["Arms"] = _frames({"idle": {"count": 11, "fps": 10.0}, "idle_tuck": {"count": 12, "fps": 10.0}})
	_expect_error(panel, parts, variations, mismatched, "mismatched idle counts", failures)

	var duplicate_parts: Array[Dictionary] = [parts[0], parts[0]]
	_expect_error(panel, duplicate_parts, [], frames_by_part, "duplicate part names", failures)

	var unknown_part: Array[Dictionary] = [
		{
			"name": "hair_tuck",
			"tracks": [{"part": "Wings", "clip": "idle_tuck"}],
			"every_loops": 5
		}
	]
	_expect_error(panel, parts, unknown_part, frames_by_part, "unknown track part", failures)

	var unknown_clip: Array[Dictionary] = [
		{
			"name": "hair_tuck",
			"tracks": [{"part": "Arms", "clip": "idle_yawn"}],
			"every_loops": 5
		}
	]
	_expect_error(panel, parts, unknown_clip, frames_by_part, "unknown track clip", failures)

	var zero_cadence: Array[Dictionary] = [
		{
			"name": "hair_tuck",
			"tracks": [{"part": "Arms", "clip": "idle_tuck"}],
			"every_loops": 0
		}
	]
	_expect_error(panel, parts, zero_cadence, frames_by_part, "every_loops of 0", failures)

	var clamped: Array[Dictionary] = [
		{
			"name": "hair_tuck",
			"tracks": [{"part": "Arms", "clip": "idle_tuck"}],
			"every_loops": 5,
			"phase_frames": 12
		}
	]
	var clamp_result := _validate(panel, parts, clamped, frames_by_part)
	if not clamp_result.is_empty():
		failures.append("phase_frames past the idle length was rejected: " + clamp_result)
	elif int(clamped[0].get("phase_frames", -1)) != 0:
		failures.append("phase_frames past the idle length was not clamped: %s" % clamped[0].get("phase_frames"))


func _expect_error(
	panel: Node,
	parts: Array[Dictionary],
	variations: Array[Dictionary],
	frames_by_part: Dictionary,
	label: String,
	failures: Array[String]
) -> void:
	if _validate(panel, parts, variations, frames_by_part).is_empty():
		failures.append("Layered validation accepted " + label)


func _validate(
	panel: Node,
	parts: Array[Dictionary],
	variations: Array[Dictionary],
	frames_by_part: Dictionary
) -> String:
	return str(panel.call("_validate_layered_frames", parts, variations, frames_by_part))


func _frames(clips: Dictionary) -> SpriteFrames:
	var frames := SpriteFrames.new()
	for clip_name in clips:
		var clip: Dictionary = clips[clip_name]
		var count := int(clip.get("count", 1))
		frames.add_animation(clip_name)
		frames.set_animation_speed(clip_name, float(clip.get("fps", 10.0)))
		frames.set_animation_loop(clip_name, bool(clip.get("loop", true)))
		for _index in range(count):
			frames.add_frame(clip_name, PlaceholderTexture2D.new())
	return frames


func _finish(failures: Array[String]) -> void:
	var base_control := EditorInterface.get_base_control()
	if failures.is_empty():
		print(PASS_MARKER + ": layered parts editor surface verified")
		base_control.get_tree().quit(0)
	else:
		for failure in failures:
			push_error(FAIL_MARKER + ": " + failure)
		base_control.get_tree().quit(1)
