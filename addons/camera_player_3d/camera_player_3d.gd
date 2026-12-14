@icon("camera_player_3d.svg")
class_name CameraPlayer3D
extends CharacterBody3D

@export var manager: UnitManager
@export var enemy_manager: UnitManager

@export var map: Map

## The player maintains their Y level while moving and looking.
## They will go up and down using the upwards and downwards input actions.

# TODO: Use node stack (components) instead?
# TODO: Scrolling in and out moves camera or only changes fov?

@export_category("Options")
@export_subgroup("Camera")
# TBD: This camera variable is probably stupid.
# Theres no reason to not just hard code it as the child camera.
@export var camera: Camera3D = null
@export var sensitivity: Vector2 = Vector2.ONE
@export var invert_mouse_y: bool = false
@export_subgroup("Body")
@export var speed_modifier: float = 4.0
@export var friction: float = 0.5
# NOTE: Don't forget to negate gravity!
@export var gravity: float = -0
## The first element is the limit for horizontal movement.
## The second element is the limit for vertical (gravity) movement.
@export var terminal_velocity: Vector2 = Vector2.ONE # BUG: Unused due to the stop axis snapping hack
@export_category("Debug")
@export var print_velocity: bool = false
## If [code]true[/code], allow passing through things that have collision. Camera
## will be stopped by things that have collision, such as terrain if [code]false[/code].
@export var collision_disabled: bool = false
# Your code is beautiful but was causing me issues when I wanted to click on UI :(
## Disable the unit spawning [RayCast3D].
@export var raycast_disabled: bool = false

# TODO: I don't like having these global :\
var move_vector: Vector2 = Vector2.ZERO
var vertical_movement: float = 0.0

@onready var raycast: RayCast3D = $Camera3D/RayCast3D

func _screen_to_world(screen_pos: Vector2) -> Vector3:
	var camera = $Camera3D
	
	if camera == null:
		return Vector3.ZERO
	
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var direction : Vector3= camera.project_ray_normal(screen_pos)

	var ray_length := 2000.0
	var target := origin + direction * ray_length

	var query := PhysicsRayQueryParameters3D.create(origin, target)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.has("position"):
		return result["position"]
	return target

func _input(event: InputEvent) -> void:
	move_vector = Input.get_vector("camera_player_3d_move_leftwards", "camera_player_3d_move_rightwards", "camera_player_3d_move_forwards", "camera_player_3d_move_backwards")
	vertical_movement = Input.get_action_strength("camera_player_3d_move_upwards") - Input.get_action_strength("camera_player_3d_move_downwards")
	
	if Input.get_action_strength("camera_player_3d_look"):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		
		if event is InputEventMouseMotion:
			look((event as InputEventMouseMotion).screen_relative)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		
	if event is InputEventMouseMotion:
		var screen_pos = get_viewport().get_mouse_position()
		var world_pos = _screen_to_world(screen_pos)
		
		raycast.target_position = raycast.get_parent().to_local(world_pos)*1.1
		
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if raycast.is_colliding():
				var hit_pos = raycast.get_collision_point()
				if hit_pos.y <0.45 or hit_pos.y >0.55:
					print("Invalid Location - Wrong Elevation")
				else:
					if map.get_tile_faction_at_position(hit_pos) == 0:
						print("Input - Click Pos: ", hit_pos/2)
						manager.spawn_unit(hit_pos/2)
						
					elif map.get_tile_faction_at_position(hit_pos) == 1:
						print ("Invalid Location - Enemy Territory")
					elif map.get_tile_faction_at_position(hit_pos) == 2:
						print ("Invalid Location - No Mans Land")
					else:
						print ("Invalid Location - No Enum")
	
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		if event.pressed:
			if raycast.is_colliding():
				var hit_pos = raycast.get_collision_point()
				if hit_pos.y <0.45 or hit_pos.y >0.55:
					print("Invalid Location - Wrong Elevation")
				else:
					if map.get_tile_faction_at_position(hit_pos) == 1:
						enemy_manager.spawn_unit(hit_pos/2)
					elif map.get_tile_faction_at_position(hit_pos) == 0:
						print ("Invalid Location - Enemy Territory")
					elif map.get_tile_faction_at_position(hit_pos) == 2:
						print ("Invalid Location - No Mans Land")
					else:
						print ("Invalid Location - No Enum")
				
				
			
	
	# Toggle collision - Keybind is Numpad 9!
	if Input.is_action_just_pressed("camera_player_3d_disable_collision"):
		_disable_collision(not collision_disabled)
	
	# TODO: Poorly implemented! - Sprint keybind is Left Shift. Walk Keybind is Left Alt.
	if Input.get_action_strength("camera_player_3d_sprint") and not Input.get_action_strength("camera_player_3d_walk"):
		speed_modifier = 64
	elif not Input.get_action_strength("camera_player_3d_sprint") and Input.get_action_strength("camera_player_3d_walk"):
		speed_modifier = 1
	else:
		speed_modifier = 4


