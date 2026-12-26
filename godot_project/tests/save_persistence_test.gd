extends SceneTree

const PlayerScript = preload("res://scripts/player.gd")

func _initialize() -> void:
	var initial := ConfigFile.new()
	initial.set_value("progress", "boss_defeated", true)
	initial.set_value("progress", "first_stage_complete", true)
	var initial_error := initial.save("user://infinity_save.cfg")
	if initial_error != OK:
		push_error("TEST FAILED: could not create initial save")
		quit(1)
		return

	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.set("souls", 321)
	player.call("_save_progress")

	var verify := ConfigFile.new()
	var verify_error := verify.load("user://infinity_save.cfg")
	if verify_error != OK:
		push_error("TEST FAILED: save could not be reloaded")
		player.free()
		quit(1)
		return
	if not bool(verify.get_value("progress", "boss_defeated", false)):
		push_error("TEST FAILED: boss defeat flag was erased by player save")
		player.free()
		quit(1)
		return
	if not bool(verify.get_value("progress", "first_stage_complete", false)):
		push_error("TEST FAILED: stage completion flag was erased by player save")
		player.free()
		quit(1)
		return
	if int(verify.get_value("progress", "souls", -1)) != 321:
		push_error("TEST FAILED: player souls were not saved")
		player.free()
		quit(1)
		return

	player.velocity = Vector3(7.0, 8.0, -4.0)
	player.knockback_velocity = Vector3(3.0, 0.0, 2.0)
	player.dodge_timer = 0.2
	player.hurt_timer = 0.3
	player.parry_timer = 0.2
	player.mana = 12.0
	player.call("_reset_combat_state_after_death")
	if player.velocity != Vector3.ZERO or player.knockback_velocity != Vector3.ZERO or player.dodge_timer != 0.0 or player.hurt_timer != 0.0 or player.parry_timer != 0.0 or player.mana != 100.0:
		push_error("TEST FAILED: respawn did not clear combat momentum and temporary states")
		player.free()
		quit(1)
		return
	player.free()

	const EnemyScript = preload("res://scripts/enemy.gd")
	var enemy := CharacterBody3D.new()
	enemy.set_script(EnemyScript)
	enemy.set("is_boss", true)
	root.add_child(enemy)
	await process_frame
	enemy.call("_flash_phase_change")
	if enemy.get("visual").material_override == enemy.get("base_skin_material"):
		push_error("TEST FAILED: boss phase change did not alter its visual material")
		enemy.queue_free()
		quit(1)
		return
	enemy.call("reset_encounter")
	if enemy.get("visual").material_override != enemy.get("base_skin_material"):
		push_error("TEST FAILED: resting did not restore the boss's original appearance")
		enemy.queue_free()
		quit(1)
		return
	enemy.queue_free()
	print("PASS: save preservation and boss phase visual reset.")
	quit(0)
