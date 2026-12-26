extends CharacterBody3D

@export var is_boss := false
@export var max_health := 120.0
@export var move_speed := 2.6
var health := 120.0
var attack_timer := 0.0
var player: Node3D
var visual: MeshInstance3D

func _ready() -> void:
	add_to_group("enemies")
	if is_boss:
		max_health = 500.0
		move_speed = 1.9
	health = max_health
	_build_creature()
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.55 if is_boss else 0.38
	shape.height = 2.0 if is_boss else 1.45
	collider.shape = shape
	add_child(collider)
	player = get_tree().get_first_node_in_group("player")

func _build_creature() -> void:
	visual = MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.58 if is_boss else 0.38
	body.height = 1.8 if is_boss else 1.25
	visual.mesh = body
	visual.position.y = 1.0 if is_boss else 0.72
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.16, 0.10, 0.09) if is_boss else Color(0.25, 0.16, 0.15)
	skin.roughness = 0.85
	visual.material_override = skin
	add_child(visual)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.8, 0.035, 0.015)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.8, 0.025, 0.005)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.07 if is_boss else 0.045
		eye.mesh = eye_mesh
		eye.position = Vector3(side * 0.18, visual.position.y + 0.2, -0.32)
		eye.material_override = eye_mat
		add_child(eye)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		return
	attack_timer = maxf(0.0, attack_timer - delta)
	var offset := player.global_position - global_position
	var distance := offset.length()
	if distance > (2.0 if is_boss else 1.5):
		var direction := offset.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z))
	else:
		velocity.x = move_toward(velocity.x, 0.0, delta * 8.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 8.0)
		if attack_timer <= 0.0:
			attack_timer = 1.6 if is_boss else 2.1
			if player.has_method("receive_damage"):
				player.receive_damage(18.0 if is_boss else 10.0)
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	move_and_slide()

func take_damage(amount: float) -> void:
	health -= amount
	if health <= 0.0:
		queue_free()

func receive_damage(amount: float) -> void:
	pass
