class_name Map
extends Node3D

enum terrain_types { land, water, mountain }

signal map_regenerated

@export var geometry_enable : bool = true
@export var width : int = 32
@export var height : int = 32
@export var tree_density : int = 1
@export var cell_size: float = 6.0
@export var cell_resolution: float = 4.0
@onready var terrain = $terrain
@onready var water = $water.mesh as PlaneMesh
@onready var trees = $tree_multimesh
@onready var walls = $wall_multimesh
@onready var bridges = $bridge_multimesh
@export var amplification: float = 24.0
@export var seed: int = 0
@export var no_mans_land_size: int = 10
var no_mans_land_horizontal: bool = true
@export_range(0.0, 1.0, 0.05) var land_height := 0.40
@export_range(0.0, 1.0, 0.05) var mountain_height := 0.625
@export var noise_resolution: float = 10.0
var height_noise: FastNoiseLite = FastNoiseLite.new()
var biome_noise: FastNoiseLite = FastNoiseLite.new()
var tree_noise: FastNoiseLite = FastNoiseLite.new()
var cells : PackedByteArray = [0]
var bridge_cells: Array[int]
var bridge_end_cells: Array[int]
var enable_bridges: bool = true
var enable_trees: bool = false
@export var biome_ease_height := 0.15
@export var wall_height = 6

const wall_model : ArrayMesh = preload("res://assets/models/wall.res")

enum faction_tile_type {
	ally,
	enemy,
	no_mans_land
}

func get_tile_faction(tile: int) -> faction_tile_type:
	var x: int = tile%width
	var y: int = tile/width
	if no_mans_land_horizontal:
		var ally_side_size: int = (height-no_mans_land_size)/2
		var enemy_side_size: int = height - (ally_side_size + no_mans_land_size)
		if y < ally_side_size: return faction_tile_type.ally
		if y < ally_side_size+no_mans_land_size: return faction_tile_type.no_mans_land
		else: return faction_tile_type.enemy
	else:
		var ally_side_size: int = (width-no_mans_land_size)/2
		var enemy_side_size: int = width - (ally_side_size + no_mans_land_size)
		if x < ally_side_size: return faction_tile_type.ally
		if x < ally_side_size+no_mans_land_size: return faction_tile_type.no_mans_land
		else: return faction_tile_type.enemy
	return faction_tile_type.no_mans_land

func get_tile_faction_at_position(pos: Vector3) -> faction_tile_type:
	var tile_loc := pos_to_tile(pos)
	return get_tile_faction(tile_loc.y * width + tile_loc.x)

func biome_value_to_height(val: float) -> float:
	var m = amplification
	var l = 0.0
	var w = -amplification * 0.75
	var result = 0.0
	
	if (val > mountain_height+biome_ease_height):
		result = lerpf(m , m*4, (val-(mountain_height+biome_ease_height))) 
	elif (val > mountain_height):
		result = lerpf(l, m, (1.0/biome_ease_height)*(val-(mountain_height)))
	elif (val > land_height):
		result = l
	elif (val > land_height-biome_ease_height):
		result = lerpf(w, l, (1.0/biome_ease_height)*(val-(land_height-biome_ease_height)))
	else: result = w
	
	return result

func clump_positions(positions : Array[Vector3], iterations : int) -> Array[Vector3]:
	for step in iterations:
		var disp : Array[Vector3]
		disp.resize(positions.size())
		disp.fill(Vector3(0.0,0.0,0.0))
		var i: int = 0
		for p1 in positions:
			for p2 in positions:
				if (p1 == p2):
					continue
				var diff: Vector3 = p2 - p1
				var distance: float = p1.distance_to(p2)
				var direction: Vector3 = diff.normalized()
				if (distance > 2.5):
					disp[i] += direction*8.0/(pow((distance), 1.1))
				else:
					disp[i] -= direction * (64.0/pow(distance, 1)) 
			var move := disp[i]*0.05
			var move_dist_scale := clampf(move.length(), -5.0, 5.0) # dont want things to move too far if values are extreme
			positions[i] += move * (move_dist_scale/move.length())
			i += 1
	return positions
		
