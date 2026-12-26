extends CharacterBody3D

@export var move_speed := 5.0
@export var dodge_speed := 12.5
@export var max_health := 100.0
@export var max_stamina := 100.0
var health := 100.0
var stamina := 100.0
var stamina_regen_delay := 0.0
var souls := 0
var lost_souls := 0
var lost_soul_drop: Area3D
var parry_timer := 0.0
var heavy_cooldown := 0.0
var potions := 3
var mana := 100.0
var spell_cooldown := 0.0
var attack_cooldown := 0.0
var dodge_timer := 0.0
var hurt_timer := 0.0
var camera_rig: Node3D
var visual: Node3D
var locked_target: Node3D
var lock_scan_timer := 0.0
var attack_number := 0
var touch_move := Vector2.ZERO
var camera_touch_id := -1
var camera_drag_sensitivity := 0.006
var camera_pitch_sensitivity := 0.004
var checkpoint_position := Vector3(0, 1.0, 8)
var fall_start_y := 0.0
var was_on_floor := true
var knockback_velocity := Vector3.ZERO
var left_arm: MeshInstance3D
var right_arm: MeshInstance3D
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var weapon_blade: MeshInstance3D
var visual_time := 0.0
var attack_anim_timer := 0.0
var heavy_anim_timer := 0.0
var collected_pickups: Array[String] = []
var collected_relics: Array[String] = []
var weapon_level := 0
var armor_level := 0
var lock_marker: MeshInstance3D

