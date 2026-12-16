@tool
extends Panel

# --- Constants from original MobCreator.gd ---
const MOBS_DB_PATH = "res://mobs/mobs_db.json"
const MOBS_DIR = "res://mobs/"
const DEMO_HP_BAR_PATH = "res://addons/mobcreator/demo/demo_hp_bar.tscn"

const ANIM_MODES = [
	"AnimatedSprite2D",
	"AnimationTree",
	"Layered parts"
]

const MOB_RIG_PATH := "res://addons/mobcreator/runtime/mob_rig.gd"
const BLACKBOARD_TOOLTIPS_SCRIPT := preload("res://addons/mobcreator/ui/editor/blackboard_tooltips.gd")
const TOOLTIP_LABEL_SCRIPT := preload("res://addons/mobcreator/ui/editor/tooltip_label.gd")
const COLLISION_LAYERS_ICON_PATH := "res://addons/mobcreator/assets/icons/collision_layers.svg"
const COLLISION_MASKS_ICON_PATH := "res://addons/mobcreator/assets/icons/collision_mask.svg"
const NPC_KOFI_URL := "https://ko-fi.com/Y6D12C47Z8"
const NPC_PATREON_URL := "https://www.patreon.com/bitsofwisdom"
const NPC_MOCK_FIELDS := [
	"Display Name:", "Resolved NPC ID:", "NarrativeNPC:", "Dialogue:", "Portrait:",
	"World Visual Type:", "World Visual:", "Initial Animation:", "StatsData:",
	"LootTable:", "Insight Profile:", "Custom NPC Script:",
]


const DIRECTION_MODES = [
	"8-dir",
	"4-dir (E/W only)"
]

# Animation queue storage
var animation_queue: Array[Dictionary] = []


const MOVEMENT_PRESETS = {
	"Patrol": {
		"waypoint_count": {"type": "int", "default": 4}
	},
	"Sentry": {},
	"Charge": {
		"charge_speed_multiplier": {"type": "float", "default": 2.0},
		"charge_cooldown": {"type": "float", "default": 3.0}
	},
	"Strafe": {
		"strafe_radius": {"type": "float", "default": 120.0},
		"strafe_speed": {"type": "float", "default": 80.0}
	},
	"Flee": {
		"flee_distance": {"type": "float", "default": 250.0},
		"flee_speed_multiplier": {"type": "float", "default": 1.5}
	}
}

const COMBAT_PRESETS = {
	"Melee Rushdown": {
		"attack_range": {"type": "float", "default": 40.0},
		"attack_cooldown": {"type": "float", "default": 1.0},
		"melee_combo_length": {"type": "int", "default": 2},
		"melee_combo_window": {"type": "float", "default": 1.25},
		"melee_windup": {"type": "float", "default": 0.18},
		"melee_hit_window": {"type": "float", "default": 0.15},
		"melee_recovery": {"type": "float", "default": 0.28}
	},
	"Ranged Kiter": {
		"preferred_distance": {"type": "float", "default": 180.0},
		"retreat_threshold": {"type": "float", "default": 80.0},
		"projectile_id": {"type": "String", "default": ""},
		"fire_rate": {"type": "float", "default": 1.5}
	},
	"Burst and Retreat": {
		"burst_count": {"type": "int", "default": 3},
		"burst_interval": {"type": "float", "default": 0.2},
		"retreat_duration": {"type": "float", "default": 1.5}
	},
	"Berserker": {
		"berserk_threshold_pct": {"type": "float", "default": 0.3},
		"berserk_damage_multiplier": {"type": "float", "default": 2.0},
		"melee_combo_length": {"type": "int", "default": 2},
		"melee_combo_window": {"type": "float", "default": 1.25},
		"melee_windup": {"type": "float", "default": 0.12},
		"melee_hit_window": {"type": "float", "default": 0.15},
		"melee_recovery": {"type": "float", "default": 0.2}
	},
	"Pack Signal": {
		"alert_range": {"type": "float", "default": 300.0},
		"ally_group": {"type": "String", "default": ""}
	},
	"Turret": {
		"fire_rate": {"type": "float", "default": 1.0},
		"attack_range": {"type": "float", "default": 250.0}
	}
}

const MOVEMENT_COMMON_KEYS = {
	"aggro_range": {"type": "float", "default": 200.0},
	"patrol_radius": {"type": "float", "default": 200.0},
	"target": {"type": "NodePath", "default": ""}
}

const PRESET_LEAF_MAPPING = {
	"Patrol": {"condition": "has_waypoint_target", "action": "patrol_move"},
	"Wander": {"condition": "has_waypoint_target", "action": "wander_move"},
	"Sentry": {"condition": "", "action": ""},
	"Charge": {"condition": "has_target", "action": "charge_move"},
	"Strafe": {"condition": "has_target", "action": "strafe_move"},
	"Flee":   {"condition": "has_target", "action": "flee_move"}
}

const COMBAT_LEAF_MAPPING = {
	"Melee Rushdown":    {"condition1": "has_target", "condition2": "is_in_attack_range",  "action": "melee_attack"},
	"Ranged Kiter":      {"condition1": "has_target", "condition2": "is_in_ranged_attack_range", "action": "ranged_attack"},
	"Burst and Retreat": {"condition1": "has_target", "condition2": "is_in_attack_range",  "action": "burst_attack"},
	"Berserker":         {"condition1": "has_target", "condition2": "is_in_attack_range",  "action": "melee_attack"},
	"Pack Signal":       {"condition1": "has_target", "condition2": "is_in_attack_range",  "action": "alert_allies"},
	"Turret":            {"condition1": "has_target", "condition2": "is_in_ranged_attack_range", "action": "ranged_attack"}
}

# Maps presets to StateChart structures
const STATE_CHART_MAPPING = {
	"Movement": {
		"Patrol": ["Idle", "Patrolling"],
		"Wander": ["Idle", "Wandering"],
		"Sentry": ["Idle"],
		"Charge": ["Idle", "Charging"],
		"Strafe": ["Idle", "Strafing"],
		"Flee": ["Idle", "Fleeing"]
	},
	"Combat": {
		"Melee Rushdown": ["Chasing", "Attacking"],
		"Ranged Kiter": ["Kiting", "Shooting"],
		"Burst and Retreat": ["Bursting", "Retreating"],
		"Berserker": ["Enraged", "Attacking"],
		"Pack Signal": ["Signaling", "Attacking"],
		"Turret": ["Scanning", "Attacking"]
	}
}

## Mirrors tiers 1–3 "ordinary" in data/balance/progression.json.
## Parity is asserted by mob_spec_editor_test.gd; change both together.
const STATS_PRESETS := {
	"Easy": {
		"max_health": 100.0,
		"defence": 0.0,
		"attack": 14.0,
		"dexterity": 0.0,
		"max_mana": 0.0,
		"mana_regeneration": 0.0,
		"xp_drop": 10.0,
	},
	"Medium": {
		"max_health": 150.0,
		"defence": 0.0,
		"attack": 17.0,
		"dexterity": 0.0,
		"max_mana": 0.0,
		"mana_regeneration": 0.0,
		"xp_drop": 14.0,
	},
	"Hard": {
		"max_health": 200.0,
		"defence": 0.0,
		"attack": 24.0,
		"dexterity": 0.0,
		"max_mana": 0.0,
		"mana_regeneration": 0.0,
		"xp_drop": 21.0,
	},
}

# ─── Scene-tree nodes ────────────────────────────────────────────
@onready var tab_container: TabContainer      = %TabContainer
@onready var status_label: Label              = %StatusLabel

# Identity
@onready var mob_name_edit: LineEdit          = %MobNameEdit
@onready var mob_type_edit: OptionButton      = %MobTypeEdit
@onready var faction_edit: LineEdit           = %FactionEdit
@onready var easy_stats_button: Button        = %EasyStatsButton
@onready var medium_stats_button: Button      = %MediumStatsButton
@onready var hard_stats_button: Button        = %HardStatsButton
@onready var custom_stats_button: Button      = %CustomStatsButton

# Stats
@onready var base_max_health_edit: SpinBox    = %BaseMaxHealthEdit
@onready var base_defence_edit: SpinBox       = %BaseDefenceEdit
@onready var base_attack_edit: SpinBox        = %BaseAttackEdit
@onready var base_dexterity_edit: SpinBox     = %BaseDexterityEdit
@onready var base_max_mana_edit: SpinBox      = %BaseMaxManaEdit
@onready var mana_regeneration_edit: SpinBox  = %ManaRegenerationEdit
@onready var base_xp_drop_edit: SpinBox       = %BaseXpDropEdit

# Behavior
@onready var movement_preset_edit: OptionButton   = %MovementPresetEdit
@onready var combat_preset_edit: OptionButton     = %CombatPresetEdit
@onready var blackboard_config_container: VBoxContainer = %BlackboardConfigContainer
@onready var custom_keys_container: VBoxContainer       = %CustomKeysContainer
@onready var save_behavior_scene_checkbox: CheckBox     = %SaveBehaviorSceneCheckbox

# Assets
@onready var anim_mode_edit: OptionButton     = %AnimModeEdit
@onready var sprite_path_edit: LineEdit       = %SpritePathEdit
@onready var spritesheet_json_edit: LineEdit  = %SpriteJsonEdit
@onready var spritesheet_row: HBoxContainer   = %SpritePathHBox
@onready var spritesheet_json_row: HBoxContainer = %SpriteJsonHBox
@onready var spritesheet_json_pick_button: Button = %SpriteJsonPickButton
@onready var sprite_pick_button: Button       = %SpritePickButton
@onready var anim_tree_root_path_edit: LineEdit = %AnimTreeRootPathEdit
@onready var anim_tree_pick_button: Button    = %AnimTreePickButton
@onready var anim_tree_row: HBoxContainer     = %AnimTreeRootPathHBox
@onready var direction_mode_edit: OptionButton = %DirectionModeEdit
@onready var direction_mode_row: HBoxContainer = %DirectionModeHBox

# Experimental panel
@onready var experimental_panel: VBoxContainer = %ExperimentalPanel
@onready var add_anim_button: Button = %AddAnimButton
@onready var anim_queue_container: VBoxContainer = %AnimQueueContainer
@onready var loot_table_path_edit: LineEdit   = %LootTablePathEdit
@onready var loot_table_pick_button: Button   = %LootTablePickButton
@onready var projectile_profile_path_edit: LineEdit = %ProjectileProfilePathEdit
@onready var projectile_profile_pick_button: Button = %ProjectileProfilePickButton
@onready var projectile_sheet_path_edit: LineEdit = %ProjectileSheetPathEdit
@onready var projectile_sheet_pick_button: Button = %ProjectileSheetPickButton
@onready var projectile_frames_spin: SpinBox = %ProjectileFramesSpin
@onready var projectile_fps_spin: SpinBox = %ProjectileFpsSpin

# Collision
@onready var collision_layers_grid: GridContainer = %CollisionLayersGrid
@onready var collision_masks_grid: GridContainer = %CollisionMasksGrid
@onready var collision_layers_icon: TextureRect = %CollisionLayersIcon
@onready var collision_masks_icon: TextureRect = %CollisionMasksIcon

@onready var create_btn: Button               = %CreateButton
@onready var mob_footer: HBoxContainer         = %footer

@onready var scroll: ScrollContainer =  %ScrollContainer
@onready var npc_scroll: ScrollContainer = %NpcScrollContainer
@onready var npc_teaser_root: Control = %NpcForm
@onready var npc_mock_form: VBoxContainer = %NpcMockForm
@onready var npc_notice_panel: PanelContainer = %NpcNoticePanel
@onready var npc_kofi_link: LinkButton = %NpcKofiLink
@onready var npc_patreon_link: LinkButton = %NpcPatreonLink

# ─── Runtime state ────────────────────────────────────────────────────────────
var movement_preset: String
var combat_preset: String
var collision_layers_value: int = 1
var collision_masks_value: int = 1
var sprite_scale_value: float = 1.0
var body_radius_value: float = 10.0
var body_height_value: float = 20.0
var mob_id_override: String = ""
var layered_container: VBoxContainer
var parts_container: VBoxContainer
var variations_container: VBoxContainer
var _applying_stats_preset: bool = false
var _active_stats_preset: String = "Custom"

func _ready() -> void:
	_populate_preset_dropdowns()
	_build_layered_ui()
	_connect_signals()
	_set_stats_preset_display("Custom")
	easy_stats_button.tooltip_text = "Applies the Tier 1 ordinary balance baseline (Easy)."
	medium_stats_button.tooltip_text = "Applies the Tier 2 ordinary balance baseline (Medium)."
	hard_stats_button.tooltip_text = "Applies the Tier 3 ordinary balance baseline (Hard)."
	custom_stats_button.tooltip_text = "Any manual stat change switches the preset to Custom."
	_on_preset_changed(0)
	_setup_collision_buttons()
	_update_collision_icons()
	_setup_npc_teaser()
	_layout_npc_teaser()
	_on_creator_tab_changed(tab_container.current_tab)
	var scrollbar = scroll.get_v_scroll_bar()
	scrollbar.custom_minimum_size.x = 12


# ─── Initialisation ───────────────────────────────────────────────────────────

func _populate_preset_dropdowns() -> void:
	# Movement
	movement_preset_edit.clear()
	for key in MOVEMENT_PRESETS.keys():
		movement_preset_edit.add_item(key)

	# Combat
	combat_preset_edit.clear()
	for key in COMBAT_PRESETS.keys():
		combat_preset_edit.add_item(key)

	# Animation Mode
	anim_mode_edit.clear()
	for mode in ANIM_MODES:
		anim_mode_edit.add_item(mode)
	anim_mode_edit.selected = 1  # Default to AnimationTree

	# Direction Mode
	direction_mode_edit.clear()
	for mode in DIRECTION_MODES:
		direction_mode_edit.add_item(mode)
	_update_direction_mode_visibility()


func _connect_signals() -> void:
	create_btn.pressed.connect(_on_create_pressed)

	movement_preset_edit.item_selected.connect(_on_preset_changed)
	combat_preset_edit.item_selected.connect(_on_preset_changed)

	anim_mode_edit.item_selected.connect(_on_anim_mode_changed)
	direction_mode_edit.item_selected.connect(_on_direction_mode_changed)
	add_anim_button.pressed.connect(_on_add_animation_pressed)

	sprite_pick_button.pressed.connect(_on_sprite_button_pressed)
	spritesheet_json_pick_button.pressed.connect(_on_spritesheet_json_button_pressed)
	anim_tree_pick_button.pressed.connect(_on_anim_tree_root_button_pressed)
	loot_table_pick_button.pressed.connect(_on_loot_table_button_pressed)
	projectile_profile_pick_button.pressed.connect(_on_projectile_profile_button_pressed)
	projectile_sheet_pick_button.pressed.connect(_on_projectile_sheet_button_pressed)

	tab_container.tab_changed.connect(_on_creator_tab_changed)

	easy_stats_button.pressed.connect(_on_stats_preset_pressed.bind("Easy"))
	medium_stats_button.pressed.connect(_on_stats_preset_pressed.bind("Medium"))
	hard_stats_button.pressed.connect(_on_stats_preset_pressed.bind("Hard"))
	for spin in _stats_spinboxes().values():
		spin.value_changed.connect(_on_stats_spinbox_value_changed)


func _on_creator_tab_changed(tab_index: int) -> void:
	mob_footer.visible = tab_index != 2
	if tab_index == 2:
		_layout_npc_teaser.call_deferred()


func _setup_npc_teaser() -> void:
	npc_mock_form.mouse_filter = Control.MOUSE_FILTER_IGNORE
	npc_mock_form.focus_mode = Control.FOCUS_NONE
	if npc_mock_form.get_child_count() == 0:
		var heading := Label.new()
		heading.text = "Passive NPC"
		npc_mock_form.add_child(heading)
		var help := Label.new()
		help.text = "Assemble a passive NPC from existing project resources."
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		npc_mock_form.add_child(help)
		var grid := GridContainer.new()
		grid.columns = 2
		npc_mock_form.add_child(grid)
		for label_text: String in NPC_MOCK_FIELDS:
			var label := Label.new()
			label.text = label_text
			label.custom_minimum_size.x = 160
			label.clip_text = true
			grid.add_child(label)
			var field := Panel.new()
			field.custom_minimum_size = Vector2(80, 26)
			field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(field)
		var create := Label.new()
		create.text = "Create NPC"
		create.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		npc_mock_form.add_child(create)
		for child in npc_mock_form.find_children("*", "Control", true, false):
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			(child as Control).focus_mode = Control.FOCUS_NONE
	npc_kofi_link.pressed.connect(_open_npc_link.bind(NPC_KOFI_URL))
	npc_patreon_link.pressed.connect(_open_npc_link.bind(NPC_PATREON_URL))
	npc_scroll.resized.connect(_layout_npc_teaser)


func _layout_npc_teaser() -> void:
	if not is_instance_valid(npc_notice_panel) or not is_instance_valid(npc_scroll):
		return
	var margin := 16.0
	var viewport_width := npc_scroll.size.x if npc_scroll.size.x > 0.0 else 500.0
	var panel_width := clampf(viewport_width - margin * 2.0, 140.0, 420.0)
	npc_notice_panel.custom_minimum_size.x = panel_width
	npc_notice_panel.size.x = panel_width
	npc_notice_panel.reset_size()
	var notice_width := maxf(panel_width, npc_notice_panel.get_combined_minimum_size().x)
	var notice_height := npc_notice_panel.get_combined_minimum_size().y
	var mock_size := npc_mock_form.get_combined_minimum_size()
	var content_width := maxf(viewport_width, maxf(mock_size.x, notice_width + margin * 2.0))
	var content_height := maxf(mock_size.y, notice_height + margin * 2.0)
	npc_teaser_root.custom_minimum_size = Vector2(content_width, content_height)
	npc_notice_panel.size = Vector2(notice_width, notice_height)
	npc_notice_panel.position = Vector2(
		maxf(margin, (content_width - notice_width) * 0.5),
		maxf(margin, (content_height - notice_height) * 0.5)
	)


func _open_npc_link(url: String) -> void:
	OS.shell_open(url)


# ─── Collision UI ────────────────────────────────────────────────────────────

func _setup_collision_buttons() -> void:
	# Connect layer buttons
	for i in range(16):
		var button = collision_layers_grid.get_child(i) as Button
		if button:
			button.toggle_mode = true
			button.custom_minimum_size = Vector2(32, 28)
			button.pressed.connect(_on_collision_layer_toggled.bind(i + 1))
			# Set initial state
			button.button_pressed = (collision_layers_value & (1 << i)) != 0

	# Connect mask buttons
	for i in range(16):
		var button = collision_masks_grid.get_child(i) as Button
		if button:
			button.toggle_mode = true
			button.custom_minimum_size = Vector2(32, 28)
			button.pressed.connect(_on_collision_mask_toggled.bind(i + 1))
			# Set initial state
			button.button_pressed = (collision_masks_value & (1 << i)) != 0