func create_foliage():
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = preload("res://assets/models/tree.res")
	var trees_x := (width+4)*tree_density 
	var trees_y := (height+4)*tree_density
	var trees_dist := cell_size/tree_density
	var tree_positions : Array[Vector3] = []
	for i in range(trees_x*trees_y):
		var tree_pos := Vector3(
			(float(i%trees_x) - trees_x/2.0) * trees_dist + randf_range(-trees_dist/2.0, trees_dist/2.0),
			0.0,
			(float(i/trees_x) - trees_y/2.0) * trees_dist  + randf_range(-trees_dist/2.0, trees_dist/2.0)
		)
		var tree_chance: float = pow((tree_noise.get_noise_2d(tree_pos.x, tree_pos.z) + 1.0) / 2.0, 1.5)
		if (tree_chance > randf()):
			tree_positions.append(tree_pos)
		
	tree_positions = clump_positions(tree_positions, 35)
	
	multimesh.instance_count = tree_positions.size()
	var i := 0
	for t in tree_positions:
		var bv: float = get_biome_value(Vector2(t.x, t.z))
		if (bv > land_height and bv < mountain_height):
			var tree_scale := randf_range(0.4, 0.6)
			var tree_transform = Transform3D(Basis.from_scale(Vector3(tree_scale, tree_scale, tree_scale)), t)
			multimesh.set_instance_transform(i, tree_transform)
			i+=1
	trees.multimesh = multimesh
	
func create_bridge_multimesh():
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = BoxMesh.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.753, 0.594, 0.469, 1.0)
	multimesh.mesh.surface_set_material(0, mat)
	
	multimesh.instance_count = bridge_cells.size()
	
	var count: int = 0
	for i in bridge_cells:
		var trans: Transform3D = Transform3D(Basis.from_scale(Vector3(cell_size, 0.2, cell_size)), Vector3(
			(i%width) * cell_size - ((width-1.0)*cell_size)/2.0,
			0.500,
			(i/width) * cell_size - ((height-1.0)*cell_size)/2.0
		))
		multimesh.set_instance_transform(count, trans)
		count += 1
	bridges.multimesh = multimesh
	
	var collision_bridge_cells: Array[int] = bridge_cells.duplicate()
	collision_bridge_cells.append_array(bridge_end_cells)
	for i in collision_bridge_cells:
		var collision := CollisionShape3D.new()
		collision.shape = BoxShape3D.new()
		var trans: Transform3D = Transform3D(Basis.from_scale(Vector3(cell_size*1.25, 0.2, cell_size*1.25)), Vector3(
			(i%width) * cell_size - ((width-1.0)*cell_size)/2.0,
			0.500,
			(i/width) * cell_size - ((height-1.0)*cell_size)/2.0
		))
		var s = StaticBody3D.new()
		s.transform = trans
		s.add_child(collision)
		add_child(s)
		

func update_mesh():
	var plane := PlaneMesh.new()
	plane.subdivide_depth = height*cell_resolution
	plane.subdivide_width = width*cell_resolution
	plane.size = Vector2(width*cell_size, height*cell_size)
	water.size = Vector2(width*cell_size, height*cell_size)
	
	var plane_arrays := plane.get_mesh_arrays()
	var vertex_array: PackedVector3Array = plane_arrays[ArrayMesh.ARRAY_VERTEX]
	for i in vertex_array.size():
		var vertex := vertex_array[i]
		if height_noise and biome_noise:
			var biome_val = get_biome_value(Vector2(vertex.x, vertex.z))
			var h = get_height(Vector2(vertex.x, vertex.z))
			vertex.y += biome_value_to_height(biome_val) + 0.5 # + h
			
		vertex_array[i] = vertex
		
	var array_mesh := ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plane_arrays)
	terrain.mesh = array_mesh
	var waterplane := PlaneMesh.new()
	waterplane.size = Vector2(
		width * cell_size,
		height * cell_size
	)
	var collision_shape = $body/collision
	collision_shape.shape = array_mesh.create_trimesh_shape()

