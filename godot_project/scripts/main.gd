extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")

var player: CharacterBody3D
var enemies: Array[Node3D] = []
var boss: Node3D
var hud: CanvasLayer
var message_label: Label
var boss_bar: ProgressBar
var health_bar: ProgressBar
var stamina_bar: ProgressBar

func _ready() -> void:
	_build_environment()
	_build_player()
	_build_enemies()
	_build_ui()

func _process(_delta: float) -> void:
	if is_instance_valid(player):
		health_bar.value = player.health
		stamina_bar.value = player.stamina
	if is_instance_valid(boss) and boss_bar:
		boss_bar.value = boss.health

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.30, 0.31)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.34, 0.36, 0.35)
	env.fog_density = 0.012
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

	var floor_body := StaticBody3D.new()
	floor_body.name = "AshenGround"
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(100, 100)
	floor_mesh.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.20, 0.19, 0.17)
	ground_mat.roughness = 1.0
	ground_mat.vertex_color_use_as_albedo = false
	floor_mesh.material_override = ground_mat
	floor_body.add_child(floor_mesh)
	var floor_collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 0.5, 100)
	floor_collision.shape = box
	floor_collision.position.y = -0.25
	floor_body.add_child(floor_collision)
	add_child(floor_body)

	for i in range(34):
		var angle := float(i) * TAU / 34.0
		var radius := 12.0 + float((i * 7) % 11)
		_make_ruin(Vector3(cos(angle) * radius, 0, sin(angle) * radius), i)

	for i in range(42):
		var x := float((i * 17) % 47) - 23.0
		var z := float((i * 29) % 47) - 23.0
		if Vector2(x, z).length() > 5.0:
			_make_dead_tree(Vector3(x, 0, z), i)
	_build_first_stage_path()
	_build_checkpoint()
	_build_physics_props()


func _build_physics_props() -> void:
	# A small number of simulated props keeps mobile physics affordable.
	for i in range(12):
		var prop := RigidBody3D.new()
		prop.name = "PhysicsDebris_%02d" % i
		prop.add_to_group("physics_props")
		prop.mass = 1.2 if i % 3 == 0 else 2.8
		prop.linear_damp = 1.4
		prop.angular_damp = 2.0
		var mesh_instance := MeshInstance3D.new()
		var collision_shape := CollisionShape3D.new()
		if i % 3 == 0:
			var barrel := CylinderMesh.new()
			barrel.top_radius = 0.38
			barrel.bottom_radius = 0.38
			barrel.height = 0.85
			mesh_instance.mesh = barrel
			var cylinder_shape := CylinderShape3D.new()
			cylinder_shape.radius = 0.38
			cylinder_shape.height = 0.85
			collision_shape.shape = cylinder_shape
		else:
			var crate := BoxMesh.new()
			crate.size = Vector3(0.8, 0.8, 0.8)
			mesh_instance.mesh = crate
			var box_shape := BoxShape3D.new()
			box_shape.size = Vector3(0.8, 0.8, 0.8)
			collision_shape.shape = box_shape
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.19, 0.12, 0.075) if i % 3 == 0 else Color(0.25, 0.22, 0.18)
		mat.roughness = 0.92
		mesh_instance.material_override = mat
		prop.add_child(mesh_instance)
		prop.add_child(collision_shape)
		prop.position = Vector3(-7.0 + float(i % 4) * 4.5, 0.65, -4.0 - float(i / 4) * 5.0)
		add_child(prop)

func _make_ruin(pos: Vector3, seed: int) -> void:
	var mesh := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = Vector3(1.2 + float(seed % 3) * 0.3, 1.5 + float(seed % 4) * 0.4, 1.0)
	mesh.mesh = block
	mesh.position = pos + Vector3(0, block.size.y * 0.5, 0)
	mesh.rotation.y = float(seed) * 0.7
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.24, 0.23, 0.22)
	material.roughness = 0.96
	mesh.material_override = material
	add_child(mesh)

func _make_dead_tree(pos: Vector3, seed: int) -> void:
	var trunk := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.12
	cylinder.bottom_radius = 0.28
	cylinder.height = 3.8 + float(seed % 4)
	trunk.mesh = cylinder
	trunk.position = pos + Vector3(0, cylinder.height * 0.5, 0)
	trunk.rotation.z = sin(float(seed)) * 0.16
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.12, 0.105, 0.09)
	trunk.material_override = bark
	add_child(trunk)
	for branch in range(3):
		var limb := MeshInstance3D.new()
		var limb_mesh := CylinderMesh.new()
		limb_mesh.top_radius = 0.035
		limb_mesh.bottom_radius = 0.09
		limb_mesh.height = 1.7
		limb.mesh = limb_mesh
		limb.position = trunk.position + Vector3(sin(float(seed + branch)) * 0.55, 1.0 + branch * 0.45, cos(float(seed + branch)) * 0.45)
		limb.rotation_degrees = Vector3(0, branch * 120, 48 - branch * 35)
		limb.material_override = bark
		add_child(limb)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "SOFIAN"
	player.set_script(PlayerScript)
	player.position = Vector3(0, 1.0, 8)
	add_child(player)
	var camera_rig := Node3D.new()
	camera_rig.name = "CameraRig"
	camera_rig.position = Vector3(0, 1.5, 0)
	player.add_child(camera_rig)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 3.5, 7.5)
	camera.rotation_degrees.x = -18
	camera.current = true
	camera_rig.add_child(camera)
	player.set("camera_rig", camera_rig)