func _ready() -> void:
	add_to_group("player")
	health = max_health
	stamina = max_stamina
	_load_progress()
	_build_body()
	_apply_armor_appearance()
	_build_weapon()
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.8
	collider.shape = shape
	add_child(collider)
	if lost_souls > 0:
		_spawn_lost_souls(lost_souls, checkpoint_position + Vector3(0, 0.4, 0))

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
	var chest_plate := MeshInstance3D.new()
	var chest_mesh := BoxMesh.new()
	chest_mesh.size = Vector3(0.52, 0.68, 0.13)
	chest_plate.mesh = chest_mesh
	chest_plate.name = "ChestPlate"
	chest_plate.position = Vector3(0, 1.18, -0.315)
	var plate_material := StandardMaterial3D.new()
	plate_material.albedo_color = Color(0.13, 0.15, 0.17)
	plate_material.metallic = 0.92
	plate_material.roughness = 0.24
	chest_plate.material_override = plate_material
	visual.add_child(chest_plate)
	var waist_guard := MeshInstance3D.new()
	var waist_mesh := BoxMesh.new()
	waist_mesh.size = Vector3(0.62, 0.16, 0.24)
	waist_guard.mesh = waist_mesh
	waist_guard.position = Vector3(0, 0.72, -0.015)
	waist_guard.material_override = armor
	visual.add_child(waist_guard)
	for side in [-1.0, 1.0]:
		var boot := MeshInstance3D.new()
		var boot_mesh := BoxMesh.new()
		boot_mesh.size = Vector3(0.31, 0.22, 0.43)
		boot.mesh = boot_mesh
		boot.position = Vector3(side * 0.19, 0.12, -0.06)
		boot.material_override = armor
		visual.add_child(boot)
	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.13
		arm_mesh.height = 0.72
		arm.mesh = arm_mesh
		arm.position = Vector3(side * 0.42, 1.18, -0.015)
		if side < 0.0:
			left_arm = arm
		else:
			right_arm = arm
		arm.rotation.z = side * 0.16
		arm.material_override = armor
		visual.add_child(arm)
		var leg := MeshInstance3D.new()
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.16
		leg_mesh.height = 0.82
		leg.mesh = leg_mesh
		leg.position = Vector3(side * 0.19, 0.48, 0.015)
		if side < 0.0:
			left_leg = leg
		else:
			right_leg = leg
		leg.material_override = armor
		visual.add_child(leg)
		var shoulder := MeshInstance3D.new()
		var shoulder_mesh := SphereMesh.new()
		shoulder_mesh.radius = 0.22
		shoulder_mesh.height = 0.32
		shoulder.mesh = shoulder_mesh
		shoulder.position = Vector3(side * 0.37, 1.48, 0)
		shoulder.material_override = armor
		visual.add_child(shoulder)


	# Signature silhouette: hood, layered chest armor, bracers and ember eyes.
	var hood := MeshInstance3D.new()
	var hood_mesh := SphereMesh.new()
	hood_mesh.radius = 0.255
	hood_mesh.height = 0.52
	hood.mesh = hood_mesh
	hood.position = Vector3(0, 1.91, 0.075)
	hood.scale = Vector3(1.08, 1.0, 1.0)
	var hood_mat := StandardMaterial3D.new()
	hood_mat.albedo_color = Color(0.018, 0.022, 0.03)
	hood_mat.roughness = 0.98
	hood.material_override = hood_mat
	visual.add_child(hood)
	var face := MeshInstance3D.new()
	var face_mesh := SphereMesh.new()
	face_mesh.radius = 0.18
	face_mesh.height = 0.36
	face.mesh = face_mesh
	face.position = Vector3(0, 1.88, -0.145)
	face.scale = Vector3(0.88, 0.95, 0.62)
	face.material_override = skin
	visual.add_child(face)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.72, 0.025, 0.018)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.42, 0.008, 0.004)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.025
		eye_mesh.height = 0.035
		eye.mesh = eye_mesh
		eye.position = Vector3(side * 0.072, 1.91, -0.302)
		eye.material_override = eye_mat
		visual.add_child(eye)
		var bracer := MeshInstance3D.new()
		var bracer_mesh := BoxMesh.new()
		bracer_mesh.size = Vector3(0.19, 0.30, 0.22)
		bracer.mesh = bracer_mesh
		bracer.position = Vector3(side * 0.44, 0.91, -0.025)
		bracer.rotation.z = side * -0.12
		bracer.material_override = armor
		visual.add_child(bracer)
		var shoulder_trim := MeshInstance3D.new()
		var trim_mesh := BoxMesh.new()
		trim_mesh.size = Vector3(0.32, 0.075, 0.29)
		shoulder_trim.mesh = trim_mesh
		shoulder_trim.position = Vector3(side * 0.37, 1.51, -0.015)
		shoulder_trim.rotation.z = side * 0.12
		shoulder_trim.material_override = plate_material
		visual.add_child(shoulder_trim)
		var shin_guard := MeshInstance3D.new()
		var shin_mesh := BoxMesh.new()
		shin_mesh.size = Vector3(0.22, 0.42, 0.11)
		shin_guard.mesh = shin_mesh
		shin_guard.position = Vector3(side * 0.19, 0.39, -0.145)
		shin_guard.material_override = armor
		visual.add_child(shin_guard)
	var belt := MeshInstance3D.new()
	var belt_mesh := BoxMesh.new()
	belt_mesh.size = Vector3(0.64, 0.11, 0.27)
	belt.mesh = belt_mesh
	belt.position = Vector3(0, 0.79, -0.02)
	var belt_mat := StandardMaterial3D.new()
	belt_mat.albedo_color = Color(0.12, 0.065, 0.028)
	belt_mat.metallic = 0.22
	belt_mat.roughness = 0.78
	belt.material_override = belt_mat
	visual.add_child(belt)
	var crest := MeshInstance3D.new()
	var crest_mesh := SphereMesh.new()
	crest_mesh.radius = 0.085
	crest_mesh.height = 0.12
	crest.mesh = crest_mesh
	crest.position = Vector3(0, 1.2, -0.39)
	var crest_mat := StandardMaterial3D.new()
	crest_mat.albedo_color = Color(0.42, 0.12, 0.045)
	crest_mat.metallic = 0.78
	crest_mat.roughness = 0.25
	crest.material_override = crest_mat
	visual.add_child(crest)