func pos_to_tile(pos: Vector3) -> Vector2i:
	var relative =  pos - global_position 
	relative.x = relative.x+(width*cell_size)/2
	relative.z = relative.z+(height*cell_size)/2
	var x = int(floor(relative.x/cell_size))
	var y = int(floor(relative.z/cell_size))
	x = clampi(x, 0, width-1)
	y = clampi(y, 0, height-1)

	return Vector2i(x, y)
	
func world_to_map_pos(pos: Vector3) -> Vector2:
	var relative =  pos - global_position 
	relative.x = relative.x+(width*cell_size)/2
	relative.z = relative.z+(height*cell_size)/2
	return Vector2((relative.x/cell_size), (relative.z/cell_size))
	
func get_biome_value(pos: Vector2):
	return (1.0+biome_noise.get_noise_2d(pos.x*noise_resolution/8.0, pos.y*noise_resolution/8.0))/2.0
	
func get_height(pos: Vector2):
	return (height_noise.get_noise_2d(pos.x*noise_resolution, pos.y*noise_resolution))*2.0

func pos_to_tile_type(pos: Vector3) -> terrain_types:
	var relative =  pos - global_position 
	relative.x = relative.x+(width*cell_size)/2
	relative.z = relative.z+(height*cell_size)/2
	var x = int(floor(relative.x/cell_size))
	var y = int(floor(relative.z/cell_size))
	x = clampi(x, 0, width-1)
	y = clampi(y, 0, height-1)
	return cells[x + y*width]

func get_tile_index(x: int, y: int):
	if x < 0 or x >= width or y < 0 or y >= height:
		return -1
	return cells[x+y*width]

func create_walls():
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = wall_model
	multimesh.instance_count = (width * 2 + height * 2)*wall_height
	var current := 0
	for i in height*wall_height:
		multimesh.set_instance_transform(current, Transform3D.IDENTITY.scaled(Vector3(cell_size,cell_size,cell_size)).translated(Vector3(
			-((width/2)*cell_size),
			((i%wall_height)-2) * (cell_size*2),
			-((height/2)*cell_size) + cell_size*(i/wall_height + 1)
		)))
		current += 1
	for i in height*wall_height:
		multimesh.set_instance_transform(current, Transform3D.IDENTITY.scaled(Vector3(cell_size,cell_size,cell_size)).rotated(
			Vector3(0, 1, 0),
			PI
		).translated(Vector3(
			((width/2)*cell_size),
			((i%wall_height)-2) * (cell_size*2),
			-((height/2)*cell_size) + cell_size*(i/wall_height)
		)))
		current += 1
	for i in width*wall_height:
		multimesh.set_instance_transform(current, Transform3D.IDENTITY.scaled(Vector3(cell_size,cell_size,cell_size)).rotated(
			Vector3(0, 1, 0),
			-PI/2.0
		).translated(Vector3(
			-((width/2)*cell_size) + cell_size*(i/wall_height),
			((i%wall_height)-2) * (cell_size*2),
			-((height/2)*cell_size),
		)))
		current += 1
	for i in width*wall_height:
		multimesh.set_instance_transform(current, Transform3D.IDENTITY.scaled(Vector3(cell_size,cell_size,cell_size)).rotated(
			Vector3(0, 1, 0),
			PI/2.0
		).translated(Vector3(
			-((width/2)*cell_size) + cell_size*(i/wall_height+1),
			((i%wall_height)-2) * (cell_size*2),
			((height/2)*cell_size),
		)))
		current += 1
	walls.multimesh = multimesh

func regenerate_map():
	bridge_end_cells.clear()
	bridge_cells.clear()
	biome_noise.seed = seed
	height_noise.seed = seed + 1
	tree_noise.seed = seed + 2
	generate_grid()
	if (enable_bridges): postprocess_grid()
	if (geometry_enable):
		update_mesh()
		if enable_trees: create_foliage()
		if enable_bridges: create_bridge_multimesh()
		create_walls()
	map_regenerated.emit()

