extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const MAP_DATA_PATH := "res://data/parand_phases_1_6.json"
const MAP_ORIGIN := Vector2(50.95, 35.49) # longitude, latitude
const CITY_LIFE_SCRIPT = preload("res://scripts/city_life.gd")

var player: CharacterBody3D
var player_camera: Camera3D
var road_segments: Array[Dictionary] = []
var city_life: Node3D
var active_vehicle: Node3D
var vehicle_speed: float = 0.0


func _ready() -> void:
	_setup_input()
	_create_world()
	_create_city()
	_spawn_city_life()
	_spawn_player()
	_create_mobile_controls()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("interact"):
		_toggle_vehicle()
	if active_vehicle != null and player != null:
		var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var camera_forward := -player_camera.global_basis.z
		var camera_right := player_camera.global_basis.x
		var direction := camera_right * input_vector.x + camera_forward * -input_vector.y
		direction.y = 0.0
		if direction.length() > 0.01:
			direction = direction.normalized()
			var target_speed := 15.0 if input_vector.y < -0.1 else -5.0
			vehicle_speed = move_toward(vehicle_speed, target_speed, 10.0 * delta)
			active_vehicle.global_position += direction * absf(vehicle_speed) * delta
			var target_angle := atan2(direction.x, direction.z)
			active_vehicle.rotation.y = lerp_angle(active_vehicle.rotation.y, target_angle, minf(7.0 * delta, 1.0))
		else:
			vehicle_speed = move_toward(vehicle_speed, 0.0, 12.0 * delta)
		player.global_position = active_vehicle.global_position


func _toggle_vehicle() -> void:
	if city_life == null or player == null:
		return
	if active_vehicle == null:
		var candidate: Node3D = city_life.call("find_nearest_car", player.global_position, 5.0)
		if candidate == null:
			return
		active_vehicle = candidate
		vehicle_speed = 0.0
		city_life.call("set_car_controlled", active_vehicle, true)
		player.visible = false
		player.set_physics_process(false)
	else:
		player.global_position = active_vehicle.global_position + active_vehicle.global_basis.x * 2.2
		player.visible = true
		player.set_physics_process(true)
		city_life.call("set_car_controlled", active_vehicle, false)
		active_vehicle = null
		vehicle_speed = 0.0


func _setup_input() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("jump", KEY_SPACE)
	_add_key_action("sprint", KEY_SHIFT)
	_add_key_action("interact", KEY_E)
	_add_key_action("interact", KEY_E)
	_add_key_action("move_forward", KEY_UP)
	_add_key_action("move_back", KEY_DOWN)
	_add_key_action("move_left", KEY_LEFT)
	_add_key_action("move_right", KEY_RIGHT)


func _add_key_action(action_name: String, key: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.keycode = key
	if not InputMap.action_has_event(action_name, event):
		InputMap.action_add_event(action_name, event)


func _create_world() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.58, 0.75, 0.91)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.76, 0.82)
	environment.ambient_light_energy = 0.8
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

	_add_box(Vector3(0, -0.3, 0), Vector3(10000, 0.5, 10000), Color(0.32, 0.43, 0.29), true)


func _create_city() -> void:
	if FileAccess.file_exists(MAP_DATA_PATH):
		_load_osm_city()
	else:
		push_warning("OSM map data not found. Using the small prototype placeholder city.")
		_create_placeholder_city()


func _load_osm_city() -> void:
	var file := FileAccess.open(MAP_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open Parand OSM map data.")
		_create_placeholder_city()
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.has("features"):
		push_error("Parand OSM map data has an invalid format.")
		_create_placeholder_city()
		return

	var road_count := 0
	var building_count := 0
	for feature in parsed["features"]:
		if not feature is Dictionary:
			continue
		var points: Array = feature.get("points", [])
		if points.size() < 2:
			continue
		match str(feature.get("kind", "")):
			"road":
				_create_road(points, float(feature.get("width", 6.0)))
				road_count += 1
			"building":
				_create_building(points, float(feature.get("height", 6.0)))
				building_count += 1

	print("PRAND CITY OSM loaded: ", road_count, " road segments, ", building_count, " buildings.")


func _create_road(points: Array, road_width: float) -> void:
	var width := clampf(road_width, 2.5, 24.0)
	for i in range(points.size() - 1):
		var a: Vector2 = Vector2(float(points[i][0]), float(points[i][1]))
		var b: Vector2 = Vector2(float(points[i + 1][0]), float(points[i + 1][1]))
		var length := a.distance_to(b)
		if length < 1.0:
			continue
		var center := (a + b) * 0.5
		road_segments.append({"a": Vector3(a.x, 0.0, a.y), "b": Vector3(b.x, 0.0, b.y)})
		var road := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, 0.12, length)
		road.mesh = mesh
		road.position = Vector3(center.x, 0.0, center.y)
		road.rotation.y = atan2(b.x - a.x, b.y - a.y)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.14, 0.15, 0.16)
		material.roughness = 1.0
		road.material_override = material
		add_child(road)


