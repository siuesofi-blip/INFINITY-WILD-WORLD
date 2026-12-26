extends CharacterBody3D

@export var move_speed := 5.0
@export var dodge_speed := 12.5
@export var max_health := 100.0
@export var max_stamina := 100.0
var health := 100.0
var stamina := 100.0
var attack_cooldown := 0.0
var dodge_timer := 0.0
var hurt_timer := 0.0
var camera_rig: Node3D
var visual: Node3D
var locked_target: Node3D
var lock_scan_timer := 0.0
var attack_number := 0
var move_touch_id := -1
var move_touch_origin := Vector2.ZERO
var touch_move := Vector2.ZERO
var checkpoint_position := Vector3(0, 1.0, 8)
var fall_start_y := 0.0
var was_on_floor := true
var knockback_velocity := Vector3.ZERO

func _ready() -> void:
	add_to_group("player")
	health = max_health
	stamina = max_stamina
	_load_progress()
	_build_body()
	_build_weapon()
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.8
	collider.shape = shape
	add_child(collider)

func _build_body() -> void:
	visual = Node3D.new()
	visual.name = "SofianVisual"
	add_child(visual)
	var torso := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.34
	body_mesh.height = 1.05
	torso.mesh = body_mesh
	torso.position.y = 1.12
	var armor := StandardMaterial3D.new()
	armor.albedo_color = Color(0.055, 0.065, 0.078)
	armor.metallic = 0.78
	armor.roughness = 0.27
	torso.material_override = armor
	visual.add_child(torso)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position.y = 1.88
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.34, 0.25, 0.21)
	head.material_override = skin
	visual.add_child(head)
	var cloak := MeshInstance3D.new()
	var cloak_mesh := BoxMesh.new()
	cloak_mesh.size = Vector3(0.78, 1.12, 0.10)
	cloak.mesh = cloak_mesh
	cloak.position = Vector3(0, 1.0, 0.28)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.075, 0.018, 0.028)
	cloth.roughness = 0.96
	cloak.material_override = cloth
	visual.add_child(cloak)

func _build_weapon() -> void:
	var blade := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.075, 0.92, 0.035)
	blade.mesh = mesh
	blade.position = Vector3(0.43, 1.05, -0.32)
	blade.rotation_degrees.x = -18
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.58, 0.62, 0.66)
	metal.metallic = 0.95
	metal.roughness = 0.19
	blade.material_override = metal
	visual.add_child(blade)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport().get_visible_rect().size.x * 0.42 and move_touch_id == -1:
			move_touch_id = event.index
			move_touch_origin = event.position
			touch_move = Vector2.ZERO
		elif not event.pressed and event.index == move_touch_id:
			move_touch_id = -1
			touch_move = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == move_touch_id:
		var delta_touch := event.position - move_touch_origin
		touch_move = (delta_touch / 85.0).limit_length(1.0)