func _ready() -> void:
	if (seed == 0):
		seed = randi()
	regenerate_map()

func generate_grid():
	cells.clear()
	cells.resize(width*height)
	var t_width : float = float(width)*cell_size
	var t_height : float = float(height)*cell_size
	no_mans_land_horizontal = (height >= width)
	for i in width*height:
		var x: float = float(i%width)*cell_size + cell_size/2.0 - t_width/2
		var y: float = float(i/width)*cell_size + cell_size/2.0 - t_height/2
		var biome_val: float = get_biome_value(Vector2(x, y))
		if (biome_val < land_height):
			cells[i] = terrain_types.water
		elif (biome_val < mountain_height):
			cells[i] = terrain_types.land
		else:
			cells[i] = terrain_types.mountain

func postprocess_grid():
	var land_tiles : Array[int]
	land_tiles.resize(width*height)
	var num_land_tiles : int = 0
	for i in (width*height):
		if (cells[i] != terrain_types.water): 
			land_tiles[num_land_tiles] = i
			num_land_tiles += 1
	if (num_land_tiles == 0): return
	land_tiles.resize(num_land_tiles)
	var landmasses: Array[Array]
	while (true):
		var landmass : Array[int] = get_landmass(land_tiles[randi_range(0, num_land_tiles-1)])
		landmasses.append(landmass.duplicate())
		for i in landmass:
			if (land_tiles.has(i)): 
				land_tiles.remove_at(land_tiles.find(i, false))
				num_land_tiles -= 1
		if (land_tiles.size() == 0): break
		
	#prims algorithm
	var traversed: Array[Array] 
	traversed.append(landmasses.pop_at(0))
	while (landmasses.size()>0):
		var shortest: int = width + height + 2
		var best_bridge: Array[int]
		var connected_landmass: int = 0 
		for l1 in traversed:
			var landmass_index: int = 0
			for l2 in landmasses:
				var bridge: Array[int] = create_bridge(l1, l2)
				if (bridge.size() < shortest):
					shortest = bridge.size()
					best_bridge = bridge
					connected_landmass = landmass_index
				landmass_index += 1
		for t in best_bridge:
			if (cells[t] == terrain_types.water):
				cells[t] = terrain_types.land
				bridge_cells.append(t)
			else:
				bridge_end_cells.append(t)
		traversed.append(landmasses.pop_at(connected_landmass))
		
func create_bridge(a: Array[int], b: Array[int]) -> Array[int]:
	var p1 = a[randi_range(0, a.size()-1)]
	
	# alternating minimization
	var p2: int = 0
	var iterations: int = 0
	while true:
		if iterations == 8: break
		var prev: int = p2
		p2 = find_closest_point(p1, b)
		if p2 == prev: break
		prev = p1
		p1 = find_closest_point(p2, a)
		if p1 == prev: break
		iterations += 1
	
	var temp: int = p1
	var new_tiles1: Array[int]
	new_tiles1.append(p1)
	new_tiles1.append(p2)
	var dx: int = p2%width - p1%width
	var dy: int = p2/width - p1/width
	while (dx != 0):
		p1 += sign(dx)
		new_tiles1.append(p1)
		dx = p2%width - p1%width
	while (dy != 0):
		p1 += width*sign(dy)
		new_tiles1.append(p1)
		dy = p2/width - p1/width
	
	p1 = temp
	var new_tiles2: Array[int]
	new_tiles2.append(p1)
	new_tiles2.append(p2)
	dx = p2%width - p1%width
	dy = p2/width - p1/width
	while (dy != 0):
		p1 += width*sign(dy)
		if cells[p1] == terrain_types.water: new_tiles2.append(p1)
		dy = p2/width - p1/width
	while (dx != 0):
		p1 += sign(dx)
		if cells[p1] == terrain_types.water: new_tiles2.append(p1)
		dx = p2%width - p1%width
	
	var new_tiles: Array[int]
	if new_tiles1.size() > new_tiles2.size(): new_tiles = new_tiles2.duplicate()
	else: new_tiles = new_tiles1.duplicate()
	
	return new_tiles

