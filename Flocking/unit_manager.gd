extends Node
class_name UnitManager

@export var other_manager: UnitManager

@export var grid_manager: GridManager

var units: Array[Node3D]
var army_colour
var army_colour_a_0
var army_colour_a_1

func _show_path_for_unit(unit: Unit) -> void:
	for path_info in grid_manager.registry:
		if path_info.creep != unit:
			continue

		for tile in path_info.path:
			var marker := MeshInstance3D.new()
			var cube := BoxMesh.new()
			cube.size = Vector3(0.35, 0.15, 0.35)

			marker.mesh = cube

			var material := StandardMaterial3D.new()
			material.albedo_color = Color.DARK_ORANGE
			marker.material_override = material
			add_child(marker)
			marker.global_position = (
				grid_manager.grid.tile_to_world_position(tile)
				+ Vector3(0, 0.1, 0)
			)

		break

func spawn_unit(newPosition:Vector3) ->void:
	var scene: PackedScene = load("res://Flocking/unit.tscn")
	if scene == null:
		push_error("Failed to load boid: res://Flocking/unit.tscn")
		return
	var instance: Unit = scene.instantiate()
	instance.position = newPosition*2
	#instance.position.y+=10
	instance.name = "Unit"+str(units.size()+1)
	instance.manager = self
	instance.map = $"../Map"
	instance.startingBoids = 10
	instance.cohesionSize=3
	instance.seperationSize = 0.6
	add_child(instance)
	add_unit(instance)
	grid_manager.register(instance)
	grid_manager.new_position_requested(instance, grid_manager.waypoint.position)
	_show_path_for_unit(instance)

func add_unit(newUnit:Node3D) -> void:
	if not units.has(newUnit):
		print("Added unit: ", newUnit.name)
		newUnit.boid_colour = army_colour
		newUnit.boid_accessory_0_colour = army_colour_a_0
		newUnit.boid_accessory_1_colour= army_colour_a_1
		units.append(newUnit)

func remove_unit(unit: Node3D) -> void:
	units.erase(unit)

func get_units() -> Array[Node3D]:
	return units

func find_nearest_other_unit(unit: Node3D) -> Unit: 
	var dist
	var closestDist
	var c_unit
	for e_unit in get_other_units():
		dist = unit.global_position.distance_to(e_unit.global_position)
		if closestDist == null or dist < closestDist:
			closestDist = dist
			c_unit = e_unit
	return c_unit

func get_other_units() -> Array[Node3D]:
	return other_manager.get_units()

func get_overlapping_units(unit: Node3D) -> Array[Node3D]:
	var overlapping_units: Array[Node3D]
	for other in units:
		if other == unit:
			continue
		var dist = unit.global_position.distance_to(other.global_position)
		var combined_radius = unit.cohesionSize + other.cohesionSize
		if dist < combined_radius:
			overlapping_units.append(other)
	return overlapping_units

func get_overlapping_other_units(unit: Node3D) -> Array[Node3D]:
	var overlapping_units: Array[Node3D]
	for other in other_manager.units:
		if other == unit:
			continue
		var dist = unit.global_position.distance_to(other.global_position)
		var combined_radius = unit.cohesionSize + other.cohesionSize
		if dist < combined_radius:
			overlapping_units.append(other)
	return overlapping_units

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	army_colour = Color(randf_range(0.2,1),randf_range(0.2,1),randf_range(0.2,1))
	army_colour_a_0 = Color(randf_range(0.5,0.7),randf_range(0.5,0.7),randf_range(0.5,0.7))
	army_colour_a_1 = Color(randf_range(0.1,1),randf_range(0.1,1),randf_range(0.1,1))
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	
	for unit in units:
		unit.desiredPosition = grid_manager.boid_next_prefered_position(unit)
	
	pass
