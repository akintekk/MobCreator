extends SceneTree

# Verifies that a JSON-shaped mob spec drives the MobCreator panel widgets the
# same way the "Create Mob" form does. It deliberately stops before
# create_scene() so the test never writes mob output into res://.

const EDITOR_SCENE_PATH := "res://addons/mobcreator/ui/editor/editor.tscn"
const PANEL_PATH := "."
const BLACKBOARD_TOOLTIPS_SCRIPT := preload("res://addons/mobcreator/ui/editor/blackboard_tooltips.gd")
const DEFAULT_PROFILE_PATH := "res://addons/mobcreator/runtime/projectiles/basic_bolt.tres"
const PROJECTILE_SHEET_PATH := "user://mobcreator_mob_spec_sheet.png"
const PASS_MARKER := "MOBCREATOR_MOB_SPEC_EDITOR_PASS"
const FAIL_MARKER := "MOBCREATOR_MOB_SPEC_EDITOR_FAIL"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	_write_synthetic_sheet()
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

	_check_stats_presets(panel, failures)
	_check_collision_icons(panel, failures)
	_check_valid_spec(panel, failures)
	_check_preset_switch_clears_blackboard(panel, failures)
	_check_editor_tooltips(editor_ui, panel, failures)
	_check_ranged_kiter_tree(panel, failures)
	_check_projectile_profile_spec(panel, failures)
	_check_excluded_specs(panel, failures)
	_check_invalid_specs(panel, failures)

	_finish(failures)


func _write_synthetic_sheet() -> void:
	var image := Image.create(70, 10, false, Image.FORMAT_RGBA8)
	image.save_png(ProjectSettings.globalize_path(PROJECTILE_SHEET_PATH))


func _check_stats_presets(panel: Node, failures: Array[String]) -> void:
	var easy := panel.get_node_or_null("%EasyStatsButton") as Button
	var medium := panel.get_node_or_null("%MediumStatsButton") as Button
	var hard := panel.get_node_or_null("%HardStatsButton") as Button
	var custom := panel.get_node_or_null("%CustomStatsButton") as Button
	if easy == null or medium == null or hard == null or custom == null:
		failures.append("Quick Setup stats buttons are missing")
		return
	if not custom.disabled:
		failures.append("Custom stats button should be disabled")
	if not custom.button_pressed or easy.button_pressed or medium.button_pressed or hard.button_pressed:
		failures.append("Quick Setup should start on Custom")

	easy.pressed.emit()
	_expect_stats(panel, failures, "Easy", 100.0, 14.0, 10.0)
	if not easy.button_pressed:
		failures.append("Easy button is not pressed after applying Easy")

	var health := _stat_spin(panel, "BaseMaxHealthEdit")
	if health != null:
		health.value = 321.0
	if health == null or health.value != 321.0:
		failures.append("Manual max_health edit did not reach the spinbox")
	if not custom.button_pressed or easy.button_pressed:
		failures.append("Manual stat edit did not switch the display to Custom")

	medium.pressed.emit()
	_expect_stats(panel, failures, "Medium", 150.0, 17.0, 14.0)
	if not medium.button_pressed:
		failures.append("Medium button is not pressed after applying Medium")

	hard.pressed.emit()
	_expect_stats(panel, failures, "Hard", 200.0, 24.0, 21.0)
	if not hard.button_pressed:
		failures.append("Hard button is not pressed after applying Hard")

	var apply_error: String = panel.call("apply_mob_spec", {
		"name": "Preset Hard",
		"stats_preset": "Hard",
	})
	if not apply_error.is_empty():
		failures.append("Hard preset spec was rejected: " + apply_error)
	else:
		_expect_stats(panel, failures, "Hard spec", 200.0, 24.0, 21.0)
		if not hard.button_pressed:
			failures.append("Hard preset spec did not select the Hard button")

	apply_error = panel.call("apply_mob_spec", {
		"name": "Preset Override",
		"stats_preset": "Easy",
		"stats": {"max_health": 60},
	})
	if not apply_error.is_empty():
		failures.append("Preset override spec was rejected: " + apply_error)
	else:
		_expect_stats(panel, failures, "Preset override", 60.0, 14.0, 10.0)
		if not custom.button_pressed:
			failures.append("A stats override did not switch the display to Custom")

	var before := _stats_snapshot(panel)
	apply_error = panel.call("apply_mob_spec", {
		"name": "Preset Invalid",
		"stats_preset": "Nightmare",
	})
	if apply_error.is_empty():
		failures.append("Unknown stats preset was accepted")
	elif not apply_error.contains("Nightmare"):
		failures.append("Unknown stats preset error does not name the preset: " + apply_error)
	if _stats_snapshot(panel) != before:
		failures.append("Unknown stats preset changed the spinboxes")

	var script: Script = panel.get_script()
	var constants: Dictionary = script.get_script_constant_map() if script != null else {}
	var presets: Dictionary = constants.get("STATS_PRESETS", {})
	var expected := {
		"Easy": {"max_health": 100.0, "defence": 0.0, "attack": 14.0, "dexterity": 0.0,
			"max_mana": 0.0, "mana_regeneration": 0.0, "xp_drop": 10.0},
		"Medium": {"max_health": 150.0, "defence": 0.0, "attack": 17.0, "dexterity": 0.0,
			"max_mana": 0.0, "mana_regeneration": 0.0, "xp_drop": 14.0},
		"Hard": {"max_health": 200.0, "defence": 0.0, "attack": 24.0, "dexterity": 0.0,
			"max_mana": 0.0, "mana_regeneration": 0.0, "xp_drop": 21.0},
	}
	for preset_name: String in expected:
		var preset: Dictionary = presets.get(preset_name, {})
		for field: String in expected[preset_name]:
			if not is_equal_approx(float(preset.get(field, -1.0)), float(expected[preset_name][field])):
				failures.append("%s preset %s is %s, expected %s" % [
					preset_name, field, preset.get(field, "<missing>"), expected[preset_name][field]])


