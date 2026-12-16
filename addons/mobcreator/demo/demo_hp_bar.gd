extends ProgressBar

@export var follow_target: Node2D
@export var offset: Vector2 = Vector2(0, -30)

func _ready():
	# Default styling if not set
	if get_theme_stylebox("fill") == null:
		var fill_style = StyleBoxFlat.new()
		fill_style.bg_color = Color.RED
		add_theme_stylebox_override("fill", fill_style)
	
	if get_theme_stylebox("background") == null:
		var bg_style = StyleBoxFlat.new()
		bg_style.bg_color = Color(0.2, 0.2, 0.2, 0.8)
		add_theme_stylebox_override("background", bg_style)
	
	custom_minimum_size = Vector2(40, 6)
	max_value = 100.0
	value = max_value
	show_percentage = false

func _process(delta):
	if is_instance_valid(follow_target):
		global_position = follow_target.global_position + offset
	else:
		queue_free()

func update_health(current: float, maximum: float):
	max_value = maximum
	value = current