func _apply_armor_appearance() -> void:
	if not is_instance_valid(visual):
		return
	var chest := visual.get_node_or_null("ChestPlate") as MeshInstance3D
	if not is_instance_valid(chest):
		return
	var plate := StandardMaterial3D.new()
	plate.albedo_color = Color(0.13, 0.15, 0.17).lightened(float(armor_level) * 0.12)
	plate.metallic = 0.94
	plate.roughness = maxf(0.16, 0.28 - float(armor_level) * 0.035)
	if armor_level == 3:
		plate.emission_enabled = true
		plate.emission = Color(0.11, 0.035, 0.012)
	chest.material_override = plate
	chest.scale = Vector3(1.0 + float(armor_level) * 0.035, 1.0 + float(armor_level) * 0.025, 1.0)

func _build_weapon() -> void:
	var blade := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.075, 0.92, 0.035)
	blade.mesh = mesh
	weapon_blade = blade
	blade.position = Vector3(0.43, 1.05, -0.32)
	blade.rotation_degrees.x = -18
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.58, 0.62, 0.66)
	metal.metallic = 0.95
	metal.roughness = 0.19
	blade.material_override = metal
	visual.add_child(blade)
	var guard := MeshInstance3D.new()
	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3(0.34, 0.065, 0.11)
	guard.mesh = guard_mesh
	guard.position = Vector3(0.43, 0.59, -0.32)
	guard.material_override = metal
	visual.add_child(guard)
	var grip := MeshInstance3D.new()
	var grip_mesh := CylinderMesh.new()
	grip_mesh.top_radius = 0.045
	grip_mesh.bottom_radius = 0.045
	grip_mesh.height = 0.28
	grip.mesh = grip_mesh
	grip.position = Vector3(0.43, 0.42, -0.32)
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.12, 0.075, 0.045)
	grip_mat.roughness = 0.82
	grip.material_override = grip_mat
	visual.add_child(grip)
	_apply_weapon_appearance()