func _update_collision_icons() -> void:
	if not Engine.is_editor_hint():
		return
	collision_layers_icon.texture = _load_svg_icon(COLLISION_LAYERS_ICON_PATH)
	collision_masks_icon.texture = _load_svg_icon(COLLISION_MASKS_ICON_PATH)
	_update_collision_icon_tint()


func _load_svg_icon(path: String) -> DPITexture:
	var source := FileAccess.get_file_as_string(path)
	if source.is_empty():
		push_warning("MobCreator: collision icon source is missing or empty: " + path)
		return null
	# ThorVG rejects the CSS keyword currentColor and renders it black.
	source = source.replace("currentColor", "#7582a8")
	var texture := DPITexture.create_from_string(source, 1.0, 1.0, {})
	if texture == null or texture.get_width() <= 0:
		push_warning("MobCreator: collision icon SVG could not be parsed: " + path)
		return null
	return texture


func _update_collision_icon_tint() -> void:
	if not Engine.is_editor_hint():
		return
	var tint := Color(0.8, 0.8, 0.8, 0.85)
	var editor_theme := EditorInterface.get_editor_theme()
	if editor_theme != null and editor_theme.has_color("icon_normal_color", "Button"):
		tint = editor_theme.get_color("icon_normal_color", "Button")
	collision_layers_icon.self_modulate = tint
	collision_masks_icon.self_modulate = tint


func _notification(what: int) -> void:
	if what != NOTIFICATION_THEME_CHANGED or not Engine.is_editor_hint():
		return
	if collision_layers_icon != null and collision_masks_icon != null:
		_update_collision_icon_tint()


func _on_collision_layer_toggled(layer: int) -> void:
	var bit = 1 << (layer - 1)
	if (collision_layers_value & bit) != 0:
		collision_layers_value &= ~bit  # Clear bit
	else:
		collision_layers_value |= bit  # Set bit
	# Update button state
	var button = collision_layers_grid.get_child(layer - 1) as Button
	if button:
		button.button_pressed = (collision_layers_value & bit) != 0


func _on_collision_mask_toggled(mask: int) -> void:
	var bit = 1 << (mask - 1)
	if (collision_masks_value & bit) != 0:
		collision_masks_value &= ~bit  # Clear bit
	else:
		collision_masks_value |= bit  # Set bit
	# Update button state
	var button = collision_masks_grid.get_child(mask - 1) as Button
	if button:
		button.button_pressed = (collision_masks_value & bit) != 0


func get_collision_layers() -> int:
	return collision_layers_value


func get_collision_masks() -> int:
	return collision_masks_value


# ─── Preset / blackboard UI ───────────────────────────────────────────────────

func _on_preset_changed(_index: int) -> void:
	# Clear dynamic containers
	_clear_container_children(blackboard_config_container)
	_clear_container_children(custom_keys_container)

	movement_preset = movement_preset_edit.get_item_text(movement_preset_edit.selected)
	combat_preset   = combat_preset_edit.get_item_text(combat_preset_edit.selected)

	# Rebuild blackboard rows
	_add_blackboard_keys("movement", MOVEMENT_PRESETS[movement_preset])
	_add_blackboard_keys("movement", MOVEMENT_COMMON_KEYS)
	_add_blackboard_keys("combat",   COMBAT_PRESETS[combat_preset])

	# Seed one blank custom-key row
	_add_custom_key_row()


func _add_blackboard_keys(namespace_: String, keys: Dictionary) -> void:
	for key_name in keys:
		var cfg          = keys[key_name]
		var key_type     = cfg["type"]
		var default_val  = cfg["default"]

		var hbox = HBoxContainer.new()
		hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var key_label = TOOLTIP_LABEL_SCRIPT.new()
		key_label.text = key_name
		key_label.custom_minimum_size = Vector2(120, 0)
		key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(key_label)

		key_label.mouse_filter = Control.MOUSE_FILTER_PASS
		key_label.tooltip_text = BLACKBOARD_TOOLTIPS_SCRIPT.text_for(key_name)

		var value_control: Control
		var value_edit := LineEdit.new()
		value_edit.text = str(default_val)
		value_control = value_edit
		value_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(value_control)

		var type_label = Label.new()
		type_label.text = key_type
		type_label.custom_minimum_size = Vector2(60, 0)
		type_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		hbox.add_child(type_label)

		var ns_label = Label.new()
		ns_label.text = namespace_
		ns_label.custom_minimum_size = Vector2(60, 0)
		ns_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		hbox.add_child(ns_label)

		blackboard_config_container.add_child(hbox)


func _add_custom_key_row() -> void:
	var hbox = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var key_name_input = LineEdit.new()
	key_name_input.placeholder_text = "Key name"
	key_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(key_name_input)

	var value_input = LineEdit.new()
	value_input.placeholder_text = "Value"
	value_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(value_input)

	var type_option = OptionButton.new()
	for item in ["String", "float", "int", "bool", "NodePath"]:
		type_option.add_item(item)
	type_option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hbox.add_child(type_option)

	var ns_option = OptionButton.new()
	ns_option.add_item("movement")
	ns_option.add_item("combat")
	ns_option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hbox.add_child(ns_option)

	var add_btn = Button.new()
	add_btn.text = "+"
	add_btn.custom_minimum_size = Vector2(28, 0)
	add_btn.pressed.connect(_add_custom_key_row)
	hbox.add_child(add_btn)

	var remove_btn = Button.new()
	remove_btn.text = "-"
	remove_btn.custom_minimum_size = Vector2(28, 0)
	remove_btn.pressed.connect(func(): hbox.queue_free())
	hbox.add_child(remove_btn)

	custom_keys_container.add_child(hbox)


# ─── Animation mode ───────────────────────────────────────────────────────────

func _on_anim_mode_changed(_index: int) -> void:
	_update_direction_mode_visibility()

func _update_direction_mode_visibility() -> void:
	var mode := anim_mode_edit.get_item_text(anim_mode_edit.selected)
	var is_sprite := mode == "AnimatedSprite2D"
	if anim_tree_row:
		anim_tree_row.visible = mode == "AnimationTree"
	if spritesheet_row:
		spritesheet_row.visible = is_sprite
	if spritesheet_json_row:
		spritesheet_json_row.visible = is_sprite
	if direction_mode_row:
		direction_mode_row.visible = is_sprite
	if layered_container:
		layered_container.visible = mode == "Layered parts"

func _build_layered_ui() -> void:
	var anim_row := anim_mode_edit.get_parent() as HBoxContainer
	if anim_row == null:
		return
	var parent := anim_row.get_parent() as VBoxContainer
	if parent == null:
		return

	layered_container = VBoxContainer.new()
	layered_container.name = "LayeredContainer"
	parent.add_child(layered_container)
	parent.move_child(layered_container, anim_row.get_index() + 1)

	var parts_header := HBoxContainer.new()
	parts_header.name = "PartsHeader"
	var parts_label := Label.new()
	parts_label.text = "Parts"
	parts_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts_header.add_child(parts_label)
	var add_part_button := Button.new()
	add_part_button.text = "Add part"
	add_part_button.pressed.connect(func() -> void: _add_layered_part_row())
	parts_header.add_child(add_part_button)
	layered_container.add_child(parts_header)

	parts_container = VBoxContainer.new()
	parts_container.name = "PartsContainer"
	layered_container.add_child(parts_container)

	var variations_header := HBoxContainer.new()
	variations_header.name = "VariationsHeader"
	var variations_label := Label.new()
	variations_label.text = "Variations"
	variations_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	variations_header.add_child(variations_label)
	var add_variation_button := Button.new()
	add_variation_button.text = "Add variation"
	add_variation_button.pressed.connect(func() -> void: _add_layered_variation_row())
	variations_header.add_child(add_variation_button)
	layered_container.add_child(variations_header)

	variations_container = VBoxContainer.new()
	variations_container.name = "VariationsContainer"
	layered_container.add_child(variations_container)

	layered_container.visible = false

func _on_direction_mode_changed(_index: int) -> void:
	pass  # Value stored in direction_mode_edit.selected


# ─── Layered parts ────────────────────────────────────────────────────────────

func _add_layered_part_row(entry: Dictionary = {}) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_edit := LineEdit.new()
	name_edit.name = "NameEdit"
	name_edit.placeholder_text = "Part name"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text = str(entry.get("name", ""))
	row.add_child(name_edit)

	var sprite_edit := LineEdit.new()
	sprite_edit.name = "SpritePathEdit"
	sprite_edit.placeholder_text = "res://... .png"
	sprite_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprite_edit.text = str(entry.get("sprite_path", ""))
	row.add_child(sprite_edit)

	var sprite_button := Button.new()
	sprite_button.text = "..."
	sprite_button.pressed.connect(func() -> void:
		_pick_layered_path(sprite_edit, PackedStringArray(["*.png; PNG sprite sheet"])))
	row.add_child(sprite_button)

	var json_edit := LineEdit.new()
	json_edit.name = "JsonPathEdit"
	json_edit.placeholder_text = "res://... .json"
	json_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	json_edit.text = str(entry.get("json_path", ""))
	row.add_child(json_edit)

	var json_button := Button.new()
	json_button.text = "..."
	json_button.pressed.connect(func() -> void:
		_pick_layered_path(json_edit, PackedStringArray(["*.json; Aseprite JSON"])))
	row.add_child(json_button)

	var offset: Array = entry.get("offset", [0, 0]) if entry.get("offset") is Array else [0, 0]
	var offset_x := _layered_offset_spin("OffsetX", offset[0] if offset.size() > 0 else 0)
	row.add_child(offset_x)
	var offset_y := _layered_offset_spin("OffsetY", offset[1] if offset.size() > 1 else 0)
	row.add_child(offset_y)

	var up_button := Button.new()
	up_button.text = "↑"
	up_button.custom_minimum_size = Vector2(28, 0)
	up_button.pressed.connect(func() -> void: _move_layered_row(row, -1))
	row.add_child(up_button)

	var down_button := Button.new()
	down_button.text = "↓"
	down_button.custom_minimum_size = Vector2(28, 0)
	down_button.pressed.connect(func() -> void: _move_layered_row(row, 1))
	row.add_child(down_button)

	var remove_button := Button.new()
	remove_button.text = "✕"
	remove_button.custom_minimum_size = Vector2(28, 0)
	remove_button.pressed.connect(func() -> void: row.queue_free())
	row.add_child(remove_button)

	parts_container.add_child(row)
	return row


func _layered_offset_spin(node_name: String, value: Variant) -> SpinBox:
	var spin := SpinBox.new()
	spin.name = node_name
	spin.min_value = -512.0
	spin.max_value = 512.0
	spin.step = 1.0
	spin.suffix = " px"
	spin.custom_minimum_size = Vector2(96, 0)
	spin.value = float(value) if value is int or value is float else 0.0
	return spin


func _pick_layered_path(target: LineEdit, filters: PackedStringArray) -> void:
	_open_file_picker(filters, func(path: String) -> void: target.text = path)


func _move_layered_row(row: HBoxContainer, delta: int) -> void:
	var container := row.get_parent()
	if container == null:
		return
	var target := row.get_index() + delta
	if target < 0 or target >= container.get_child_count():
		return
	container.move_child(row, target)


func _collect_layered_parts() -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	if parts_container == null:
		return parts
	for child in parts_container.get_children():
		if not child is HBoxContainer:
			continue
		var name_edit := child.get_node_or_null("NameEdit") as LineEdit
		if name_edit == null:
			continue
		var sprite_edit := child.get_node_or_null("SpritePathEdit") as LineEdit
		var json_edit := child.get_node_or_null("JsonPathEdit") as LineEdit
		var offset_x := child.get_node_or_null("OffsetX") as SpinBox
		var offset_y := child.get_node_or_null("OffsetY") as SpinBox
		parts.append({
			"name": name_edit.text.strip_edges(),
			"sprite_path": sprite_edit.text.strip_edges() if sprite_edit != null else "",
			"json_path": json_edit.text.strip_edges() if json_edit != null else "",
			"offset": [
				int(offset_x.value) if offset_x != null else 0,
				int(offset_y.value) if offset_y != null else 0,
			],
		})
	return parts


# ─── Layered variations ───────────────────────────────────────────────────────

func _add_layered_variation_row(entry: Dictionary = {}) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_edit := LineEdit.new()
	name_edit.name = "NameEdit"
	name_edit.placeholder_text = "Variation name"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text = str(entry.get("name", ""))
	row.add_child(name_edit)

	var every_loops := _layered_number_spin("EveryLoops", 1.0, 999.0, 1.0, entry.get("every_loops", 1))
	row.add_child(every_loops)

	var jitter_loops := _layered_number_spin("JitterLoops", 0.0, 99.0, 1.0, entry.get("jitter_loops", 0))
	row.add_child(jitter_loops)

	var phase_frames := _layered_number_spin("PhaseFrames", 0.0, 999.0, 1.0, entry.get("phase_frames", 0))
	row.add_child(phase_frames)

	var weight := _layered_number_spin("Weight", 0.0, 100.0, 0.1, entry.get("weight", 1.0))
	row.add_child(weight)

	var cooldown_loops := _layered_number_spin("CooldownLoops", 0.0, 999.0, 1.0, entry.get("cooldown_loops", 0))
	row.add_child(cooldown_loops)

	var tracks_edit := LineEdit.new()
	tracks_edit.name = "TracksEdit"
	tracks_edit.placeholder_text = "Arms:idle_tuck, Group 1:idle_yawn"
	tracks_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tracks: Array = entry.get("tracks", []) if entry.get("tracks") is Array else []
	tracks_edit.text = _tracks_to_text(tracks)
	row.add_child(tracks_edit)

	var remove_button := Button.new()
	remove_button.text = "✕"
	remove_button.custom_minimum_size = Vector2(28, 0)
	remove_button.pressed.connect(func() -> void: row.queue_free())
	row.add_child(remove_button)

	variations_container.add_child(row)
	return row


func _layered_number_spin(node_name: String, minimum: float, maximum: float, step: float, value: Variant) -> SpinBox:
	var spin := SpinBox.new()
	spin.name = node_name
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.custom_minimum_size = Vector2(84, 0)
	spin.value = float(value) if value is int or value is float else minimum
	return spin


func _tracks_to_text(tracks: Array) -> String:
	var segments: PackedStringArray = []
	for track in tracks:
		if not track is Dictionary:
			continue
		var part_name := str(track.get("part", "")).strip_edges()
		var clip_name := str(track.get("clip", "")).strip_edges()
		if part_name.is_empty() and clip_name.is_empty():
			continue
		segments.append("%s:%s" % [part_name, clip_name])
	return ", ".join(segments)


func _parse_tracks_text(text: String) -> Array[Dictionary]:
	var tracks: Array[Dictionary] = []
	for segment in text.split(","):
		var trimmed := segment.strip_edges()
		if trimmed.is_empty():
			continue
		var split_index := trimmed.find(":")
		if split_index < 0:
			tracks.append({"part": trimmed, "clip": ""})
			continue
		tracks.append({
			"part": trimmed.substr(0, split_index).strip_edges(),
			"clip": trimmed.substr(split_index + 1).strip_edges(),
		})
	return tracks


func _collect_layered_variations() -> Array[Dictionary]:
	var variations: Array[Dictionary] = []
	if variations_container == null:
		return variations
	for child in variations_container.get_children():
		if not child is HBoxContainer:
			continue
		var name_edit := child.get_node_or_null("NameEdit") as LineEdit
		if name_edit == null:
			continue
		var tracks_edit := child.get_node_or_null("TracksEdit") as LineEdit
		variations.append({
			"name": name_edit.text.strip_edges(),
			"tracks": _parse_tracks_text(tracks_edit.text if tracks_edit != null else ""),
			"every_loops": int(_layered_spin_value(child, "EveryLoops", 1)),
			"jitter_loops": int(_layered_spin_value(child, "JitterLoops", 0)),
			"phase_frames": int(_layered_spin_value(child, "PhaseFrames", 0)),
			"weight": _layered_spin_value(child, "Weight", 1.0),
			"cooldown_loops": int(_layered_spin_value(child, "CooldownLoops", 0)),
		})
	return variations


func _layered_spin_value(row: Node, node_name: String, fallback: float) -> float:
	var spin := row.get_node_or_null(node_name) as SpinBox
	return spin.value if spin != null else fallback


# ─── Layered frame loading and validation ─────────────────────────────────────

func _load_layered_frames(parts: Array[Dictionary], cache: Dictionary = {}) -> Dictionary:
	var frames_by_part := {}
	for part in parts:
		var part_name := str(part.get("name", "")).strip_edges()
		if cache.has(part_name) and cache[part_name] != null:
			frames_by_part[part_name] = cache[part_name]
			continue
		var sprite_path := str(part.get("sprite_path", "")).strip_edges()
		var json_path := str(part.get("json_path", "")).strip_edges()
		if sprite_path.is_empty() or json_path.is_empty():
			return {
				"ok": false,
				"error": "Part '%s' needs both a sprite PNG and an Aseprite JSON path." % part_name,
				"frames_by_part": frames_by_part,
			}
		if not FileAccess.file_exists(sprite_path):
			return {
				"ok": false,
				"error": "Part '%s' sprite could not be found: %s" % [part_name, sprite_path],
				"frames_by_part": frames_by_part,
			}
		if not FileAccess.file_exists(json_path):
			return {
				"ok": false,
				"error": "Part '%s' JSON could not be found: %s" % [part_name, json_path],
				"frames_by_part": frames_by_part,
			}
		var frames := create_sprite_frames_from_json(sprite_path, json_path)
		if frames == null:
			return {
				"ok": false,
				"error": "Part '%s' could not be read from '%s'." % [part_name, json_path],
				"frames_by_part": frames_by_part,
			}
		frames_by_part[part_name] = frames
	return {"ok": true, "error": "", "frames_by_part": frames_by_part}


