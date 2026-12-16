extends SceneTree

# Focused headless coverage for the MobCreator projectile authoring helpers.
# The runner prints the pass marker only when every check passes.

const PASS_MARKER := "MOBCREATOR_PROJECTILE_AUTHORING_PASS"
const FAIL_MARKER := "MOBCREATOR_PROJECTILE_AUTHORING_FAIL"

const Authoring := preload("res://addons/mobcreator/ui/editor/mob_projectile_authoring.gd")
const ProfileScript := preload("res://addons/mobcreator/runtime/projectiles/mob_projectile_profile.gd")
const BASIC_PROFILE_PATH := "res://addons/mobcreator/runtime/projectiles/basic_bolt.tres"
const CATALOG_PATH := "res://addons/mobcreator/runtime/projectiles/projectile_visual_catalog.json"
const SHEET_PATH := "user://mobcreator_projectile_sheet.png"
const TEMP_CUSTOM_ROOT := "user://mobcreator_projectile_visuals"
const TEMP_CATALOG_PATH := "user://mobcreator_authoring_catalog.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	_write_synthetic_sheet()
	_test_custom_visual_paths(failures)
	_test_build_strip_sprite_frames(failures)
	_test_sprite_frames_text(failures)
	_test_profile_from_basic_bolt(failures)
	_test_plan_authoring(failures)
	_test_register_custom_visual(failures)
	_test_resolve_visual_id(failures)
	_test_public_catalog(failures)

	if failures.is_empty():
		print(PASS_MARKER)
		quit(0)
		return
	for failure in failures:
		push_error(FAIL_MARKER + ": " + failure)
	print("%s (%d)" % [FAIL_MARKER, failures.size()])
	quit(1)


func _write_synthetic_sheet() -> void:
	var image := Image.create(49, 8, false, Image.FORMAT_RGBA8)
	image.save_png(ProjectSettings.globalize_path(SHEET_PATH))