func _create_building(points: Array, building_height: float) -> void:
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for point in points:
		var x := float(point[0])
		var z := float(point[1])
		min_x = minf(min_x, x)
		max_x = maxf(max_x, x)
		min_z = minf(min_z, z)
		max_z = maxf(max_z, z)

	var width := maxf(max_x - min_x, 2.0)
	var depth := maxf(max_z - min_z, 2.0)
	if width * depth > 12000.0:
		return
	var height := clampf(building_height, 3.0, 60.0)
	var center := Vector3((min_x + max_x) * 0.5, height * 0.5, (min_z + max_z) * 0.5)
	var tint := Color(0.68, 0.65, 0.59)
	_add_box(center, Vector3(width, height, depth), tint, true)


func _create_placeholder_city() -> void:
	_add_box(Vector3(0, -0.02, 0), Vector3(180, 0.08, 9), Color(0.16, 0.17, 0.18), false)
	_add_box(Vector3(0, 0.0, 0), Vector3(9, 0.09, 180), Color(0.16, 0.17, 0.18), false)
	for x in range(-3, 4):
		for z in range(-3, 4):
			if abs(x) <= 1 and abs(z) <= 1:
				continue
			var height := 5.0 + float(((x * 7 + z * 11) % 4 + 4) % 4) * 2.0
			_add_box(
				Vector3(float(x) * 23.0, height / 2.0, float(z) * 23.0),
				Vector3(8.0, height, 8.0),
				Color(0.68, 0.65, 0.59),
				true
			)


func _add_box(position: Vector3, size: Vector3, color: Color, solid: bool) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	var mesh := BoxMesh.new()
	mesh.size = size

	if solid:
		var body := StaticBody3D.new()
		body.position = position
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = mesh
		mesh_instance.material_override = material
		body.add_child(mesh_instance)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		add_child(body)
	else:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.position = position
		mesh_instance.mesh = mesh
		mesh_instance.material_override = material
		add_child(mesh_instance)


func _spawn_city_life() -> void:
	city_life = Node3D.new()
	city_life.name = "CityLife"
	city_life.set_script(CITY_LIFE_SCRIPT)
	add_child(city_life)
	city_life.call("setup", road_segments)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player_camera = player.get_node("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	player.position = Vector3(0, 0.2, 0)
	add_child(player)


func _create_mobile_controls() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MobileControls"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)
	_make_hold_button(root, "◀", "move_left", Vector2(28, -112), Vector2(92, -48), false)
	_make_hold_button(root, "▶", "move_right", Vector2(164, -112), Vector2(228, -48), false)
	_make_hold_button(root, "▲", "move_forward", Vector2(96, -180), Vector2(160, -116), false)
	_make_hold_button(root, "▼", "move_back", Vector2(96, -108), Vector2(160, -44), false)
	_make_hold_button(root, "پرش", "jump", Vector2(-124, -104), Vector2(-28, -28), true)
	_make_hold_button(root, "دویدن", "sprint", Vector2(-270, -104), Vector2(-132, -28), true)
	var enter_button := Button.new()
	enter_button.text = "سوار / پیاده"
	enter_button.focus_mode = Control.FOCUS_NONE
	enter_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	enter_button.offset_left = -190
	enter_button.offset_top = -190
	enter_button.offset_right = -28
	enter_button.offset_bottom = -130
	enter_button.pressed.connect(_toggle_vehicle)
	root.add_child(enter_button)
	_add_map_attribution(root)


func _make_hold_button(
	parent: Control,
	label: String,
	action_name: String,
	top_left: Vector2,
	bottom_right: Vector2,
	right_side: bool
) -> void:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.modulate = Color(1, 1, 1, 0.78)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color(0.08, 0.09, 0.1))
	button.add_theme_color_override("font_pressed_color", Color(0.05, 0.05, 0.05))
	if right_side:
		button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	else:
		button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = top_left.x
	button.offset_top = top_left.y
	button.offset_right = bottom_right.x
	button.offset_bottom = bottom_right.y
	button.button_down.connect(func() -> void: Input.action_press(action_name))
	button.button_up.connect(func() -> void: Input.action_release(action_name))
	parent.add_child(button)


func _add_map_attribution(parent: Control) -> void:
	var attribution := Label.new()
	attribution.text = "Map data © OpenStreetMap contributors (ODbL)"
	attribution.add_theme_font_size_override("font_size", 12)
	attribution.modulate = Color(1, 1, 1, 0.85)
	attribution.set_anchors_preset(Control.PRESET_TOP_LEFT)
	attribution.offset_left = 12
	attribution.offset_top = 10
	attribution.offset_right = 390
	attribution.offset_bottom = 30
	parent.add_child(attribution)