func _stat_spin(panel: Node, unique_name: String) -> SpinBox:
	return panel.get_node_or_null("%" + unique_name) as SpinBox


func _expect_stats(panel: Node, failures: Array[String], label: String,
		health: float, attack: float, xp: float) -> void:
	var expected := {
		"BaseMaxHealthEdit": health,
		"BaseDefenceEdit": 0.0,
		"BaseAttackEdit": attack,
		"BaseDexterityEdit": 0.0,
		"BaseMaxManaEdit": 0.0,
		"ManaRegenerationEdit": 0.0,
		"BaseXpDropEdit": xp,
	}
	for node_name: String in expected:
		var spin := _stat_spin(panel, node_name)
		if spin == null:
			failures.append("%s: %s is missing" % [label, node_name])
		elif not is_equal_approx(spin.value, float(expected[node_name])):
			failures.append("%s: %s is %s, expected %s" % [
				label, node_name, spin.value, expected[node_name]])


func _stats_snapshot(panel: Node) -> Array[float]:
	var values: Array[float] = []
	for node_name in [
		"BaseMaxHealthEdit", "BaseDefenceEdit", "BaseAttackEdit", "BaseDexterityEdit",
		"BaseMaxManaEdit", "ManaRegenerationEdit", "BaseXpDropEdit",
	]:
		var spin := _stat_spin(panel, node_name)
		values.append(spin.value if spin != null else -1.0)
	return values


func _check_collision_icons(panel: Node, failures: Array[String]) -> void:
	var layers := panel.get_node_or_null("%CollisionLayersIcon") as TextureRect
	var masks := panel.get_node_or_null("%CollisionMasksIcon") as TextureRect
	if layers == null or masks == null:
		failures.append("Collision icon TextureRects are missing")
		return
	var layers_texture := layers.texture as DPITexture
	var masks_texture := masks.texture as DPITexture
	if layers_texture == null or masks_texture == null:
		failures.append("Collision icons are not DPITexture resources")
		return
	if layers.texture == masks.texture:
		failures.append("Collision layers and masks share one icon texture")
	if "lucide-layers" not in layers_texture.get_source():
		failures.append("Collision layers icon source is not the Lucide layers glyph")
	if "lucide-book-copy" not in masks_texture.get_source():
		failures.append("Collision masks icon source is not the Lucide book-copy glyph")
	if "currentColor" in layers_texture.get_source() or "currentColor" in masks_texture.get_source():
		failures.append("Collision icon source still uses unsupported currentColor")

	var expected_tint := Color(0.8, 0.8, 0.8, 0.85)
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme != null and editor_theme.has_color("icon_normal_color", "Button"):
		expected_tint = editor_theme.get_color("icon_normal_color", "Button")
	if not layers.self_modulate.is_equal_approx(expected_tint):
		failures.append("Collision layers icon tint does not match the editor theme")
	if not masks.self_modulate.is_equal_approx(expected_tint):
		failures.append("Collision masks icon tint does not match the editor theme")


