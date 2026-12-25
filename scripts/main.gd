extends Node3D

const MOBILE_CONTROLS = preload("res://scripts/mobile_controls.gd")

@export var city_blocks := 5
@export var block_size := 42.0
@export var road_width := 13.0

var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var move_input := Vector2.ZERO
var camera_yaw := 0.0
var camera_pitch := -0.16
var jump_queued := false
var controls: Control

func _ready() -> void:
	_setup_environment()
	_build_city()
	_create_player()
	_create_mobile_ui()

func _setup_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.12, 0.28, 0.48)
	sky_mat.sky_horizon_color = Color(0.72, 0.78, 0.82)
	sky_mat.ground_bottom_color = Color(0.12, 0.14, 0.16)
	sky_mat.ground_horizon_color = Color(0.48, 0.52, 0.54)
	sky.sky_material = sky_mat
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.73, 0.78)
	env.fog_density = 0.0018
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

func _mat(color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, collision := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)
	if collision:
		var body := StaticBody3D.new()
		body.position = pos
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		parent.add_child(body)
	return instance

func _build_city() -> void:
	var asphalt := _mat(Color(0.105, 0.12, 0.135), 0.96)
	var concrete := _mat(Color(0.43, 0.46, 0.46), 0.95)
	var line_mat := _mat(Color(0.88, 0.79, 0.55), 0.8)
	var glass := _mat(Color(0.12, 0.27, 0.34), 0.24, 0.35)
	var roof_mat := _mat(Color(0.24, 0.27, 0.29), 0.9)
	var building_mats := [
		_mat(Color(0.62, 0.55, 0.45)), _mat(Color(0.48, 0.53, 0.55)),
		_mat(Color(0.72, 0.68, 0.58)), _mat(Color(0.38, 0.43, 0.46)),
		_mat(Color(0.67, 0.61, 0.52))
	]
	var extent := float(city_blocks) * block_size
	_box(self, Vector3(0, -0.42, 0), Vector3(extent * 2.0 + 80.0, 0.8, extent * 2.0 + 80.0), concrete, true)

	for i in range(-city_blocks, city_blocks + 1):
		var road_pos := float(i) * block_size
		_box(self, Vector3(road_pos, 0.015, 0), Vector3(road_width, 0.04, extent * 2.0 + 55.0), asphalt)
		_box(self, Vector3(0, 0.016, road_pos), Vector3(extent * 2.0 + 55.0, 0.04, road_width), asphalt)
		for j in range(-city_blocks, city_blocks):
			var dash_z := float(j) * block_size + block_size * 0.5
			_box(self, Vector3(road_pos, 0.045, dash_z), Vector3(0.18, 0.025, 4.0), line_mat)
			var dash_x := float(j) * block_size + block_size * 0.5
			_box(self, Vector3(dash_x, 0.045, road_pos), Vector3(4.0, 0.025, 0.18), line_mat)

	for x in range(-city_blocks, city_blocks):
		for z in range(-city_blocks, city_blocks):
			var center := Vector3((float(x) + 0.5) * block_size, 0.0, (float(z) + 0.5) * block_size)
			var w := block_size - road_width - 3.0
			var depth := block_size - road_width - 3.0
			var h := randf_range(9.0, 29.0)
			var building_size := Vector3(w * randf_range(0.60, 0.92), h, depth * randf_range(0.60, 0.92))
			var building := _box(self, center + Vector3(0, h * 0.5, 0), building_size, building_mats[randi_range(0, building_mats.size() - 1)], true)
			_box(self, center + Vector3(0, h + 0.25, 0), Vector3(building_size.x + 0.7, 0.5, building_size.z + 0.7), roof_mat)
			_add_building_windows(center, building_size, h, glass)
			_add_tree(center + Vector3(-w * 0.48, 0, depth * 0.48))
			_add_tree(center + Vector3(w * 0.48, 0, -depth * 0.48))

	for i in range(-city_blocks, city_blocks + 1):
		for side in [-1.0, 1.0]:
			var p := Vector3(float(i) * block_size + side * (road_width * 0.5 + 1.2), 0.10, 0)
			_box(self, p, Vector3(1.0, 0.2, extent * 2.0 + 55.0), concrete)
			p = Vector3(0, 0.10, float(i) * block_size + side * (road_width * 0.5 + 1.2))
			_box(self, p, Vector3(extent * 2.0 + 55.0, 0.2, 1.0), concrete)
	_add_streetlights(extent)

