extends CharacterBody3D

@export var move_speed := 5.2
@export var dodge_speed := 12.0
@export var max_health := 100.0
@export var max_stamina := 100.0
var health := 100.0
var stamina := 100.0
var attack_cooldown := 0.0
var dodge_timer := 0.0
var camera_rig: Node3D
var visual: Node3D
var weapon_hitbox: Area3D

func _ready() -> void:
	add_to_group("player")
	health = max_health
	stamina = max_stamina
	_build_body()
	_build_weapon()
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.8
	collider.shape = shape
	add_child(collider)

func _build_body() -> void:
	visual = Node3D.new()
	visual.name = "SofianVisual"
	add_child(visual)
	var torso := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.38
	body_mesh.height = 1.1
	torso.mesh = body_mesh
	torso.position.y = 1.12
	var armor := StandardMaterial3D.new()
	armor.albedo_color = Color(0.075, 0.085, 0.095)
	armor.metallic = 0.72
	armor.roughness = 0.32
	torso.material_override = armor
	visual.add_child(torso)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.25
	head_mesh.height = 0.5
	head.mesh = head_mesh
	head.position.y = 1.92
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.38, 0.30, 0.26)
	head.material_override = skin
	visual.add_child(head)
	var cloak := MeshInstance3D.new()
	var cloak_mesh := BoxMesh.new()
	cloak_mesh.size = Vector3(0.85, 1.15, 0.12)
	cloak.mesh = cloak_mesh
	cloak.position = Vector3(0, 1.0, 0.28)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.08, 0.025, 0.03)
	cloth.roughness = 0.95
	cloak.material_override = cloth
	visual.add_child(cloak)

func _build_weapon() -> void:
	var blade := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.09, 0.95, 0.045)
	blade.mesh = mesh
	blade.position = Vector3(0.48, 1.05, -0.35)
	blade.rotation_degrees.x = -18
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.48, 0.52, 0.55)
	metal.metallic = 0.9
	metal.roughness = 0.22
	blade.material_override = metal
	visual.add_child(blade)

func _physics_process(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	dodge_timer = maxf(0.0, dodge_timer - delta)
	stamina = minf(100.0, stamina + delta * 18.0)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0, input.y)
	if direction.length() > 0.1:
		direction = direction.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 10.0)
	var speed := dodge_speed if dodge_timer > 0.0 else move_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	if Input.is_action_just_pressed("dodge") and stamina >= 25.0 and dodge_timer <= 0.0:
		stamina -= 25.0
		dodge_timer = 0.28
	if Input.is_action_just_pressed("attack") and attack_cooldown <= 0.0 and stamina >= 15.0:
		stamina -= 15.0
		attack_cooldown = 0.55
		_attack()
	move_and_slide()

func _attack() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var distance := global_position.distance_to(node.global_position)
		var facing := -global_transform.basis.z
		var to_enemy := (node.global_position - global_position).normalized()
		if distance < 2.6 and facing.dot(to_enemy) > 0.25:
			if node.has_method("take_damage"):
				node.take_damage(45.0)

func receive_damage(amount: float) -> void:
	if dodge_timer > 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		get_tree().reload_current_scene()
