extends RefCounted
## HexPathfinder - path search over revealed hexes using terrain travel costs.

static func find_lowest_cost_path(start: Vector2i, target: Vector2i, hex_data: Dictionary, neighbors: Array[Vector2i], options: Dictionary = {}) -> Dictionary:
	var allow_water = bool(options.get("allow_water", false))
	var water_cost = int(options.get("water_cost", 2))
	var frontier: Array[Vector2i] = [start]
	var best_costs: Dictionary = {start: 0}
	var previous: Dictionary = {}
	var visited: Dictionary = {}

	while not frontier.is_empty():
		var current = _pop_lowest_cost(frontier, best_costs)
		if visited.get(current, false):
			continue
		visited[current] = true

		if current == target:
			break

		for dir in neighbors:
			var next = current + dir
			if not hex_data.has(next):
				continue
			var next_data = hex_data[next]
			if next_data.get("state", "unknown") != "revealed":
				continue
			var step_cost = GameData.get_travel_cost(next_data.get("terrain", "unknown"))
			if step_cost == null and allow_water and str(next_data.get("terrain", "")) == "water":
				step_cost = water_cost
			if step_cost == null:
				continue
			var new_cost = best_costs[current] + step_cost
			if not best_costs.has(next) or new_cost < best_costs[next]:
				best_costs[next] = new_cost
				previous[next] = current
				frontier.append(next)

	if not best_costs.has(target):
		return {}

	var path: Array[Vector2i] = []
	var cursor = target
	while true:
		path.push_front(cursor)
		if cursor == start:
			break
		cursor = previous[cursor]

	var path_costs: Dictionary = {}
	for coord in path:
		path_costs[coord] = best_costs.get(coord, 0)

	return {"path": path, "costs": path_costs}

static func _pop_lowest_cost(frontier: Array[Vector2i], costs: Dictionary) -> Vector2i:
	var best_index = 0
	var best_coord = frontier[0]
	var best_cost = float(costs.get(best_coord, 999999))
	for i in range(1, frontier.size()):
		var coord = frontier[i]
		var cost = float(costs.get(coord, 999999))
		if cost < best_cost:
			best_coord = coord
			best_cost = cost
			best_index = i
	frontier.remove_at(best_index)
	return best_coord