func _ready() -> void:
	# Set initial states based on whatever the debug variables were set to
	_disable_collision(collision_disabled)
	_disable_raycast(raycast_disabled)


func _physics_process(_delta: float) -> void:
	move(move_vector)


func move(vector: Vector2) -> void:
	# APPLY THE BASIS FIRST!!!!!
	# HACK: No rampup so we don't need to respect terminal velocity.
	# Fixes locked to axis bug (used to be += insead of just =)
	velocity = basis * Vector3(vector.x, vertical_movement, vector.y) * speed_modifier
	
	# BUG: This can lock movement to axis if the camera is at certain rotations
	# when speed_modifier == terminal_velocity.x OR if terminal velocity is reached via ramp-up.
	#velocity = velocity.limit_length(terminal_velocity.x)
	
	if print_velocity:
		print_debug("Velocity is: ", velocity)
	
	var _body_collided: bool = move_and_slide()
	
	# TODO: There is a better way of doing this...
	velocity.x = move_toward(velocity.x, 0, friction)
	velocity.z = move_toward(velocity.z, 0, friction)
	
	# Don't use the evil gravity function. WE DONT WANT GRAVITY >:(
	#velocity.y = move_toward(velocity.y, terminal_velocity.y, gravity)
	velocity.y = 0.0


func look(mouse_delta: Vector2) -> void:
	# Don't even try if camera is invalid
	if not camera:
		return
	
	rotate_y(deg_to_rad(-mouse_delta.x) * sensitivity.x)
	# Camera rotates on the y axis if player tries to look up/down while at up/down look limit
	# Remember the y rotation so we can reset to it before the x rotation messes it up 
	var hold_y: float = rotation.y
	
	if invert_mouse_y:
		camera.rotate_x(deg_to_rad(mouse_delta.y) * -1 * sensitivity.y)
	else:
		camera.rotate_x(deg_to_rad(mouse_delta.y) * sensitivity.y)
		
	camera.rotation_degrees.x = clampf(camera.rotation_degrees.x, -90.0, 90.0)
	rotation.y = hold_y
	
	rotation.z = 0.0


## Enable or disable the camera's [CollisionShape3D]. Returns [method CollisionShape3D.is_disabled].
func _disable_collision(disable: bool) -> bool:
	collision_disabled = disable
	$CollisionShape3D.set_deferred("disabled", disable) # NOTE: Docs say this is the proper way to do this
	
	if disable:
		print_debug(self, " disabled its collision.")
	else:
		print_debug(self, " enabled its collision.")
	
	return $CollisionShape3D.is_disabled()


## Enable or disable the unit spawning [RayCast3D]. Returns [method RayCast3D.is_enabled].
func _disable_raycast(disable: bool) -> bool:
	raycast_disabled = disable
	
	$Camera3D/RayCast3D.set_enabled(not disable)
	
	if not disable:
		print_debug(self, " enabled RayCast3D.")
	else:
		print_debug(self, " disabled RayCast3D.")
	
	return $Camera3D/RayCast3D.is_enabled()
