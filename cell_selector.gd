
extends Node2D

@onready var ground: TileMapLayer = $"../TileMapLayer"
@onready var unit: IsoUnit = $"../TileMapLayer/Avatar2D"

var hovered_cell := Vector2i.ZERO
var selected_cell := Vector2i.ZERO

var has_hover: bool = false
var has_selection: bool = false
var moving: bool = false

var current_path: Array[Vector2i] = []


func _ready() -> void:
	z_index = 1


func _process(_delta: float) -> void:
	hovered_cell = ground.local_to_map(
		ground.get_local_mouse_position()
	)

	has_hover = ground.get_cell_source_id(hovered_cell) != -1

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if moving or unit.is_moving:
				return

			if has_hover:
				selected_cell = hovered_cell
				has_selection = true

				current_path = find_path(
					unit.grid_pos,
					selected_cell
				)

				move_unit()


func find_path(start: Vector2i, target: Vector2i) -> Array[Vector2i]:
	var astar := AStarGrid2D.new()

	astar.region = ground.get_used_rect()
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()

	for y in range(astar.region.position.y, astar.region.end.y):
		for x in range(astar.region.position.x, astar.region.end.x):
			var cell := Vector2i(x, y)

			if ground.get_cell_source_id(cell) == -1:
				astar.set_point_solid(cell, true)

	if not astar.is_in_boundsv(start):
		return []

	if not astar.is_in_boundsv(target):
		return []

	return astar.get_id_path(start, target)


func move_unit() -> void:
	if current_path.size() < 2:
		return

	moving = true

	while current_path.size() > 1:
		var next_cell = current_path[1]
		var direction = next_cell - unit.grid_pos

		await unit.step(direction)

		if unit.grid_pos != next_cell:
			break

		current_path.pop_front()

	current_path.clear()
	moving = false
	queue_redraw()


func _draw() -> void:
	if has_hover:
		draw_cell(hovered_cell, Color(1, 1, 1, 0.7))

	for cell in current_path:
		draw_cell(cell, Color(0.3, 0.7, 1.0, 0.8))

	if has_selection:
		draw_cell(selected_cell, Color(1, 0.8, 0.1, 1))


func draw_cell(cell: Vector2i, color: Color) -> void:
	var center = to_local(
		ground.to_global(ground.map_to_local(cell))
	)

	var points = PackedVector2Array([
		center + Vector2(0, -16),
		center + Vector2(32, 0),
		center + Vector2(0, 16),
		center + Vector2(-32, 0)
	])

	draw_colored_polygon(
		points,
		Color(color.r, color.g, color.b, 0.18)
	)

	points.append(points[0])

	draw_polyline(points, color, 1.5)
