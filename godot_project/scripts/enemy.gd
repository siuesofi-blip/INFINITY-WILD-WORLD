extends CharacterBody3D

signal defeated_event(is_boss: bool)

@export var is_boss := false
@export var max_health := 120.0
@export var move_speed := 2.6
@export var archetype := "ash_soldier"
var health := 120.0
var spawn_position := Vector3.ZERO
var defeated := false
var attack_pattern := 0
var attack_timer := 1.0
var windup_timer := 0.0
var recovery_timer := 0.0
var player: Node3D
var visual: MeshInstance3D
var phase_two := false
var stagger_timer := 0.0
var attack_flash: MeshInstance3D
var impact_velocity := Vector3.ZERO
var animation_clock := 0.0
var base_visual_height := 1.0
var charge_timer := 0.0
var charge_direction := Vector3.ZERO
var death_tween: Tween
var hit_tween: Tween
var base_skin_material: StandardMaterial3D

func _ready() -> void:
	add_to_group("enemies")
	spawn_position = global_position
	if is_boss:
		max_health = 500.0
		move_speed = 1.75
	else:
		match archetype:
			"grave_hunter":
				max_health = 82.0
				move_speed = 3.15
			"corpse_eater":
				max_health = 105.0
				move_speed = 3.75
			"cursed_knight":
				max_health = 190.0
				move_speed = 2.0
			_:
				max_health = 120.0
				move_speed = 2.55
	health = max_health
	_build_creature()
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.62 if is_boss else 0.38
	shape.height = 2.15 if is_boss else 1.45
	collider.shape = shape
	add_child(collider)
	player = get_tree().get_first_node_in_group("player")