func _apply_weapon_appearance() -> void:
	if not is_instance_valid(weapon_blade):
		return
	var blade_material := StandardMaterial3D.new()
	blade_material.albedo_color = Color(0.58, 0.62, 0.66) if weapon_level == 0 else Color(0.62 + weapon_level * 0.08, 0.66 + weapon_level * 0.07, 0.7 + weapon_level * 0.06)
	blade_material.metallic = 0.96
	blade_material.roughness = maxf(0.1, 0.2 - weapon_level * 0.025)
	if weapon_level >= 2:
		blade_material.emission_enabled = true
		blade_material.emission = Color(0.025, 0.12, 0.18) if weapon_level == 2 else Color(0.18, 0.07, 0.015)
	weapon_blade.material_override = blade_material
	weapon_blade.scale = Vector3(1.0 + weapon_level * 0.04, 1.0 + weapon_level * 0.08, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	# The middle of the screen is reserved for camera orbit. GUI controls and
	# the left movement pad consume their own touches before they reach here.
	var viewport_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed and camera_touch_id == -1:
			var normalized_x: float = event.position.x / maxf(1.0, viewport_size.x)
			var normalized_y: float = event.position.y / maxf(1.0, viewport_size.y)
			if normalized_x >= 0.27 and normalized_x <= 0.72 and normalized_y >= 0.12 and normalized_y <= 0.92:
				camera_touch_id = event.index
		elif not event.pressed and event.index == camera_touch_id:
			camera_touch_id = -1
	elif event is InputEventScreenDrag and event.index == camera_touch_id:
		_rotate_camera_from_drag(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			camera_touch_id = -2
		elif camera_touch_id == -2:
			camera_touch_id = -1
	elif event is InputEventMouseMotion and camera_touch_id == -2:
		_rotate_camera_from_drag(event.relative)

func _rotate_camera_from_drag(drag: Vector2) -> void:
	if not is_instance_valid(camera_rig):
		return
	camera_rig.rotation.y -= drag.x * camera_drag_sensitivity
	camera_rig.rotation.x = clampf(
		camera_rig.rotation.x + drag.y * camera_pitch_sensitivity,
		deg_to_rad(-18.0),
		deg_to_rad(22.0)
	)

func _physics_process(delta: float) -> void:
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	dodge_timer = maxf(0.0, dodge_timer - delta)
	hurt_timer = maxf(0.0, hurt_timer - delta)
	parry_timer = maxf(0.0, parry_timer - delta)
	heavy_cooldown = maxf(0.0, heavy_cooldown - delta)
	spell_cooldown = maxf(0.0, spell_cooldown - delta)
	mana = minf(100.0, mana + delta * 4.0)
	stamina_regen_delay = maxf(0.0, stamina_regen_delay - delta)
	if stamina_regen_delay <= 0.0:
		stamina = minf(max_stamina, stamina + delta * 17.0)
	lock_scan_timer = maxf(0.0, lock_scan_timer - delta)

	if Input.is_action_just_pressed("lock_target"):
		_toggle_lock()
	if is_instance_valid(locked_target):
		if locked_target.is_queued_for_deletion() or not locked_target.is_in_group("enemies") or global_position.distance_to(locked_target.global_position) > 18.0:
			locked_target = null
			_clear_lock_marker()
	elif is_instance_valid(lock_marker):
		_clear_lock_marker()

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if touch_move.length() > 0.08:
		input = touch_move
	var direction := Vector3(input.x, 0, input.y)
	if is_instance_valid(camera_rig) and not is_instance_valid(locked_target):
		var camera_right := camera_rig.global_transform.basis.x
		var camera_forward := -camera_rig.global_transform.basis.z
		camera_right.y = 0.0
		camera_forward.y = 0.0
		if camera_right.length() > 0.01 and camera_forward.length() > 0.01:
			direction = (camera_right.normalized() * input.x + camera_forward.normalized() * -input.y).normalized()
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
		if is_instance_valid(camera_rig):
			camera_rig.rotation.y = lerp_angle(camera_rig.rotation.y, 0.0, delta * 1.8)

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
		stamina_regen_delay = 0.85
		dodge_timer = 0.32
		var dodge_direction := direction if direction.length() > 0.1 else -global_transform.basis.z
		dodge_direction.y = 0.0
		dodge_direction = dodge_direction.normalized()
		velocity.x = dodge_direction.x * dodge_speed
		velocity.z = dodge_direction.z * dodge_speed
	if Input.is_action_just_pressed("jump") and is_on_floor() and stamina >= 8.0:
		stamina -= 8.0
		stamina_regen_delay = 0.65
		velocity.y = 7.2
	if Input.is_action_just_pressed("parry") and stamina >= 20.0:
		stamina -= 20.0
		stamina_regen_delay = 0.9
		parry_timer = 0.24
	if Input.is_action_just_pressed("attack") and attack_cooldown <= 0.0 and stamina >= 16.0:
		stamina -= 16.0
		stamina_regen_delay = 0.75
		attack_cooldown = 0.62
		attack_number += 1
		attack_anim_timer = 0.22
		_attack()
	if Input.is_action_just_pressed("heavy_attack") and heavy_cooldown <= 0.0 and stamina >= 32.0:
		stamina -= 32.0
		stamina_regen_delay = 1.0
		heavy_cooldown = 0.95
		attack_number += 1
		heavy_anim_timer = 0.34
		_heavy_attack()
	if Input.is_action_just_pressed("use_potion") and potions > 0 and health < max_health:
		potions -= 1
		health = minf(max_health, health + 45.0)
		_save_progress()
	if Input.is_action_just_pressed("cast_spell") and mana >= 30.0 and spell_cooldown <= 0.0:
		mana -= 30.0
		spell_cooldown = 2.2
		_cast_spell()
	move_and_slide()
	_update_combat_animation(delta, direction.length() > 0.1)

func _update_combat_animation(delta: float, moving: bool) -> void:
	visual_time += delta * (7.2 if moving else 2.0)
	attack_anim_timer = maxf(0.0, attack_anim_timer - delta)
	heavy_anim_timer = maxf(0.0, heavy_anim_timer - delta)
	if visual:
		visual.position.y = sin(visual_time * 2.0) * (0.035 if moving else 0.012)
		visual.rotation.z = lerpf(visual.rotation.z, -0.08 if dodge_timer > 0.0 else 0.0, delta * 10.0)
	var stride := sin(visual_time) * (0.62 if moving else 0.035)
	if left_leg:
		left_leg.rotation.x = stride
	if right_leg:
		right_leg.rotation.x = -stride
	if left_arm:
		left_arm.rotation.x = -stride * 0.55
	if right_arm:
		right_arm.rotation.x = stride * 0.55
	if weapon_blade:
		var swing := 0.0
		if attack_anim_timer > 0.0:
			swing = -sin((1.0 - attack_anim_timer / 0.22) * PI) * 1.05
		elif heavy_anim_timer > 0.0:
			swing = -sin((1.0 - heavy_anim_timer / 0.34) * PI) * 1.45
		weapon_blade.rotation.x = lerpf(weapon_blade.rotation.x, -0.31 + swing, delta * 20.0)

func _clear_lock_marker() -> void:
	if is_instance_valid(lock_marker):
		lock_marker.queue_free()
	lock_marker = null

func _toggle_lock() -> void:
	if is_instance_valid(locked_target):
		locked_target = null
		_clear_lock_marker()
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
	if is_instance_valid(locked_target):
		lock_marker = MeshInstance3D.new()
		lock_marker.name = "TargetLockMarker"
		var ring := TorusMesh.new()
		ring.inner_radius = 0.34
		ring.outer_radius = 0.43
		ring.rings = 8
		ring.ring_segments = 20
		lock_marker.mesh = ring
		lock_marker.position = Vector3(0, 2.35 if bool(locked_target.get("is_boss")) else 1.85, 0)
		var marker_material := StandardMaterial3D.new()
		marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		marker_material.albedo_color = Color(0.95, 0.72, 0.28)
		marker_material.emission_enabled = true
		marker_material.emission = Color(0.95, 0.42, 0.08)
		lock_marker.material_override = marker_material
		locked_target.add_child(lock_marker)

func _attack() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var offset: Vector3 = node.global_position - global_position
		var distance: float = offset.length()
		var facing: Vector3 = -global_transform.basis.z
		var to_enemy: Vector3 = offset.normalized()
		if distance < 2.65 and facing.dot(to_enemy) > 0.18:
			if node.has_method("take_damage"):
				node.take_damage((48.0 if attack_number % 3 == 0 else 36.0) * (1.0 + weapon_level * 0.18), self)
			if node.has_method("apply_impact"):
				node.apply_impact(to_enemy, 5.5 if attack_number % 3 == 0 else 3.2)
	for prop in get_tree().get_nodes_in_group("physics_props"):
		if not is_instance_valid(prop) or not prop is RigidBody3D:
			continue
		var prop_offset: Vector3 = prop.global_position - global_position
		var prop_distance := prop_offset.length()
		if prop_distance < 2.8 and (-global_transform.basis.z).dot(prop_offset.normalized()) > 0.0:
			prop.apply_central_impulse(prop_offset.normalized() * (7.0 if attack_number % 3 == 0 else 4.5) + Vector3.UP * 2.0)

func _heavy_attack() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var offset: Vector3 = node.global_position - global_position
		var distance: float = offset.length()
		var direction: Vector3 = offset.normalized()
		if distance < 3.25 and (-global_transform.basis.z).dot(direction) > -0.05:
			if node.has_method("take_damage"):
				node.take_damage(88.0 * (1.0 + weapon_level * 0.18), self)
			if node.has_method("apply_impact"):
				node.apply_impact(direction, 10.0)
	for prop in get_tree().get_nodes_in_group("physics_props"):
		if is_instance_valid(prop) and prop is RigidBody3D:
			var offset: Vector3 = prop.global_position - global_position
			if offset.length() < 3.2:
				prop.apply_central_impulse(offset.normalized() * 10.0 + Vector3.UP * 3.0)

func _cast_spell() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var offset: Vector3 = node.global_position - global_position
		if offset.length() <= 7.0:
			if node.has_method("take_damage"):
				node.take_damage(38.0, self)
			if node.has_method("apply_impact"):
				node.apply_impact(offset.normalized(), 3.0)

func activate_checkpoint(point: Vector3) -> void:
	checkpoint_position = point + Vector3(0, 1.0, 0)
	health = max_health
	stamina = max_stamina
	mana = 100.0
	potions = mini(5, potions + 2)
	stamina_regen_delay = 0.0
	hurt_timer = 0.0
	_save_progress()

func upgrade_weapon() -> bool:
	if weapon_level >= 3:
		return false
	var cost := 180 + weapon_level * 140
	if souls < cost:
		return false
	souls -= cost
	weapon_level += 1
	_apply_weapon_appearance()
	_save_progress()
	return true

func upgrade_armor() -> bool:
	if armor_level >= 3:
		return false
	var cost := 160 + armor_level * 125
	if souls < cost:
		return false
	souls -= cost
	armor_level += 1
	_apply_armor_appearance()
	_save_progress()
	return true

func has_collected_pickup(pickup_id: String) -> bool:
	return collected_pickups.has(pickup_id)

func collect_pickup(pickup_id: String, kind: String, amount: int) -> bool:
	if collected_pickups.has(pickup_id):
		return false
	match kind:
		"healing_herb":
			if potions >= 5:
				return false
			potions = mini(5, potions + amount)
		"ember_shard":
			if mana >= 99.0:
				return false
			mana = minf(100.0, mana + float(amount))
		"soul_cache":
			souls += amount
		_:
			return false
	collected_pickups.append(pickup_id)
	_save_progress()
	return true

func has_collected_relic(relic_id: String) -> bool:
	return collected_relics.has(relic_id)

func collect_lore_relic(relic_id: String, soul_reward: int = 45) -> bool:
	if collected_relics.has(relic_id):
		return false
	collected_relics.append(relic_id)
	souls += soul_reward
	_save_progress()
	return true

func add_souls(amount: int) -> void:
	if amount <= 0:
		return
	souls += amount
	_save_progress()

func _spawn_lost_souls(amount: int, at_position: Vector3) -> void:
	if amount <= 0:
		return
	if is_instance_valid(lost_soul_drop):
		lost_soul_drop.queue_free()
	lost_soul_drop = Area3D.new()
	lost_soul_drop.name = "LostSoulsDrop"
	lost_soul_drop.position = at_position
	var orb := MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.32
	orb_mesh.height = 0.64
	orb.mesh = orb_mesh
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.08, 0.55, 0.72)
	glow.emission_enabled = true
	glow.emission = Color(0.04, 0.55, 0.9)
	glow.roughness = 0.2
	orb.material_override = glow
	lost_soul_drop.add_child(orb)
	var pickup_shape := CollisionShape3D.new()
	var pickup_sphere := SphereShape3D.new()
	pickup_sphere.radius = 1.15
	pickup_shape.shape = pickup_sphere
	lost_soul_drop.add_child(pickup_shape)
	lost_soul_drop.body_entered.connect(_on_lost_souls_body_entered)
	get_tree().current_scene.add_child(lost_soul_drop)

func _on_lost_souls_body_entered(body: Node3D) -> void:
	if body != self or lost_souls <= 0:
		return
	souls += lost_souls
	lost_souls = 0
	if is_instance_valid(lost_soul_drop):
		lost_soul_drop.queue_free()
	lost_soul_drop = null
	_save_progress()

func _save_progress() -> void:
	var config := ConfigFile.new()
	# Preserve world-level progress written by main.gd (boss and stage completion).
	# Never replace a damaged existing save with a partial player-only save.
	if FileAccess.file_exists("user://infinity_save.cfg"):
		var load_error := config.load("user://infinity_save.cfg")
		if load_error != OK:
			push_warning("Could not read existing save; refusing to overwrite it: %s" % load_error)
			return
	config.set_value("progress", "checkpoint", checkpoint_position)
	config.set_value("progress", "health", health)
	config.set_value("progress", "souls", souls)
	config.set_value("progress", "lost_souls", lost_souls)
	config.set_value("progress", "potions", potions)
	config.set_value("progress", "weapon_level", weapon_level)
	config.set_value("progress", "armor_level", armor_level)
	config.set_value("progress", "collected_pickups", PackedStringArray(collected_pickups))
	config.set_value("progress", "collected_relics", PackedStringArray(collected_relics))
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
	health = float(config.get_value("progress", "health", max_health))
	health = clampf(health, 1.0, max_health)
	stamina = max_stamina
	souls = int(config.get_value("progress", "souls", 0))
	lost_souls = int(config.get_value("progress", "lost_souls", 0))
	potions = clampi(int(config.get_value("progress", "potions", 3)), 0, 5)
	weapon_level = clampi(int(config.get_value("progress", "weapon_level", 0)), 0, 3)
	armor_level = clampi(int(config.get_value("progress", "armor_level", 0)), 0, 3)
	collected_pickups.clear()
	var saved_pickups: PackedStringArray = config.get_value("progress", "collected_pickups", PackedStringArray())
	for pickup_id in saved_pickups:
		collected_pickups.append(str(pickup_id))
	collected_relics.clear()
	var saved_relics: PackedStringArray = config.get_value("progress", "collected_relics", PackedStringArray())
	for relic_id in saved_relics:
		collected_relics.append(str(relic_id))

func apply_impact(direction: Vector3, force: float) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	knockback_velocity += flat * force

func _reset_combat_state_after_death() -> void:
	velocity = Vector3.ZERO
	knockback_velocity = Vector3.ZERO
	dodge_timer = 0.0
	hurt_timer = 0.0
	parry_timer = 0.0
	attack_cooldown = 0.0
	heavy_cooldown = 0.0
	spell_cooldown = 0.0
	attack_anim_timer = 0.0
	heavy_anim_timer = 0.0
	stamina_regen_delay = 0.0
	stamina = max_stamina
	mana = 100.0
	was_on_floor = true
	fall_start_y = global_position.y
	locked_target = null
	_clear_lock_marker()


func receive_damage(amount: float, impact: Vector3 = Vector3.ZERO, attacker: Node3D = null) -> void:
	if dodge_timer > 0.0 or hurt_timer > 0.0:
		return
	if parry_timer > 0.0 and is_instance_valid(attacker):
		if attacker.has_method("apply_parry_stagger"):
			attacker.apply_parry_stagger()
		stamina = minf(max_stamina, stamina + 14.0)
		parry_timer = 0.0
		return
	if impact.length() > 0.01:
		apply_impact(impact, 5.0)
	var damage_reduction := float(armor_level) * 0.09
	health = maxf(0.0, health - amount * (1.0 - damage_reduction))
	hurt_timer = 0.45
	if health <= 0.0:
		var death_position := global_position
		lost_souls += souls
		souls = 0
		_spawn_lost_souls(lost_souls, death_position + Vector3(0, 0.45, 0))
		health = max_health
		stamina = max_stamina
		stamina_regen_delay = 0.0
		global_position = checkpoint_position
		_reset_combat_state_after_death()
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.has_method("reset_encounter"):
				var keep_defeated_boss := bool(enemy.get("is_boss")) and bool(enemy.get("defeated"))
				if not keep_defeated_boss:
					enemy.reset_encounter()
		_save_progress()
