class_name PathfindingAware
extends Node

## Attach this node as a child to another node to make it aware of the pathfinding system.

@export var speed: float = 1.0

var current_path_index: int = 0
var path: Array[Vector3] = []

## @experimental
var _secret_debug_timer: Timer = null


func _ready() -> void:
	_secret_debug_timer = Timer.new()
	
	_secret_debug_timer.timeout.connect(_on_secret_debug_timer_timeout)


func move():
	if path.is_empty():
		push_warning("Cannot move. No positions in my path :(")


func _start_secret_debug_timer() -> void:
	_secret_debug_timer.start();


func _on_secret_debug_timer_timeout() -> void:
	if current_path_index >= path.size():
		return
	
	current_path_index += 1
	get_parent().set_position(path[current_path_index])