func _build_creature() -> void:
	visual = MeshInstance3D.new()
	var body_radius := 0.62 if is_boss else 0.38
	var body_height := 1.9 if is_boss else 1.25
	var skin_color := Color(0.105, 0.075, 0.07) if is_boss else Color(0.19, 0.12, 0.12)
	var eye_color := Color(0.9, 0.035, 0.008)
	if not is_boss:
		match archetype:
			"grave_hunter":
				body_radius = 0.31
				body_height = 1.45
				skin_color = Color(0.075, 0.12, 0.16)
				eye_color = Color(0.9, 0.48, 0.08)
			"corpse_eater":
				body_radius = 0.47
				body_height = 1.38
				skin_color = Color(0.12, 0.17, 0.095)
				eye_color = Color(0.55, 0.9, 0.12)
			"cursed_knight":
				body_radius = 0.48
				body_height = 1.62
				skin_color = Color(0.16, 0.17, 0.19)
				eye_color = Color(0.95, 0.08, 0.015)
	var body := CapsuleMesh.new()
	body.radius = body_radius
	body.height = body_height
	visual.mesh = body
	visual.position.y = 1.0 if is_boss else body_height * 0.58
	base_visual_height = visual.position.y
	var skin := StandardMaterial3D.new()
	skin.albedo_color = skin_color
	skin.metallic = 0.62 if archetype == "cursed_knight" or is_boss else 0.12
	skin.roughness = 0.9
	base_skin_material = skin
	visual.material_override = skin
	add_child(visual)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.24 if is_boss else 0.17
	head_mesh.height = 0.48 if is_boss else 0.34
	head.mesh = head_mesh
	head.position.y = body_height * 0.49
	var head_material := StandardMaterial3D.new()
	head_material.albedo_color = Color(0.075, 0.055, 0.05) if is_boss else skin_color.lightened(0.08)
	head_material.roughness = 0.82
	head.material_override = head_material
	visual.add_child(head)
	var armor_material := StandardMaterial3D.new()
	armor_material.albedo_color = Color(0.19, 0.15, 0.11) if is_boss else skin_color.darkened(0.22)
	armor_material.metallic = 0.78
	armor_material.roughness = 0.34
	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.16 if is_boss else 0.105
		arm_mesh.height = 0.86 if is_boss else 0.62
		arm.mesh = arm_mesh
		arm.position = Vector3(side * body_radius * 1.22, -0.02, 0.0)
		arm.rotation.z = side * 0.12
		arm.material_override = armor_material
		visual.add_child(arm)
		var shoulder := MeshInstance3D.new()
		var shoulder_mesh := SphereMesh.new()
		shoulder_mesh.radius = 0.24 if is_boss else 0.15
		shoulder_mesh.height = 0.30 if is_boss else 0.20
		shoulder.mesh = shoulder_mesh
		shoulder.position = Vector3(side * body_radius * 1.28, 0.30, 0.0)
		shoulder.material_override = armor_material
		visual.add_child(shoulder)
		var leg := MeshInstance3D.new()
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.18 if is_boss else 0.12
		leg_mesh.height = 0.82 if is_boss else 0.68
		leg.mesh = leg_mesh
		leg.position = Vector3(side * (0.22 if is_boss else 0.15), -0.82 if is_boss else -0.66, 0.02)
		leg.material_override = armor_material
		visual.add_child(leg)
	var weapon := MeshInstance3D.new()
	var weapon_mesh := BoxMesh.new()
	weapon_mesh.size = Vector3(0.085 if is_boss else 0.055, 1.05 if is_boss else 0.68, 0.065)
	weapon.mesh = weapon_mesh
	weapon.position = Vector3(body_radius * 1.65, -0.02, -0.32)
	weapon.rotation.x = -0.18
	var weapon_material := StandardMaterial3D.new()
	weapon_material.albedo_color = Color(0.46, 0.43, 0.38)
	weapon_material.metallic = 0.94
	weapon_material.roughness = 0.23
	weapon.material_override = weapon_material
	visual.add_child(weapon)

	# Distinct armor silhouettes keep the first-stage enemy types readable.
	if archetype == "grave_hunter":
		var hood := MeshInstance3D.new()
		var hood_mesh := SphereMesh.new()
		hood_mesh.radius = 0.29
		hood_mesh.height = 0.48
		hood.mesh = hood_mesh
		hood.position = Vector3(0, body_height * 0.48, 0.075)
		hood.material_override = armor_material
		visual.add_child(hood)
	elif archetype == "corpse_eater":
		var jaw := MeshInstance3D.new()
		var jaw_mesh := BoxMesh.new()
		jaw_mesh.size = Vector3(0.46, 0.18, 0.24)
		jaw.mesh = jaw_mesh
		jaw.position = Vector3(0, body_height * 0.32, -body_radius * 0.72)
		var bone_mat := StandardMaterial3D.new()
		bone_mat.albedo_color = Color(0.43, 0.39, 0.27)
		bone_mat.roughness = 0.94
		jaw.material_override = bone_mat
		visual.add_child(jaw)
	elif archetype == "cursed_knight":
		var chest_guard := MeshInstance3D.new()
		var guard_mesh := BoxMesh.new()
		guard_mesh.size = Vector3(0.72, 0.68, 0.18)
		chest_guard.mesh = guard_mesh
		chest_guard.position = Vector3(0, 0.02, -body_radius * 0.88)
		chest_guard.material_override = armor_material
		visual.add_child(chest_guard)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = eye_color
	eye_mat.emission_enabled = true
	eye_mat.emission = eye_color
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.075 if is_boss else 0.045
		eye.mesh = eye_mesh
		eye.position = Vector3(side * (0.2 if is_boss else 0.15), body_height * 0.49 + 0.045, -body_radius * 0.82)
		eye.material_override = eye_mat
		visual.add_child(eye)
	if is_boss:
		var crown := MeshInstance3D.new()
		var crown_mesh := CylinderMesh.new()
		crown_mesh.top_radius = 0.12
		crown_mesh.bottom_radius = 0.72
		crown_mesh.height = 0.28
		crown.mesh = crown_mesh
		crown.position.y = body_height * 0.49 + 0.22
		var crown_mat := StandardMaterial3D.new()
		crown_mat.albedo_color = Color(0.22, 0.16, 0.08)
		crown_mat.metallic = 0.85
		crown_mat.roughness = 0.3
		crown.material_override = crown_mat
		visual.add_child(crown)

		# Gravewarden identity: horned iron crown, layered breastplate and glowing core.
		var breastplate := MeshInstance3D.new()
		var breast_mesh := BoxMesh.new()
		breast_mesh.size = Vector3(0.88, 0.82, 0.22)
		breastplate.mesh = breast_mesh
		breastplate.position = Vector3(0, 0.0, -body_radius * 0.9)
		breastplate.material_override = crown_mat
		visual.add_child(breastplate)
		var core := MeshInstance3D.new()
		var core_mesh := SphereMesh.new()
		core_mesh.radius = 0.14
		core_mesh.height = 0.22
		core.mesh = core_mesh
		core.position = Vector3(0, 0.05, -body_radius * 1.12)
		var core_mat := StandardMaterial3D.new()
		core_mat.albedo_color = Color(0.8, 0.035, 0.008)
		core_mat.emission_enabled = true
		core_mat.emission = Color(0.58, 0.012, 0.002)
		core.material_override = core_mat
		visual.add_child(core)
		for side in [-1.0, 1.0]:
			var horn := MeshInstance3D.new()
			var horn_mesh := CylinderMesh.new()
			horn_mesh.bottom_radius = 0.12
			horn_mesh.top_radius = 0.015
			horn_mesh.height = 0.62
			horn.mesh = horn_mesh
			horn.position = Vector3(side * 0.28, body_height * 0.49 + 0.36, 0.02)
			horn.rotation.z = side * -0.42
			horn.material_override = crown_mat
			visual.add_child(horn)
			var spike := MeshInstance3D.new()
			var spike_mesh := CylinderMesh.new()
			spike_mesh.bottom_radius = 0.16
			spike_mesh.top_radius = 0.012
			spike_mesh.height = 0.42
			spike.mesh = spike_mesh
			spike.position = Vector3(side * 0.73, 0.38, 0.0)
			spike.rotation.z = side * -1.05
			spike.material_override = crown_mat
			visual.add_child(spike)


	# Distinct creature anatomy: exposed rib plates, bone spurs and faction-specific trophies.
	if archetype == "corpse_eater":
		var bone := StandardMaterial3D.new()
		bone.albedo_color = Color(0.48, 0.43, 0.31)
		bone.roughness = 0.98
		for rib in range(4):
			var rib_mesh := CapsuleMesh.new()
			rib_mesh.radius = 0.055
			rib_mesh.height = 0.72
			var rib_piece := MeshInstance3D.new()
			rib_piece.mesh = rib_mesh
			rib_piece.position = Vector3(0.0, -0.22 + float(rib) * 0.16, -body_radius * 0.78)
			rib_piece.rotation.z = PI * 0.5
			rib_piece.material_override = bone
			visual.add_child(rib_piece)
		for side in [-1.0, 1.0]:
			var tusk := MeshInstance3D.new()
			var tusk_mesh := CylinderMesh.new()
			tusk_mesh.bottom_radius = 0.075
			tusk_mesh.top_radius = 0.008
			tusk_mesh.height = 0.34
			tusk.mesh = tusk_mesh
			tusk.position = Vector3(side * 0.14, body_height * 0.34, -body_radius * 0.95)
			tusk.rotation.z = side * 0.28
			tusk.material_override = bone
			visual.add_child(tusk)
	elif archetype == "grave_hunter":
		var leather := _creature_material(Color(0.035, 0.055, 0.075), 0.12, 0.92)
		var scarf := MeshInstance3D.new()
		var scarf_mesh := BoxMesh.new()
		scarf_mesh.size = Vector3(0.72, 0.18, 0.52)
		scarf.mesh = scarf_mesh
		scarf.position = Vector3(0, 0.2, 0.34)
		scarf.material_override = leather
		visual.add_child(scarf)
		for side in [-1.0, 1.0]:
			var shoulder_blade := MeshInstance3D.new()
			var blade_mesh := BoxMesh.new()
			blade_mesh.size = Vector3(0.16, 0.62, 0.22)
			shoulder_blade.mesh = blade_mesh
			shoulder_blade.position = Vector3(side * 0.34, 0.42, 0.04)
			shoulder_blade.rotation.z = side * -0.38
			shoulder_blade.material_override = armor_material
			visual.add_child(shoulder_blade)
	elif archetype == "cursed_knight":
		var crest := MeshInstance3D.new()
		var crest_mesh := BoxMesh.new()
		crest_mesh.size = Vector3(0.16, 0.85, 0.2)
		crest.mesh = crest_mesh
		crest.position = Vector3(0, body_height * 0.48 + 0.28, 0.02)
		crest.material_override = armor_material
		visual.add_child(crest)
		for side in [-1.0, 1.0]:
			var knee_spike := MeshInstance3D.new()
			var spike_mesh := CylinderMesh.new()
			spike_mesh.bottom_radius = 0.12
			spike_mesh.top_radius = 0.012
			spike_mesh.height = 0.38
			knee_spike.mesh = spike_mesh
			knee_spike.position = Vector3(side * 0.22, -0.72, -0.18)
			knee_spike.rotation.z = side * 0.52
			knee_spike.material_override = armor_material
			visual.add_child(knee_spike)
	if is_boss:
		var mantle := MeshInstance3D.new()
		var mantle_mesh := BoxMesh.new()
		mantle_mesh.size = Vector3(1.42, 1.55, 0.16)
		mantle.mesh = mantle_mesh
		mantle.position = Vector3(0, -0.05, 0.54)
		var mantle_mat := StandardMaterial3D.new()
		mantle_mat.albedo_color = Color(0.12, 0.018, 0.012)
		mantle_mat.roughness = 1.0
		mantle.material_override = mantle_mat
		visual.add_child(mantle)