func _check_valid_spec(panel: Node, failures: Array[String]) -> void:
	var spec := {
		"name": "Spec Goblin",
		"mob_type": "humanoid",
		"faction": "goblins",
		"stats": {"max_health": 60, "attack": 8, "xp_drop": 15},
		"movement_preset": "Patrol",
		"combat_preset": "Melee Rushdown",
		"animation_mode": "AnimationTree",
		"collision_layers": 4,
		"collision_masks": 1,
		"blackboard": {
			"movement": {"aggro_range": 250.0, "waypoint_count": 3, "spec_flag": true},
			"combat": {"attack_range": 46.0, "attack_cooldown": 1.4}
		},
		"animations": [
			{"name": "dash", "directional": false, "advance": "", "transitions_from": "idle", "transitions_to": "run"}
		]
	}

	var apply_error: String = panel.call("apply_mob_spec", spec)
	if not apply_error.is_empty():
		failures.append("Valid spec was rejected: " + apply_error)
		return

	var name_edit := panel.get_node_or_null("%MobNameEdit") as LineEdit
	if name_edit == null or name_edit.text != "Spec Goblin":
		failures.append("Spec name did not reach the name field")

	var movement: Dictionary = panel.call("_collect_blackboard_values", "movement")
	if movement.get("aggro_range", 0.0) != 250.0:
		failures.append("Movement override aggro_range was not applied: %s" % movement.get("aggro_range"))
	if int(movement.get("waypoint_count", 0)) != 3:
		failures.append("Movement override waypoint_count was not applied: %s" % movement.get("waypoint_count"))
	if movement.get("spec_flag", false) != true:
		failures.append("Unknown movement key was not added as a custom key")
	if movement.get("patrol_radius", 0.0) != 200.0:
		failures.append("Preset default patrol_radius was lost")

	var combat: Dictionary = panel.call("_collect_blackboard_values", "combat")
	if combat.get("attack_range", 0.0) != 46.0:
		failures.append("Combat override attack_range was not applied: %s" % combat.get("attack_range"))
	if combat.get("attack_cooldown", 0.0) != 1.4:
		failures.append("Combat override attack_cooldown was not applied: %s" % combat.get("attack_cooldown"))
	if combat.get("melee_windup", 0.0) != 0.18:
		failures.append("Preset default melee_windup was lost")

	if int(panel.call("get_collision_layers")) != 4:
		failures.append("Collision layers override was not applied")
	if int(panel.call("get_collision_masks")) != 1:
		failures.append("Collision masks override was not applied")

	var anim_mode_edit := panel.get_node_or_null("%AnimModeEdit") as OptionButton
	if anim_mode_edit == null or anim_mode_edit.get_item_text(anim_mode_edit.selected) != "AnimationTree":
		failures.append("Animation mode override was not applied")

	var queue: Array = panel.call("_collect_animation_queue")
	if queue.size() != 1 or queue[0].get("name", "") != "dash":
		failures.append("Animation queue entry was not applied: %s" % str(queue))


func _check_preset_switch_clears_blackboard(panel: Node, failures: Array[String]) -> void:
	var apply_error: String = panel.call("apply_mob_spec", {
		"name": "Spec Goblin",
		"movement_preset": "Flee",
		"combat_preset": "Turret"
	})
	if not apply_error.is_empty():
		failures.append("Preset-switch spec was rejected: " + apply_error)
		return

	var movement: Dictionary = panel.call("_collect_blackboard_values", "movement")
	if not movement.has("flee_distance"):
		failures.append("Switching movement preset did not rebuild the blackboard rows")
	if movement.has("waypoint_count") or movement.has("spec_flag"):
		failures.append("Stale movement rows survived a preset switch: %s" % str(movement.keys()))
	if movement.get("aggro_range", 0.0) != 200.0:
		failures.append("Shared movement key did not return to its preset default: %s" % movement.get("aggro_range"))

	var combat: Dictionary = panel.call("_collect_blackboard_values", "combat")
	if not combat.has("fire_rate") or combat.has("attack_cooldown"):
		failures.append("Stale combat rows survived a preset switch: %s" % str(combat.keys()))

	var queue: Array = panel.call("_collect_animation_queue")
	if not queue.is_empty():
		failures.append("Animation queue was not cleared before reapplying a spec")


