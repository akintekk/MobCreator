class_name MobProjectileAuthoring
extends RefCounted
## Editor-only authoring helpers for per-mob projectile visuals. Pure
## functions build and validate values; only `register_custom_visual` (added
## with the Create Mob pipeline) touches the filesystem or the catalog.

const BASIC_PROFILE_PATH := "res://addons/mobcreator/runtime/projectiles/basic_bolt.tres"
const CUSTOM_ROOT := "res://addons/mobcreator/data/projectile_visuals"
const CATALOG_PATH := "res://addons/mobcreator/runtime/projectiles/projectile_visual_catalog.json"
const DEFAULT_FPS := 12.0

const RANGED_PRESETS: Array[String] = ["Ranged Kiter", "Turret"]


static func custom_visual_paths(mob_id: String, custom_root := CUSTOM_ROOT) -> Dictionary:
	var folder := custom_root.path_join(mob_id).path_join("spritesheet").path_join(mob_id).path_join(mob_id)
	return {
		"pack": mob_id,
		"family": mob_id,
		"variant": mob_id,
		"folder": folder,
		"sheet_path": folder.path_join("sheet.png"),
		"frames_path": folder.path_join("sprite_frames.tres"),
	}


static func build_strip_sprite_frames(texture: Texture2D, frame_count: int, fps: float) -> SpriteFrames:
	if texture == null or frame_count < 1:
		return null
	var width := texture.get_width()
	if width < 1 or width % frame_count != 0:
		return null
	var frame_width := width / frame_count
	var height := texture.get_height()
	var frames := SpriteFrames.new()
	if not frames.has_animation(&"default"):
		frames.add_animation(&"default")
	frames.set_animation_loop(&"default", true)
	frames.set_animation_speed(&"default", fps)
	for index in range(frame_count):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(index * frame_width, 0, frame_width, height)
		frames.add_frame(&"default", atlas, 1.0)
	return frames


static func sprite_frames_text(sheet_path: String, frame_count: int, fps: float) -> String:
	var sheet := sheet_path.strip_edges()
	if sheet.is_empty() or frame_count < 1 or not FileAccess.file_exists(sheet):
		return ""
	var image := Image.load_from_file(ProjectSettings.globalize_path(sheet))
	if image == null or image.is_empty():
		return ""
	var width := image.get_width()
	if width < 1 or width % frame_count != 0:
		return ""
	var frame_width := width / frame_count
	var height := image.get_height()
	var lines := PackedStringArray()
	lines.append('[gd_resource type="SpriteFrames" load_steps=%d format=3]' % (frame_count + 2))
	lines.append("")
	lines.append('[ext_resource type="Texture2D" path="%s" id="1_sheet"]' % sheet)
	lines.append("")
	for index in range(frame_count):
		lines.append('[sub_resource type="AtlasTexture" id="AtlasTexture_frame%d"]' % index)
		lines.append('atlas = ExtResource("1_sheet")')
		lines.append("region = Rect2(%d, 0, %d, %d)" % [index * frame_width, frame_width, height])
		lines.append("")
	lines.append("[resource]")
	lines.append("animations = [{")
	lines.append('"frames": [{')
	for index in range(frame_count):
		lines.append('"duration": 1.0,')
		lines.append('"texture": SubResource("AtlasTexture_frame%d")' % index)
		lines.append("}, {" if index < frame_count - 1 else "}],")
	lines.append('"loop": 1,')
	lines.append('"name": &"default",')
	lines.append('"speed": %s' % str(fps))
	lines.append("}]")
	return "\n".join(lines) + "\n"


static func profile_from_basic_bolt(_mob_id: String, mob_name: String, visual_id: StringName) -> MobProjectileProfile:
	var base := ResourceLoader.load(BASIC_PROFILE_PATH) as MobProjectileProfile
	if base == null:
		return null
	var profile := MobProjectileProfile.new()
	profile.display_name = "%s Projectile" % mob_name
	profile.visual_id = visual_id if visual_id != &"" else MobProjectileProfile.DEFAULT_VISUAL_ID
	profile.speed = base.speed
	profile.radius = base.radius
	profile.max_range = base.max_range
	profile.lifetime = base.lifetime
	profile.damage = base.damage
	profile.damage_multiplier = base.damage_multiplier
	profile.knockback_force = base.knockback_force
	profile.hit_policy = base.hit_policy
	profile.pierces = base.pierces
	profile.explosion_radius = base.explosion_radius
	profile.gameplay_element = base.gameplay_element
	profile.tags = base.tags.duplicate()
	profile.hit_metadata = base.hit_metadata.duplicate()
	profile.spawn_offset = base.spawn_offset
	profile.fallback_color = base.fallback_color
	return profile