func find_closest_point(p1: int, points: Array[int]) -> int:
	var best: int = 0
	var min_dist: int = width+height+2
	var x1: int = p1%width
	var y1: int = p1/width
	for i in points.size():
		var p2: int = points[i]
		var x2: int = p2%width
		var y2: int = p2/width 
		var dist: int = abs((x2 - x1) + (y2 - y1))
		if (dist < min_dist):
			best = p2
			min_dist = dist
	return best
	
func get_landmass(cell: int) -> Array[int]:
	var landmass_grid: PackedByteArray
	landmass_grid.resize(height*width)
	traverse_land(cell, landmass_grid, 0)
	var landmass: Array[int]
	for i in height*width:
		if (landmass_grid[i] == 1): 
			landmass.append(i)
	return landmass

func traverse_land(current: int, traversed: PackedByteArray, depth: int):
	if (traversed[current] == 1 or cells[current] == terrain_types.water or depth > 1000): return
	traversed[current] = 1
	var adjacent = get_adjacent_tiles(current)
	for i in adjacent:
		if cells[i] != terrain_types.water: 
			traverse_land(i, traversed, depth+1)

func get_adjacent_tiles(tile: int) -> Array[int]:
	if (!tile_index_is_valid(tile)): return []
	var x: int = tile%width
	var y: int = tile/width
	var adjacent: Array[int]
	if (x > 0):
		adjacent.append((x-1)+(y*width))
	if (x < width-1):
		adjacent.append((x+1)+(y*width))
	if (y > 0):
		adjacent.append((y-1)*width+x)
	if (y < height-1):
		adjacent.append((y+1)*width+x)
	return adjacent

func tile_location_is_valid(loc: Vector2i) -> bool:
	if (loc.x < 0 or loc.x >= width): return false	
	if (loc.y < 0 or loc.y >= height): return false	
	return true


func tile_index_is_valid(tile: int) -> bool:
	if (tile < 0 or tile >= cells.size()): return false
	return true
	
# Inverse of pos_to_tile
# Example to convert the map position a tile a creep is on to a world position 
# ActualPos = 0, 0
# TilePos = 4, 4
# CellSize = 8
#
# tile_pos * cell_size = result (32, 32)
#
# result * 2 = result (64, 64)
#
# result - (width * cell_size) = result (0, 0)

## Translates a tile's position in the map to a world position.
## This method will only return positions that are multiples of cell_size
## so there can be substantial loss in precision.
## This method also floors everything. If your original position was -2, this method
## will return -8 (or whatever cell_size is)
## The debug perameter will output the tile's grid position and its real 
## position to the output log.
func tile_to_world_position(tile: Vector2i, debug: bool = false) -> Vector3:
	# NOTE: This probably wont work if we ever need to get the hight of a tile :/
	var result: Vector3 = Vector3(tile.x, 0, tile.y) * cell_size # Expand to local map position
	result -= Vector3(0.5 * width * cell_size, 0, 0.5 * height * cell_size) # Back into world position
	
	if debug:
		print_debug("Tile ", tile, " was translated to ", result, "!")
	
	return result

## Translates an array of tile positions into an array of real positions.
func tiles_to_world_positions(tiles: Array[Vector2i]) -> Array[Vector3]:
	var tmp_path: Array[Vector3] = []
	for tile: Vector2i in tiles:
		tmp_path.push_back(tile_to_world_position(tile))
	
	return tmp_path

## Translates an array of real positions into an array of tile positions.
func positions_to_tiles(positions: Array[Vector3]) -> Array[Vector2i]:
	var tmp_array: Array[Vector2i] = []
	for pos: Vector3 in positions:
		tmp_array.push_back(pos_to_tile(pos))
	
	return tmp_array
