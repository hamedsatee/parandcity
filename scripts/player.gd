extends CharacterBody3D

@export var move_speed: float = 6.0
@export var sprint_speed: float = 9.0
@export var acceleration: float = 18.0
@export var jump_velocity: float = 5.0
@export var avatar_display_name: String = "Hamed"

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _walk_phase: float = 0.0
var _visual_root: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _camera_dragging := false
var _last_pointer := Vector2.ZERO

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D


func _ready() -> void:
	_build_hamed_avatar()


func _physics_process(delta: float) -> void:
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var camera_forward := -camera.global_basis.z
	var camera_right := camera.global_basis.x
	var direction := camera_right * input_vector.x + camera_forward * -input_vector.y
	direction.y = 0.0
	direction = direction.normalized()

	var target_speed := sprint_speed if Input.is_action_pressed("sprint") else move_speed
	if direction.length() > 0.01:
		velocity.x = move_toward(velocity.x, direction.x * target_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, direction.z * target_speed, acceleration * delta)
		var target_angle := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_angle, minf(10.0 * delta, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	move_and_slide()


func _process(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if horizontal_speed > 0.15:
		_walk_phase += delta * (9.0 if horizontal_speed > move_speed + 0.5 else 6.5)
		var swing := sin(_walk_phase) * clampf(horizontal_speed / sprint_speed, 0.0, 1.0) * 0.62
		_left_arm.rotation.x = swing
		_right_arm.rotation.x = -swing
		_left_leg.rotation.x = -swing
		_right_leg.rotation.x = swing
	else:
		_left_arm.rotation.x = move_toward(_left_arm.rotation.x, 0.0, delta * 4.0)
		_right_arm.rotation.x = move_toward(_right_arm.rotation.x, 0.0, delta * 4.0)
		_left_leg.rotation.x = move_toward(_left_leg.rotation.x, 0.0, delta * 5.0)
		_right_leg.rotation.x = move_toward(_right_leg.rotation.x, 0.0, delta * 5.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.position.x > get_viewport().get_visible_rect().size.x * 0.38:
			_camera_dragging = event.pressed
			_last_pointer = event.position
	elif event is InputEventScreenDrag and _camera_dragging:
		var delta_pointer: Vector2 = event.position - _last_pointer
		_last_pointer = event.position
		_rotate_camera(delta_pointer)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_camera_dragging = event.pressed
	elif event is InputEventMouseMotion and _camera_dragging:
		_rotate_camera(event.relative)


func _rotate_camera(pointer_delta: Vector2) -> void:
	camera_pivot.rotation.y -= pointer_delta.x * 0.005
	var spring := $CameraPivot/SpringArm3D as SpringArm3D
	spring.rotation.x = clampf(spring.rotation.x - pointer_delta.y * 0.003, deg_to_rad(-55.0), deg_to_rad(15.0))


func _build_hamed_avatar() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "HamedCharacterModel"
	add_child(_visual_root)

	var skin := _material(Color(0.69, 0.48, 0.36))
	var hair := _material(Color(0.075, 0.055, 0.045))
	var jacket := _material(Color(0.025, 0.16, 0.095))
	var jacket_light := _material(Color(0.82, 0.80, 0.70))
	var pants := _material(Color(0.10, 0.12, 0.15))
	var shoes := _material(Color(0.035, 0.04, 0.045))
	var eye_mat := _material(Color(0.025, 0.02, 0.018))

	_add_capsule(_visual_root, "Torso", 0.255, 0.72, Vector3(0, 1.08, 0), jacket)
	_add_box(_visual_root, "JacketFront", Vector3(0, 1.12, -0.224), Vector3(0.025, 0.53, 0.018), jacket_light)
	_add_capsule(_visual_root, "Neck", 0.095, 0.18, Vector3(0, 1.53, 0), skin)
	_add_sphere(_visual_root, "Head", Vector3(0, 1.73, 0), Vector3(0.205, 0.265, 0.19), skin)
	_add_sphere(_visual_root, "HairTop", Vector3(0, 1.91, 0.015), Vector3(0.211, 0.115, 0.198), hair)
	_add_sphere(_visual_root, "HairBack", Vector3(0, 1.76, 0.105), Vector3(0.19, 0.21, 0.105), hair)
	_add_sphere(_visual_root, "LeftEar", Vector3(-0.205, 1.73, 0), Vector3(0.045, 0.065, 0.045), skin)
	_add_sphere(_visual_root, "RightEar", Vector3(0.205, 1.73, 0), Vector3(0.045, 0.065, 0.045), skin)
	_add_sphere(_visual_root, "LeftEye", Vector3(-0.073, 1.765, -0.177), Vector3(0.025, 0.025, 0.012), eye_mat)
	_add_sphere(_visual_root, "RightEye", Vector3(0.073, 1.765, -0.177), Vector3(0.025, 0.025, 0.012), eye_mat)

	# Dense curly black hair silhouette.
	for i in range(22):
		var angle := TAU * float(i) / 22.0
		var curl_pos := Vector3(cos(angle) * 0.17, 1.91 + sin(angle * 3.0) * 0.025, sin(angle) * 0.145)
		_add_sphere(_visual_root, "HairCurl_%02d" % i, curl_pos, Vector3(0.075, 0.075, 0.07), hair)
	for i in range(9):
		var curl_x := -0.16 + float(i) * 0.04
		_add_sphere(_visual_root, "TopCurl_%02d" % i, Vector3(curl_x, 2.015 + sin(float(i)) * 0.012, -0.005), Vector3(0.065, 0.07, 0.065), hair)

	# Round dark sunglasses and bridge.
	var glasses := _material(Color(0.008, 0.009, 0.012))
	_add_sphere(_visual_root, "LeftSunglassLens", Vector3(-0.09, 1.755, -0.194), Vector3(0.092, 0.105, 0.026), glasses)
	_add_sphere(_visual_root, "RightSunglassLens", Vector3(0.09, 1.755, -0.194), Vector3(0.092, 0.105, 0.026), glasses)
	_add_box(_visual_root, "GlassesBridge", Vector3(0, 1.79, -0.218), Vector3(0.055, 0.014, 0.014), glasses)
	_add_box(_visual_root, "GlassesLeftArm", Vector3(-0.19, 1.79, -0.07), Vector3(0.018, 0.018, 0.22), glasses)
	_add_box(_visual_root, "GlassesRightArm", Vector3(0.19, 1.79, -0.07), Vector3(0.018, 0.018, 0.22), glasses)

	# Full beard and moustache silhouette.
	var beard := _material(Color(0.035, 0.025, 0.022))
	_add_sphere(_visual_root, "BeardMain", Vector3(0, 1.48, -0.105), Vector3(0.145, 0.19, 0.115), beard)
	_add_sphere(_visual_root, "BeardTip", Vector3(0, 1.385, -0.07), Vector3(0.105, 0.12, 0.09), beard)
	_add_sphere(_visual_root, "MoustacheLeft", Vector3(-0.065, 1.565, -0.17), Vector3(0.075, 0.035, 0.035), beard)
	_add_sphere(_visual_root, "MoustacheRight", Vector3(0.065, 1.565, -0.17), Vector3(0.075, 0.035, 0.035), beard)

	# Recognizable tattoo-inspired markings, including Saturn on forehead and rose on cheek.
	var ink := _material(Color(0.10, 0.095, 0.085))
	var rose := _material(Color(0.34, 0.055, 0.075))
	_add_sphere(_visual_root, "SaturnPlanetTattoo", Vector3(-0.105, 1.91, -0.168), Vector3(0.052, 0.052, 0.012), ink)
	var saturn_ring := MeshInstance3D.new()
	saturn_ring.name = "SaturnRingTattoo"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.055
	ring_mesh.outer_radius = 0.066
	saturn_ring.mesh = ring_mesh
	saturn_ring.position = Vector3(-0.105, 1.91, -0.18)
	saturn_ring.rotation_degrees = Vector3(90, -18, -22)
	saturn_ring.scale = Vector3(1.0, 0.65, 1.0)
	saturn_ring.material_override = ink
	_visual_root.add_child(saturn_ring)
	_add_sphere(_visual_root, "RoseTattooCenter", Vector3(0.145, 1.625, -0.171), Vector3(0.047, 0.055, 0.012), rose)
	for i in range(5):
		var petal_angle := TAU * float(i) / 5.0
		_add_sphere(_visual_root, "RosePetal_%d" % i, Vector3(0.145 + cos(petal_angle) * 0.043, 1.625 + sin(petal_angle) * 0.045, -0.17), Vector3(0.025, 0.03, 0.009), ink)
	_add_box(_visual_root, "CheekTattooLine", Vector3(-0.145, 1.57, -0.177), Vector3(0.012, 0.15, 0.008), ink)
	_add_box(_visual_root, "NeckTattooLeft", Vector3(-0.075, 1.48, -0.09), Vector3(0.012, 0.16, 0.012), ink)
	_add_box(_visual_root, "NeckTattooRight", Vector3(0.075, 1.48, -0.09), Vector3(0.012, 0.16, 0.012), ink)

	# Knit sweater motif: pale chest band and small reindeer-like geometric emblems.
	_add_box(_visual_root, "SweaterChestBand", Vector3(0, 1.08, -0.242), Vector3(0.43, 0.22, 0.012), jacket_light)
	var pattern_green := _material(Color(0.035, 0.29, 0.16))
	var pattern_brown := _material(Color(0.48, 0.30, 0.17))
	for i in range(5):
		var px := -0.18 + float(i) * 0.09
		_add_sphere(_visual_root, "SweaterPatternGreen_%d" % i, Vector3(px, 1.12, -0.255), Vector3(0.025, 0.035, 0.009), pattern_green)
	_add_sphere(_visual_root, "SweaterDeerHead", Vector3(0, 1.03, -0.257), Vector3(0.07, 0.07, 0.012), pattern_brown)
	_add_box(_visual_root, "SweaterDeerAntlerL", Vector3(-0.07, 1.115, -0.258), Vector3(0.012, 0.09, 0.009), pattern_brown)
	_add_box(_visual_root, "SweaterDeerAntlerR", Vector3(0.07, 1.115, -0.258), Vector3(0.012, 0.09, 0.009), pattern_brown)

	_left_arm = _make_limb_pivot("LeftArm", Vector3(-0.30, 1.37, 0), skin, jacket, shoes)
	_right_arm = _make_limb_pivot("RightArm", Vector3(0.30, 1.37, 0), skin, jacket, shoes)
	_visual_root.add_child(_left_arm)
	_visual_root.add_child(_right_arm)
	_left_leg = _make_leg_pivot("LeftLeg", Vector3(-0.13, 0.76, 0), pants, shoes)
	_right_leg = _make_leg_pivot("RightLeg", Vector3(0.13, 0.76, 0), pants, shoes)
	_visual_root.add_child(_left_leg)
	_visual_root.add_child(_right_leg)


func _make_limb_pivot(node_name: String, pivot_position: Vector3, skin: StandardMaterial3D, sleeve: StandardMaterial3D, shoe_mat: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_position
	_add_capsule(pivot, "Sleeve", 0.105, 0.43, Vector3(0, -0.22, 0), sleeve)
	_add_capsule(pivot, "Forearm", 0.075, 0.34, Vector3(0, -0.57, 0), skin)
	_add_sphere(pivot, "Hand", Vector3(0, -0.76, 0), Vector3(0.075, 0.09, 0.065), skin)
	return pivot


func _make_leg_pivot(node_name: String, pivot_position: Vector3, pants_mat: StandardMaterial3D, shoe_mat: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pivot_position
	_add_capsule(pivot, "TrouserLeg", 0.125, 0.62, Vector3(0, -0.31, 0), pants_mat)
	_add_box(pivot, "Shoe", Vector3(0, -0.67, -0.055), Vector3(0.19, 0.12, 0.32), shoe_mat)
	return pivot


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	return material


func _add_capsule(parent: Node3D, node_name: String, radius: float, height: float, position: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	parent.add_child(instance)


func _add_sphere(parent: Node3D, node_name: String, position: Vector3, scale_value: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	instance.mesh = mesh
	instance.position = position
	instance.scale = scale_value
	instance.material_override = material
	parent.add_child(instance)


func _add_box(parent: Node3D, node_name: String, position: Vector3, size: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	parent.add_child(instance)