func _add_building_windows(center: Vector3, size: Vector3, height: float, glass: Material) -> void:
	var floor_count := int(height / 3.2)
	for floor_index in range(1, floor_count + 1):
		var y := float(floor_index) * 3.0
		for side in [-1.0, 1.0]:
			for n in range(2):
				var x := float(n) * (size.x * 0.34) * side
				_box(self, center + Vector3(x, y, size.z * 0.501), Vector3(1.45, 1.35, 0.08), glass)
				_box(self, center + Vector3(size.x * 0.501, y, x), Vector3(0.08, 1.35, 1.45), glass)

func _add_tree(pos: Vector3) -> void:
	var trunk := _mat(Color(0.25, 0.17, 0.11))
	var leaves := _mat(Color(0.10, 0.29, 0.18), 0.95)
	var stem := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.16
	cylinder.bottom_radius = 0.23
	cylinder.height = 3.2
	stem.mesh = cylinder
	stem.material_override = trunk
	stem.position = pos + Vector3(0, 1.6, 0)
	add_child(stem)
	var crown := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.7
	sphere.height = 3.3
	crown.mesh = sphere
	crown.material_override = leaves
	crown.position = pos + Vector3(0, 3.7, 0)
	add_child(crown)

func _add_streetlights(extent: float) -> void:
	var metal := _mat(Color(0.16, 0.18, 0.20), 0.35, 0.7)
	var lamp_mat := _mat(Color(1.0, 0.82, 0.55), 0.3, 0.1)
	for i in range(-city_blocks, city_blocks + 1):
		for side in [-1.0, 1.0]:
			var x := float(i) * block_size + side * (road_width * 0.5 + 2.0)
			var pole := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.07
			cylinder.bottom_radius = 0.11
			cylinder.height = 6.2
			pole.mesh = cylinder
			pole.material_override = metal
			pole.position = Vector3(x, 3.1, -extent + 8.0)
			add_child(pole)
			_box(self, Vector3(x + 0.55, 6.05, -extent + 8.0), Vector3(1.2, 0.12, 0.18), lamp_mat)

func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0, 1.2, 0)
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.8
	var body_mesh := MeshInstance3D.new()
	body_mesh.mesh = capsule
	body_mesh.material_override = _mat(Color(0.12, 0.24, 0.42), 0.7)
	body_mesh.position.y = 0.9
	player.add_child(body_mesh)
	var collision := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.42
	capsule_shape.height = 1.8
	collision.shape = capsule_shape
	collision.position.y = 0.9
	player.add_child(collision)
	add_child(player)

	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.45, 0)
	player.add_child(camera_pivot)
	var spring := SpringArm3D.new()
	spring.spring_length = 5.8
	spring.margin = 0.25
	camera_pivot.add_child(spring)
	camera = Camera3D.new()
	camera.position = Vector3(0, 0, 0)
	camera.fov = 72.0
	spring.add_child(camera)
	camera.current = true

func _create_mobile_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	controls = MOBILE_CONTROLS.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(controls)
	controls.move_changed.connect(func(value: Vector2): move_input = value)
	controls.look_changed.connect(_on_look_changed)
	controls.jump_requested.connect(func(): jump_queued = true)

func _on_look_changed(delta: Vector2) -> void:
	camera_yaw -= delta.x * 0.004
	camera_pitch = clampf(camera_pitch - delta.y * 0.003, -0.75, 0.18)
	camera_pivot.rotation = Vector3(camera_pitch, camera_yaw, 0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var input_dir := Vector3(move_input.x, 0.0, move_input.y)
	var basis := camera_pivot.global_transform.basis
	var forward := -basis.z
	var right := basis.x
	var direction := (right * input_dir.x + forward * -input_dir.z)
	direction.y = 0.0
	direction = direction.normalized()
	var speed := 6.0
	if direction.length() > 0.01:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-direction.x, -direction.z), delta * 9.0)
	player.velocity.x = direction.x * speed
	player.velocity.z = direction.z * speed
	if not player.is_on_floor():
		player.velocity.y -= 22.0 * delta
	elif jump_queued:
		player.velocity.y = 7.2
	jump_queued = false
	player.move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_W:
			move_input.y = -1.0
		elif event.keycode == KEY_S:
			move_input.y = 1.0
		elif event.keycode == KEY_A:
			move_input.x = -1.0
		elif event.keycode == KEY_D:
			move_input.x = 1.0
		elif event.keycode == KEY_SPACE:
			jump_queued = true
	elif event is InputEventKey and not event.pressed:
		if event.keycode == KEY_W or event.keycode == KEY_S:
			move_input.y = 0.0
		elif event.keycode == KEY_A or event.keycode == KEY_D:
			move_input.x = 0.0
