class_name SpatialGrid
extends RefCounted

var cell_size: float = 80.0
var grid: Dictionary = {} # Dictionary[Vector2i, Array[Node2D]]

func clear() -> void:
	grid.clear()

func _get_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floor(pos.x / cell_size), floor(pos.y / cell_size))

func insert(entity: Node2D) -> void:
	var cell = _get_cell(entity.global_position)
	if not grid.has(cell):
		grid[cell] = []
	grid[cell].append(entity)

func query_radius(center: Vector2, radius: float) -> Array[Node2D]:
	var results: Array[Node2D] = []
	var r_cells = ceil(radius / cell_size)
	var center_cell = _get_cell(center)
	
	for x in range(-r_cells, r_cells + 1):
		for y in range(-r_cells, r_cells + 1):
			var cell = center_cell + Vector2i(x, y)
			if grid.has(cell):
				for entity in grid[cell]:
					if is_instance_valid(entity) and entity.global_position.distance_to(center) <= radius:
						results.append(entity)
	return results