func _validate_layered_frames(
	parts: Array[Dictionary],
	variations: Array[Dictionary],
	frames_by_part: Dictionary
) -> String:
	if parts.is_empty():
		return "A layered mob needs at least one part."
	var seen_names := {}
	var seen_file_names := {}
	for part in parts:
		var part_name := str(part.get("name", "")).strip_edges()
		if part_name.is_empty():
			return "Every layered part needs a name."
		for forbidden in ["/", ":", "@", "\""]:
			if part_name.contains(forbidden):
				return "Part name '%s' cannot contain '%s'." % [part_name, forbidden]
		if seen_names.has(part_name):
			return "Part name '%s' is used more than once." % part_name
		seen_names[part_name] = true
		var file_name := part_name.to_snake_case()
		if file_name.is_empty():
			return "Part name '%s' has no letters or digits for its frames file." % part_name
		if seen_file_names.has(file_name):
			return "Parts '%s' and '%s' would share the frames file '%s_frames.tres'." % [
				seen_file_names[file_name], part_name, file_name
			]
		seen_file_names[file_name] = part_name

	for part in parts:
		var part_name := str(part.get("name", "")).strip_edges()
		var frames: SpriteFrames = frames_by_part.get(part_name, null)
		if frames == null:
			return "Part '%s' has no loaded frames." % part_name
		if not frames.has_animation(&"idle"):
			return "Part '%s' has no 'idle' clip." % part_name

	var reference_name := str(parts[0].get("name", "")).strip_edges()
	var reference_frames: SpriteFrames = frames_by_part[reference_name]
	var idle_count := reference_frames.get_frame_count(&"idle")
	var idle_fps := reference_frames.get_animation_speed(&"idle")
	for part in parts:
		var part_name := str(part.get("name", "")).strip_edges()
		var frames: SpriteFrames = frames_by_part[part_name]
		var part_count := frames.get_frame_count(&"idle")
		var part_fps := frames.get_animation_speed(&"idle")
		if part_count != idle_count or not is_equal_approx(part_fps, idle_fps):
			return "Part '%s' idle has %d frames at %s fps; '%s' has %d frames at %s fps." % [
				part_name, part_count, part_fps, reference_name, idle_count, idle_fps
			]

	var clip_counts := {}
	var clip_parts := {}
	for part in parts:
		var part_name := str(part.get("name", "")).strip_edges()
		var frames: SpriteFrames = frames_by_part[part_name]
		for anim_name in frames.get_animation_names():
			var clip := StringName(anim_name)
			if clip == &"default":
				continue
			var counts: Dictionary = clip_counts.get(clip, {})
			counts[part_name] = frames.get_frame_count(clip)
			clip_counts[clip] = counts
			var owners: Array = clip_parts.get(clip, [])
			if not owners.has(part_name):
				owners.append(part_name)
			clip_parts[clip] = owners

	for clip in clip_counts:
		var counts: Dictionary = clip_counts[clip]
		if counts.size() < 2:
			continue
		var first_count := int(counts.values()[0])
		for part_name in counts:
			if int(counts[part_name]) != first_count:
				return "Clip '%s' has different frame counts across parts (%s)." % [
					clip, _layered_count_summary(counts)
				]

	var seen_variations := {}
	for variation in variations:
		var variation_name := str(variation.get("name", "")).strip_edges()
		if variation_name.is_empty():
			return "Every variation needs a name."
		if seen_variations.has(variation_name):
			return "Variation name '%s' is used more than once." % variation_name
		seen_variations[variation_name] = true
		if int(variation.get("every_loops", 0)) < 1:
			return "Variation '%s' needs every_loops of at least 1." % variation_name
		if int(variation.get("jitter_loops", 0)) < 0:
			return "Variation '%s' needs jitter_loops of at least 0." % variation_name
		if int(variation.get("phase_frames", 0)) < 0:
			return "Variation '%s' needs phase_frames of at least 0." % variation_name
		if float(variation.get("weight", 1.0)) < 0.0:
			return "Variation '%s' needs weight of at least 0." % variation_name
		if int(variation.get("cooldown_loops", 0)) < 0:
			return "Variation '%s' needs cooldown_loops of at least 0." % variation_name
		var tracks: Array = variation.get("tracks", []) if variation.get("tracks") is Array else []
		if tracks.is_empty():
			return "Variation '%s' needs at least one track." % variation_name
		for track in tracks:
			if not track is Dictionary:
				return "Variation '%s' has a malformed track." % variation_name
			var track_part := str(track.get("part", "")).strip_edges()
			var track_clip := str(track.get("clip", "")).strip_edges()
			if track_part.is_empty() or track_clip.is_empty():
				return "Variation '%s' has a track without both a part and a clip." % variation_name
			var frames: SpriteFrames = frames_by_part.get(track_part, null)
			if frames == null:
				return "Variation '%s' references unknown part '%s'." % [variation_name, track_part]
			if not frames.has_animation(StringName(track_clip)):
				return "Variation '%s' needs clip '%s' on part '%s'." % [
					variation_name, track_clip, track_part
				]

	for variation in variations:
		var phase_frames := int(variation.get("phase_frames", 0))
		if phase_frames >= idle_count and idle_count > 0:
			push_warning("MobCreator: variation '%s' phase_frames %d reaches past the %d-frame idle; using 0." % [
				str(variation.get("name", "")), phase_frames, idle_count
			])
			variation["phase_frames"] = 0

	var variation_clips := {}
	for variation in variations:
		for track in variation.get("tracks", []):
			variation_clips[StringName(str(track.get("clip", "")).strip_edges())] = true

	for part in parts:
		var part_name := str(part.get("name", "")).strip_edges()
		var frames: SpriteFrames = frames_by_part[part_name]
		var carries_clips := false
		for anim_name in frames.get_animation_names():
			if StringName(anim_name) != &"default":
				carries_clips = true
				break
		if not carries_clips:
			continue
		for clip in clip_parts:
			if variation_clips.has(clip) or clip == &"idle":
				continue
			if not frames.has_animation(clip):
				push_warning("MobCreator: part '%s' is missing clip '%s' that other parts carry." % [
					part_name, clip
				])

	var queued_names := {}
	for entry in _collect_animation_queue():
		queued_names[str(entry.get("name", ""))] = true
	for variation in variations:
		var variation_name := str(variation.get("name", ""))
		var tracks: Array = variation.get("tracks", [])
		var track_part_names := {}
		for track in tracks:
			track_part_names[str(track.get("part", "")).strip_edges()] = true
		for track in tracks:
			var clip_name := str(track.get("clip", "")).strip_edges()
			if clip_name.is_empty():
				continue
			if clip_name == "idle":
				push_warning("MobCreator: variation '%s' reuses the canonical clip name 'idle'." % variation_name)
				continue
			if queued_names.has(clip_name):
				push_warning("MobCreator: variation '%s' clip '%s' is also in the animation queue." % [
					variation_name, clip_name
				])
				continue
			var owners: Array = clip_parts.get(StringName(clip_name), [])
			for owner_name in owners:
				if not track_part_names.has(str(owner_name)):
					push_warning("MobCreator: variation '%s' clip '%s' is also a canonical clip of part '%s'." % [
						variation_name, clip_name, owner_name
					])
					break
	return ""


func _layered_count_summary(counts: Dictionary) -> String:
	var segments: PackedStringArray = []
	for part_name in counts:
		segments.append("%s=%d" % [part_name, int(counts[part_name])])
	return ", ".join(segments)


func _variation_clips(variations: Array[Dictionary]) -> Array[StringName]:
	var clips: Array[StringName] = []
	for variation in variations:
		for track in variation.get("tracks", []):
			var clip := StringName(str(track.get("clip", "")).strip_edges())
			if clip.is_empty() or clip == &"idle" or clips.has(clip):
				continue
			clips.append(clip)
	return clips


# ─── File pickers ─────────────────────────────────────────────────────────────

func _on_sprite_button_pressed() -> void:
	_open_file_picker(
		PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp; Images"]),
		func(path: String) -> void: sprite_path_edit.text = path
	)

func _on_spritesheet_json_button_pressed() -> void:
	_open_file_picker(
		PackedStringArray(["*.json; Sprite Sheet JSON"]),
		func(path: String) -> void: spritesheet_json_edit.text = path
	)

func _on_anim_tree_root_button_pressed() -> void:
	_open_file_picker(
		PackedStringArray(["*.tres, *.res; AnimationNodeStateMachine"]),
		func(path: String) -> void: anim_tree_root_path_edit.text = path
	)

func _on_loot_table_button_pressed() -> void:
	_open_file_picker(
		PackedStringArray(["*.tres, *.res; Loot Table"]),
		func(path: String) -> void: loot_table_path_edit.text = path
	)

func _on_projectile_profile_button_pressed() -> void:
	_open_file_picker(
		PackedStringArray(["*.tres, *.res; Mob Projectile Profile"]),
		func(path: String) -> void: projectile_profile_path_edit.text = path
	)

func _on_projectile_sheet_button_pressed() -> void:
	_open_file_picker(
		PackedStringArray(["*.png, *.png; Projectile Sheet"]),
		func(path: String) -> void: projectile_sheet_path_edit.text = path
	)

func _open_file_picker(filters: PackedStringArray, on_selected: Callable) -> void:
	var dialog = EditorFileDialog.new()
	dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	dialog.access = EditorFileDialog.ACCESS_RESOURCES
	dialog.filters = filters
	dialog.file_selected.connect(on_selected)
	dialog.file_selected.connect(func(_p: String) -> void: dialog.queue_free())
	dialog.canceled.connect(func() -> void: dialog.queue_free())
	# Attach to the editor's base control so it outlives this panel
	EditorInterface.get_base_control().add_child(dialog)
	dialog.popup_centered_ratio(0.7)




# ─── Create ───────────────────────────────────────────────────────────────────

func _on_create_pressed() -> void:
	var mob_name = mob_name_edit.text.strip_edges()
	status_label.text = "Creating..."
	var error_message := create_scene()
	if not error_message.is_empty():
		status_label.text = "Error: " + error_message
		push_error("MobCreator: " + error_message)
		return
	status_label.text = "Created: " + mob_name


# ─── Spec-driven creation ─────────────────────────────────────────────────────
#
# apply_mob_spec() writes a plain Dictionary onto the same widgets the "Create
# Mob" button reads, so create_scene() stays the single generation path. The
# headless entry point is addons/mobcreator/tools/create_mob_from_json.gd and
# the accepted JSON shape is addons/mobcreator/tools/example_mob_spec.json.

const ANIMATION_TRANSITION_STATES := ["idle", "run", "melee"]


func _reject_excluded_spec(spec: Dictionary) -> String:
	if spec.has("kind"):
		var kind := str(spec.get("kind", "")).strip_edges().to_lower()
		if kind != "mob":
			return "Unsupported spec kind '%s'. Only 'mob' authoring is supported in the public edition." % kind
	for key_name: String in ["npc", "npc_payload", "narrative_npc"]:
		if spec.has(key_name):
			return "Unsupported spec field '%s' = %s. NPC authoring is not available in the public edition." % [key_name, str(spec[key_name])]
	var excluded := _find_excluded_key(spec, "defense_archetype")
	if not excluded.is_empty():
		return "Unsupported spec field '%s' = %s. defense_archetype is not available in the public edition." % [excluded.get("path", "defense_archetype"), str(excluded.get("value", ""))]
	return ""


func _find_excluded_key(value: Variant, key_name: String, path: String = "") -> Dictionary:
	if value is Dictionary:
		for key in value:
			var next_path := str(key) if path.is_empty() else "%s.%s" % [path, str(key)]
			if str(key).to_lower() == key_name:
				return {"path": next_path, "value": value[key]}
			var found := _find_excluded_key(value[key], key_name, next_path)
			if not found.is_empty():
				return found
	elif value is Array:
		for index in range(value.size()):
			var next_path := ""
			if path.is_empty():
				next_path = "[%d]" % index
			else:
				next_path = "%s[%d]" % [path, index]
			var found := _find_excluded_key(value[index], key_name, next_path)
			if not found.is_empty():
				return found
	return {}


func apply_mob_spec(spec: Dictionary) -> String:
	var rejection := _reject_excluded_spec(spec)
	if not rejection.is_empty():
		return rejection
	var mob_name := str(spec.get("name", "")).strip_edges()
	var name_error := _validate_mob_name(mob_name)
	if not name_error.is_empty():
		return name_error
	mob_name_edit.text = mob_name

	mob_id_override = str(spec.get("id", "")).strip_edges()
	if not mob_id_override.is_empty() and not mob_id_override.is_valid_filename():
		return "Spec id '%s' is not a safe file name." % mob_id_override

	if spec.has("mob_type"):
		_select_option_text(mob_type_edit, str(spec["mob_type"]))
	faction_edit.text = str(spec.get("faction", ""))

	var stats_preset_name := str(spec.get("stats_preset", "")).strip_edges()
	if not stats_preset_name.is_empty():
		var preset_error := _apply_stats_preset(stats_preset_name)
		if not preset_error.is_empty():
			return preset_error

	var stats: Dictionary = spec.get("stats", {}) if spec.get("stats") is Dictionary else {}
	_apply_spin_value(stats, "max_health", base_max_health_edit)
	_apply_spin_value(stats, "defence", base_defence_edit)
	_apply_spin_value(stats, "attack", base_attack_edit)
	_apply_spin_value(stats, "dexterity", base_dexterity_edit)
	_apply_spin_value(stats, "max_mana", base_max_mana_edit)
	_apply_spin_value(stats, "mana_regeneration", mana_regeneration_edit)
	_apply_spin_value(stats, "xp_drop", base_xp_drop_edit)
	var stat_spins := _stats_spinboxes()
	for key in stats:
		if stat_spins.has(key):
			_set_stats_preset_display("Custom")
			break

	if spec.has("sprite_scale"):
		sprite_scale_value = clampf(float(spec["sprite_scale"]), 0.1, 4.0)
	if spec.has("body_radius"):
		body_radius_value = clampf(float(spec["body_radius"]), 2.0, 128.0)
	if spec.has("body_height"):
		body_height_value = clampf(float(spec["body_height"]), 4.0, 256.0)
	body_height_value = maxf(body_height_value, body_radius_value * 2.0)

	# Presets come first: _on_preset_changed() rebuilds the blackboard rows.
	if spec.has("movement_preset"):
		_select_option_text(movement_preset_edit, str(spec["movement_preset"]))
	if spec.has("combat_preset"):
		_select_option_text(combat_preset_edit, str(spec["combat_preset"]))
	_on_preset_changed(0)

	var blackboard_spec: Dictionary = spec.get("blackboard", {}) if spec.get("blackboard") is Dictionary else {}
	_apply_blackboard_overrides("movement", blackboard_spec.get("movement", {}))
	_apply_blackboard_overrides("combat", blackboard_spec.get("combat", {}))

	if spec.has("animation_mode"):
		_select_option_text(anim_mode_edit, str(spec["animation_mode"]))
	sprite_path_edit.text = str(spec.get("sprite_path", ""))
	spritesheet_json_edit.text = str(spec.get("spritesheet_json", ""))
	anim_tree_root_path_edit.text = str(spec.get("anim_tree_root_path", ""))
	if spec.has("direction_mode"):
		_select_option_text(direction_mode_edit, str(spec["direction_mode"]))
	_on_anim_mode_changed(0)

	if str(spec.get("visual_mode", "")) == "layered":
		_select_option_text(anim_mode_edit, "Layered parts")
		if parts_container != null and variations_container != null:
			_clear_container_children(parts_container)
			_clear_container_children(variations_container)
			var spec_parts: Array = spec.get("parts", []) if spec.get("parts") is Array else []
			for entry in spec_parts:
				if entry is Dictionary:
					_add_layered_part_row(entry)
			var spec_variations: Array = spec.get("variations", []) if spec.get("variations") is Array else []
			for entry in spec_variations:
				if entry is Dictionary:
					_add_layered_variation_row(entry)
		_on_anim_mode_changed(0)

	if spec.has("collision_layers"):
		collision_layers_value = int(spec["collision_layers"])
	if spec.has("collision_masks"):
		collision_masks_value = int(spec["collision_masks"])
	_sync_collision_buttons()

	save_behavior_scene_checkbox.button_pressed = bool(spec.get("save_behavior_scene", false))
	loot_table_path_edit.text = str(spec.get("loot_table_path", ""))
	projectile_profile_path_edit.text = str(spec.get("projectile_profile_path", ""))
	projectile_sheet_path_edit.text = str(spec.get("projectile_sheet_path", ""))
	projectile_frames_spin.value = float(spec.get("projectile_frames", 1))
	projectile_fps_spin.value = float(spec.get("projectile_fps", 12))

	_clear_container_children(anim_queue_container)
	var animations: Array = spec.get("animations", []) if spec.get("animations") is Array else []
	for entry in animations:
		if entry is Dictionary:
			_add_animation_row(_normalize_animation_entry(entry))

	return ""


func _select_option_text(option: OptionButton, text: String) -> void:
	if text.is_empty():
		return
	for index in range(option.item_count):
		if option.get_item_text(index).to_lower() == text.to_lower():
			option.selected = index
			return
	option.add_item(text)
	option.selected = option.item_count - 1


func _apply_spin_value(source: Dictionary, key: String, spin: SpinBox) -> void:
	if source.has(key):
		spin.value = float(source[key])


# ─── Quick Setup stats presets ───────────────────────────────────────────────

func _stats_spinboxes() -> Dictionary:
	return {
		"max_health": base_max_health_edit,
		"defence": base_defence_edit,
		"attack": base_attack_edit,
		"dexterity": base_dexterity_edit,
		"max_mana": base_max_mana_edit,
		"mana_regeneration": mana_regeneration_edit,
		"xp_drop": base_xp_drop_edit,
	}


func _canonical_stats_preset(preset_name: String) -> String:
	var wanted := preset_name.strip_edges().to_lower()
	for key in STATS_PRESETS:
		if key.to_lower() == wanted:
			return key
	return ""


func _apply_stats_preset(preset_name: String) -> String:
	var canonical := _canonical_stats_preset(preset_name)
	if canonical.is_empty():
		return "Unknown stats preset '%s'. Expected Easy, Medium, or Hard." % preset_name
	var spins := _stats_spinboxes()
	_applying_stats_preset = true
	for key in STATS_PRESETS[canonical]:
		var spin: SpinBox = spins.get(key)
		if spin != null:
			spin.value = float(STATS_PRESETS[canonical][key])
	_applying_stats_preset = false
	_set_stats_preset_display(canonical)
	return ""


func _on_stats_preset_pressed(preset_name: String) -> void:
	_apply_stats_preset(preset_name)


func _on_stats_spinbox_value_changed(_value: float) -> void:
	if _applying_stats_preset:
		return
	_set_stats_preset_display("Custom")


func _set_stats_preset_display(preset_name: String) -> void:
	_active_stats_preset = preset_name if preset_name in STATS_PRESETS or preset_name == "Custom" else "Custom"
	easy_stats_button.button_pressed = _active_stats_preset == "Easy"
	medium_stats_button.button_pressed = _active_stats_preset == "Medium"
	hard_stats_button.button_pressed = _active_stats_preset == "Hard"
	custom_stats_button.button_pressed = _active_stats_preset == "Custom"


func _apply_blackboard_overrides(namespace_: String, overrides: Dictionary) -> void:
	for key in overrides:
		if not _set_blackboard_row_value(namespace_, str(key), overrides[key]):
			_add_custom_blackboard_row(namespace_, str(key), overrides[key])


func _set_blackboard_row_value(namespace_: String, key: String, value: Variant) -> bool:
	for child in blackboard_config_container.get_children():
		if child is HBoxContainer:
			var ch := child.get_children()
			if ch.size() >= 4:
				var key_label := ch[0] as Label
				var value_control := ch[1] as Control
				var ns_label := ch[3] as Label
				if key_label and value_control and ns_label \
						and ns_label.text == namespace_ and key_label.text == key:
					if value_control is OptionButton:
						_select_option_text(value_control as OptionButton, str(value))
					else:
						(value_control as LineEdit).text = str(value)
					return true
	return false


