class_name GridManager
extends Node

## GridManager manages all things that need to use the grid! The grid being
## the tiles that make up the Map. It's currently being used for finding paths
## between nodes since it can know where the nodes are in relation to eachother.

## This class holds a reference to a creep so GrMn can remember its path and index for the creep!
class CreepPathfindingInfo:
	var creep: Node3D
	var prefered_algo: Pathfinding.Algorithm
	var path: Array[Vector2i]
	var path_index: int

@export var grid: Map
# TODO: THis could probably just be created on this scripts creation
@export var pathfinding: Pathfinding

# @experimental: Debug
@export var creep_1: Node3D
@export var creep_2: Node3D
@export var creep_3: Node3D
@export var creep_4: Node3D
@export var waypoint: Node3D

## Holds a reference to each registered node. No duplcicates please.
var registry: Array[CreepPathfindingInfo]

# Tiles that are reserved by other creeps. Int array because we need to know who claimed it.
# Set to negative when removing old enties made to indicate the space has beem freed
# NOTE: WE ACTUALLY DGAF IF UNITS ARE ON THE SAME TILE <-- Would be a nice to have though
var claimed_tiles_x: Array[int]
var claimed_tiles_y: Array[int]


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# @experimental: Debug
	register(creep_1)
	register(creep_2)
	register(creep_3)
	#register(creep_4) Don't register final creep to test auto-register
	# Test for adding duplicate creeps
	register(creep_1)


## Add the given node to a list of nodes that we check potiential collisions for
func register(node: Node3D) -> CreepPathfindingInfo:
	# Check if node is already in the registry
	var new_creep: CreepPathfindingInfo = _duplicate_checker(node)
	if new_creep != null:
		push_warning(node, " is already registered in ", new_creep, ". Node will NOT be re-registered.")
		return new_creep
	
	new_creep = CreepPathfindingInfo.new()
	new_creep.creep = node
	new_creep.prefered_algo = Pathfinding.Algorithm.DEPTH_FIRST_SEARCH # TODO: REMOVE THIS
	new_creep.path = []
	new_creep.path_index = 0
	
	registry.push_back(new_creep)
	
	# This should be the node we just added
	return registry.back()


# Return true/false since this is a request?
func new_position_requested(node: Node3D, new_position: Vector3) -> bool:
	# Find node in registry
	var current_struct: CreepPathfindingInfo = _duplicate_checker(node)
	if current_struct == null:
		push_warning("Unregistered Node >:( We're going to register it.")
		current_struct = register(node)
	
	# Pathfind
	current_struct.path = pathfinding.find_path(current_struct.creep.position, new_position, current_struct.prefered_algo)
	# Should we really be resetting the index here? What if it doesn't need to be reset?
	current_struct.path_index = 0
	
	return true


## Move all registered nodes
func pathfinding_next_positions() -> void:
	for i: int in range(registry.size() - 1, -1, -1): # Decrementing (exclusive) for loop
		if registry[i].path_index + 1 < registry[i].path.size() - 1:
			registry[i].path_index += 1
			registry[i].creep.set_position(grid.tile_to_world_position(registry[i].path[registry[i].path_index]))
			print(registry[i], " is now on ", registry[i].path[registry[i].path_index])
		else:
			print(registry[i], " is at the end of its path already!")


# TODO: Work out boid and destination offset so any values we return don't snap
# instantly to the grid
## @experimental: Give the boid Unit its next prefered position
func boid_next_prefered_position(unit: Node3D) -> Vector3:
	# TODO: This isn't needed if we have register check for duplucates anyway
	# (and it will return the existing one if its found)
	var current_struct: CreepPathfindingInfo = _duplicate_checker(unit)
	if current_struct == null:
		current_struct = register(unit)
		push_warning("Unit was not registered but it's registered now")
	
	current_struct.path_index += 1
	if current_struct.path_index < current_struct.path.size():
		return Vector3(grid.tile_to_world_position(current_struct.path[current_struct.path_index]).x, current_struct.creep.get_position().y, grid.tile_to_world_position(current_struct.path[current_struct.path_index]).z)
	else:
		return Vector3(grid.tile_to_world_position(current_struct.path.back()).x, current_struct.creep.get_position().y, grid.tile_to_world_position(current_struct.path.back()).z)


## Checks if the passed in [Node3D] already exists in the [member GridManager.registry].
## Returns the corresponding [CreepPathfindingInfo] if found. Returns [code]null[/code] otherwise.
func _duplicate_checker(node: Node3D) -> CreepPathfindingInfo:
	for struct in registry:
		if struct.creep == node:
			return struct
	
	return null


# TODO: REMOVE THIS METHOD
## @experimental: Debug method
func _on_start_tests_button_up() -> void:
	for entry: CreepPathfindingInfo in registry:
		new_position_requested(entry.creep, waypoint.get_position())


func _on_move_all_next_button_up() -> void:
	pathfinding_next_positions()


func _on_button_button_up() -> void:
	pathfinding.dijkstra(creep_1.position, waypoint.position)