func _creature_material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _physics_process(delta: float) -> void:
	if defeated:
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		return
	stagger_timer = maxf(0.0, stagger_timer - delta)
	recovery_timer = maxf(0.0, recovery_timer - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	charge_timer = maxf(0.0, charge_timer - delta)
	if is_boss and not phase_two and health <= max_health * 0.5:
		phase_two = true
		move_speed *= 1.35
		attack_timer = 0.35
		_flash_phase_change()
	if charge_timer > 0.0:
		velocity.x = charge_direction.x * 11.5
		velocity.z = charge_direction.z * 11.5
	elif stagger_timer > 0.0 or recovery_timer > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, delta * 9.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 9.0)
	else:
		var offset := player.global_position - global_position
		offset.y = 0
		var distance := offset.length()
		var attack_range := (5.5 if attack_pattern % 3 == 2 else 2.35) if is_boss else (2.35 if archetype == "grave_hunter" else 1.65)
		if windup_timer > 0.0:
			windup_timer -= delta
			velocity.x = 0
			velocity.z = 0
			if windup_timer <= 0.0:
				_perform_attack()
		elif distance > attack_range:
			var direction := offset.normalized()
			velocity.x = direction.x * move_speed
			velocity.z = direction.z * move_speed
			look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z))
		else:
			velocity.x = move_toward(velocity.x, 0.0, delta * 10.0)
			velocity.z = move_toward(velocity.z, 0.0, delta * 10.0)
			if attack_timer <= 0.0:
				windup_timer = (0.92 if attack_pattern % 3 == 1 else (0.62 if attack_pattern % 3 == 2 else 0.72)) if is_boss else 0.55
				attack_timer = (1.35 if phase_two else 1.85) if is_boss else 2.4
				_show_telegraph()
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = -0.5
	velocity.x += impact_velocity.x
	velocity.z += impact_velocity.z
	impact_velocity = impact_velocity.move_toward(Vector3.ZERO, 18.0 * delta)
	move_and_slide()
	if charge_timer > 0.0:
		for collision_index in range(get_slide_collision_count()):
			var collision := get_slide_collision(collision_index)
			if collision.get_collider() == player:
				if player.has_method("receive_damage"):
					player.receive_damage(43.0 if phase_two else 36.0, charge_direction * 9.0, self)
				charge_timer = 0.0
				recovery_timer = 0.9
				break
	_update_creature_animation(delta)