func _add_custom_blackboard_row(namespace_: String, key: String, value: Variant) -> void:
	_add_custom_key_row()
	var row := custom_keys_container.get_child(custom_keys_container.get_child_count() - 1) as HBoxContainer
	if row == null:
		return
	var ch := row.get_children()
	(ch[0] as LineEdit).text = key
	(ch[1] as LineEdit).text = str(value)
	var type_option := ch[2] as OptionButton
	var type_name := "String"
	if value is bool:
		type_name = "bool"
	elif value is int:
		type_name = "int"
	elif value is float:
		type_name = "float"
	for index in range(type_option.item_count):
		if type_option.get_item_text(index) == type_name:
			type_option.selected = index
			break
	var ns_option := ch[3] as OptionButton
	for index in range(ns_option.item_count):
		if ns_option.get_item_text(index) == namespace_:
			ns_option.selected = index
			break


func _normalize_animation_entry(entry: Dictionary) -> Dictionary:
	var normalized := entry.duplicate()
	normalized["direction_mode"] = _index_of_option(DIRECTION_MODES, str(entry.get("direction_mode", "8-dir")))
	normalized["transitions_from"] = _index_of_option(ANIMATION_TRANSITION_STATES, str(entry.get("transitions_from", "idle")))
	normalized["transitions_to"] = _index_of_option(ANIMATION_TRANSITION_STATES, str(entry.get("transitions_to", "idle")))
	return normalized


func _index_of_option(options: Array, value: String) -> int:
	for index in range(options.size()):
		if str(options[index]).to_lower() == value.to_lower():
			return index
	return 0


