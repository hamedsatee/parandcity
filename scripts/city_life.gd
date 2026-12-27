extends Node3D
## Lightweight procedural city population for PRAND CITY.
## Uses primitive meshes so the prototype needs no external model downloads.

var rng := RandomNumberGenerator.new()
var traffic: Array[Dictionary] = []
var walkers: Array[Dictionary] = []
var road_segments: Array[Dictionary] = []
var cars: Array[Node3D] = []


func setup(segments: Array[Dictionary]) -> void:
	rng.randomize()
	road_segments = segments
	_spawn_walkers(24)
	_spawn_cars(12)
	_spawn_motorcycles(10)


func _process(delta: float) -> void:
	for actor in traffic:
		var node: Node3D = actor["node"]
		if bool(actor.get("player_controlled", false)):
			continue
		var a: Vector3 = actor["a"]
		var b: Vector3 = actor["b"]
		var t: float = fposmod(float(actor["t"]) + delta * float(actor["speed"]) / maxf(a.distance_to(b), 1.0), 1.0)
		actor["t"] = t
		node.position = a.lerp(b, t)
		node.position.y = 0.12
		var direction := (b - a).normalized()
		if direction.length() > 0.01:
			node.rotation.y = atan2(direction.x, direction.z)
	for walker in walkers:
		var node: Node3D = walker["node"]
		var target: Vector3 = walker["target"]
		var direction := target - node.position
		direction.y = 0.0
		if direction.length() < 0.5:
			walker["target"] = _random_sidewalk_point()
			continue
		direction = direction.normalized()
		node.position += direction * float(walker["speed"]) * delta
		node.rotation.y = atan2(direction.x, direction.z)


func _spawn_walkers(amount: int) -> void:
	for i in range(amount):
		var person := Node3D.new()
		person.position = _random_sidewalk_point()
		add_child(person)
		_add_person_model(person, Color(
			rng.randf_range(0.18, 0.85),
			rng.randf_range(0.18, 0.75),
			rng.randf_range(0.18, 0.75)
		))
		walkers.append({"node": person, "target": _random_sidewalk_point(), "speed": rng.randf_range(0.65, 1.25)})


func _spawn_cars(amount: int) -> void:
	if road_segments.is_empty():
		return
	for i in range(amount):
		var segment: Dictionary = road_segments[rng.randi_range(0, road_segments.size() - 1)]
		var a: Vector3 = segment["a"]
		var b: Vector3 = segment["b"]
		if a.distance_to(b) < 12.0:
			continue
		var car := Node3D.new()
		add_child(car)
		_add_car_model(car, [Color(0.78,0.12,0.10), Color(0.12,0.22,0.72), Color(0.82,0.82,0.78), Color(0.12,0.12,0.13), Color(0.72,0.62,0.18)][i % 5])
		cars.append(car)
		traffic.append({"node": car, "a": a, "b": b, "t": rng.randf(), "speed": rng.randf_range(5.0, 9.0), "player_controlled": false})


func _spawn_motorcycles(amount: int) -> void:
	if road_segments.is_empty():
		return
	for i in range(amount):
		var segment: Dictionary = road_segments[rng.randi_range(0, road_segments.size() - 1)]
		var a: Vector3 = segment["a"]
		var b: Vector3 = segment["b"]
		if a.distance_to(b) < 8.0:
			continue
		var bike := Node3D.new()
		bike.name = "Honda125_%02d" % (i + 1)
		add_child(bike)
		_add_honda_125_model(bike)
		cars.append(bike)
		traffic.append({
			"node": bike,
			"a": a,
			"b": b,
			"t": rng.randf(),
			"speed": rng.randf_range(4.0, 7.0),
			"player_controlled": false
		})


func _random_sidewalk_point() -> Vector3:
	if road_segments.is_empty():
		return Vector3(rng.randf_range(-30.0, 30.0), 0.0, rng.randf_range(-30.0, 30.0))
	var segment: Dictionary = road_segments[rng.randi_range(0, road_segments.size() - 1)]
	var a: Vector3 = segment["a"]
	var b: Vector3 = segment["b"]
	var direction := (b - a).normalized()
	var side := Vector3(-direction.z, 0.0, direction.x)
	var t := rng.randf()
	return a.lerp(b, t) + side * rng.randf_range(5.0, 8.0)


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	instance.material_override = material
	parent.add_child(instance)


func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, rotate_x: bool = false) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	if rotate_x:
		instance.rotation.x = PI / 2.0
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	instance.material_override = material
	parent.add_child(instance)


func _add_person_model(parent: Node3D, shirt: Color) -> void:
	_cylinder(parent, Vector3(0, 0.82, 0), 0.19, 0.72, shirt)
	_cylinder(parent, Vector3(0, 1.36, 0), 0.14, 0.25, Color(0.72, 0.52, 0.38))
	_box(parent, Vector3(-0.11, 0.27, 0), Vector3(0.13, 0.5, 0.14), Color(0.12, 0.16, 0.22))
	_box(parent, Vector3(0.11, 0.27, 0), Vector3(0.13, 0.5, 0.14), Color(0.12, 0.16, 0.22))


func _add_car_model(parent: Node3D, paint: Color) -> void:
	_box(parent, Vector3(0, 0.62, 0), Vector3(1.85, 0.62, 3.8), paint)
	_box(parent, Vector3(0, 1.08, -0.15), Vector3(1.55, 0.62, 1.85), Color(0.12, 0.19, 0.24))
	for x in [-0.98, 0.98]:
		for z in [-1.25, 1.25]:
			_cylinder(parent, Vector3(x, 0.32, z), 0.34, 0.18, Color(0.035,0.035,0.04), true)
	_box(parent, Vector3(-0.58, 0.65, 1.94), Vector3(0.34, 0.18, 0.05), Color(1.0,0.82,0.42))
	_box(parent, Vector3(0.58, 0.65, 1.94), Vector3(0.34, 0.18, 0.05), Color(1.0,0.82,0.42))


func _add_honda_125_model(parent: Node3D) -> void:
	var black := Color(0.035, 0.04, 0.045)
	var red := Color(0.72, 0.035, 0.025)
	var metal := Color(0.48, 0.5, 0.52)
	# Two wheels and a simple commuter-bike frame.
	_cylinder(parent, Vector3(0, 0.48, -0.92), 0.43, 0.14, black, true)
	_cylinder(parent, Vector3(0, 0.48, 0.92), 0.43, 0.14, black, true)
	_box(parent, Vector3(0, 0.86, 0), Vector3(0.13, 0.12, 1.55), metal)
	_box(parent, Vector3(0, 1.0, -0.05), Vector3(0.5, 0.24, 0.62), red)
	_box(parent, Vector3(0, 1.18, -0.52), Vector3(0.38, 0.12, 0.7), black)
	_box(parent, Vector3(0, 1.18, 0.63), Vector3(0.12, 0.58, 0.12), metal)
	_box(parent, Vector3(0, 1.48, 0.63), Vector3(0.82, 0.07, 0.09), black)
	_cylinder(parent, Vector3(0, 1.08, 1.02), 0.16, 0.12, Color(1.0,0.9,0.62))
	_box(parent, Vector3(0, 0.72, -0.12), Vector3(0.32, 0.38, 0.34), metal)


func find_nearest_car(origin: Vector3, max_distance: float) -> Node3D:
	var nearest: Node3D
	var best_distance := max_distance
	for car in cars:
		var distance := origin.distance_to(car.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = car
	return nearest


func set_car_controlled(car: Node3D, controlled: bool) -> void:
	for actor in traffic:
		if actor["node"] == car:
			actor["player_controlled"] = controlled
			return
