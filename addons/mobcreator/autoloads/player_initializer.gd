extends Node

## Demo Player Initializer
## Fallback initializer that uses demo assets when project files don't exist

signal player_registered(player_instance: Node)

const DEMO_PLAYER_SCENE := "res://addons/mobcreator/demo/demo_player.tscn"
const DEMO_HP_BAR_SCENE := "res://addons/mobcreator/demo/demo_hp_bar.tscn"

var player_instance: Node
var using_demo_assets: bool = false

func _ready():
	print("[DemoPlayerInitializer] Ready - checking for player...")

func spawn_demo_player():
	print("[DemoPlayerInitializer] Spawning demo player...")
	if ResourceLoader.exists(DEMO_PLAYER_SCENE):
		var scene = load(DEMO_PLAYER_SCENE)
		player_instance = scene.instantiate()
		get_tree().root.add_child(player_instance)
		using_demo_assets = true
		print("[DemoPlayerInitializer] Demo player spawned successfully")
		emit_signal("player_registered", player_instance)
		return true
	else:
		push_error("[DemoPlayerInitializer] Demo player scene not found at: " + DEMO_PLAYER_SCENE)
		return false

func get_player() -> Node:
	if not is_instance_valid(player_instance):
		# Try to spawn demo player if none exists
		if not spawn_demo_player():
			return null
	return player_instance

func get_body() -> Node:
	return player_instance

func is_using_demo() -> bool:
	return using_demo_assets

func create_demo_hp_bar(target: Node2D) -> Node:
	if ResourceLoader.exists(DEMO_HP_BAR_SCENE):
		var hp_bar = load(DEMO_HP_BAR_SCENE).instantiate()
		hp_bar.follow_target = target
		get_tree().root.add_child(hp_bar)
		return hp_bar
	return null