func _update_creature_animation(delta: float) -> void:
	animation_clock += delta * (5.5 if Vector2(velocity.x, velocity.z).length() > 0.25 else 1.7)
	if not is_instance_valid(visual):
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.25
	visual.position.y = base_visual_height + sin(animation_clock * 2.0) * (0.075 if moving else 0.018)
	visual.rotation.z = lerpf(visual.rotation.z, -0.09 if windup_timer > 0.0 else 0.0, delta * 7.0)

func _show_telegraph() -> void:
	if not is_instance_valid(attack_flash):
		attack_flash = MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = 0.82 if is_boss else 0.55
		ring.bottom_radius = ring.top_radius
		ring.height = 0.035
		attack_flash.mesh = ring
		attack_flash.position.y = 0.08
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.95, 0.12, 0.025, 0.75)
		mat.emission_enabled = true
		mat.emission = Color(0.9, 0.04, 0.005)
		attack_flash.material_override = mat
		add_child(attack_flash)
	if is_boss and attack_pattern % 3 == 1:
		attack_flash.scale = Vector3(1.85, 1.0, 1.85)
	elif is_boss and attack_pattern % 3 == 2:
		attack_flash.scale = Vector3(0.72, 1.0, 1.9)
	else:
		attack_flash.scale = Vector3.ONE
	if is_boss and is_instance_valid(player):
		var target_direction := player.global_position - global_position
		target_direction.y = 0.0
		if target_direction.length() > 0.1:
			attack_flash.rotation.y = atan2(-target_direction.x, -target_direction.z)
	attack_flash.visible = true