func _check_editor_tooltips(editor_ui: Node, panel: Node, failures: Array[String]) -> void:
	var script: Script = panel.get_script()
	var constants: Dictionary = script.get_script_constant_map() if script != null else {}
	for key in _blackboard_keys(constants):
		if BLACKBOARD_TOOLTIPS_SCRIPT.text_for(key).is_empty():
			failures.append("Blackboard key %s has no tooltip text" % key)

	var container := editor_ui.find_child("BlackboardConfigContainer", true, false)
	if container == null:
		failures.append("Blackboard config container is missing")
	else:
		for row in container.get_children():
			if row.get_child_count() == 0 or not (row.get_child(0) is Label):
				failures.append("Blackboard row %s does not start with a label" % row.name)
				continue
			var row_label := row.get_child(0) as Label
			if row_label.tooltip_text.is_empty():
				failures.append("Blackboard row %s has no tooltip" % row_label.text)
			if row_label.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				failures.append("Blackboard row %s tooltip is unreachable" % row_label.text)
			_check_tooltip_render(row_label, failures)

	for label_path in [
		"TabContainer/CreateMobTab/ScrollContainer/Other/CollisionLayersHBox/CollisionLayersLabel",
		"TabContainer/CreateMobTab/ScrollContainer/Other/CollisionMasksHBox/CollisionMasksLabel",
	]:
		var label := editor_ui.get_node_or_null(label_path) as Label
		if label == null:
			failures.append("Collision label is missing at " + label_path)
			continue
		if label.tooltip_text.is_empty():
			failures.append("Collision label %s has no tooltip" % label_path)
		if label.mouse_filter != Control.MOUSE_FILTER_PASS:
			failures.append("Collision label %s must use MOUSE_FILTER_PASS" % label_path)
		_check_tooltip_render(label, failures)


func _check_tooltip_render(label: Label, failures: Array[String]) -> void:
	var tooltip: Object = label.call("_make_custom_tooltip", label.tooltip_text)
	if not (tooltip is RichTextLabel):
		failures.append("%s tooltip is not a rich-text control" % label.text)
		return
	var rich := tooltip as RichTextLabel
	if rich.get_parsed_text() != label.tooltip_text:
		failures.append("%s tooltip lost copy while rendering" % label.text)
	var script: Script = label.get_script()
	var constants: Dictionary = script.get_script_constant_map() if script != null else {}
	if constants.has("DEFINITION_FONT") or constants.has("EXAMPLE_FONT"):
		failures.append("%s tooltip script still defines custom fonts" % label.text)
	rich.free()