func _clear_container_children(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _sync_collision_buttons() -> void:
	for index in range(16):
		var layer_button := collision_layers_grid.get_child(index) as Button
		if layer_button:
			layer_button.button_pressed = (collision_layers_value & (1 << index)) != 0
		var mask_button := collision_masks_grid.get_child(index) as Button
		if mask_button:
			mask_button.button_pressed = (collision_masks_value & (1 << index)) != 0


# ─── Experimental: Animation Queue ───────────────────────────────────────────

func _on_add_animation_pressed() -> void:
	_add_animation_row()

func _add_animation_row(anim_data: Dictionary = {}) -> void:
	var row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# Animation name
	var name_edit = LineEdit.new()
	name_edit.placeholder_text = "e.g. dash"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text = anim_data.get("name", "")
	name_edit.name = "NameEdit"
	row.add_child(name_edit)

	# Directional toggle
	var directional_check = CheckBox.new()
	directional_check.text = "Dir?"
	directional_check.button_pressed = anim_data.get("directional", false)
	directional_check.name = "DirectionalCheck"
	row.add_child(directional_check)

	# Direction mode dropdown (visible when directional)
	var dir_mode_opt = OptionButton.new()
	for mode in DIRECTION_MODES:
		dir_mode_opt.add_item(mode)
	dir_mode_opt.selected = anim_data.get("direction_mode", 0)
	dir_mode_opt.visible = directional_check.button_pressed
	dir_mode_opt.name = "DirModeOpt"
	row.add_child(dir_mode_opt)

	# Advance expression (AnimationTree only)
	var advance_edit = LineEdit.new()
	advance_edit.placeholder_text = "e.g. is_dashing"
	advance_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	advance_edit.text = anim_data.get("advance", "")
	advance_edit.name = "AdvanceEdit"
	row.add_child(advance_edit)

	# Transitions from
	var from_opt = OptionButton.new()
	from_opt.add_item("idle")
	from_opt.add_item("run")
	from_opt.add_item("melee")
	from_opt.selected = anim_data.get("transitions_from", 0)
	from_opt.name = "FromOpt"
	row.add_child(from_opt)

	# Transitions to
	var to_opt = OptionButton.new()
	to_opt.add_item("idle")
	to_opt.add_item("run")
	to_opt.add_item("melee")
	to_opt.selected = anim_data.get("transitions_to", 0)
	to_opt.name = "ToOpt"
	row.add_child(to_opt)

	# Remove button
	var remove_btn = Button.new()
	remove_btn.text = "-"
	remove_btn.custom_minimum_size = Vector2(28, 0)
	remove_btn.pressed.connect(func(): _remove_animation_row(row))
	row.add_child(remove_btn)

	# Connect directional toggle to show/hide direction mode
	directional_check.toggled.connect(func(pressed: bool): dir_mode_opt.visible = pressed)

	anim_queue_container.add_child(row)

func _remove_animation_row(row: HBoxContainer) -> void:
	row.queue_free()

func _collect_animation_queue() -> Array[Dictionary]:
	var queue: Array[Dictionary] = []
	for child in anim_queue_container.get_children():
		if child is HBoxContainer:
			var ch = child.get_children()
			if ch.size() >= 6:
				var name_edit = ch[0] as LineEdit
				var dir_check = ch[1] as CheckBox
				var dir_mode = ch[2] as OptionButton
				var advance = ch[3] as LineEdit
				var from_opt = ch[4] as OptionButton
				var to_opt = ch[5] as OptionButton

				var name_text = name_edit.text.strip_edges()
				if name_text.is_empty():
					continue

				# Validate: warn if collides with default or has spaces
				var defaults = ["idle", "run", "melee", "melee_2", "bow_charge", "bow_hold", "bow_release", "block", "hurt", "death"]
				if name_text in defaults:
					push_warning("Animation name '%s' collides with default animation" % name_text)
				if " " in name_text:
					push_warning("Animation name '%s' contains spaces" % name_text)

				queue.append({
					"name": name_text,
					"directional": dir_check.button_pressed,
					"direction_mode": dir_mode.selected,
					"advance": advance.text.strip_edges(),
					"transitions_from": from_opt.selected,
					"transitions_to": to_opt.selected
				})
	return queue

# ─── Blackboard value collection ──────────────────────────────────────────────

func _collect_blackboard_values(namespace_: String) -> Dictionary:
	var bb_dict: Dictionary = {}

	# Preset rows (key_label | value_edit | type_label | ns_label)
	for child in blackboard_config_container.get_children():
		if child is HBoxContainer:
			var ch = child.get_children()
			if ch.size() >= 4:
				var ns_lbl = ch[3] as Label
				if ns_lbl and ns_lbl.text == namespace_:
					var key   = (ch[0] as Label).text
					var val_s := ""
					if ch[1] is OptionButton:
						var option := ch[1] as OptionButton
						if option.selected >= 0:
							val_s = option.get_item_text(option.selected)
					elif ch[1] is LineEdit:
						val_s = (ch[1] as LineEdit).text
					var type  = (ch[2] as Label).text
					bb_dict[key] = _parse_value(val_s, type)

	# Custom rows (key_input | val_input | type_option | ns_option | + | -)
	for child in custom_keys_container.get_children():
		if child is HBoxContainer:
			var ch = child.get_children()
			if ch.size() >= 4:
				var key_input  = ch[0] as LineEdit
				var val_input  = ch[1] as LineEdit
				var type_opt   = ch[2] as OptionButton
				var ns_opt     = ch[3] as OptionButton
				if ns_opt and ns_opt.get_item_text(ns_opt.selected) == namespace_ \
						and key_input and key_input.text.strip_edges() != "":
					bb_dict[key_input.text.strip_edges()] = _parse_value(
						val_input.text,
						type_opt.get_item_text(type_opt.selected)
					)

	return bb_dict


func _parse_value(value_str: String, type: String) -> Variant:
	match type:
		"float":    return float(value_str)
		"int":      return int(value_str)
		"bool":     return value_str.to_lower() == "true"
		"NodePath": return NodePath(value_str)
		_:          return value_str


func create_sprite_frames_from_json(
    texture_path: String,
    json_path: String
) -> SpriteFrames:

	var texture := ResourceLoader.load(texture_path) as Texture2D
	print("[create_sprite_frames_from_json] texture loaded: ", texture, " from ", texture_path)
	if texture == null:
		push_error("MobCreator: sprite texture could not be loaded: " + texture_path)
		return null

	var file := FileAccess.open(json_path, FileAccess.READ)
	print("[create_sprite_frames_from_json] file opened: ", file, " from ", json_path)
	if file == null:
		push_error("MobCreator: sprite JSON could not be opened: " + json_path)
		return null
	var json_text := file.get_as_text()
	file.close()
	print("[create_sprite_frames_from_json] raw JSON text (first 200 chars): ", json_text.substr(0, 200))
	var data := JSON.parse_string(json_text)
	print("[create_sprite_frames_from_json] parsed JSON data: ", data)

	var sprite_frames := SpriteFrames.new()

	if not data is Dictionary or not data.has("meta") or not data.meta is Dictionary \
			or not data.meta.has("frameTags") or not data.meta.frameTags is Array \
			or not data.has("frames") or not data.frames is Array:
		print("[create_sprite_frames_from_json] ERROR: data is null or missing meta.frameTags. data=", data)
		return null

	print("[create_sprite_frames_from_json] frameTags count: ", data.meta.frameTags.size())
	print("[create_sprite_frames_from_json] total frames count: ", data.frames.size())

	for tag in data.meta.frameTags:
		if not tag is Dictionary or not tag.has("name") or not tag.has("from") or not tag.has("to"):
			push_error("MobCreator: invalid frame tag in sprite JSON.")
			return null
		var anim: StringName = tag.name
		print("[create_sprite_frames_from_json] processing tag: ", anim, " from ", tag.from, " to ", tag.to)
		if int(tag.from) < 0 or int(tag.to) < int(tag.from) or int(tag.to) >= data.frames.size():
			push_error("MobCreator: frame tag '%s' has an invalid range." % anim)
			return null

		sprite_frames.add_animation(anim)

		for i in range(tag.from, tag.to + 1):
			print("[create_sprite_frames_from_json]   frame index: ", i)
			var frame_data = data.frames[i]
			if not frame_data is Dictionary or not frame_data.has("frame") \
					or not frame_data.frame is Dictionary:
				push_error("MobCreator: frame %d is missing rectangle data." % i)
				return null
			var rect = frame_data.frame
			for coordinate in ["x", "y", "w", "h"]:
				if not rect.has(coordinate):
					push_error("MobCreator: frame %d is missing '%s'." % [i, coordinate])
					return null
			print("[create_sprite_frames_from_json]     frame data: x=", rect.x, " y=", rect.y, " w=", rect.w, " h=", rect.h)

			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2i(
				rect.x,
				rect.y,
				rect.w,
				rect.h
			)
			sprite_frames.add_frame(anim, atlas)

		sprite_frames.set_animation_speed(anim, 10)
		sprite_frames.set_animation_loop(anim, true)
		print("[create_sprite_frames_from_json] animation '", anim, "' done — frame count: ", sprite_frames.get_frame_count(anim))

	print("[create_sprite_frames_from_json] returning sprite_frames with ", sprite_frames.get_animation_names().size(), " animations")
	return sprite_frames

# ─── Scene creation ───────────────────────────────

func create_scene() -> String:
	var mob_name     = mob_name_edit.text.strip_edges()
	var anim_mode    = anim_mode_edit.get_item_text(anim_mode_edit.selected)
	var use_anim_tree = anim_mode == "AnimationTree"
	var layered      = anim_mode == "Layered parts"
	var validation_error := _validate_mob_name(mob_name)
	if not validation_error.is_empty():
		return validation_error

	var anim_queue := _collect_animation_queue()
	validation_error = _validate_animation_queue(anim_queue)
	if not validation_error.is_empty():
		return validation_error
	if use_anim_tree:
		validation_error = _validate_animation_tree_source(anim_tree_root_path_edit.text.strip_edges())
		if not validation_error.is_empty():
			return validation_error

	var layered_parts: Array[Dictionary] = []
	var layered_variations: Array[Dictionary] = []
	var frames_by_part := {}
	if layered:
		layered_parts = _collect_layered_parts()
		layered_variations = _collect_layered_variations()
		var loaded := _load_layered_frames(layered_parts)
		if not loaded.get("ok", false):
			return str(loaded.get("error", "Could not load the layered part frames."))
		frames_by_part = loaded.get("frames_by_part", {})
		validation_error = _validate_layered_frames(layered_parts, layered_variations, frames_by_part)
		if not validation_error.is_empty():
			return validation_error

	var database_result := _load_mobs_database()
	if not database_result.get("ok", false):
		return database_result.get("error", "Could not read mobs_db.json.")
	var db_array: Array = database_result.get("data", [])
	var mob_id := _current_mob_id()
	var duplicate_count := 0
	for existing in db_array:
		if existing is Dictionary and existing.get("id", "") == mob_id:
			duplicate_count += 1
	if duplicate_count > 1:
		return "mobs_db.json contains multiple entries with ID '%s'; resolve them before regenerating." % mob_id

	movement_preset = movement_preset_edit.get_item_text(movement_preset_edit.selected)
	combat_preset   = combat_preset_edit.get_item_text(combat_preset_edit.selected)

	var projectile_sheet_path := projectile_sheet_path_edit.text.strip_edges()
	var projectile_frames := int(projectile_frames_spin.value)
	var projectile_fps := int(projectile_fps_spin.value)
	var projectile_plan := MobProjectileAuthoring.plan_authoring(
		mob_id,
		mob_name,
		combat_preset,
		projectile_profile_path_edit.text.strip_edges(),
		projectile_sheet_path,
		projectile_frames,
		projectile_fps
	)
	if not projectile_plan.get("ok", false):
		return str(projectile_plan.get("message", "Could not plan the projectile profile."))
	var projectile_profile_path: String = projectile_plan.get("profile_path", "")
	var loaded_profile: MobProjectileProfile = projectile_plan.get("profile", null)

	var behavior_scene_path: Variant = null
	if save_behavior_scene_checkbox.button_pressed:
		behavior_scene_path = "res://addons/mobcreator/behaviors/%s_behavior.tscn" % mob_id

	var output_dir := "res://mobs/%s" % mob_name
	var scene_path := "%s/%s.tscn" % [output_dir, mob_id]
	var script_path := "%s/%s.gd" % [output_dir, mob_id]
	var stats_data_path := "res://addons/mobcreator/data/%s_stats.tres" % mob_name
	var frames_path := "%s/%s_frames.tres" % [output_dir, mob_name]
	var sm_path := "%s/%s_sm.tres" % [output_dir, mob_id]
	var part_frames_paths: Array[String] = []
	for part in layered_parts:
		var part_file_name := str(part.get("name", "")).strip_edges().to_snake_case()
		part_frames_paths.append("%s/parts/%s_frames.tres" % [output_dir, part_file_name])
	var transaction_targets := _build_generation_targets(
		mob_name,
		use_anim_tree,
		anim_queue,
		behavior_scene_path,
		scene_path,
		script_path,
		stats_data_path,
		frames_path,
		sm_path,
		layered,
		part_frames_paths
	)
	for target in projectile_plan.get("targets", PackedStringArray()):
		transaction_targets.append(str(target))
	var transaction := _begin_generation_transaction(transaction_targets)
	if not transaction.get("ok", false):
		return transaction.get("error", "Could not prepare regeneration backup.")

	if not projectile_sheet_path.is_empty():
		var registration := MobProjectileAuthoring.register_custom_visual(
			mob_id, projectile_sheet_path, projectile_frames, projectile_fps)
		if not registration.get("ok", false):
			return _abort_generation(transaction,
				str(registration.get("message", "Could not register the projectile visual.")))
		for created_dir in registration.get("created_dirs", PackedStringArray()):
			transaction["created_dirs"].append(str(created_dir))
		if loaded_profile != null:
			loaded_profile.visual_id = registration.get("visual_id", &"")
	if projectile_plan.get("mode", "") == "auto":
		var profile_save_error := ResourceSaver.save(loaded_profile, projectile_profile_path)
		if profile_save_error != OK:
			return _abort_generation(transaction, "Could not save projectile profile '%s' (%s)."
				% [projectile_profile_path, error_string(profile_save_error)])
		loaded_profile = ResourceLoader.load(
			projectile_profile_path, "", ResourceLoader.CACHE_MODE_REPLACE) as MobProjectileProfile
		if loaded_profile == null:
			return _abort_generation(transaction,
				"Saved projectile profile did not reload: '%s'." % projectile_profile_path)

	var output_dir_absolute := ProjectSettings.globalize_path(output_dir)
	var output_dir_existed := DirAccess.dir_exists_absolute(output_dir_absolute)
	if not output_dir_existed:
		var directory_error := DirAccess.make_dir_recursive_absolute(output_dir_absolute)
		if directory_error != OK:
			return _abort_generation(transaction, "Could not create mob folder '%s' (%s)." % [output_dir, error_string(directory_error)])
		transaction["created_dirs"].append(output_dir_absolute)

	var part_frames: Array[SpriteFrames] = []
	if layered:
		var parts_dir_absolute := ProjectSettings.globalize_path(output_dir + "/parts")
		if not DirAccess.dir_exists_absolute(parts_dir_absolute):
			var parts_dir_error := DirAccess.make_dir_recursive_absolute(parts_dir_absolute)
			if parts_dir_error != OK:
				return _abort_generation(transaction, "Could not create parts folder '%s/parts' (%s)." % [output_dir, error_string(parts_dir_error)])
			transaction["created_dirs"].append(parts_dir_absolute)

	# Root node
	var mob = enemy_node.new()
	mob.name = mob_name

	# Stats resource
	var stats_data = StatsData.new()
	stats_data.base_max_health = float(base_max_health_edit.value)
	stats_data.base_defence = float(base_defence_edit.value)
	stats_data.base_attack = float(base_attack_edit.value)
	stats_data.base_dexterity = float(base_dexterity_edit.value)
	stats_data.base_max_mana = float(base_max_mana_edit.value)
	stats_data.mana_regeneration = float(mana_regeneration_edit.value)
	stats_data.base_xp_drop = float(base_xp_drop_edit.value)
	var dir = DirAccess.open("res://addons/mobcreator/")
	if dir and not dir.dir_exists("data"):
		var data_dir_error := dir.make_dir("data")
		if data_dir_error != OK:
			return _abort_generation(transaction, "Could not create MobCreator data directory (%s)." % error_string(data_dir_error))
	var save_error := ResourceSaver.save(stats_data, stats_data_path)
	if save_error != OK:
		return _abort_generation(transaction, "Could not save stats resource '%s' (%s)." % [stats_data_path, error_string(save_error)])

	# Visual node is selected entirely at generation time.
	var sprite: Node2D
	if use_anim_tree:
		sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
	elif layered:
		var rig = load(MOB_RIG_PATH).new()
		rig.name = "Rig"
		rig.variations = layered_variations
		for index in range(layered_parts.size()):
			var part := layered_parts[index]
			var part_name := str(part.get("name", "")).strip_edges()
			var part_frames_resource: SpriteFrames = frames_by_part[part_name]
			save_error = ResourceSaver.save(part_frames_resource, part_frames_paths[index])
			if save_error != OK:
				return _abort_generation(transaction, "Could not save part frames '%s' (%s)." % [part_frames_paths[index], error_string(save_error)])
			var reloaded_frames := ResourceLoader.load(part_frames_paths[index], "", ResourceLoader.CACHE_MODE_REPLACE) as SpriteFrames
			if reloaded_frames == null:
				return _abort_generation(transaction, "Saved part frames did not reload: '%s'." % part_frames_paths[index])
			part_frames.append(reloaded_frames)
			var part_offset: Array = part.get("offset", [0, 0]) if part.get("offset") is Array else [0, 0]
			var part_node := AnimatedSprite2D.new()
			part_node.name = part_name
			part_node.sprite_frames = reloaded_frames
			part_node.position = Vector2(
				float(part_offset[0]) if part_offset.size() > 0 else 0.0,
				float(part_offset[1]) if part_offset.size() > 1 else 0.0
			)
			part_node.centered = true
			rig.add_child(part_node)
			part_node.owner = mob
		sprite = rig
	else:
		var animated_sprite := AnimatedSprite2D.new()
		if sprite_path_edit.text.strip_edges() != "":
			if spritesheet_json_edit.text.strip_edges() != "":
				var frames = create_sprite_frames_from_json(sprite_path_edit.text, spritesheet_json_edit.text)
				if frames != null:
					save_error = ResourceSaver.save(frames, frames_path)
					if save_error != OK:
						return _abort_generation(transaction, "Could not save sprite frames '%s' (%s)." % [frames_path, error_string(save_error)])
					animated_sprite.sprite_frames = ResourceLoader.load(frames_path, "", ResourceLoader.CACHE_MODE_REPLACE)
					print("Created sprite frames from JSON")
				else:
					return _abort_generation(transaction, "Could not create SpriteFrames from the selected JSON.")
			else:
				animated_sprite.sprite_frames = ResourceLoader.load(sprite_path_edit.text) as SpriteFrames
				if animated_sprite.sprite_frames == null:
					return _abort_generation(transaction, "Selected SpriteFrames resource could not be loaded: '%s'." % sprite_path_edit.text)
				print("JSON not provided, loaded SpriteFrames from %s" % sprite_path_edit.text)
		animated_sprite.name = "AnimatedSprite2D"
		sprite = animated_sprite

	mob.add_child(sprite)
	sprite.owner = mob
	sprite.scale = Vector2(sprite_scale_value, sprite_scale_value)

	var animation_flags: Dictionary = {}
	if layered:
		animation_flags = _infer_animation_flags(
			MobRig.build_union_from_frames(part_frames, _variation_clips(layered_variations)),
			anim_queue
		)
	elif not use_anim_tree:
		var animated_sprite_node := sprite as AnimatedSprite2D
		if animated_sprite_node != null and animated_sprite_node.sprite_frames != null:
			animation_flags = _infer_animation_flags(animated_sprite_node.sprite_frames, anim_queue)

	# AnimationPlayer + AnimationTree (conditional)
	if use_anim_tree:
		var anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		mob.add_child(anim_player)
		anim_player.owner = mob

		var anim_tree_node = AnimationTree.new()
		anim_tree_node.name = "AnimationTree"
		mob.add_child(anim_tree_node)
		anim_tree_node.owner = mob

		# Copy template .tres file to mob folder
		var template_result := _copy_animation_template(mob_name, anim_tree_root_path_edit.text.strip_edges())
		if not template_result.get("ok", false):
			return _abort_generation(transaction, template_result.get("error", "Could not copy AnimationTree template."))
		sm_path = template_result.get("path", sm_path)
		var sidecar_error := _generate_animation_sidecars(mob_name, anim_queue, sm_path)
		if sidecar_error != OK:
			return _abort_generation(transaction, "Could not generate AnimationTree sidecars (%s)." % error_string(sidecar_error))

		var sm_resource = ResourceLoader.load(sm_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		if sm_resource == null:
			return _abort_generation(transaction, "Generated AnimationTree resource could not be reloaded: '%s'." % sm_path)
		anim_tree_node.tree_root = sm_resource
		anim_tree_node.anim_player = anim_tree_node.get_path_to(anim_player)


	# Blackboard
	var blackboard = Blackboard.new()
	blackboard.name = "Blackboard"
	mob.add_child(blackboard)
	blackboard.owner = mob

	var movement_bb_dict = _collect_blackboard_values("movement")
	var combat_bb_dict   = _collect_blackboard_values("combat")

	var blackboard_values := movement_bb_dict.duplicate()
	blackboard_values.merge(combat_bb_dict, true)
	blackboard.blackboard = blackboard_values

	# BeehaveTree
	var behavior_tree = _build_beehave_tree()

	# Behavior scene (optional standalone save)
	if save_behavior_scene_checkbox.button_pressed:
		var behavior_save_error := _save_behavior_scene(behavior_tree, behavior_scene_path)
		if behavior_save_error != OK:
			return _abort_generation(transaction, "Could not save behavior scene '%s' (%s)." % [behavior_scene_path, error_string(behavior_save_error)])
		var loaded = ResourceLoader.load(behavior_scene_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		if loaded:
			behavior_tree = loaded.instantiate()
		else:
			return _abort_generation(transaction, "Could not reload saved behavior scene '%s'." % behavior_scene_path)

	mob.add_child(behavior_tree)
	behavior_tree.owner = mob

	# Standard child nodes
	var combat_hurtbox := CombatHurtbox2D.new()
	combat_hurtbox.name = "Hurtbox"
	combat_hurtbox.faction = CombatFaction.Faction.ENEMY
	combat_hurtbox.collision_layer = 1 << 7
	combat_hurtbox.collision_mask = 1 << 6
	mob.add_child(combat_hurtbox)
	combat_hurtbox.owner = mob

	var combat_collision = CollisionShape2D.new()
	var shape_combat_collion = CapsuleShape2D.new()
	combat_collision.shape = shape_combat_collion
	shape_combat_collion.radius = body_radius_value
	shape_combat_collion.height = body_height_value

	combat_collision.name = "CollisionShape2D"
	combat_hurtbox.add_child(combat_collision)
	combat_collision.owner = mob

	var melee_hitbox := CombatHitbox2D.new()
	melee_hitbox.name = "MeleeHitbox"
	melee_hitbox.damage = float(base_attack_edit.value)
	melee_hitbox.source_faction = CombatFaction.Faction.ENEMY
	melee_hitbox.target_factions = CombatFaction.Faction.PLAYER
	melee_hitbox.collision_layer = 1 << 6
	melee_hitbox.collision_mask = 1 << 7
	mob.add_child(melee_hitbox)
	melee_hitbox.owner = mob

	var melee_collision := CollisionShape2D.new()
	melee_collision.name = "CollisionShape2D"
	var melee_shape := CapsuleShape2D.new()
	melee_shape.radius = 10.0
	melee_shape.height = 30.0
	melee_collision.shape = melee_shape
	melee_hitbox.add_child(melee_collision)
	melee_collision.owner = mob

	var collision = CollisionShape2D.new()
	var shape_collision = CapsuleShape2D.new()
	collision.shape = shape_collision
	shape_collision.radius = body_radius_value
	shape_collision.height = body_height_value
	collision.name = "CollisionShape2D"
	mob.collision_layer = 1 << 2
	mob.collision_mask = 1
	mob.add_child(collision)
	collision.owner = mob

	var hp_bar_path = DEMO_HP_BAR_PATH
	if FileAccess.file_exists(hp_bar_path):
		var health_bar = load(hp_bar_path).instantiate()
		health_bar.name = "HealthBar"
		mob.add_child(health_bar)
		health_bar.owner = mob

	var stats_node = Stats.new()
	stats_node.name = "Stats"
	mob.add_child(stats_node)
	stats_node.owner = mob
	if not _has_property(stats_node, "max_health"):
		return _abort_generation(transaction, "Stats node does not expose 'max_health'.")
	stats_node.set("max_health", float(base_max_health_edit.value))

	var status_effects = StatusEffect.new()
	status_effects.name = "StatusEffect"
	mob.add_child(status_effects)
	status_effects.owner = mob

	var area = Area2D.new()
	area.name = "Area2D"
	area.collision_layer = collision_layers_value
	area.collision_mask = collision_masks_value
	mob.add_child(area)
	area.owner = mob

	var drop_sound = AudioStreamPlayer2D.new()
	drop_sound.name = "AudioStreamPlayer2D"
	mob.add_child(drop_sound)
	drop_sound.owner = mob

	var agent = NavigationAgent2D.new()
	agent.name = "NavigationAgent2D"
	mob.add_child(agent)
	agent.owner = mob

	# StateChart
	var sc = StateChart.new()
	sc.name = "StateChart"
	mob.add_child(sc)
	sc.owner = mob

	var current_move_preset = movement_preset_edit.get_item_text(movement_preset_edit.selected)
	var current_combat_preset = combat_preset_edit.get_item_text(combat_preset_edit.selected)
	_build_state_chart_logic(sc, current_move_preset, current_combat_preset, mob)

	# Loot table
	var loot_path = loot_table_path_edit.text.strip_edges()
	if loot_path != "" and FileAccess.file_exists(loot_path):
		pass  # mob.loot_table = load(loot_path)

	# Script generation
	var backend := 0 if use_anim_tree else (2 if layered else 1)
	var script_content = _build_script_content(mob_name, backend, anim_queue, animation_flags)

	# Write files
	var script_write_error := _write_text_file(script_path, script_content)
	if script_write_error != OK:
		return _abort_generation(transaction, "Could not write generated script '%s' (%s)." % [script_path, error_string(script_write_error)])

	var mob_script = ResourceLoader.load(script_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	if mob_script == null:
		return _abort_generation(transaction, "Generated script did not load successfully: '%s'." % script_path)
	mob.set_script(mob_script)
	if loaded_profile != null:
		mob.set("projectile_profile", loaded_profile)
	# Exported values must be written after set_script(): replacing the script
	# instance resets every exported property to the new script's default.
	mob.mob_type = mob_type_edit.get_item_text(mob_type_edit.selected).to_lower()
	mob.animation_backend = backend
	mob.base_xp_drop = int(base_xp_drop_edit.value)
	mob.stats_data = ResourceLoader.load(stats_data_path, "", ResourceLoader.CACHE_MODE_REPLACE) as StatsData
	var combat_contract_error := _validate_generated_combat_contract(mob)
	if not combat_contract_error.is_empty():
		return _abort_generation(transaction, combat_contract_error)

	set_owner_recursive(mob, mob)
	var scene = PackedScene.new()
	var result = scene.pack(mob)
	if result != OK:
		return _abort_generation(transaction, "Scene packing failed (%s)." % error_string(result))

	save_error = ResourceSaver.save(scene, scene_path)
	if save_error != OK:
		return _abort_generation(transaction, "Could not save generated scene '%s' (%s)." % [scene_path, error_string(save_error)])
	if ResourceLoader.load(scene_path, "", ResourceLoader.CACHE_MODE_REPLACE) == null:
		return _abort_generation(transaction, "Generated scene did not reload successfully: '%s'." % scene_path)

	var db_write_error := _write_mobs_db_entry(
		movement_bb_dict,
		combat_bb_dict,
		behavior_scene_path,
		db_array,
		layered,
		layered_parts,
		layered_variations,
		projectile_profile_path,
		projectile_sheet_path,
		projectile_frames,
		projectile_fps
	)
	if db_write_error != OK:
		return _abort_generation(transaction, "Could not update mobs_db.json (%s)." % error_string(db_write_error))

	_commit_generation_transaction(transaction)
	return ""


# ─── Script content builder ───────────────────────────────────────────────────

const ANIMATION_TEMPLATE_PATH = "res://addons/mobcreator/templates/animation_tree_template.tres"
const DIRECTION_TOKENS := ["E", "W", "NE", "NW", "SE", "SW"]


func _infer_animation_flags(sprite_frames: SpriteFrames, anim_queue: Array) -> Dictionary:
	var flags := {
		"idle": {"directional": false},
		"run": {"directional": true},
		"melee": {"directional": true},
		"melee_2": {"directional": true},
		"bow_charge": {"directional": true},
		"bow_hold": {"directional": true},
		"bow_release": {"directional": true},
		"block": {"directional": false},
		"hurt": {"directional": true},
		"stunned": {"directional": false},
		"death": {"directional": false},
	}
	for anim in anim_queue:
		var custom_name: String = anim.get("name", "")
		if not custom_name.is_empty():
			flags[custom_name] = {"directional": bool(anim.get("directional", false))}
	for clip in sprite_frames.get_animation_names():
		var base_name := _base_animation_name(String(clip))
		if not base_name.is_empty():
			flags[base_name] = {"directional": _clip_has_direction(String(clip))}
	return flags


func _base_animation_name(clip: String) -> String:
	var parts := clip.split("_")
	if parts.size() == 3 and parts[0] == "melee":
		if parts[2].is_valid_int() and parts[1] in DIRECTION_TOKENS:
			return "melee_" + parts[2]
		if parts[1].is_valid_int() and parts[2] in DIRECTION_TOKENS:
			return "melee_" + parts[1]
	for suffix in ["_NE", "_NW", "_SE", "_SW", "_E", "_W"]:
		if clip.ends_with(suffix):
			return clip.substr(0, clip.length() - suffix.length())
	return clip


func _clip_has_direction(clip: String) -> bool:
	var parts := clip.split("_")
	for index in range(1, parts.size()):
		if parts[index] in DIRECTION_TOKENS:
			return true
	return false


func _has_property(object: Object, property_name: String) -> bool:
	for property in object.get_property_list():
		if String(property.get("name", "")) == property_name:
			return true
	return false

func _build_script_content(mob_name: String, backend: int, anim_queue: Array[Dictionary] = [], animation_flags: Dictionary = {}) -> String:
	movement_preset = movement_preset_edit.get_item_text(movement_preset_edit.selected)
	combat_preset = combat_preset_edit.get_item_text(combat_preset_edit.selected)

	var content: String
	if backend == 0:
		content = """extends enemy_node
@export var projectile_profile: MobProjectileProfile

func _ready():
	sc = $StateChart
	agent = $NavigationAgent2D
	health_bar = $HealthBar
	combat_hurtbox = $Hurtbox
	melee_hitbox = $MeleeHitbox
	mob_animation_tree = $AnimationTree
	sprite = $Sprite2D
	animation_player = $AnimationPlayer
	status_effects = $StatusEffect
	area = $Area2D
	stats = $Stats
	drop_sound = $AudioStreamPlayer2D

	blackboard = get_node_or_null("Blackboard")
	if blackboard:
		blackboard.set_value("state_chart", sc)

	# Initialize AnimationTree state machine
	if mob_animation_tree:
		mob_animation_tree.active = true
		sm = mob_animation_tree["parameters/playback"]

	_connect_lifecycle_signals()
	super._ready()
	if status_effects and status_effects.is_stunned() and sc:
		sc.send_event(&"stunned")


var _missing_animation_warnings: Dictionary = {}


func _play_anim(anim_name: StringName) -> void:
	if not sm or not _has_animation_state(anim_name):
		_warn_missing_animation(anim_name)
		return
	sm.travel(anim_name)


func _set_blend_position(state: StringName, direction: Vector2) -> void:
	if mob_animation_tree and _has_animation_state(state):
		mob_animation_tree.set("parameters/%s/blend_position" % state, direction)


func _play_directional(anim_name: StringName, direction: Vector2) -> void:
	_play_anim(anim_name)
	_set_blend_position(anim_name, direction)


func _animate_directional(anim_name: StringName, direction: Vector2) -> void:
	_play_directional(anim_name, direction)


func _is_animation_playing(anim_name: StringName) -> bool:
	if not animation_player or not animation_player.is_playing():
		return false
	var current := String(animation_player.current_animation)
	var base_name := String(anim_name)
	return current == base_name or current.begins_with(base_name + "_")


func _has_animation_available(anim_name: StringName) -> bool:
	return _has_animation_state(anim_name)


func _has_animation_state(anim_name: StringName) -> bool:
	if not mob_animation_tree or not mob_animation_tree.tree_root is AnimationNodeStateMachine:
		return false
	return (mob_animation_tree.tree_root as AnimationNodeStateMachine).has_node(anim_name)


func _warn_missing_animation(anim_name: StringName) -> void:
	if _missing_animation_warnings.has(anim_name):
		return
	_missing_animation_warnings[anim_name] = true
	push_warning("%s: animation '%s' is unavailable." % [name, anim_name])


"""
	else:
		var direction_mode = direction_mode_edit.get_item_text(direction_mode_edit.selected)
		var is_4_dir = direction_mode == "4-dir (E/W only)"

		# Build the complete default/custom animation metadata table.
		var flags_by_name: Dictionary = {}
		if animation_flags.is_empty():
			flags_by_name = {
				"idle": false,
				"run": true,
				"melee": true,
				"melee_2": true,
				"bow_charge": true,
				"bow_hold": true,
				"bow_release": true,
				"block": false,
				"hurt": true,
				"stunned": false,
				"death": false
			}
			for anim in anim_queue:
				var custom_name: String = anim.get("name", "")
				if not custom_name.is_empty():
					flags_by_name[custom_name] = anim.get("directional", false)
		else:
			for anim_name in animation_flags:
				var entry: Variant = animation_flags[anim_name]
				flags_by_name[anim_name] = bool(entry.get("directional", false)) if entry is Dictionary else bool(entry)

		var anim_dict_entries: Array[String] = []
		for anim_name in flags_by_name:
			var is_directional: bool = flags_by_name[anim_name]
			var dir_comment := " # 4-dir: W, E only" if is_4_dir and is_directional else ""
			anim_dict_entries.append('\t"%s": {"directional": %s},%s' % [anim_name, is_directional, dir_comment])

		var anim_dict_content := "\n" + "\n".join(anim_dict_entries) + "\n"

		content = """extends enemy_node
@export var projectile_profile: MobProjectileProfile

const ANIMATIONS: Dictionary = {%s}
const FOUR_DIRECTIONAL: bool = %s
""" % [anim_dict_content, str(is_4_dir).to_lower()] + """
func _ready():
	sc = $StateChart
	agent = $NavigationAgent2D
	health_bar = $HealthBar
	combat_hurtbox = $Hurtbox
	melee_hitbox = $MeleeHitbox
	sprite = $AnimatedSprite2D
	status_effects = $StatusEffect
	area = $Area2D
	stats = $Stats
	drop_sound = $AudioStreamPlayer2D

	blackboard = get_node_or_null("Blackboard")
	if blackboard:
		blackboard.set_value("state_chart", sc)

	_connect_lifecycle_signals()
	super._ready()
	if status_effects and status_effects.is_stunned() and sc:
		sc.send_event(&"stunned")


var _missing_animation_warnings: Dictionary = {}


func _play_anim(anim_name: StringName) -> void:
	_play_directional(anim_name, velocity)


func _play_directional(anim_name: StringName, direction: Vector2) -> void:
	if not sprite or not sprite.sprite_frames:
		_warn_missing_animation(anim_name)
		return
	var clip_name := _animation_clip_name(anim_name, direction)
	var metadata: Dictionary = ANIMATIONS.get(String(anim_name), {"directional": false})
	var east_clip := _animation_clip_name(anim_name, Vector2.RIGHT)
	var west_clip := _animation_clip_name(anim_name, Vector2.LEFT)
	var has_east_only: bool = FOUR_DIRECTIONAL and metadata.get("directional", false) \
			and sprite.sprite_frames.has_animation(east_clip) \
			and not sprite.sprite_frames.has_animation(west_clip)
	if has_east_only:
		clip_name = east_clip
		sprite.flip_h = direction.x < 0.0
	elif not sprite.sprite_frames.has_animation(clip_name):
		_warn_missing_animation(clip_name)
		return
	else:
		sprite.flip_h = false
	sprite.play(clip_name)


func _animate_directional(anim_name: StringName, direction: Vector2) -> void:
	_play_directional(anim_name, direction)


func _is_animation_playing(anim_name: StringName) -> bool:
	if not sprite or not sprite.is_playing():
		return false
	var current := String(sprite.animation)
	var base_name := String(anim_name)
	return current == base_name or current.begins_with(base_name + "_")


func _has_animation_available(anim_name: StringName) -> bool:
	if not sprite or not sprite.sprite_frames:
		return false
	var metadata: Dictionary = ANIMATIONS.get(String(anim_name), {"directional": false})
	if not metadata.get("directional", false):
		return sprite.sprite_frames.has_animation(anim_name)
	var prefix := String(anim_name) + "_"
	for clip_name in sprite.sprite_frames.get_animation_names():
		if String(clip_name).begins_with(prefix):
			return true
	return false


func _animation_clip_name(anim_name: StringName, direction: Vector2) -> StringName:
	var metadata: Dictionary = ANIMATIONS.get(String(anim_name), {"directional": false})
	if metadata.get("directional", false):
		# Combo clips use melee_E_2 rather than melee_2_E.
		var base_name := String(anim_name)
		if base_name.begins_with("melee_"):
			return StringName("melee_%s_%s" % [_dir_suffix(direction), base_name.trim_prefix("melee_")])
		return StringName("%s_%s" % [anim_name, _dir_suffix(direction)])
	return anim_name


func _warn_missing_animation(anim_name: StringName) -> void:
	if _missing_animation_warnings.has(anim_name):
		return
	_missing_animation_warnings[anim_name] = true
	push_warning("%s: animation '%s' is unavailable." % [name, anim_name])


func _dir_suffix(dir: Vector2) -> String:
	var ax := absf(dir.x)
	var ay := absf(dir.y)"""

		if is_4_dir:
			content += """
	return "E" if dir.x >= 0.0 else "W"

"""
		else:
			content += """
	if ax >= ay:
		return "E" if dir.x >= 0.0 else "W"
	else:
		if dir.y > 0.0:
			return "SE" if dir.x >= 0.0 else "SW"
		else:
			return "NE" if dir.x >= 0.0 else "NW"

"""

	content += _generate_lifecycle_handler_methods()
	content += _generate_helper_methods(backend == 0)
	if backend == 2:
		content = content.replace("$AnimatedSprite2D", "$Rig")
	return content


# ─── State Handler Generation ─────────────────────────────────────────────────

func _generate_lifecycle_handler_methods() -> String:
	return """# ── GENERATED LIFECYCLE HANDLERS ────────────────────────────────
var _lifecycle_stunned: bool = false
var _lifecycle_dead: bool = false
var _death_sequence_started: bool = false
var _death_rewards_emitted: bool = false
var _stun_direction: Vector2 = Vector2.RIGHT
const DEATH_ANIMATION_TIMEOUT_MSEC: int = 2000


func _connect_lifecycle_signals() -> void:
	if not sc:
		return
	var stunned_state := sc.get_node_or_null("Root/Stunned") as StateChartState
	var death_state := sc.get_node_or_null("Root/Death") as StateChartState
	if stunned_state:
		if not stunned_state.state_entered.is_connected(_on_stunned_state_entered):
			stunned_state.state_entered.connect(_on_stunned_state_entered)
		if not stunned_state.state_exited.is_connected(_on_stunned_state_exited):
			stunned_state.state_exited.connect(_on_stunned_state_exited)
	if death_state and not death_state.state_entered.is_connected(_on_death_state_entered):
		death_state.state_entered.connect(_on_death_state_entered)
	if status_effects:
		if not status_effects.effect_added.is_connected(_on_status_effect_added):
			status_effects.effect_added.connect(_on_status_effect_added)
		if not status_effects.effect_removed.is_connected(_on_status_effect_removed):
			status_effects.effect_removed.connect(_on_status_effect_removed)


func _on_status_effect_added(effect_type: String, _duration: float, _potency: float) -> void:
	if effect_type.to_lower() == "stun" and not _lifecycle_dead and sc:
		sc.send_event(&"stunned")


func _on_status_effect_removed(effect_type: String) -> void:
	if effect_type.to_lower() == "stun" and _lifecycle_stunned and not _lifecycle_dead and sc:
		sc.send_event(&"stun_ended")


func _on_stunned_state_entered() -> void:
	if _lifecycle_dead:
		return
	_lifecycle_stunned = true
	_stun_direction = velocity.normalized()
	if _stun_direction == Vector2.ZERO:
		_stun_direction = Vector2.RIGHT
	velocity = Vector2.ZERO
	_reset_melee_combo()
	_set_lifecycle_ai_suspended(true)
	if _has_animation_available(&"stunned"):
		_play_directional(&"stunned", _stun_direction)
	else:
		_play_directional(&"hurt", _stun_direction)


func _on_stunned_state_exited() -> void:
	_lifecycle_stunned = false
	if _lifecycle_dead:
		return
	_set_lifecycle_ai_suspended(false)
	_play_anim(&"idle")


func _on_died() -> void:
	if _lifecycle_dead:
		return
	_lifecycle_dead = true
	_reset_melee_combo()
	if sc:
		sc.send_event(&"died")
		call_deferred("_ensure_death_sequence_started")
	else:
		_begin_death_sequence()


func _on_death_state_entered() -> void:
	_lifecycle_dead = true
	_begin_death_sequence()


func _ensure_death_sequence_started() -> void:
	if _lifecycle_dead and not _death_sequence_started:
		_begin_death_sequence()


func _begin_death_sequence() -> void:
	if _death_sequence_started:
		return
	_death_sequence_started = true
	velocity = Vector2.ZERO
	_reset_melee_combo()
	_set_lifecycle_ai_suspended(true)
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	if combat_hurtbox:
		combat_hurtbox.enabled = false
	cancel_attack_window()
	if area:
		area.monitoring = false
		area.monitorable = false
	_play_anim(&"death")
	_wait_for_death_animation()


func _wait_for_death_animation() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var deadline := Time.get_ticks_msec() + DEATH_ANIMATION_TIMEOUT_MSEC
	while _is_animation_playing(&"death") and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_finalize_death()


func _finalize_death() -> void:
	if _death_rewards_emitted:
		return
	_death_rewards_emitted = true
	died.emit(base_xp_drop, position)
	if loot_table:
		var loot_generator := get_node_or_null("/root/LootGenerator")
		if loot_generator != null and loot_generator.has_method("spawn_loot"):
			loot_generator.call("spawn_loot", loot_table, global_position)
	if drop_sound and drop_sound.stream:
		drop_sound.play(0.0)
	queue_free()


func _set_lifecycle_ai_suspended(suspended: bool) -> void:
	if _lifecycle_dead:
		suspended = true
	var ai_tree := get_node_or_null("BeehaveTree")
	if ai_tree:
		ai_tree.process_mode = Node.PROCESS_MODE_DISABLED if suspended else Node.PROCESS_MODE_INHERIT
	if agent:
		agent.process_mode = Node.PROCESS_MODE_DISABLED if suspended else Node.PROCESS_MODE_INHERIT
	if suspended:
		velocity = Vector2.ZERO


"""


func _generate_state_handler_methods(move_p: String, combat_p: String) -> String:
	var output: String = "# ── GENERATED STATE HANDLERS ───────────────────────────────────\n"

	# 1. Identify all unique states from the selected presets
	var active_states: Array = []
	if STATE_CHART_MAPPING["Movement"].has(move_p):
		active_states.append_array(STATE_CHART_MAPPING["Movement"][move_p])
	if STATE_CHART_MAPPING["Combat"].has(combat_p):
		active_states.append_array(STATE_CHART_MAPPING["Combat"][combat_p])

	# 2. Generate the logic blocks for each state
	for s in active_states:
		output += _state_block(s.to_lower())


	return output


func _state_block(s: String) -> String:
	match s.to_lower():
		# ── PASSIVE / MOVEMENT STATES ─────────────────────────────────────────
		"idle":
			return """func _on_idle_state_entered() -> void:
	_set_tree_move_state(false)
	velocity = Vector2.ZERO
	_play_anim("idle")


func _on_idle_state_processing(_delta: float) -> void:
	pass


func _on_idle_state_exited() -> void:
	pass

"""

		"patrolling":
			return """func _on_patrolling_state_entered() -> void:
	_set_tree_move_state(true)
	_play_anim("run")
	_pick_new_wander_target()


func _on_patrolling_state_processing(delta: float) -> void:
	if not agent or agent.is_navigation_finished():
		sc.send_event("idle")
		return
	var next_path_pos = agent.get_next_path_position()
	var direction = global_position.direction_to(next_path_pos)
	var intended_velocity = direction * (speed * 0.6)
	velocity = velocity.lerp(intended_velocity, delta * accel)


func _on_patrolling_state_exited() -> void:
	pass

"""

		"wandering":
			return """var _wander_timer: float = 0.0


func _on_wandering_state_entered() -> void:
	_set_tree_move_state(true)
	_play_anim("run")
	_wander_timer = 0.0
	_pick_new_wander_target()


func _on_wandering_state_processing(delta: float) -> void:
	_wander_timer += delta
	var wander_interval: float = blackboard.get_value("wander_interval") if blackboard else 2.0
	if _wander_timer >= wander_interval:
		_wander_timer = 0.0
		_pick_new_wander_target()
		return
	if not agent or agent.is_navigation_finished():
		return
	var next_path_pos = agent.get_next_path_position()
	var direction = global_position.direction_to(next_path_pos)
	velocity = velocity.lerp(direction * (speed * 0.6), delta * accel)


func _on_wandering_state_exited() -> void:
	pass

"""

		"charging":
			return """func _on_charging_state_entered() -> void:
	_set_tree_move_state(true)
	_play_anim("run")


func _on_charging_state_processing(delta: float) -> void:
	if not player or not agent: return
	var charge_multiplier: float = blackboard.get_value("charge_speed_multiplier") if blackboard else 2.0
	var distance_to_player = global_position.distance_to(player.global_position)
	if distance_to_player > attack_range:
		agent.target_position = player.global_position
		var next_path_pos = agent.get_next_path_position()
		var direction = global_position.direction_to(next_path_pos)
		velocity = velocity.lerp(direction * (speed * charge_multiplier), delta * accel)
	else:
		sc.send_event("attack")


func _on_charging_state_exited() -> void:
	pass

"""

		"strafing":
			return """func _on_strafing_state_entered() -> void:
	_set_tree_move_state(true)
	_play_anim("run")


func _on_strafing_state_processing(delta: float) -> void:
	if not player: return
	var strafe_radius: float = blackboard.get_value("strafe_radius") if blackboard else 120.0
	var strafe_speed: float  = blackboard.get_value("strafe_speed")  if blackboard else 80.0
	var to_player = global_position.direction_to(player.global_position)
	var perpendicular = Vector2(-to_player.y, to_player.x)
	var current_dist = global_position.distance_to(player.global_position)
	var radial = to_player * (current_dist - strafe_radius)
	var intended_velocity = (radial + perpendicular * strafe_speed).normalized() * strafe_speed
	velocity = velocity.lerp(intended_velocity, delta * accel)
	if sprite:
		sprite.flip_h = to_player.x < 0


func _on_strafing_state_exited() -> void:
	pass

"""

		"fleeing":
			return """func _on_fleeing_state_entered() -> void:
	_set_tree_move_state(false)
	_play_anim("run")


func _on_fleeing_state_processing(delta: float) -> void:
	if not player: return
	var flee_multiplier: float = blackboard.get_value("flee_speed_multiplier") if blackboard else 1.5
	var dir_away = player.global_position.direction_to(global_position)
	velocity = velocity.lerp(dir_away * (speed * flee_multiplier), delta * accel)
	if sprite:
		sprite.flip_h = dir_away.x < 0


func _on_fleeing_state_exited() -> void:
	pass

"""

		# ── ACTIVE / COMBAT STATES ────────────────────────────────────────────
		"chasing":
			return """func _on_chasing_state_entered() -> void:
	_set_tree_move_state(true)
	_play_anim("run")


func _on_chasing_state_processing(delta: float) -> void:
	if not player or not agent: return
	var attack_range_val: float = blackboard.get_value("attack_range") if blackboard else 40.0
	var distance_to_player = global_position.distance_to(player.global_position)
	if distance_to_player <= attack_range_val:
		sc.send_event("attack")
		return
	agent.target_position = player.global_position
	var next_path_pos = agent.get_next_path_position()
	var direction = global_position.direction_to(next_path_pos)
	velocity = velocity.lerp(direction * speed, delta * accel)


func _on_chasing_state_exited() -> void:
	pass

"""

		"attacking":
			return """func _on_attacking_state_entered() -> void:
	_set_tree_move_state(false)
	_perform_attack()


func _on_attacking_state_processing(_delta: float) -> void:
	# Animation-driven, transition handled by animation finished signal or timer
	pass


func _on_attacking_state_exited() -> void:
	pass

"""

		"kiting":
			return """func _on_kiting_state_entered() -> void:
	_set_tree_move_state(true)
	_play_anim("run")


func _on_kiting_state_processing(delta: float) -> void:
	if not player: return
	var preferred_dist: float = blackboard.get_value("preferred_distance") if blackboard else 180.0
	var retreat_threshold: float = blackboard.get_value("retreat_threshold") if blackboard else 80.0
	var dist = global_position.distance_to(player.global_position)
	var dir_to_player = global_position.direction_to(player.global_position)
	if dist < retreat_threshold:
		# Move away
		velocity = velocity.lerp(-dir_to_player * speed, delta * accel)
	elif dist > preferred_dist:
		# Move closer
		velocity = velocity.lerp(dir_to_player * speed, delta * accel)
	else:
		# Strafe perpendicular
		var perp = Vector2(-dir_to_player.y, dir_to_player.x)
		velocity = velocity.lerp(perp * speed, delta * accel)
	if dist <= preferred_dist + 20 and dist >= preferred_dist - 20:
		sc.send_event("shoot")


func _on_kiting_state_exited() -> void:
	pass

"""

		"shooting":
			return """func _on_shooting_state_entered() -> void:
	_set_tree_move_state(false)
	_play_anim("shoot")
	_fire_projectile(blackboard.get_value("projectile_id") if blackboard else "")
	# Transition back after cooldown or animation finished
	await get_tree().create_timer(1.0 / (blackboard.get_value("fire_rate") if blackboard else 1.5)).timeout
	sc.send_event("kite")


func _on_shooting_state_processing(_delta: float) -> void:
	pass


func _on_shooting_state_exited() -> void:
	pass

"""

		"bursting":
			return """var _burst_count: int = 0


func _on_bursting_state_entered() -> void:
	_burst_count = 0
	_set_tree_move_state(false)
	_play_anim("attack")
	_burst_loop()


func _burst_loop() -> void:
	var max_burst: int = blackboard.get_value("burst_count") if blackboard else 3
	var interval: float = blackboard.get_value("burst_interval") if blackboard else 0.2
	while _burst_count < max_burst:
		_perform_attack()
		_burst_count += 1
		await get_tree().create_timer(interval).timeout
	sc.send_event("retreat")


func _on_bursting_state_processing(_delta: float) -> void:
	pass


func _on_bursting_state_exited() -> void:
	pass

"""

		"retreating":
			return """func _on_retreating_state_entered() -> void:
	_set_tree_move_state(true)
	_play_anim("run")
	var duration: float = blackboard.get_value("retreat_duration") if blackboard else 1.5
	await get_tree().create_timer(duration).timeout
	sc.send_event("chase")


func _on_retreating_state_processing(delta: float) -> void:
	if not player: return
	var dir_away = player.global_position.direction_to(global_position)
	velocity = velocity.lerp(dir_away * speed, delta * accel)
	if sprite:
		sprite.flip_h = dir_away.x < 0


func _on_retreating_state_exited() -> void:
	pass

"""

		"enraged":
			return """func _on_enraged_state_entered() -> void:
	# Apply damage multiplier
	var mult: float = blackboard.get_value("berserk_damage_multiplier") if blackboard else 2.0
	# Modify attack stat (example)
	stats_data.base_attack *= mult
	_set_tree_move_state(true)
	_play_anim("run")


func _on_enraged_state_processing(delta: float) -> void:
	if not player or not agent: return
	agent.target_position = player.global_position
	var next_path_pos = agent.get_next_path_position()
	var direction = global_position.direction_to(next_path_pos)
	velocity = velocity.lerp(direction * speed * 1.3, delta * accel)
	if global_position.distance_to(player.global_position) <= attack_range:
		sc.send_event("attack")


func _on_enraged_state_exited() -> void:
	# Revert damage multiplier
	var mult: float = blackboard.get_value("berserk_damage_multiplier") if blackboard else 2.0
	stats_data.base_attack /= mult
	pass

"""

		"signaling":
			return """func _on_signaling_state_entered() -> void:
	_set_tree_move_state(false)
	_play_anim("signal")
	var alert_range: float = blackboard.get_value("alert_range") if blackboard else 300.0
	_alert_allies(alert_range)
	await get_tree().create_timer(0.5).timeout
	sc.send_event("attack")


func _on_signaling_state_processing(_delta: float) -> void:
	pass


func _on_signaling_state_exited() -> void:
	pass

"""

		"scanning":
			return """var _scan_angle: float = 0.0


func _on_scanning_state_entered() -> void:
	_set_tree_move_state(false)
	_play_anim("idle")
	_scan_angle = 0.0


func _on_scanning_state_processing(delta: float) -> void:
	_scan_angle += delta * 90.0  # degrees per second
	if _scan_angle >= 360.0:
		_scan_angle = 0.0
	# Rotate sprite or detection cone
	if sprite:
		sprite.rotation_degrees = sin(_scan_angle * PI / 180.0) * 45.0
	if _can_see_player():
		sc.send_event("attack")


func _on_scanning_state_exited() -> void:
	if sprite:
		sprite.rotation_degrees = 0.0
	pass

"""

		# ── FALLBACK FOR UNKNOWN STATES ───────────────────────────────────────
		_:
			var template = """func _on_%s_state_entered() -> void:
	pass


func _on_%s_state_processing(_delta: float) -> void:
	pass


func _on_%s_state_exited() -> void:
	pass

"""
			return template % [s, s, s]


# ─── BeehaveTree builder ──────────────────────────────────────────────────────

func _build_beehave_tree() -> BeehaveTree:
	var tree = BeehaveTree.new()
	tree.name = "BeehaveTree"

	# A kiter's kite leaf returns RUNNING for as long as it holds distance. The
	# plain selector would then latch on that branch and never re-evaluate the
	# ranged attack, so a kiter would fire once and stop. The reactive selector
	# restarts from the first child every tick and keeps the shot cooldown live.
	var selector = SelectorReactiveComposite.new() if combat_preset == "Ranged Kiter" else SelectorComposite.new()
	tree.add_child(selector)

	var combat_mapping = COMBAT_LEAF_MAPPING[combat_preset]

	var combat_sequence = SequenceComposite.new()
	combat_sequence.name = "CombatSequence"
	selector.add_child(combat_sequence)

	if combat_mapping["condition1"] != "":
		var cond1 = _create_leaf_node(combat_mapping["condition1"], "ConditionLeaf")
		if cond1: combat_sequence.add_child(cond1)
	if combat_mapping["condition2"] != "":
		var cond2 = _create_leaf_node(combat_mapping["condition2"], "ConditionLeaf")
		if cond2: combat_sequence.add_child(cond2)
	if combat_mapping["action"] != "":
		var act = _create_leaf_node(combat_mapping["action"], "ActionLeaf")
		if act: combat_sequence.add_child(act)

	# The kiter keeps its distance while the combat sequence is not firing.
	if combat_preset == "Ranged Kiter":
		var kite_sequence = SequenceComposite.new()
		kite_sequence.name = "KiteSequence"
		selector.add_child(kite_sequence)
		var kite_target = _create_leaf_node("has_target", "ConditionLeaf")
		if kite_target: kite_sequence.add_child(kite_target)
		var kite_leaf = _create_leaf_node("kite_move", "ActionLeaf")
		if kite_leaf: kite_sequence.add_child(kite_leaf)

	var movement_mapping = PRESET_LEAF_MAPPING[movement_preset]

	if movement_preset == "Flee":
		var until_fail = UntilFailDecorator.new()
		until_fail.name = "FleeUntilSafe"
		selector.add_child(until_fail)
		var flee_seq = SequenceComposite.new()
		flee_seq.name = "FleeSequence"
		until_fail.add_child(flee_seq)
		if movement_mapping["condition"] != "":
			var c = _create_leaf_node(movement_mapping["condition"], "ConditionLeaf")
			if c: flee_seq.add_child(c)
		if movement_mapping["action"] != "":
			var a = _create_leaf_node(movement_mapping["action"], "ActionLeaf")
			if a: flee_seq.add_child(a)
	else:
		# An empty SequenceComposite returns SUCCESS, which would mask the idle
		# fallback below. Only create the movement sequence when it has work.
		if movement_mapping["condition"] != "" or movement_mapping["action"] != "":
			var move_seq = SequenceComposite.new()
			move_seq.name = "MovementSequence"
			selector.add_child(move_seq)
			if movement_mapping["condition"] != "":
				var c = _create_leaf_node(movement_mapping["condition"], "ConditionLeaf")
				if c: move_seq.add_child(c)
			if movement_mapping["action"] != "":
				var a = _create_leaf_node(movement_mapping["action"], "ActionLeaf")
				if a: move_seq.add_child(a)

	# Default idle fallback: every generated mob stands still when neither
	# combat nor the movement preset applies.
	var idle_sequence = SequenceComposite.new()
	idle_sequence.name = "IdleSequence"
	selector.add_child(idle_sequence)
	var idle_leaf = _create_leaf_node("idle", "ActionLeaf")
	if idle_leaf: idle_sequence.add_child(idle_leaf)

	return tree


func _create_leaf_node(script_name: String, node_type: String) -> Node:
	var script_path = "res://addons/mobcreator/nodes/leaves/" + script_name + ".gd"
	if not FileAccess.file_exists(script_path):
		push_warning("Leaf script not found: " + script_path)
		return null
	var script = load(script_path)
	if not script:
		push_warning("Failed to load leaf script: " + script_path)
		return null
	var node = ConditionLeaf.new() if node_type == "ConditionLeaf" else ActionLeaf.new()
	node.set_script(script)
	node.name = script_name
	return node


# ─── Behavior scene saver ─────────────────────────────────────────────────────

func _save_behavior_scene(behavior_tree: Node, scene_path: String) -> Error:
	set_owner_recursive(behavior_tree, behavior_tree)
	var scene = PackedScene.new()
	var result = scene.pack(behavior_tree)
	if result != OK:
		push_error("Failed to pack behavior scene: %d" % result)
		return result
	var addon_dir = DirAccess.open("res://addons/mobcreator/")
	if addon_dir == null:
		return ERR_CANT_OPEN
	if not addon_dir.dir_exists("behaviors"):
		result = addon_dir.make_dir("behaviors")
		if result != OK:
			return result
	result = ResourceSaver.save(scene, scene_path)
	if result != OK:
		push_error("Failed to save behavior scene to: " + scene_path)
	return result


# ─── StateChart Building ──────────────────────────────────────────────────────

func _build_state_chart_logic(sc_root: Node, _move_p: String, _combat_p: String, owner_node: Node) -> void:
	var root_state := CompoundState.new()
	root_state.name = "Root"
	sc_root.add_child(root_state)
	root_state.owner = owner_node

	var alive_state := CompoundState.new()
	alive_state.name = "Alive"
	root_state.add_child(alive_state)
	alive_state.owner = owner_node

	var resume_state := HistoryState.new()
	resume_state.name = "Resume"
	resume_state.deep = true
	alive_state.add_child(resume_state)
	resume_state.owner = owner_node

	var normal_state := AtomicState.new()
	normal_state.name = "Normal"
	alive_state.add_child(normal_state)
	normal_state.owner = owner_node

	var stunned_state := AtomicState.new()
	stunned_state.name = "Stunned"
	root_state.add_child(stunned_state)
	stunned_state.owner = owner_node

	var death_state := AtomicState.new()
	death_state.name = "Death"
	root_state.add_child(death_state)
	death_state.owner = owner_node

	root_state.initial_state = root_state.get_path_to(alive_state)
	alive_state.initial_state = alive_state.get_path_to(normal_state)
	resume_state.default_state = resume_state.get_path_to(normal_state)

	_add_transition(alive_state, stunned_state, "stunned", owner_node)
	_add_transition(alive_state, death_state, "died", owner_node)
	_add_transition(stunned_state, resume_state, "stun_ended", owner_node)
	_add_transition(stunned_state, death_state, "died", owner_node)


func _add_transition(
	from_node: StateChartState,
	to_node: StateChartState,
	event_name: String,
	owner_node: Node
) -> void:
	var trans := Transition.new()
	trans.name = "On" + event_name.to_pascal_case()
	trans.event = event_name
	from_node.add_child(trans)
	trans.to = trans.get_path_to(to_node)
	trans.owner = owner_node


# ─── mobs_db writer ─────────────────────────────────────────────────────────--

func _current_mob_id() -> String:
	return mob_id_override if not mob_id_override.is_empty() else mob_name_edit.text.strip_edges().to_snake_case()


func _build_mobs_db_entry(
	movement_bb_dict: Dictionary,
	combat_bb_dict: Dictionary,
	behavior_path: Variant,
	layered: bool = false,
	parts: Array[Dictionary] = [],
	variations: Array[Dictionary] = [],
	projectile_profile_path: String = "",
	projectile_sheet_path: String = "",
	projectile_frames: int = 1,
	projectile_fps: int = 12
) -> Dictionary:
	var entry = {
		"id": _current_mob_id(),
		"display_name": mob_name_edit.text.strip_edges(),
		"mob_type": mob_type_edit.get_item_text(mob_type_edit.selected).to_lower(),
		"faction": faction_edit.text,
		"movement_preset": movement_preset,
		"combat_preset": combat_preset,
		"blackboard_movement": movement_bb_dict,
		"blackboard_combat": combat_bb_dict,
		"behavior_scene": behavior_path,
		"projectile_profile": projectile_profile_path if not projectile_profile_path.is_empty() else null,
		"projectile_sheet_path": projectile_sheet_path,
		"projectile_frames": projectile_frames,
		"projectile_fps": projectile_fps
	}

	if layered:
		entry["visual_mode"] = "layered"
		var part_entries: Array[Dictionary] = []
		for part in parts:
			var offset: Array = part.get("offset", [0, 0]) if part.get("offset") is Array else [0, 0]
			part_entries.append({
				"name": str(part.get("name", "")).strip_edges(),
				"offset": [
					int(offset[0]) if offset.size() > 0 else 0,
					int(offset[1]) if offset.size() > 1 else 0,
				],
			})
		entry["parts"] = part_entries
		entry["variations"] = variations
	return entry


func _write_mobs_db_entry(
	movement_bb_dict: Dictionary,
	combat_bb_dict: Dictionary,
	behavior_path: Variant,
	db_array: Array,
	layered: bool = false,
	parts: Array[Dictionary] = [],
	variations: Array[Dictionary] = [],
	projectile_profile_path: String = "",
	projectile_sheet_path: String = "",
	projectile_frames: int = 1,
	projectile_fps: int = 12
) -> Error:
	var entry := _build_mobs_db_entry(
		movement_bb_dict,
		combat_bb_dict,
		behavior_path,
		layered,
		parts,
		variations,
		projectile_profile_path,
		projectile_sheet_path,
		projectile_frames,
		projectile_fps
	)

	var upsert_error := _upsert_mob_entry(db_array, entry)
	if upsert_error != OK:
		return upsert_error
	return _write_text_file(MOBS_DB_PATH, JSON.stringify(db_array, "\t"))


func _upsert_mob_entry(db_array: Array, entry: Dictionary) -> Error:
	var entry_id: String = entry.get("id", "")
	if entry_id.is_empty():
		return ERR_INVALID_DATA
	var replace_index := -1
	for index in range(db_array.size()):
		var existing = db_array[index]
		if existing is Dictionary and existing.get("id", "") == entry_id:
			if replace_index >= 0:
				return ERR_ALREADY_EXISTS
			replace_index = index
	if replace_index >= 0:
		db_array[replace_index] = entry
	else:
		db_array.append(entry)
	return OK


# ─── Utility ──────────────────────────────────────────────────────────────────

func _validate_mob_name(mob_name: String) -> String:
	if mob_name.is_empty():
		return "Name is required."
	if mob_name == "." or mob_name == ".." or not mob_name.is_valid_filename():
		return "Name '%s' is not a safe folder name." % mob_name
	if mob_name.to_snake_case().is_empty():
		return "Name must contain at least one letter or number."
	return ""


func _validate_generated_combat_contract(mob: Node) -> String:
	var hurtbox := mob.get_node_or_null("Hurtbox")
	var hitbox := mob.get_node_or_null("MeleeHitbox")
	if not hurtbox is CombatHurtbox2D:
		return "Generated scene requires Hurtbox as CombatHurtbox2D."
	if not hitbox is CombatHitbox2D:
		return "Generated scene requires MeleeHitbox as CombatHitbox2D."
	if not (hurtbox as CombatHurtbox2D).enabled:
		return "Generated Hurtbox must start enabled."
	if (hitbox as CombatHitbox2D).is_active or (hitbox as CombatHitbox2D).active_on_ready:
		return "Generated MeleeHitbox must start inactive."
	for method_name: StringName in [&"begin_attack_window", &"end_attack_window", &"cancel_attack_window"]:
		if not mob.has_method(method_name):
			return "Generated script is missing attack-window method '%s'." % method_name
	return ""


func _write_text_file(path: String, content: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(content)
	var write_error := file.get_error()
	file.close()
	return write_error


func _validate_animation_queue(anim_queue: Array[Dictionary]) -> String:
	var seen_names: Dictionary = {}
	for anim in anim_queue:
		var anim_name: String = anim.get("name", "").strip_edges()
		if anim_name.is_empty():
			continue
		if not anim_name.is_valid_identifier():
			return "Animation name '%s' must be a valid identifier." % anim_name
		if seen_names.has(anim_name):
			return "Animation name '%s' is listed more than once." % anim_name
		seen_names[anim_name] = true
	return ""


func _validate_animation_tree_source(selected_path: String) -> String:
	var source_path := selected_path if not selected_path.is_empty() else ANIMATION_TEMPLATE_PATH
	if not FileAccess.file_exists(source_path):
		return "Animation state-machine resource not found: " + source_path
	var state_machine := ResourceLoader.load(source_path, "", ResourceLoader.CACHE_MODE_REUSE)
	if not state_machine is AnimationNodeStateMachine:
		return "Animation resource must be an AnimationNodeStateMachine: " + source_path
	return ""


func _load_mobs_database() -> Dictionary:
	if not FileAccess.file_exists(MOBS_DB_PATH):
		return {"ok": true, "data": []}

	var db_file := FileAccess.open(MOBS_DB_PATH, FileAccess.READ)
	if db_file == null:
		return {
			"ok": false,
			"error": "Could not open mobs_db.json (%s)." % error_string(FileAccess.get_open_error())
		}

	var content := db_file.get_as_text()
	db_file.close()
	return _parse_mobs_database(content)


func _parse_mobs_database(content: String) -> Dictionary:
	var json := JSON.new()
	var parse_error := json.parse(content)
	if parse_error != OK:
		return {
			"ok": false,
			"error": "mobs_db.json is invalid at line %d: %s" % [json.get_error_line(), json.get_error_message()]
		}
	if not json.data is Array:
		return {"ok": false, "error": "mobs_db.json must contain a JSON array."}
	return {"ok": true, "data": json.data}


func _build_generation_targets(
	mob_name: String,
	use_anim_tree: bool,
	anim_queue: Array[Dictionary],
	behavior_scene_path: Variant,
	scene_path: String,
	script_path: String,
	stats_data_path: String,
	frames_path: String,
	sm_path: String,
	layered: bool = false,
	part_frames_paths: Array[String] = []
) -> Array[String]:
	var targets: Array[String] = [scene_path, script_path, stats_data_path, MOBS_DB_PATH]
	if not use_anim_tree and not layered and not sprite_path_edit.text.strip_edges().is_empty() \
			and not spritesheet_json_edit.text.strip_edges().is_empty():
		targets.append(frames_path)
	if layered:
		for part_frames_path in part_frames_paths:
			targets.append(part_frames_path)
	if use_anim_tree:
		targets.append(sm_path)
		var mob_folder := "res://mobs/%s/" % mob_name
		for anim in anim_queue:
			var anim_name: String = anim.get("name", "")
			var suffix := "_BS2D.tres" if anim.get("directional", false) else "_Anim.tres"
			targets.append(mob_folder + anim_name + suffix)
	if behavior_scene_path != null:
		targets.append(str(behavior_scene_path))

	var unique_targets: Array[String] = []
	for target in targets:
		if not unique_targets.has(target):
			unique_targets.append(target)
	return unique_targets


func _begin_generation_transaction(targets: Array[String]) -> Dictionary:
	var backup_dir := ProjectSettings.globalize_path(
		"res://.godot/mobcreator_backups/%d_%d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()]
	)
	var directory_error := DirAccess.make_dir_recursive_absolute(backup_dir)
	if directory_error != OK:
		return {
			"ok": false,
			"error": "Could not create regeneration backup directory (%s)." % error_string(directory_error)
		}

	var transaction := {
		"ok": true,
		"backup_dir": backup_dir,
		"snapshots": {},
		"new_files": [],
		"created_dirs": []
	}
	for index in range(targets.size()):
		var target := targets[index]
		if FileAccess.file_exists(target):
			var backup_path := backup_dir.path_join("%04d.bak" % index)
			var copy_error := DirAccess.copy_absolute(
				ProjectSettings.globalize_path(target),
				backup_path
			)
			if copy_error != OK:
				_discard_generation_backup(transaction)
				return {
					"ok": false,
					"error": "Could not back up '%s' (%s)." % [target, error_string(copy_error)]
				}
			transaction["snapshots"][target] = backup_path
		else:
			transaction["new_files"].append(target)
	return transaction


func _abort_generation(transaction: Dictionary, message: String) -> String:
	var rollback_errors := _rollback_generation_transaction(transaction)
	if rollback_errors.is_empty():
		return message
	return "%s Rollback also failed for: %s" % [message, ", ".join(rollback_errors)]


func _rollback_generation_transaction(transaction: Dictionary) -> PackedStringArray:
	var rollback_errors := PackedStringArray()
	var snapshots: Dictionary = transaction.get("snapshots", {})
	for target in snapshots:
		var restore_error := DirAccess.copy_absolute(
			snapshots[target],
			ProjectSettings.globalize_path(target)
		)
		if restore_error != OK:
			rollback_errors.append(str(target))
		elif _is_resource_path(str(target)):
			var restored_resource := ResourceLoader.load(
				str(target),
				"",
				ResourceLoader.CACHE_MODE_REPLACE
			)
			if restored_resource == null:
				rollback_errors.append(str(target) + " (cache refresh)")

	var new_files: Array = transaction.get("new_files", [])
	for target in new_files:
		if FileAccess.file_exists(target):
			var remove_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
			if remove_error != OK:
				rollback_errors.append(str(target))

	var created_dirs: Array = transaction.get("created_dirs", [])
	created_dirs.reverse()
	for directory in created_dirs:
		if DirAccess.dir_exists_absolute(directory):
			var remove_dir_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))
			if remove_dir_error != OK:
				rollback_errors.append(str(directory))

	_discard_generation_backup(transaction)
	return rollback_errors


func _commit_generation_transaction(transaction: Dictionary) -> void:
	var cleanup_errors := _discard_generation_backup(transaction)
	if not cleanup_errors.is_empty():
		push_warning("MobCreator: generation succeeded, but backup cleanup failed for: %s" % ", ".join(cleanup_errors))


func _discard_generation_backup(transaction: Dictionary) -> PackedStringArray:
	var cleanup_errors := PackedStringArray()
	var backup_dir: String = transaction.get("backup_dir", "")
	if backup_dir.is_empty():
		return cleanup_errors

	var backup_access := DirAccess.open(backup_dir)
	if backup_access:
		backup_access.list_dir_begin()
		var file_name := backup_access.get_next()
		while not file_name.is_empty():
			if not backup_access.current_is_dir():
				var backup_file := backup_dir.path_join(file_name)
				var remove_error := DirAccess.remove_absolute(backup_file)
				if remove_error != OK:
					cleanup_errors.append(backup_file)
			file_name = backup_access.get_next()
		backup_access.list_dir_end()

	if DirAccess.dir_exists_absolute(backup_dir):
		var remove_dir_error := DirAccess.remove_absolute(backup_dir)
		if remove_dir_error != OK:
			cleanup_errors.append(backup_dir)
	return cleanup_errors


func _is_resource_path(path: String) -> bool:
	var extension := path.get_extension().to_lower()
	return extension in ["gd", "tscn", "tres", "res"]


func set_owner_recursive(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		set_owner_recursive(child, owner_node)


func _copy_animation_template(mob_name: String, selected_path: String = "") -> Dictionary:
	var source_path := selected_path if not selected_path.is_empty() else ANIMATION_TEMPLATE_PATH
	if not FileAccess.file_exists(source_path):
		return {
			"ok": false,
			"error": "Animation state-machine resource not found: " + source_path
		}

	var template = ResourceLoader.load(source_path, "", ResourceLoader.CACHE_MODE_REUSE)
	if not template is AnimationNodeStateMachine:
		return {
			"ok": false,
			"error": "Animation resource must be an AnimationNodeStateMachine: " + source_path
		}

	var mob_folder = "res://mobs/" + mob_name + "/"
	var sm_path = mob_folder + mob_name.to_snake_case() + "_sm.tres"
	var mob_folder_absolute := ProjectSettings.globalize_path(mob_folder)

	if not DirAccess.dir_exists_absolute(mob_folder_absolute):
		var err = DirAccess.make_dir_recursive_absolute(mob_folder_absolute)
		if err != OK:
			return {
				"ok": false,
				"error": "Failed to create mob directory '%s' (%s)." % [mob_folder, error_string(err)]
			}

	var result = ResourceSaver.save(template, sm_path)
	if result != OK:
		return {
			"ok": false,
			"error": "Failed to save animation state machine '%s' (%s)." % [sm_path, error_string(result)]
		}

	return {"ok": true, "path": sm_path}


func _generate_animation_sidecars(mob_name: String, anim_queue: Array[Dictionary], sm_path: String) -> Error:
	if anim_queue.is_empty():
		return OK

	var mob_folder = "res://mobs/" + mob_name + "/"
	var ext_resources: Array[String] = []
	var states_entries: Array[String] = []
	var transitions_entries: Array[String] = []
	var sub_resource_id := 100  # Start from 100 to avoid conflicts with template

	for anim in anim_queue:
		var anim_name: String = anim.get("name", "")
		var is_directional: bool = anim.get("directional", false)
		var dir_mode_idx: int = anim.get("direction_mode", 0)
		var is_4_dir := dir_mode_idx == 1
		var advance_expr: String = anim.get("advance", "")
		var from_state: String = ["idle", "run", "melee"][anim.get("transitions_from", 0)]
		var to_state: String = ["idle", "run", "melee"][anim.get("transitions_to", 0)]

		if anim_name.is_empty():
			continue

		if is_directional:
			# Generate BS2D resource
			var bs2d_path: String = mob_folder + anim_name + "_BS2D.tres"
			var bs2d_content := _generate_bs2d_content(anim_name, is_4_dir, sub_resource_id)
			var write_error := _write_text_file(bs2d_path, bs2d_content)
			if write_error != OK:
				return write_error

			# Add ext_resource entry for BS2D
			var uid := _generate_fake_uid()
			ext_resources.append('[ext_resource type="AnimationNodeBlendSpace2D" uid="%s" path="%s" id="anim_%s"]' % [uid, bs2d_path, anim_name])

			# Add state entry
			states_entries.append('states/%s/node = ExtResource("anim_%s")' % [anim_name, anim_name])
			states_entries.append('states/%s/position = Vector2(%d, %d)' % [anim_name, 300 + randi() % 200, 500 + randi() % 100])
		else:
			# Generate AnimationNodeAnimation resource
			var anim_path: String = mob_folder + anim_name + "_Anim.tres"
			var anim_content := _generate_anim_content(anim_name, sub_resource_id)
			var write_error := _write_text_file(anim_path, anim_content)
			if write_error != OK:
				return write_error

			# Add ext_resource entry for Animation
			var uid := _generate_fake_uid()
			ext_resources.append('[ext_resource type="AnimationNodeAnimation" uid="%s" path="%s" id="anim_%s"]' % [uid, anim_path, anim_name])

			# Add state entry
			states_entries.append('states/%s/node = ExtResource("anim_%s")' % [anim_name, anim_name])
			states_entries.append('states/%s/position = Vector2(%d, %d)' % [anim_name, 300 + randi() % 200, 500 + randi() % 100])

		# Generate transition entries
		var transition_id := "Transition_%s_%d" % [anim_name, sub_resource_id]
		var advance_mode := "2" if advance_expr.is_empty() else "0"
		var expr_line := "" if advance_expr.is_empty() else 'advance_expression = "%s"' % advance_expr

		transitions_entries.append('[sub_resource type="AnimationNodeStateMachineTransition" id="%s"]' % transition_id)
		transitions_entries.append('advance_mode = %s' % advance_mode)
		if not expr_line.is_empty():
			transitions_entries.append(expr_line)
		transitions_entries.append("")

		# Add to transitions array
		transitions_entries.append('"%s", "%s", SubResource("%s")' % [from_state, anim_name, transition_id])

		sub_resource_id += 1

	# Modify the SM .tres file
	return _modify_sm_tres(sm_path, ext_resources, states_entries, transitions_entries)


func _generate_bs2d_content(anim_name: String, is_4_dir: bool, base_id: int) -> String:
	var content := "[gd_resource type=\"AnimationNodeBlendSpace2D\" format=3]\n\n"
	var sub_id := base_id

	if is_4_dir:
		# 4-dir: W and E only
		content += "[sub_resource type=\"AnimationNodeAnimation\" id=\"Animation_%d\"]\n" % sub_id
		content += "animation = &\"%s_W\"\n\n" % anim_name
		sub_id += 1

		content += "[sub_resource type=\"AnimationNodeAnimation\" id=\"Animation_%d\"]\n" % sub_id
		content += "animation = &\"%s_E\"\n\n" % anim_name
		sub_id += 1

		content += "[resource]\n"
		content += "blend_point_0/node = SubResource(\"Animation_%d\")\n" % base_id
		content += "blend_point_0/pos = Vector2(-1, 0)\n"
		content += "blend_point_1/node = SubResource(\"Animation_%d\")\n" % (base_id + 1)
		content += "blend_point_1/pos = Vector2(1, 0)\n"
		content += "blend_mode = 1\n"
	else:
		# 8-dir: W, E, SW, SE, NW, NE
		var dirs := ["W", "E", "SW", "SE", "NW", "NE"]
		var poses := ["Vector2(-1, 0)", "Vector2(1, 0)", "Vector2(-0.1, 0.1)", "Vector2(0.1, 0.1)", "Vector2(-0.1, -0.1)", "Vector2(0.1, -0.1)"]

		for i in range(6):
			content += "[sub_resource type=\"AnimationNodeAnimation\" id=\"Animation_%d\"]\n" % sub_id
			content += "animation = &\"%s_%s\"\n\n" % [anim_name, dirs[i]]
			sub_id += 1

		content += "[resource]\n"
		for i in range(6):
			content += "blend_point_%d/node = SubResource(\"Animation_%d\")\n" % [i, base_id + i]
			content += "blend_point_%d/pos = %s\n" % [i, poses[i]]
		content += "blend_mode = 1\n"
		content += "sync = true\n"

	return content


func _generate_anim_content(anim_name: String, base_id: int) -> String:
	var content := "[gd_resource type=\"AnimationNodeAnimation\" format=3]\n\n"
	content += "[resource]\n"
	content += "animation = &\"%s\"\n" % anim_name
	return content


func _modify_sm_tres(sm_path: String, ext_resources: Array[String], states: Array[String], transitions: Array[String]) -> Error:
	if ext_resources.is_empty():
		return OK

	var file := FileAccess.open(sm_path, FileAccess.READ)
	if not file:
		push_error("Failed to read SM file: " + sm_path)
		return FileAccess.get_open_error()

	var content := file.get_as_text()
	file.close()

	# Insert ext_resources after the first line (gd_resource declaration)
	var lines := content.split("\n")
	var new_lines: Array[String] = []
	var inserted_resources := false
	var in_resource_section := false

	for line in lines:
		if line.begins_with("[ext_resource") or line.begins_with("[sub_resource"):
			if not inserted_resources:
				# Insert new ext_resources before existing ones
				for ext in ext_resources:
					new_lines.append(ext)
				inserted_resources = true
			in_resource_section = true

		if line.begins_with("[resource]"):
			if not inserted_resources:
				for ext in ext_resources:
					new_lines.append(ext)
				inserted_resources = true
			in_resource_section = true

		new_lines.append(line)

	# Append states and transitions to the [resource] section
	var final_content := "\n".join(new_lines)

	# Find the [resource] section and append states
	var resource_idx := final_content.find("[resource]")
	if resource_idx >= 0:
		var before := final_content.substr(0, resource_idx + 11)  # +11 for "[resource]\n"
		var after := final_content.substr(resource_idx + 11)

		# Insert states after [resource] line
		var states_block := "\n".join(states) + "\n" if not states.is_empty() else ""
		final_content = before + states_block + after

		# Append transitions to the transitions array if present
		if not transitions.is_empty():
			# Find transitions line
			var trans_idx := final_content.find("transitions = [")
			if trans_idx >= 0:
				var trans_start := trans_idx + 15  # length of 'transitions = ['
				var trans_end := final_content.find("]", trans_start)
				if trans_end >= 0:
					var before_trans := final_content.substr(0, trans_end)
					var after_trans := final_content.substr(trans_end)
					var trans_entries := ", ".join(transitions)
					final_content = before_trans + ", " + trans_entries + after_trans

	# Write modified content
	return _write_text_file(sm_path, final_content)


func _generate_fake_uid() -> String:
	# Generate a fake UID for ext_resource references
	var chars := "abcdefghijklmnopqrstuvwxyz0123456789"
	var result := "uid://"
	for i in range(13):
		result += chars[randi() % chars.length()]
	return result


func _generate_helper_methods(use_anim_tree: bool) -> String:
	var output: String = "

	# ── HELPER METHODS ────────────────────────────────────────────
var _melee_combo_index: int = 0
var _melee_combo_deadline_msec: int = 0
var _melee_attack_token: int = 0
var _melee_combo_length_warned: bool = false
var _melee_attack_busy: bool = false
var _next_melee_attack_at_msec: int = 0
var _pending_attack_id: StringName = &\"\"
var _pending_animation_name: StringName = &\"melee\"
var _pending_attack_direction: Vector2 = Vector2.RIGHT
const MELEE_COMBO_ANIMATIONS: Array[StringName] = [&\"melee\", &\"melee_2\"]

\n"

	# Animation Tree state management (conditional)
	if use_anim_tree:
		output += """func _set_tree_move_state(active: bool) -> void:
	if not mob_animation_tree: return
	mob_animation_tree.set("parameters/conditions/is_moving", active)
	mob_animation_tree.set("parameters/conditions/is_idle", not active)


"""
	else:
		output += """func _set_tree_move_state(_active: bool) -> void:
	pass


"""

	output += """func _pick_new_wander_target() -> void:
	if not agent: return
	var radius: float = blackboard.get_value("patrol_radius", 200.0) if blackboard else 200.0
	var random_offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * radius
	agent.target_position = global_position + random_offset


func _fire_projectile(id: String) -> void:
	print("Mob fired projectile: ", id)


func _alert_allies(range: float) -> void:
	for ally in get_tree().get_nodes_in_group("enemies"):
		if ally != self and global_position.distance_to(ally.global_position) <= range:
			pass


"""

	output += """func _perform_attack() -> void:
	if not melee_hitbox:
		push_warning("%s: MeleeHitbox is missing." % name)
		return
	if _melee_attack_busy or _lifecycle_stunned or _lifecycle_dead:
		return

	var attack_dir := Vector2.RIGHT
	if player:
		attack_dir = (player.global_position - global_position).normalized()
	if attack_dir == Vector2.ZERO:
		attack_dir = Vector2.RIGHT

	var now_msec := Time.get_ticks_msec()
	if now_msec < _next_melee_attack_at_msec:
		return
	if now_msec > _melee_combo_deadline_msec:
		_melee_combo_index = 0

	var combo_length := 2
	var combo_window := 1.25
	var windup := 0.18
	var hit_window := 0.15
	var recovery := 0.28
	var cooldown := 1.0
	if blackboard:
		combo_length = int(blackboard.get_value("melee_combo_length", combo_length))
		combo_window = float(blackboard.get_value("melee_combo_window", combo_window))
		windup = float(blackboard.get_value("melee_windup", windup))
		hit_window = float(blackboard.get_value("melee_hit_window", hit_window))
		recovery = float(blackboard.get_value("melee_recovery", recovery))
		cooldown = float(blackboard.get_value("attack_cooldown", cooldown))
	combo_length = clampi(combo_length, 1, 16)
	combo_window = clampf(combo_window, 0.05, 10.0)
	windup = clampf(windup, 0.0, 5.0)
	hit_window = clampf(hit_window, 0.01, 2.0)
	recovery = clampf(recovery, 0.0, 5.0)
	cooldown = clampf(cooldown, 0.05, 30.0)

	if combo_length > MELEE_COMBO_ANIMATIONS.size() and not _melee_combo_length_warned:
		_melee_combo_length_warned = true
		push_warning("%s: combo length exceeds known animations; reusing melee_2." % name)

	var animation_index := mini(_melee_combo_index, MELEE_COMBO_ANIMATIONS.size() - 1)
	_melee_attack_token += 1
	var attack_token := _melee_attack_token
	_melee_attack_busy = true
	_next_melee_attack_at_msec = now_msec + roundi(cooldown * 1000.0)
	_pending_attack_id = StringName("%s_%d" % [MELEE_COMBO_ANIMATIONS[animation_index], attack_token])
	_pending_animation_name = MELEE_COMBO_ANIMATIONS[animation_index]
	_pending_attack_direction = attack_dir
	_play_directional(MELEE_COMBO_ANIMATIONS[animation_index], attack_dir)
	if _animation_has_attack_window_methods(MELEE_COMBO_ANIMATIONS[animation_index]):
		_complete_animation_driven_attack(recovery, attack_token)
	else:
		_run_timer_attack(windup, hit_window, recovery, attack_token)

	_melee_combo_index += 1
	if _melee_combo_index >= combo_length:
		_melee_combo_index = 0
		_melee_combo_deadline_msec = 0
	else:
		_melee_combo_deadline_msec = now_msec + int(combo_window * 1000.0)

func begin_attack_window(attack_id: StringName = &"", direction: Vector2 = Vector2.ZERO) -> bool:
	if not melee_hitbox or not _melee_attack_busy or _lifecycle_stunned or _lifecycle_dead:
		return false
	var resolved_id := _pending_attack_id if attack_id == &"" else attack_id
	var resolved_direction := _pending_attack_direction if direction == Vector2.ZERO else direction.normalized()
	melee_hitbox.position = resolved_direction * 18.0
	melee_hitbox.knockback_force = knockback_force
	return melee_hitbox.begin_attack(self, resolved_id, resolved_direction)


func end_attack_window() -> void:
	if melee_hitbox:
		melee_hitbox.end_attack()


func cancel_attack_window() -> void:
	if melee_hitbox:
		melee_hitbox.cancel_attack()


func is_attack_recovering() -> bool:
	return _melee_attack_busy


func _run_timer_attack(windup: float, hit_window: float, recovery: float, attack_token: int) -> void:
	if windup > 0.0:
		await get_tree().create_timer(windup).timeout
	if not _attack_token_is_valid(attack_token) or not _attack_target_is_valid():
		_reset_melee_combo()
		return
	begin_attack_window()
	await get_tree().create_timer(hit_window).timeout
	if not _attack_token_is_valid(attack_token):
		return
	end_attack_window()
	await _finish_melee_recovery(recovery, attack_token)


func _complete_animation_driven_attack(recovery: float, attack_token: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var deadline := Time.get_ticks_msec() + 5000
	while _attack_token_is_valid(attack_token) and _is_animation_playing(_pending_animation_name) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if not _attack_token_is_valid(attack_token):
		return
	end_attack_window()
	await _finish_melee_recovery(recovery, attack_token)


func _finish_melee_recovery(recovery: float, attack_token: int) -> void:
	if recovery > 0.0:
		await get_tree().create_timer(recovery).timeout
	if _attack_token_is_valid(attack_token):
		_melee_attack_busy = false


func _attack_token_is_valid(attack_token: int) -> bool:
	return attack_token == _melee_attack_token and not _lifecycle_stunned and not _lifecycle_dead and is_inside_tree()


func _attack_target_is_valid() -> bool:
	if not is_instance_valid(player):
		return false
	var attack_range_value := float(blackboard.get_value("attack_range", attack_range)) if blackboard else attack_range
	return global_position.distance_to(player.global_position) <= attack_range_value


func _animation_has_attack_window_methods(anim_name: StringName) -> bool:
	if not animation_player:
		return false
	var found_begin := false
	var found_end := false
	for library_name in animation_player.get_animation_library_list():
		var library := animation_player.get_animation_library(library_name)
		for clip_name in library.get_animation_list():
			var clip_text := String(clip_name)
			if clip_text != String(anim_name) and not clip_text.begins_with(String(anim_name) + "_"):
				continue
			var animation := library.get_animation(clip_name)
			for track_index in animation.get_track_count():
				if animation.track_get_type(track_index) != Animation.TYPE_METHOD:
					continue
				for key_index in animation.track_get_key_count(track_index):
					var key: Dictionary = animation.track_get_key_value(track_index, key_index)
					var method_name: StringName = key.get("method", &"")
					found_begin = found_begin or method_name == &"begin_attack_window"
					found_end = found_end or method_name == &"end_attack_window"
	return found_begin and found_end


func _reset_melee_combo() -> void:
	_melee_combo_index = 0
	_melee_combo_deadline_msec = 0
	_melee_attack_token += 1
	_melee_attack_busy = false
	_pending_attack_id = &""
	cancel_attack_window()

func _on_damage_taken(damage: float, potency: float, effect: String, knockback_dir: Vector2, _rotated_knockback: bool) -> void:
	_reset_melee_combo()
	super(damage, potency, effect, knockback_dir, _rotated_knockback)
	if stats.current_health > 0:
		var hit_direction := knockback_dir.normalized()
		if hit_direction == Vector2.ZERO:
			hit_direction = velocity.normalized()
		_play_directional(&"hurt", hit_direction)


func _can_see_player() -> bool:
	# Simple distance check extend with raycasting if needed
	return player != null and global_position.distance_to(player.global_position) <= (blackboard.get_value("aggro_range") if blackboard else 200.0)
"""
	return output