func _physics_process(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	dodge_timer = maxf(0.0, dodge_timer - delta)
	hurt_timer = maxf(0.0, hurt_timer - delta)
	stamina = minf(max_stamina, stamina + delta * 17.0)
	lock_scan_timer = maxf(0.0, lock_scan_timer - delta)

	if Input.is_action_just_pressed("lock_target"):
		_toggle_lock()
	if is_instance_valid(locked_target):
		if locked_target.is_queued_for_deletion() or not locked_target.is_in_group("enemies") or global_position.distance_to(locked_target.global_position) > 18.0:
			locked_target = null

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if touch_move.length() > 0.08:
		input = touch_move
	var direction := Vector3(input.x, 0, input.y)
	if is_instance_valid(locked_target):
		var to_target := locked_target.global_position - global_position
		to_target.y = 0
		if to_target.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(-to_target.x, -to_target.z), delta * 11.0)
		if direction.length() > 0.1:
			var forward := -global_transform.basis.z
			var right := global_transform.basis.x
			direction = (right * input.x + forward * -input.y).normalized()
	elif direction.length() > 0.1:
		direction = direction.normalized()
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 10.0)

	var speed := dodge_speed if dodge_timer > 0.0 else move_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		if was_on_floor:
			fall_start_y = global_position.y
		velocity.y -= 24.0 * delta
	else:
		if not was_on_floor:
			var fall_distance := fall_start_y - global_position.y
			if fall_distance > 4.5:
				receive_damage(minf(65.0, (fall_distance - 4.5) * 12.0))
		velocity.y = -0.5
	was_on_floor = is_on_floor()
	velocity.x += knockback_velocity.x
	velocity.z += knockback_velocity.z
	knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, 22.0 * delta)

	if Input.is_action_just_pressed("dodge") and stamina >= 28.0 and dodge_timer <= 0.0:
		stamina -= 28.0
		dodge_timer = 0.32
		velocity.x = -global_transform.basis.z.x * dodge_speed
		velocity.z = -global_transform.basis.z.z * dodge_speed
	if Input.is_action_just_pressed("jump") and is_on_floor() and stamina >= 8.0:
		stamina -= 8.0
		velocity.y = 7.2
	if Input.is_action_just_pressed("attack") and attack_cooldown <= 0.0 and stamina >= 16.0:
		stamina -= 16.0
		attack_cooldown = 0.62
		attack_number += 1
		_attack()
	move_and_slide()
	if visual:
		visual.position.y = sin(Time.get_ticks_msec() * 0.006) * (0.025 if direction.length() > 0.1 else 0.008)

func _toggle_lock() -> void:
	if is_instance_valid(locked_target):
		locked_target = null
		return
	var nearest: Node3D
	var best := 18.0
	for candidate in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(candidate) or candidate.is_queued_for_deletion():
			continue
		var d := global_position.distance_to(candidate.global_position)
		if d < best:
			best = d
			nearest = candidate
	locked_target = nearest

func _attack() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var offset := node.global_position - global_position
		var distance := offset.length()
		var facing := -global_transform.basis.z
		var to_enemy := offset.normalized()
		if distance < 2.65 and facing.dot(to_enemy) > 0.18:
			if node.has_method("take_damage"):
				node.take_damage(48.0 if attack_number % 3 == 0 else 36.0, self)
			if node.has_method("apply_impact"):
				node.apply_impact(to_enemy, 5.5 if attack_number % 3 == 0 else 3.2)
	for prop in get_tree().get_nodes_in_group("physics_props"):
		if not is_instance_valid(prop) or not prop is RigidBody3D:
			continue
		var prop_offset: Vector3 = prop.global_position - global_position
		var prop_distance := prop_offset.length()
		if prop_distance < 2.8 and (-global_transform.basis.z).dot(prop_offset.normalized()) > 0.0:
			prop.apply_central_impulse(prop_offset.normalized() * (7.0 if attack_number % 3 == 0 else 4.5) + Vector3.UP * 2.0)

func activate_checkpoint(point: Vector3) -> void:
	checkpoint_position = point + Vector3(0, 1.0, 0)
	_save_progress()

func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "checkpoint", checkpoint_position)
	config.set_value("progress", "health", max_health)
	var error := config.save("user://infinity_save.cfg")
	if error != OK:
		push_warning("Could not save player progress: %s" % error)

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load("user://infinity_save.cfg") != OK:
		return
	var saved_checkpoint: Variant = config.get_value("progress", "checkpoint", checkpoint_position)
	if saved_checkpoint is Vector3:
		checkpoint_position = saved_checkpoint
	global_position = checkpoint_position
	health = max_health
	stamina = max_stamina

func apply_impact(direction: Vector3, force: float) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	knockback_velocity += flat * force

func receive_damage(amount: float, impact: Vector3 = Vector3.ZERO) -> void:
	if dodge_timer > 0.0 or hurt_timer > 0.0:
		return
	if impact.length() > 0.01:
		apply_impact(impact, 5.0)
	health = maxf(0.0, health - amount)
	hurt_timer = 0.45
	if health <= 0.0:
		health = max_health
		stamina = max_stamina
		global_position = checkpoint_position
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.has_method("reset_encounter"):
				enemy.reset_encounter()