func _blackboard_keys(constants: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for preset_name: String in constants.get("MOVEMENT_PRESETS", {}):
		for key: String in constants["MOVEMENT_PRESETS"][preset_name]:
			keys.append(key)
	for preset_name: String in constants.get("COMBAT_PRESETS", {}):
		for key: String in constants["COMBAT_PRESETS"][preset_name]:
			keys.append(key)
	for key: String in constants.get("MOVEMENT_COMMON_KEYS", {}):
		keys.append(key)
	return keys


func _check_ranged_kiter_tree(panel: Node, failures: Array[String]) -> void:
	var apply_error: String = panel.call("apply_mob_spec", {
		"name": "Kite Goblin",
		"movement_preset": "Patrol",
		"combat_preset": "Ranged Kiter"
	})
	if not apply_error.is_empty():
		failures.append("Ranged Kiter spec was rejected: " + apply_error)
		return

	var tree = panel.call("_build_beehave_tree")
	if tree == null:
		failures.append("Ranged Kiter tree was not built")
		return
	var selector = tree.get_child(0) if tree.get_child_count() > 0 else null
	_expect_children(failures, selector,
		["CombatSequence", "KiteSequence", "MovementSequence", "IdleSequence"],
		"Ranged Kiter selector")
	var combat = selector.get_node_or_null("CombatSequence") if selector != null else null
	_expect_children(failures, combat,
		["has_target", "is_in_ranged_attack_range", "ranged_attack"],
		"Ranged Kiter combat sequence")
	var kite = selector.get_node_or_null("KiteSequence") if selector != null else null
	_expect_children(failures, kite, ["has_target", "kite_move"], "Ranged Kiter kite sequence")
	if combat != null and kite != null and combat.get_child_count() > 0 and kite.get_child_count() > 0:
		if combat.get_child(0).get_instance_id() == kite.get_child(0).get_instance_id():
			failures.append("Ranged Kiter shares one has_target node between sequences")
	tree.free()

	apply_error = panel.call("apply_mob_spec", {
		"name": "Turret Goblin",
		"movement_preset": "Patrol",
		"combat_preset": "Turret"
	})
	if not apply_error.is_empty():
		failures.append("Turret spec was rejected: " + apply_error)
		return

	tree = panel.call("_build_beehave_tree")
	if tree == null:
		failures.append("Turret tree was not built")
		return
	selector = tree.get_child(0) if tree.get_child_count() > 0 else null
	_expect_children(failures, selector,
		["CombatSequence", "MovementSequence", "IdleSequence"],
		"Turret selector")
	combat = selector.get_node_or_null("CombatSequence") if selector != null else null
	_expect_children(failures, combat,
		["has_target", "is_in_ranged_attack_range", "ranged_attack"],
		"Turret combat sequence")
	if selector != null and selector.get_node_or_null("KiteSequence") != null:
		failures.append("Turret should not get a KiteSequence")
	tree.free()


func _expect_children(failures: Array[String], node: Node, expected: Array, label: String) -> void:
	if node == null:
		failures.append(label + " is missing")
		return
	var names: Array[String] = []
	for child in node.get_children():
		names.append(String(child.name))
	if names.size() != expected.size():
		failures.append("%s has %s, expected %s" % [label, str(names), str(expected)])
		return
	for index in range(expected.size()):
		if names[index] != String(expected[index]):
			failures.append("%s has %s, expected %s" % [label, str(names), str(expected)])
			return


func _check_projectile_profile_spec(panel: Node, failures: Array[String]) -> void:
	var apply_error: String = panel.call("apply_mob_spec", {
		"name": "Kite Goblin",
		"movement_preset": "Patrol",
		"combat_preset": "Ranged Kiter",
		"projectile_profile_path": DEFAULT_PROFILE_PATH,
		"projectile_sheet_path": PROJECTILE_SHEET_PATH,
		"projectile_frames": 7,
		"projectile_fps": 12
	})
	if not apply_error.is_empty():
		failures.append("Profile spec was rejected: " + apply_error)
		return

	var path_edit := panel.get_node_or_null("%ProjectileProfilePathEdit") as LineEdit
	if path_edit == null or path_edit.text != DEFAULT_PROFILE_PATH:
		failures.append("Projectile profile path did not reach the field")

	var sheet_edit := panel.get_node_or_null("%ProjectileSheetPathEdit") as LineEdit
	if sheet_edit == null or sheet_edit.text != PROJECTILE_SHEET_PATH:
		failures.append("Projectile sheet path did not reach the field")
	var frames_spin := panel.get_node_or_null("%ProjectileFramesSpin") as SpinBox
	if frames_spin == null or int(frames_spin.value) != 7:
		failures.append("Projectile frame count did not reach the field")
	var fps_spin := panel.get_node_or_null("%ProjectileFpsSpin") as SpinBox
	if fps_spin == null or int(fps_spin.value) != 12:
		failures.append("Projectile fps did not reach the field")

	var no_parts: Array[Dictionary] = []
	var no_variations: Array[Dictionary] = []
	var entry: Dictionary = panel.call("_build_mobs_db_entry", {}, {}, null, false, no_parts, no_variations,
		DEFAULT_PROFILE_PATH, PROJECTILE_SHEET_PATH, 7, 12)
	if entry.get("projectile_profile", "") != DEFAULT_PROFILE_PATH:
		failures.append("mobs_db entry did not carry the projectile profile: %s" % str(entry.get("projectile_profile")))
	if entry.get("projectile_sheet_path", "") != PROJECTILE_SHEET_PATH:
		failures.append("mobs_db entry did not carry the projectile sheet: %s" % str(entry.get("projectile_sheet_path")))
	if int(entry.get("projectile_frames", 0)) != 7:
		failures.append("mobs_db entry did not carry the projectile frames: %s" % str(entry.get("projectile_frames")))
	if int(entry.get("projectile_fps", 0)) != 12:
		failures.append("mobs_db entry did not carry the projectile fps: %s" % str(entry.get("projectile_fps")))

	var empty_entry: Dictionary = panel.call("_build_mobs_db_entry", {}, {}, null, false, no_parts, no_variations)
	if not empty_entry.has("projectile_profile") or empty_entry.get("projectile_profile") != null:
		failures.append("mobs_db entry should carry a null projectile profile when unset")
	if empty_entry.get("projectile_sheet_path", "missing") != "":
		failures.append("mobs_db entry should default the projectile sheet to empty")
	if int(empty_entry.get("projectile_frames", 0)) != 1:
		failures.append("mobs_db entry should default the projectile frames to 1")
	if int(empty_entry.get("projectile_fps", 0)) != 12:
		failures.append("mobs_db entry should default the projectile fps to 12")

	var anim_sprite_script: String = panel.call("_build_script_content", "Kite Goblin", 0)
	if not anim_sprite_script.contains("@export var projectile_profile: MobProjectileProfile"):
		failures.append("AnimationTree script template is missing the projectile profile export")
	var sprite_frames_script: String = panel.call("_build_script_content", "Kite Goblin", 1)
	if not sprite_frames_script.contains("@export var projectile_profile: MobProjectileProfile"):
		failures.append("SpriteFrames script template is missing the projectile profile export")
	for generated_script: String in [anim_sprite_script, sprite_frames_script]:
		if generated_script.contains("combat_alert"):
			failures.append("Generated script template still references combat alerts")


func _check_excluded_specs(panel: Node, failures: Array[String]) -> void:
	var db_path := "res://mobs/mobs_db.json"
	var db_before := FileAccess.get_file_as_string(db_path) if FileAccess.file_exists(db_path) else ""
	var name_edit := panel.get_node_or_null("%MobNameEdit") as LineEdit
	var name_before := name_edit.text if name_edit != null else ""
	var rejected := [
		{"name": "NPC Mob", "kind": "npc"},
		{"name": "Passive NPC", "kind": "passive_npc"},
		{"name": "Other Kind", "kind": "other"},
		{"name": "Top Arch", "defense_archetype": "evasion"},
		{"name": "Explicit None", "blackboard": {"combat": {"defense_archetype": "none"}}},
		{"name": "Npc Payload", "npc_payload": {"id": "NPC-TEST"}},
		{"name": "Narrative Npc", "narrative_npc": "NPC-TEST"},
		{"name": "Npc Top", "npc": {"id": "NPC-TEST"}},
	]
	for spec: Dictionary in rejected:
		var error: String = panel.call("apply_mob_spec", spec)
		if error.is_empty():
			failures.append("Excluded spec was accepted: %s" % str(spec))
		elif name_edit != null and name_edit.text != name_before:
			failures.append("Excluded spec mutated the name field: %s" % str(spec))
	var none_error: String = panel.call("apply_mob_spec", {
		"name": "Explicit None", "defense_archetype": "none"})
	if none_error.is_empty() or not none_error.contains("defense_archetype"):
		failures.append("Explicit defense_archetype none was not reported: " + none_error)
	var valid_error: String = panel.call("apply_mob_spec", {
		"name": "Public Mob", "kind": "mob", "movement_preset": "Patrol", "combat_preset": "Melee Rushdown"})
	if not valid_error.is_empty():
		failures.append("Public mob spec was rejected: " + valid_error)
	else:
		var combat: Dictionary = panel.call("_collect_blackboard_values", "combat")
		if combat.has("defense_archetype"):
			failures.append("Public combat blackboard still injects defense_archetype")
		var no_parts: Array[Dictionary] = []
		var no_variations: Array[Dictionary] = []
		var entry: Dictionary = panel.call("_build_mobs_db_entry", {}, {}, null, false, no_parts, no_variations)
		if entry.has("defense_archetype"):
			failures.append("Public mobs_db entry still injects defense_archetype")
	var db_after := FileAccess.get_file_as_string(db_path) if FileAccess.file_exists(db_path) else ""
	if db_after != db_before:
		failures.append("Excluded specs changed the mobs database output")


func _check_invalid_specs(panel: Node, failures: Array[String]) -> void:
	var missing_name: String = panel.call("apply_mob_spec", {})
	if missing_name.is_empty():
		failures.append("Spec without a name was accepted")

	var unsafe_name: String = panel.call("apply_mob_spec", {"name": "../escape"})
	if unsafe_name.is_empty():
		failures.append("Spec with an unsafe folder name was accepted")


func _finish(failures: Array[String]) -> void:
	var base_control := EditorInterface.get_base_control()
	if failures.is_empty():
		print(PASS_MARKER + ": mob spec application verified")
		base_control.get_tree().quit(0)
	else:
		for failure in failures:
			push_error(FAIL_MARKER + ": " + failure)
		base_control.get_tree().quit(1)
