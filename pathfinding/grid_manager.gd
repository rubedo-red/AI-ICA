extends Node

## This class holds a reference to a creep so GrMn can remember its path and index for the creep!
class CreepPathfindingInfo:
	var creep: Node3D
	var prefered_algo: Pathfinding.Algorithm
	var path: Array[Vector2i]
	var path_index: int

@export var grid: Map
# TODO: THis could probably just be created on this scripts creation
@export var pathfinding: Pathfinding

var registry: Array[CreepPathfindingInfo]

# Tiles that are reserved by other creeps
var claimed_tiles_x: Array[int]
var claimed_tiles_y: Array[int]


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


## Add the given node to a list of nodes that we check potiential collisions for
func register(node: Node3D) -> CreepPathfindingInfo:
	var new_creep: CreepPathfindingInfo
	new_creep.creep = node
	new_creep.path = []
	new_creep.path_index = 0
	
	registry.push_back(new_creep)
	
	# This should be the node we just added
	return registry.back()


# Return true/false since this is a request?
func new_position_requested(node: Node3D, new_position: Vector3) -> bool:
	# Find node in registry
	var current_struct: CreepPathfindingInfo
	var node_valid: bool = false
	for struct in registry:
		if struct.creep == node:
			current_struct = struct
			node_valid = true
	
	if not node_valid:
		push_warning("Unregistered Node >:( We're going to register it.")
		current_struct = register(node)
	
	# Pathfind
	current_struct.path = pathfinding.find_path(current_struct.creep.position, new_position, current_struct.prefered_algo)
	# Should we really be resetting the index here? What if it doesn't need to be reset?
	current_struct.path_index = 0
	
	return true