func _build_enemies() -> void:
	for i in range(5):
		var enemy := CharacterBody3D.new()
		enemy.name = "AshWraith_%02d" % i
		enemy.set_script(EnemyScript)
		enemy.position = Vector3(-10 + i * 4.5, 0.9, -8 - (i % 2) * 5)
		add_child(enemy)
		enemies.append(enemy)
	boss = CharacterBody3D.new()
	boss.name = "Gravewarden"
	boss.set_script(EnemyScript)
	boss.set("is_boss", true)
	boss.position = Vector3(0, 1, -22)
	add_child(boss)
	enemies.append(boss)

func _build_ui() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 20)
	panel.custom_minimum_size = Vector2(260, 92)
	hud.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var name_label := Label.new()
	name_label.text = "SOFIAN  •  THE EXILED"
	stack.add_child(name_label)
	health_bar = ProgressBar.new()
	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false
	health_bar.name = "Health"
	stack.add_child(health_bar)
	stamina_bar = ProgressBar.new()
	stamina_bar.max_value = 100
	stamina_bar.value = 100
	stamina_bar.show_percentage = false
	stamina_bar.name = "Stamina"
	stack.add_child(stamina_bar)
	message_label = Label.new()
	message_label.text = "غابة الرماد — اعثر على حارس المقبرة"
	message_label.position = Vector2(22, 128)
	hud.add_child(message_label)
	var boss_title := Label.new()
	boss_title.text = "حارس المقبرة"
	boss_title.position = Vector2(490, 24)
	boss_title.size = Vector2(300, 26)
	boss_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(boss_title)
	boss_bar = ProgressBar.new()
	boss_bar.position = Vector2(430, 52)
	boss_bar.size = Vector2(420, 14)
	boss_bar.max_value = 500
	boss_bar.value = 500
	hud.add_child(boss_bar)
	var hint := Label.new()
	hint.text = "اسحب يسار الشاشة للحركة  •  هجوم  •  قفز  •  تفادي  •  تثبيت الهدف"
	hint.position = Vector2(22, 680)
	hud.add_child(hint)
	_build_mobile_controls()

func _build_mobile_controls() -> void:
	_add_action_button("هجوم", "attack", Vector2(-112, -120), Vector2(92, 92))
	_add_action_button("تفادي", "dodge", Vector2(-218, -78), Vector2(82, 82))
	_add_action_button("هدف", "lock_target", Vector2(-112, -225), Vector2(72, 72))
	_add_action_button("قفز", "jump", Vector2(-218, -180), Vector2(82, 82))

func _add_action_button(caption: String, action: String, offset: Vector2, button_size: Vector2) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = button_size
	button.size = button_size
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	button.position = offset
	button.add_theme_font_size_override("font_size", 20)
	button.modulate = Color(0.82, 0.78, 0.72, 0.92)
	button.button_down.connect(_press_action.bind(action))
	button.button_up.connect(_release_action.bind(action))
	hud.add_child(button)

func _press_action(action: String) -> void:
	Input.action_press(action)

func _release_action(action: String) -> void:
	Input.action_release(action)

func _build_first_stage_path() -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.29, 0.27, 0.24)
	stone_mat.roughness = 0.94
	for i in range(18):
		var slab := MeshInstance3D.new()
		var slab_mesh := BoxMesh.new()
		slab_mesh.size = Vector3(2.3 + float(i % 3) * 0.3, 0.16, 1.35)
		slab.mesh = slab_mesh
		slab.position = Vector3(sin(float(i) * 0.35) * 1.8, 0.03, 5.0 - float(i) * 1.65)
		slab.rotation.y = sin(float(i) * 0.5) * 0.12
		slab.material_override = stone_mat
		add_child(slab)
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var pillar_mesh := CylinderMesh.new()
		pillar_mesh.top_radius = 0.35
		pillar_mesh.bottom_radius = 0.52
		pillar_mesh.height = 4.2
		pillar.mesh = pillar_mesh
		pillar.position = Vector3(side * 5.2, 2.1, -23.0)
		var dark_stone := StandardMaterial3D.new()
		dark_stone.albedo_color = Color(0.12, 0.115, 0.11)
		dark_stone.roughness = 0.88
		pillar.material_override = dark_stone
		add_child(pillar)

func _build_checkpoint() -> void:
	var shrine := StaticBody3D.new()
	shrine.name = "AshenRestShrine"
	shrine.position = Vector3(0, 0, 5.0)
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 1.15
	base_mesh.bottom_radius = 1.35
	base_mesh.height = 0.35
	base.mesh = base_mesh
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.18, 0.17, 0.16)
	stone.roughness = 0.78
	base.material_override = stone
	shrine.add_child(base)
	var flame := MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.24
	flame_mesh.height = 0.55
	flame.mesh = flame_mesh
	flame.position.y = 0.65
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.8, 0.22, 0.045)
	ember.emission_enabled = true
	ember.emission = Color(0.9, 0.12, 0.015)
	flame.material_override = ember
	shrine.add_child(flame)
	add_child(shrine)
	var trigger := Area3D.new()
	trigger.position = Vector3(0, 0.8, 5.0)
	var shape_node := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.2
	shape_node.shape = sphere
	trigger.add_child(shape_node)
	trigger.body_entered.connect(_on_checkpoint_entered)
	add_child(trigger)

func _on_checkpoint_entered(body: Node3D) -> void:
	if body.has_method("activate_checkpoint"):
		body.activate_checkpoint(Vector3(0, 0, 5.0))
		if message_label:
			message_label.text = "نقطة الراحة فُعّلت — ستعود إلى هنا عند السقوط"