func _perform_attack() -> void:
	if is_instance_valid(attack_flash):
		attack_flash.visible = false
	if not is_instance_valid(player):
		return
	var offset := player.global_position - global_position
	var distance := offset.length()
	var push := offset.normalized()
	if is_boss:
		var pattern := attack_pattern % 3
		var attack_radius := 3.35 if pattern == 0 else (4.8 if pattern == 1 else 2.9)
		var damage := (31.0 if phase_two else 25.0) if pattern == 0 else ((39.0 if phase_two else 33.0) if pattern == 1 else (43.0 if phase_two else 36.0))
		var in_sweep_arc := pattern != 0 or (-global_transform.basis.z).dot(push) > 0.12
		if pattern != 2 and distance <= attack_radius and in_sweep_arc and player.has_method("receive_damage"):
			var force := 9.0 if pattern == 1 else 6.5
			player.receive_damage(damage, push * force, self)
		if pattern == 2:
			charge_direction = push
			charge_timer = 0.42
		attack_pattern += 1
	else:
		var attack_radius := 2.65 if archetype == "grave_hunter" else 2.0
		var damage := 16.0 if archetype == "cursed_knight" else (14.0 if archetype == "corpse_eater" else 11.0)
		if distance <= attack_radius and player.has_method("receive_damage"):
			player.receive_damage(damage, push * 4.5, self)
	recovery_timer = 0.78 if is_boss else 0.48

func _flash_phase_change() -> void:
	if visual:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.035, 0.015)
		mat.emission_enabled = true
		mat.emission = Color(0.55, 0.025, 0.005)
		visual.material_override = mat

func apply_parry_stagger() -> void:
	stagger_timer = maxf(stagger_timer, 1.15)
	windup_timer = 0.0
	if is_instance_valid(attack_flash):
		attack_flash.visible = false

func apply_impact(direction: Vector3, force: float) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	impact_velocity += flat * force
	stagger_timer = maxf(stagger_timer, 0.22)

func _play_hit_feedback() -> void:
	if not is_instance_valid(visual) or defeated:
		return
	if is_instance_valid(hit_tween):
		hit_tween.kill()
	visual.scale = Vector3.ONE
	hit_tween = create_tween()
	hit_tween.tween_property(visual, "scale", Vector3(1.07, 0.94, 1.07), 0.055).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hit_tween.tween_property(visual, "scale", Vector3.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func take_damage(amount: float, attacker: Node3D = null) -> void:
	if defeated:
		return
	health = maxf(0.0, health - amount)
	stagger_timer = 0.16
	_play_hit_feedback()
	if attacker and is_boss and phase_two:
		stagger_timer *= 0.6
	if health <= 0.0:
		defeated = true
		if is_instance_valid(attacker) and attacker.has_method("add_souls"):
			attacker.add_souls(250 if is_boss else (65 if archetype == "cursed_knight" else 30))
		emit_signal("defeated_event", is_boss)
		if is_boss:
			var reward := Label3D.new()
			reward.text = "حارس المقبرة سقط — الطريق انفتح"
			reward.position = Vector3(0, 3.2, 0)
			add_child(reward)
		set_physics_process(false)
		collision_layer = 0
		collision_mask = 0
		remove_from_group("enemies")
		if is_instance_valid(hit_tween):
			hit_tween.kill()
		hit_tween = null
		if is_instance_valid(visual):
			death_tween = create_tween()
			death_tween.tween_property(visual, "scale", Vector3(0.01, 0.01, 0.01), 0.62).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			death_tween.tween_callback(func() -> void: visible = false)
		else:
			visible = false


func reset_encounter() -> void:
	health = max_health
	attack_timer = 1.0
	windup_timer = 0.0
	recovery_timer = 0.0
	phase_two = false
	attack_pattern = 0
	if is_instance_valid(visual) and is_instance_valid(base_skin_material):
		visual.material_override = base_skin_material
	if is_instance_valid(attack_flash):
		attack_flash.visible = false
	charge_timer = 0.0
	charge_direction = Vector3.ZERO
	defeated = false
	if is_instance_valid(death_tween):
		death_tween.kill()
	death_tween = null
	if is_instance_valid(visual):
		visual.scale = Vector3.ONE
	global_position = spawn_position
	velocity = Vector3.ZERO
	impact_velocity = Vector3.ZERO
	collision_layer = 1
	collision_mask = 1
	visible = true
	if not is_in_group("enemies"):
		add_to_group("enemies")
	set_physics_process(true)
