class_name DemoPlayer extends CharacterBody2D

@export var speed: float = 200.0

func _ready():
	add_to_group("player")
	# Ensure we have a collision shape
	if not has_node("CollisionShape2D"):
		var collision = CollisionShape2D.new()
		var shape = CircleShape2D.new()
		shape.radius = 16.0
		collision.shape = shape
		add_child(collision)
	
	# Ensure we have a visible sprite
	if not has_node("Sprite2D"):
		var sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
		add_child(sprite)

func _physics_process(delta):
	var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = input_dir * speed
	move_and_slide()