func _expect(failures: Array[String], condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _image_texture(width: int, height: int) -> ImageTexture:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(image)


func _test_custom_visual_paths(failures: Array[String]) -> void:
	var paths := Authoring.custom_visual_paths("test_mob")
	var folder := Authoring.CUSTOM_ROOT.path_join("test_mob/spritesheet/test_mob/test_mob")
	_expect(failures, Authoring.CUSTOM_ROOT.begins_with("res://addons/mobcreator/"),
		"custom visual root should live inside the public addon")
	_expect(failures, paths.get("pack", "") == "test_mob", "custom_visual_paths pack should be the mob id")
	_expect(failures, paths.get("family", "") == "test_mob", "custom_visual_paths family should be the mob id")
	_expect(failures, paths.get("variant", "") == "test_mob", "custom_visual_paths variant should be the mob id")
	_expect(failures, paths.get("folder", "") == folder, "custom_visual_paths folder should follow the scan layout")
	_expect(failures, paths.get("sheet_path", "") == folder + "/sheet.png",
		"custom_visual_paths sheet should be sheet.png in the folder")
	_expect(failures, paths.get("frames_path", "") == folder + "/sprite_frames.tres",
		"custom_visual_paths frames should be sprite_frames.tres in the folder")


func _test_build_strip_sprite_frames(failures: Array[String]) -> void:
	var frames = Authoring.build_strip_sprite_frames(_image_texture(504, 53), 7, 12.0)
	_expect(failures, frames != null, "build_strip_sprite_frames should build a valid strip")
	if frames == null:
		return
	_expect(failures, frames.get_animation_names() == PackedStringArray(["default"]),
		"the strip should expose only the default animation")
	_expect(failures, frames.get_frame_count(&"default") == 7, "the strip should hold seven frames")
	_expect(failures, frames.get_animation_loop(&"default"), "the default animation should loop")
	_expect(failures, is_equal_approx(frames.get_animation_speed(&"default"), 12.0),
		"the default animation should run at 12 fps")
	var third := frames.get_frame_texture(&"default", 3) as AtlasTexture
	_expect(failures, third != null, "each frame should be an AtlasTexture")
	if third != null:
		_expect(failures, third.region == Rect2(216, 0, 72, 53),
			"frame regions should be 72 x 53 slices in order")
	_expect(failures, Authoring.build_strip_sprite_frames(null, 7, 12.0) == null,
		"a missing texture should not build a strip")
	_expect(failures, Authoring.build_strip_sprite_frames(_image_texture(504, 53), 0, 12.0) == null,
		"a zero frame count should not build a strip")
	_expect(failures, Authoring.build_strip_sprite_frames(_image_texture(500, 53), 7, 12.0) == null,
		"a width that does not divide evenly should not build a strip")


func _test_sprite_frames_text(failures: Array[String]) -> void:
	var text: String = Authoring.sprite_frames_text(SHEET_PATH, 7, 12.0)
	_expect(failures, not text.is_empty(), "sprite_frames_text should write the synthetic sheet")
	_expect(failures, text.count("region = Rect2(") == 7, "sprite_frames_text should write seven regions")
	_expect(failures, text.contains('"name": &"default"'), "sprite_frames_text should name the animation default")
	_expect(failures, text.contains('"speed": 12.0'), "sprite_frames_text should write the fps")
	_expect(failures, text.contains(SHEET_PATH), "sprite_frames_text should reference the sheet")
	_expect(failures, Authoring.sprite_frames_text("res://missing/sheet.png", 7, 12.0) == "",
		"a missing sheet should produce no text")
	_expect(failures, Authoring.sprite_frames_text(SHEET_PATH, 5, 12.0) == "",
		"a non-divisible frame count should produce no text")


func _test_profile_from_basic_bolt(failures: Array[String]) -> void:
	var base = ResourceLoader.load(BASIC_PROFILE_PATH)
	var profile = Authoring.profile_from_basic_bolt("test_mob", "Test Mob", &"")
	_expect(failures, profile != null, "profile_from_basic_bolt should build from basic_bolt")
	if profile == null or base == null:
		return
	_expect(failures, profile is ProfileScript, "the new profile should use the MobProjectileProfile script")
	_expect(failures, profile.display_name == "Test Mob Projectile",
		"the display name should be the mob name plus Projectile")
	_expect(failures, profile.visual_id == MobProjectileProfile.DEFAULT_VISUAL_ID,
		"an empty visual id should fall back to the default")
	_expect(failures, profile.speed == base.speed and profile.radius == base.radius,
		"speed and radius should copy basic_bolt")
	_expect(failures, profile.max_range == base.max_range and profile.lifetime == base.lifetime,
		"range and lifetime should copy basic_bolt")
	_expect(failures, profile.knockback_force == base.knockback_force
		and profile.spawn_offset == base.spawn_offset, "motion values should copy basic_bolt")
	_expect(failures, profile.fallback_color.is_equal_approx(base.fallback_color),
		"the fallback color should copy basic_bolt")
	_expect(failures, profile.validate()["ok"], "the copied profile should validate")
	var custom = Authoring.profile_from_basic_bolt("test_mob", "Test Mob", &"custom_visual")
	_expect(failures, custom != null and custom.visual_id == &"custom_visual",
		"an explicit visual id should win")


func _test_plan_authoring(failures: Array[String]) -> void:
	var both := Authoring.plan_authoring("test_mob", "Test Mob", "Ranged Kiter", BASIC_PROFILE_PATH, SHEET_PATH, 7, 12.0)
	_expect(failures, not both.get("ok", true), "a profile and a sheet together should be rejected")
	_expect(failures, both.get("message", "") == "Choose either a projectile profile or a projectile sheet, not both.",
		"the both-inputs message should match")

	var melee := Authoring.plan_authoring("test_mob", "Test Mob", "Melee", "", SHEET_PATH, 7, 12.0)
	_expect(failures, melee.get("code", &"") == &"sheet_requires_ranged",
		"a sheet on a non-ranged preset should be rejected")

	var missing := Authoring.plan_authoring("test_mob", "Test Mob", "Ranged Kiter", "", "res://missing/sheet.png", 7, 12.0)
	_expect(failures, missing.get("code", &"") == &"sheet_missing", "a missing sheet should be rejected")

	var not_png := "user://mobcreator_projectile_authoring_test.txt"
	var handle := FileAccess.open(not_png, FileAccess.WRITE)
	handle.store_string("not a png")
	handle.close()
	var wrong_extension := Authoring.plan_authoring("test_mob", "Test Mob", "Ranged Kiter", "", not_png, 7, 12.0)
	_expect(failures, wrong_extension.get("code", &"") == &"sheet_not_png", "a non-png sheet should be rejected")
	DirAccess.remove_absolute(not_png)

	var uneven := Authoring.plan_authoring("test_mob", "Test Mob", "Ranged Kiter", "", SHEET_PATH, 5, 12.0)
	_expect(failures, uneven.get("code", &"") == &"sheet_frame_count",
		"a width that does not divide evenly should be rejected")

	var explicit := Authoring.plan_authoring("test_mob", "Test Mob", "Ranged Kiter", BASIC_PROFILE_PATH, "", 7, 12.0)
	_expect(failures, explicit.get("ok", false), "an explicit profile alone should plan")
	_expect(failures, explicit.get("mode", "") == "explicit", "an explicit profile should use explicit mode")
	_expect(failures, explicit.get("profile_path", "") == BASIC_PROFILE_PATH,
		"explicit mode should keep the profile path")
	_expect(failures, explicit.get("profile", null) != null, "explicit mode should load the profile")
	_expect(failures, explicit.get("targets", PackedStringArray()).size() == 1,
		"explicit mode should only cover the profile")

	var auto := Authoring.plan_authoring("test_authoring_mob", "Test Mob", "Ranged Kiter", "", "", 7, 12.0)
	_expect(failures, auto.get("ok", false), "an auto profile alone should plan")
	_expect(failures, auto.get("mode", "") == "auto", "no profile path should use auto mode")
	_expect(failures, auto.get("profile_path", "").ends_with("test_authoring_mob_projectile.tres"),
		"auto mode should derive the per-mob profile path")

	var auto_sheet := Authoring.plan_authoring("test_authoring_mob", "Test Mob", "Turret", "", SHEET_PATH, 7, 12.0)
	_expect(failures, auto_sheet.get("ok", false), "a sheet on a turret should plan")
	_expect(failures, auto_sheet.get("targets", PackedStringArray()).size() == 4,
		"a sheet plan should cover the profile, sheet, frames, and catalog")
	_expect(failures, auto_sheet.get("targets", PackedStringArray()).has(Authoring.CATALOG_PATH),
		"a sheet plan should cover the catalog")


func _test_register_custom_visual(failures: Array[String]) -> void:
	var result = Authoring.register_custom_visual("test_missing_mob", "res://missing/sheet.png", 7, 12.0)
	_expect(failures, not result.get("ok", true), "a missing sheet should not register")
	_expect(failures, result.get("code", &"") == &"sheet_missing", "a missing sheet should report sheet_missing")
	var paths := Authoring.custom_visual_paths("test_missing_mob")
	_expect(failures, not DirAccess.dir_exists_absolute(str(paths["folder"])),
		"a rejected registration should not leave the custom folder behind")

	DirAccess.remove_absolute(TEMP_CATALOG_PATH)
	var handle := FileAccess.open(TEMP_CATALOG_PATH, FileAccess.WRITE)
	handle.store_string(JSON.stringify({"schema_version": 1, "entries": []}))
	handle.close()
	var registered = Authoring.register_custom_visual("test_mob", SHEET_PATH, 7, 12.0,
		TEMP_CUSTOM_ROOT, TEMP_CATALOG_PATH)
	_expect(failures, registered.get("ok", false), "a synthetic sheet should register: " + str(registered))
	if registered.get("ok", false):
		var frames_path: String = registered.get("frames_path", "")
		var resolved = Authoring.resolve_visual_id(frames_path, TEMP_CATALOG_PATH)
		_expect(failures, resolved.get("ok", false), "the registered visual should resolve")
		_expect(failures, resolved.get("visual_id", &"") == registered.get("visual_id", &""),
			"resolve_visual_id should return the registered visual id")
		var catalog_text := FileAccess.get_file_as_string(TEMP_CATALOG_PATH)
		var parsed: Variant = JSON.parse_string(catalog_text)
		_expect(failures, parsed is Dictionary and (parsed as Dictionary).get("entries", []).size() == 1,
			"registration should write one catalog entry")
	var created_dirs: PackedStringArray = registered.get("created_dirs", PackedStringArray())
	for key in ["sheet_path", "frames_path"]:
		var path: String = registered.get(key, "")
		if not path.is_empty() and FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	for index in range(created_dirs.size() - 1, -1, -1):
		DirAccess.remove_absolute(created_dirs[index])
	DirAccess.remove_absolute(TEMP_CATALOG_PATH)


func _test_resolve_visual_id(failures: Array[String]) -> void:
	var catalog_path := "user://mobcreator_catalog_fixture.json"
	var frames_path := "res://addons/mobcreator/runtime/projectiles/test_frames.tres"
	var entries := [
		{"visual_id": "alpha", "sprite_frames_path": frames_path},
		{"visual_id": "beta", "sprite_frames_path": "res://other/sprite_frames.tres"},
	]
	var handle := FileAccess.open(catalog_path, FileAccess.WRITE)
	handle.store_string(JSON.stringify({"entries": entries}))
	handle.close()
	var found = Authoring.resolve_visual_id(frames_path, catalog_path)
	_expect(failures, found.get("ok", false), "one matching catalog entry should resolve")
	_expect(failures, found.get("visual_id", &"") == &"alpha", "the resolved visual id should be the match")
	var missing = Authoring.resolve_visual_id("res://absent/sprite_frames.tres", catalog_path)
	_expect(failures, missing.get("code", &"") == &"visual_not_found", "zero matches should report visual_not_found")
	entries.append({"visual_id": "gamma", "sprite_frames_path": frames_path})
	handle = FileAccess.open(catalog_path, FileAccess.WRITE)
	handle.store_string(JSON.stringify({"entries": entries}))
	handle.close()
	var duplicate = Authoring.resolve_visual_id(frames_path, catalog_path)
	_expect(failures, duplicate.get("code", &"") == &"duplicate_visual",
		"two matches should report duplicate_visual")
	DirAccess.remove_absolute(catalog_path)


func _test_public_catalog(failures: Array[String]) -> void:
	var text := FileAccess.get_file_as_string(CATALOG_PATH)
	var parsed: Variant = JSON.parse_string(text)
	_expect(failures, parsed is Dictionary, "the public projectile visual catalog should be valid JSON")
	if parsed is Dictionary:
		var catalog: Dictionary = parsed
		_expect(failures, int(catalog.get("schema_version", 0)) == 1,
			"the public projectile visual catalog should use schema version 1")
		_expect(failures, catalog.get("entries", null) is Array,
			"the public projectile visual catalog should carry an entries array")
	var profile = ResourceLoader.load(BASIC_PROFILE_PATH, "", ResourceLoader.CACHE_MODE_REPLACE)
	_expect(failures, profile is ProfileScript, "basic_bolt.tres should load as MobProjectileProfile")
	if profile is ProfileScript:
		_expect(failures, profile.validate()["ok"], "basic_bolt should validate")
