extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")

var player: CharacterBody3D


func _ready() -> void:
	_setup_input()
	_create_world()
	_create_city()
	_spawn_player()
	_create_mobile_controls()


func _setup_input() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("jump", KEY_SPACE)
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

	_add_box(Vector3(0, -0.3, 0), Vector3(180, 0.5, 180), Color(0.32, 0.43, 0.29), true)


func _create_city() -> void:
	# Main roads crossing the test area.
	_add_box(Vector3(0, -0.02, 0), Vector3(180, 0.08, 9), Color(0.16, 0.17, 0.18), false)
	_add_box(Vector3(0, 0.0, 0), Vector3(9, 0.09, 180), Color(0.16, 0.17, 0.18), false)

	# Simple block layout; these are placeholders, not a surveyed map of Parand.
	for x in range(-3, 4):
		for z in range(-3, 4):
			if abs(x) <= 1 and abs(z) <= 1:
				continue
			var height := 5.0 + float(((x * 7 + z * 11) % 4 + 4) % 4) * 2.0
			var width := 7.0 + float((abs(x + z) % 3))
			var depth := 7.0 + float((abs(x - z) % 3))
			var building_color := Color(0.66, 0.64, 0.59)
			if (x + z) % 2 == 0:
				building_color = Color(0.72, 0.69, 0.62)
			_add_box(
				Vector3(float(x) * 23.0, height / 2.0, float(z) * 23.0),
				Vector3(width, height, depth),
				building_color,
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


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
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
