
extends Camera2D

@export var camera_speed: float = 500.0
@export var zoom_step: float = 0.15
@export var min_zoom: float = 0.5
@export var max_zoom: float = 4.0


func _ready() -> void:
	enabled = true
	make_current()
	position_smoothing_enabled = false
	global_position = Vector2.ZERO
	zoom = Vector2(1.0, 1.0)
	set_process(true)
	set_physics_process(false)


func _process(delta: float) -> void:
	var movement := Vector2.ZERO

	if Input.is_physical_key_pressed(KEY_W):
		movement.y -= 1

	if Input.is_physical_key_pressed(KEY_S):
		movement.y += 1

	if Input.is_physical_key_pressed(KEY_A):
		movement.x -= 1

	if Input.is_physical_key_pressed(KEY_D):
		movement.x += 1

	if movement != Vector2.ZERO:
		global_position += movement.normalized() * camera_speed * delta / zoom.x


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				change_zoom(zoom_step)

			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				change_zoom(-zoom_step)


func change_zoom(amount: float) -> void:
	var new_zoom = clampf(zoom.x + (1.0 if amount > 0.0 else -1.0), 1.0, max_zoom)

	zoom = Vector2(new_zoom, new_zoom)