static func plan_authoring(mob_id: String, mob_name: String, combat_preset: String,
		explicit_profile_path: String, sheet_path: String, frame_count: int, fps: float) -> Dictionary:
	var profile_path := explicit_profile_path.strip_edges()
	var sheet := sheet_path.strip_edges()
	if not profile_path.is_empty() and not sheet.is_empty():
		return _failure(&"profile_and_sheet", "Choose either a projectile profile or a projectile sheet, not both.")
	if not sheet.is_empty():
		if not RANGED_PRESETS.has(combat_preset):
			return _failure(&"sheet_requires_ranged",
				"Projectile sheets are only supported for Ranged Kiter and Turret.")
		if not FileAccess.file_exists(sheet):
			return _failure(&"sheet_missing", "Projectile sheet does not exist: %s." % sheet)
		if sheet.get_extension().to_lower() != "png":
			return _failure(&"sheet_not_png", "Projectile sheet must be a .png.")
		if frame_count < 1:
			return _failure(&"sheet_frame_count",
				"Projectile sheet width must divide evenly by the frame count.")
		var image := Image.load_from_file(ProjectSettings.globalize_path(sheet))
		if image == null or image.is_empty():
			return _failure(&"sheet_unreadable", "Projectile sheet could not be read: %s." % sheet)
		if image.get_width() % frame_count != 0:
			return _failure(&"sheet_frame_count",
				"Projectile sheet width must divide evenly by the frame count.")
	var mode := "auto"
	var profile: MobProjectileProfile = null
	if not profile_path.is_empty():
		mode = "explicit"
		profile = ResourceLoader.load(profile_path) as MobProjectileProfile
		if profile == null:
			return _failure(&"profile_load_failed",
				"Projectile profile must load as MobProjectileProfile: %s" % profile_path)
	else:
		profile_path = BASIC_PROFILE_PATH.get_base_dir().path_join("%s_projectile.tres" % mob_id)
		if FileAccess.file_exists(profile_path):
			profile = ResourceLoader.load(profile_path) as MobProjectileProfile
		if profile == null:
			profile = profile_from_basic_bolt(mob_id, mob_name, &"")
		if profile == null:
			return _failure(&"profile_load_failed", "Projectile profile could not be created.")
	var targets := PackedStringArray([profile_path])
	if not sheet.is_empty():
		var paths := custom_visual_paths(mob_id)
		targets.append(str(paths["sheet_path"]))
		targets.append(str(paths["frames_path"]))
		targets.append(CATALOG_PATH)
	return {
		"ok": true,
		"code": &"ok",
		"message": "",
		"mode": mode,
		"profile_path": profile_path,
		"profile": profile,
		"visual_id": profile.visual_id,
		"targets": targets,
	}


static func register_custom_visual(mob_id: String, source_sheet_path: String,
		frame_count: int, fps: float, custom_root := CUSTOM_ROOT,
		catalog_path := CATALOG_PATH) -> Dictionary:
	var result := {
		"ok": false,
		"code": &"",
		"message": "",
		"visual_id": &"",
		"frames_path": "",
		"sheet_path": "",
		"created_dirs": PackedStringArray(),
	}
	var source := source_sheet_path.strip_edges()
	if source.is_empty() or not FileAccess.file_exists(source):
		result["code"] = &"sheet_missing"
		result["message"] = "Projectile sheet does not exist: %s." % source
		return result
	var paths := custom_visual_paths(mob_id, custom_root)
	var sheet_path: String = paths["sheet_path"]
	var frames_path: String = paths["frames_path"]
	result["sheet_path"] = sheet_path
	result["frames_path"] = frames_path
	var created_dirs := _ensure_dirs(str(paths["folder"]))
	result["created_dirs"] = created_dirs
	var created_files := PackedStringArray()
	var sheet_existed := FileAccess.file_exists(sheet_path)
	if DirAccess.copy_absolute(source, sheet_path) != OK:
		_rollback(created_files, created_dirs)
		result["code"] = &"sheet_copy_failed"
		result["message"] = "Projectile sheet could not be copied: %s." % sheet_path
		return result
	if not sheet_existed:
		created_files.append(sheet_path)
	var text := sprite_frames_text(sheet_path, frame_count, fps)
	if text.is_empty():
		_rollback(created_files, created_dirs)
		result["code"] = &"invalid_sheet"
		result["message"] = "Projectile sheet width must divide evenly by the frame count."
		return result
	var frames_existed := FileAccess.file_exists(frames_path)
	var handle := FileAccess.open(frames_path, FileAccess.WRITE)
	if handle == null:
		_rollback(created_files, created_dirs)
		result["code"] = &"frames_write_failed"
		result["message"] = "SpriteFrames could not be written: %s." % frames_path
		return result
	handle.store_string(text)
	handle.close()
	if not frames_existed:
		created_files.append(frames_path)
	var catalog_error := _write_catalog_entry(frames_path, sheet_path, mob_id, frame_count, fps, catalog_path)
	if not catalog_error.is_empty():
		_rollback(created_files, created_dirs)
		result["code"] = &"catalog_merge_failed"
		result["message"] = catalog_error
		return result
	var resolved := resolve_visual_id(frames_path, catalog_path)
	if not resolved.get("ok", false):
		_rollback(created_files, created_dirs)
		result["code"] = resolved.get("code", &"visual_not_found")
		result["message"] = resolved.get("message", "")
		return result
	result["ok"] = true
	result["code"] = &"ok"
	result["visual_id"] = resolved.get("visual_id", &"")
	return result


