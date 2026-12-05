
extends Node2D
class_name IsoUnit

@export var step_duration: float = 0.25

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var tile_layer: TileMapLayer
var grid_pos: Vector2i = Vector2i.ZERO
var is_moving: bool = false
var direction: String = "se"

const SIDES = [
	TileSet.CELL_NEIGHBOR_TOP_RIGHT_SIDE,
	TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_SIDE,
	TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_SIDE,
	TileSet.CELL_NEIGHBOR_TOP_LEFT_SIDE
]


func _ready() -> void:
	if has_node("Sprite2D"):
		$Sprite2D.hide()

	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim.position *= 1.5
	anim.scale *= 1.5

	show_idle()


# Начальное положение
func place_on_cell(
	layer: TileMapLayer,
	cell: Vector2i
) -> void:

	tile_layer = layer
	grid_pos = cell

	global_position = tile_layer.to_global(
		tile_layer.map_to_local(cell)
	)

	show_idle()


# Определение направления
func get_direction(movement: Vector2) -> String:
	if movement.x >= 0:
		if movement.y >= 0:
			return "se"
		else:
			return "ne"
	else:
		if movement.y >= 0:
			return "sw"
		else:
			return "nw"


# Проверка соседства по граням тайла
func is_neighbor(
	from_cell: Vector2i,
	to_cell: Vector2i
) -> bool:

	for side in SIDES:
		if tile_layer.get_neighbor_cell(from_cell, side) == to_cell:
			return true

	return false


# Анимация ожидания
func show_idle() -> void:
	var idle_name: String = "idle_" + direction
	var walk_name: String = "walk_" + direction

	if anim.sprite_frames.has_animation(idle_name):
		anim.play(idle_name)

	elif anim.sprite_frames.has_animation(walk_name):
		anim.stop()
		anim.animation = walk_name
		anim.frame = 0

	elif anim.sprite_frames.has_animation("idle"):
		anim.play("idle")


# Перемещение по маршруту
func follow_path(path: Array[Vector2i]) -> void:
	if is_moving or tile_layer == null:
		return

	if path.size() < 2:
		return

	is_moving = true

	for i in range(1, path.size()):

		var next_cell: Vector2i = path[i]

		# Проверяем реальные грани тайла
		if not is_neighbor(grid_pos, next_cell):
			break

		# Запрещаем выход за пределы карты
		if tile_layer.get_cell_source_id(next_cell) == -1:
			break
		var arena := tile_layer.get_parent()
		if arena.has_method("is_walkable") and not arena.is_walkable(next_cell):
			break

		var target_pos: Vector2 = tile_layer.to_global(
			tile_layer.map_to_local(next_cell)
		)

		var movement: Vector2 = target_pos - global_position

		direction = get_direction(movement)

		var walk_name: String = "walk_" + direction

		if anim.sprite_frames.has_animation(walk_name):

			if anim.animation != walk_name or not anim.is_playing():
				anim.play(walk_name)

		# Равномерное движение
		var tween: Tween = create_tween()

		tween.set_trans(Tween.TRANS_LINEAR)

		tween.tween_property(
			self,
			"global_position",
			target_pos,
			step_duration
		)

		await tween.finished

		grid_pos = next_cell

	is_moving = false

	show_idle()


# Перемещение на соседнюю клетку
func step(dir: Vector2i) -> void:
	var path: Array[Vector2i] = [
		grid_pos,
		grid_pos + dir
	]

	await follow_path(path)
