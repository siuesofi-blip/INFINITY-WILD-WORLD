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

	player.free()
	print("PASS: player saves preserve boss and stage completion flags.")
	quit(0)