static func resolve_visual_id(frames_path: String, catalog_path := CATALOG_PATH) -> Dictionary:
	if not FileAccess.file_exists(catalog_path):
		return {
			"ok": false,
			"code": &"catalog_missing",
			"message": "Projectile visual catalog does not exist: %s." % catalog_path,
			"visual_id": &"",
		}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(catalog_path))
	if not parsed is Dictionary:
		return {
			"ok": false,
			"code": &"catalog_invalid",
			"message": "Projectile visual catalog is not valid JSON: %s." % catalog_path,
			"visual_id": &"",
		}
	var matches: Array = []
	for entry in parsed.get("entries", []):
		if str(entry.get("sprite_frames_path", "")) == frames_path:
			matches.append(entry)
	if matches.size() == 1:
		return {
			"ok": true,
			"code": &"ok",
			"message": "",
			"visual_id": StringName(str(matches[0].get("visual_id", ""))),
		}
	if matches.is_empty():
		return {
			"ok": false,
			"code": &"visual_not_found",
			"message": "No catalog entry uses the custom SpriteFrames: %s." % frames_path,
			"visual_id": &"",
		}
	return {
		"ok": false,
		"code": &"duplicate_visual",
		"message": "More than one catalog entry uses the custom SpriteFrames: %s." % frames_path,
		"visual_id": &"",
	}


static func _write_catalog_entry(frames_path: String, sheet_path: String, mob_id: String,
		frame_count: int, fps: float, catalog_path: String) -> String:
	var catalog: Dictionary = {"schema_version": 1, "entries": []}
	if FileAccess.file_exists(catalog_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(catalog_path))
		if not parsed is Dictionary or not (parsed.get("entries", []) is Array):
			return "Projectile visual catalog is not valid JSON: %s." % catalog_path
		catalog = parsed
	var visual_id := "custom_%s" % mob_id
	var entries: Array = []
	for entry: Variant in catalog.get("entries", []):
		if not entry is Dictionary:
			continue
		if str(entry.get("sprite_frames_path", "")) == frames_path \
				or str(entry.get("visual_id", "")) == visual_id:
			continue
		entries.append(entry)
	entries.append({
		"visual_id": visual_id,
		"family_id": mob_id,
		"source_pack": "custom",
		"sprite_frames_path": frames_path,
		"texture_path": sheet_path,
		"frame_count": frame_count,
		"fps": fps,
	})
	catalog["schema_version"] = int(catalog.get("schema_version", 1))
	catalog["entries"] = entries
	_ensure_dirs(catalog_path.get_base_dir())
	var handle := FileAccess.open(catalog_path, FileAccess.WRITE)
	if handle == null:
		return "Projectile visual catalog could not be written: %s." % catalog_path
	handle.store_string(JSON.stringify(catalog, "\t"))
	handle.close()
	return ""


static func _ensure_dirs(folder: String) -> PackedStringArray:
	var created := PackedStringArray()
	var prefix := "user://" if folder.begins_with("user://") else "res://"
	var current := prefix
	for part in folder.trim_prefix(prefix).split("/", false):
		current = current.path_join(part)
		if DirAccess.dir_exists_absolute(current):
			continue
		if DirAccess.make_dir_absolute(current) != OK:
			break
		created.append(current)
	return created


static func _rollback(files: PackedStringArray, dirs: PackedStringArray) -> void:
	for path in files:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	for index in range(dirs.size() - 1, -1, -1):
		DirAccess.remove_absolute(dirs[index])


static func _failure(code: StringName, message: String) -> Dictionary:
	return {
		"ok": false,
		"code": code,
		"message": message,
		"mode": "",
		"profile_path": "",
		"profile": null,
		"visual_id": &"",
		"targets": PackedStringArray(),
	}
