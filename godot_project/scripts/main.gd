extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const CityCrownScript = preload("res://scripts/ashen_city_crown.gd")

var player: CharacterBody3D
var enemies: Array[Node3D] = []
var boss: Node3D
var hud: CanvasLayer
var message_label: Label
var boss_bar: ProgressBar
var health_bar: ProgressBar
var stamina_bar: ProgressBar
var mana_bar: ProgressBar
var souls_label: Label
var relics_label: Label
var inventory_panel: PanelContainer
var inventory_content: Label
var checkpoint_near := false
var stage_exit_near := false
var boss_defeated := false
var stage_completed := false
var stage_exit_gate: Node3D
var gate_left: Node3D
var gate_right: Node3D
var stage_complete_label: Label
var loot_collected_count := 0
var city_npcs: Array[Dictionary] = []
var nearby_city_npc: Dictionary = {}
var interaction_hint_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved_stage := ConfigFile.new()
	if saved_stage.load("user://infinity_save.cfg") == OK:
		boss_defeated = bool(saved_stage.get_value("progress", "boss_defeated", false))
		stage_completed = bool(saved_stage.get_value("progress", "first_stage_complete", false))
	_build_player()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_environment()
	_build_enemies()
	for enemy in enemies:
		enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_stage_exit()
	_build_loot_pickups()
	_build_ui()
	if boss_defeated:
		boss.set("defeated", true)
		boss.visible = false
		boss.set_physics_process(false)
		boss.collision_layer = 0
		boss.collision_mask = 0
		boss.remove_from_group("enemies")
		_on_enemy_defeated(true)
	if stage_completed and stage_complete_label:
		stage_complete_label.visible = true


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_inventory"):
		_set_inventory_visible(not inventory_panel.visible)
	if is_instance_valid(player):
		health_bar.value = player.health
		stamina_bar.value = player.stamina
		mana_bar.value = player.mana
	if is_instance_valid(boss) and boss_bar:
		boss_bar.value = boss.health
		var boss_visible: bool = not boss_defeated and is_instance_valid(player) and (player.global_position.distance_to(boss.global_position) < 23.0 or boss.health < boss.max_health)
		boss_bar.visible = boss_visible
		if boss_bar.get_parent().has_node("BossTitle"):
			var title := boss_bar.get_parent().get_node("BossTitle") as Label
			title.visible = boss_visible
			title.text = "حارس المقبرة — المرحلة الثانية" if boss.phase_two else "حارس المقبرة"
	if souls_label and is_instance_valid(player):
		souls_label.text = "الأرواح: %d   |   جرعات: %d   |   سيف: +%d   |   درع: +%d" % [player.souls, player.potions, player.weapon_level, player.armor_level]
		relics_label.text = "الذكريات: %d / 3" % player.collected_relics.size()
		inventory_content.text = _get_inventory_text()
	nearby_city_npc = _find_nearest_city_npc()
	if is_instance_valid(interaction_hint_label):
		if not nearby_city_npc.is_empty():
			interaction_hint_label.text = "تفاعل: %s" % nearby_city_npc["name"]
			interaction_hint_label.visible = true
		elif checkpoint_near:
			interaction_hint_label.text = "اضغط تفاعل للراحة واستعادة الموارد"
			interaction_hint_label.visible = true
		else:
			interaction_hint_label.visible = false
	if not nearby_city_npc.is_empty() and Input.is_action_just_pressed("interact"):
		_interact_with_city_npc(nearby_city_npc)
	elif checkpoint_near and Input.is_action_just_pressed("interact"):
		_rest_at_checkpoint()
	if checkpoint_near and Input.is_action_just_pressed("upgrade_weapon"):
		if player.upgrade_weapon():
			message_label.text = "تمت ترقية السيف إلى المستوى %d" % player.weapon_level
		else:
			message_label.text = "تحتاج إلى أرواح أكثر أو أن السيف بلغ المستوى الأقصى"
	if checkpoint_near and Input.is_action_just_pressed("upgrade_armor"):
		if player.upgrade_armor():
			message_label.text = "تمت ترقية الدرع إلى المستوى %d" % player.armor_level
		else:
			message_label.text = "تحتاج إلى أرواح أكثر أو أن الدرع بلغ المستوى الأقصى"
	elif stage_exit_near and Input.is_action_just_pressed("interact"):
		if boss_defeated:
			_complete_first_stage()
		elif message_label:
			message_label.text = "البوابة مختومة — اهزم حارس المقبرة أولاً"

func _set_inventory_visible(visible_state: bool) -> void:
	if not is_instance_valid(inventory_panel):
		return
	inventory_panel.visible = visible_state
	get_tree().paused = visible_state

func _get_inventory_text() -> String:
	if not is_instance_valid(player):
		return ""
	var items := "• عشبة الرماد: %s\n• شظية الجمر: %s\n• وديعة الأرواح: %s" % [
		"مجمعة" if player.has_collected_pickup("ashen_herb") else "غير موجودة",
		"مجمعة" if player.has_collected_pickup("ember_fragment") else "غير موجودة",
		"مجمعة" if player.has_collected_pickup("grave_soul_cache") else "غير موجودة"
	]
	var memories := "%d / 3" % player.collected_relics.size()
	return "الأرواح: %d\nالأرواح المفقودة: %d\nجرعات العلاج: %d / 5\nمستوى السيف: +%d\nمستوى الدرع: +%d\nالذكريات: %s\n\nالغنائم:\n%s" % [player.souls, player.lost_souls, player.potions, player.weapon_level, player.armor_level, memories, items]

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
	plane.size = Vector2(180, 180)
	floor_mesh.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.20, 0.19, 0.17)
	ground_mat.roughness = 1.0
	ground_mat.vertex_color_use_as_albedo = false
	floor_mesh.material_override = ground_mat
	floor_body.add_child(floor_mesh)
	var floor_collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(180, 0.5, 180)
	floor_collision.shape = box
	floor_collision.position.y = -0.25
	floor_body.add_child(floor_collision)
	add_child(floor_body)
	_build_world_boundaries()

	for i in range(34):
		var angle := float(i) * TAU / 34.0
		var radius := 25.0 + float((i * 7) % 23)
		_make_ruin(Vector3(cos(angle) * radius, 0, sin(angle) * radius), i)

	for i in range(86):
		var x := float((i * 37) % 151) - 75.0
		var z := float((i * 61) % 151) - 75.0
		if Vector2(x, z).length() > 8.0:
			_make_dead_tree(Vector3(x, 0, z), i)
	_build_graveyard_details()
	_build_ash_particles()
	_build_first_stage_path()
	_build_checkpoint()
	_build_physics_props()
	_build_stage_landmarks()
	_build_lore_relics()
	_build_ashen_city()
	var city_crown := CityCrownScript.new()
	city_crown.name = "CrownDistrictArchitecture"
	city_crown.position = Vector3(42.0, 0.0, -40.0)
	add_child(city_crown)



# The Ashen Reach: a compact explorable settlement built from modular low-cost geometry.
func _city_material(color: Color, metallic: float = 0.0, roughness: float = 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _city_mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material, node_name: String = "CityDetail") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = at
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _city_wall(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material, node_name: String = "CityWall") -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	_city_mesh(body, mesh, Vector3.ZERO, material, "Stonework")
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	body.position = at
	parent.add_child(body)

func _build_ashen_city() -> void:
	var city := Node3D.new()
	city.name = "TheAshenReach_CityDistrict"
	city.position = Vector3(42.0, 0.0, -40.0)
	add_child(city)
	var paving := _city_material(Color(0.19, 0.18, 0.17), 0.08, 0.96)
	var dark_stone := _city_material(Color(0.105, 0.105, 0.11), 0.18, 0.9)
	var wall_stone := _city_material(Color(0.27, 0.245, 0.21), 0.04, 0.94)
	var plaster := _city_material(Color(0.31, 0.255, 0.19), 0.0, 0.98)
	var roof_mat := _city_material(Color(0.095, 0.075, 0.07), 0.12, 0.86)
	var timber := _city_material(Color(0.105, 0.055, 0.032), 0.0, 0.92)
	var gold := _city_material(Color(0.48, 0.31, 0.12), 0.72, 0.32)
	var window_glow := StandardMaterial3D.new()
	window_glow.albedo_color = Color(0.95, 0.39, 0.09)
	window_glow.emission_enabled = true
	window_glow.emission = Color(0.8, 0.19, 0.035)
	window_glow.roughness = 0.5

	# Main roads, a broad market square, and a raised central fountain.
	for road in [
		[Vector3(0, 0.035, 0), Vector3(13.0, 0.07, 68.0)],
		[Vector3(0, 0.04, 0), Vector3(68.0, 0.08, 13.0)]
	]:
		var road_mesh := BoxMesh.new()
		road_mesh.size = road[1]
		_city_mesh(city, road_mesh, road[0], paving, "FlagstoneRoad")
	var square := BoxMesh.new()
	square.size = Vector3(29.0, 0.12, 29.0)
	_city_mesh(city, square, Vector3(0, 0.07, 0), wall_stone, "MarketSquare")
	for x in range(-5, 6):
		for z in range(-5, 6):
			if abs(x) == 5 or abs(z) == 5:
				var inset := BoxMesh.new()
				inset.size = Vector3(2.45, 0.035, 2.45)
				_city_mesh(city, inset, Vector3(float(x) * 2.65, 0.15, float(z) * 2.65), paving, "SquarePaver")

	var fountain := StaticBody3D.new()
	fountain.name = "CinderheartFountain"
	fountain.position = Vector3(0, 0, 0)
	var basin := CylinderMesh.new()
	basin.top_radius = 3.0
	basin.bottom_radius = 3.35
	basin.height = 0.75
	_city_mesh(fountain, basin, Vector3(0, 0.42, 0), dark_stone, "FountainBasin")
	var water := CylinderMesh.new()
	water.top_radius = 2.55
	water.bottom_radius = 2.55
	water.height = 0.08
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.025, 0.16, 0.19, 0.88)
	water_mat.metallic = 0.55
	water_mat.roughness = 0.18
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_city_mesh(fountain, water, Vector3(0, 0.79, 0), water_mat, "DarkWater")
	var obelisk := CylinderMesh.new()
	obelisk.top_radius = 0.18
	obelisk.bottom_radius = 0.34
	obelisk.height = 3.1
	_city_mesh(fountain, obelisk, Vector3(0, 2.35, 0), gold, "FountainObelisk")
	var heart := SphereMesh.new()
	heart.radius = 0.36
	heart.height = 0.72
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.55, 0.045, 0.012)
	ember.emission_enabled = true
	ember.emission = Color(0.65, 0.035, 0.004)
	_city_mesh(fountain, heart, Vector3(0, 4.0, 0), ember, "Cinderheart")
	var fountain_light := OmniLight3D.new()
	fountain_light.light_color = Color(1.0, 0.22, 0.07)
	fountain_light.light_energy = 1.0
	fountain_light.omni_range = 12.0
	fountain_light.position.y = 3.2
	fountain.add_child(fountain_light)
	var fountain_collision := CollisionShape3D.new()
	var fountain_shape := CylinderShape3D.new()
	fountain_shape.radius = 3.1
	fountain_shape.height = 0.8
	fountain_collision.shape = fountain_shape
	fountain_collision.position.y = 0.42
	fountain.add_child(fountain_collision)
	city.add_child(fountain)

	# Dense gothic blocks around the market; leave the northern axis open for the cathedral.
	for i in range(16):
		var angle := TAU * float(i) / 16.0
		var radius := 28.0 if i % 2 == 0 else 31.0
		var location := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		if location.z < -10.0 and abs(location.x) < 17.0:
			continue
		_create_ashen_house(city, location, atan2(-location.x, -location.z), i, plaster, roof_mat, timber, gold, window_glow, dark_stone)
	_build_ashen_cathedral(city, dark_stone, wall_stone, roof_mat, gold, window_glow, ember)
	_build_ashen_keep(city, dark_stone, roof_mat, gold, window_glow)

	# Defensive curtain wall with gate opening, buttresses, and two watch towers.
	for i in range(24):
		var angle := TAU * float(i) / 24.0
		var radius := 36.0
		var pos := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		if abs(pos.z) < 7.5 and pos.x < 0.0:
			continue
		var segment := BoxMesh.new()
		segment.size = Vector3(2.4, 4.8, 1.25)
		var wall_piece := _city_mesh(city, segment, pos + Vector3(0, 2.4, 0), dark_stone, "OuterCurtainWall")
		wall_piece.rotation.y = -angle
		var cap := BoxMesh.new()
		cap.size = Vector3(2.8, 0.35, 1.55)
		var cap_piece := _city_mesh(city, cap, pos + Vector3(0, 4.95, 0), gold, "WallCoping")
		cap_piece.rotation.y = -angle
	for side in [-1.0, 1.0]:
		var tower := StaticBody3D.new()
		tower.name = "AshenReachGateTower"
		tower.position = Vector3(-36.0, 0.0, side * 8.0)
		var tower_mesh := CylinderMesh.new()
		tower_mesh.top_radius = 2.2
		tower_mesh.bottom_radius = 2.8
		tower_mesh.height = 10.0
		_city_mesh(tower, tower_mesh, Vector3(0, 5.0, 0), dark_stone, "TowerStone")
		var roof := CylinderMesh.new()
		roof.top_radius = 0.0
		roof.bottom_radius = 3.1
		roof.height = 3.2
		_city_mesh(tower, roof, Vector3(0, 11.4, 0), roof_mat, "TowerRoof")
		var slit := BoxMesh.new()
		slit.size = Vector3(0.18, 1.5, 0.12)
		_city_mesh(tower, slit, Vector3(0, 6.2, -2.25), window_glow, "ArrowSlit")
		var tower_col := CollisionShape3D.new()
		var tower_shape := CylinderShape3D.new()
		tower_shape.radius = 2.65
		tower_shape.height = 10.0
		tower_col.shape = tower_shape
		tower_col.position.y = 5.0
		tower.add_child(tower_col)
		city.add_child(tower)

	# Main gate arch, portcullis bars, and an illuminated city sigil.
	_city_wall(city, Vector3(-36.0, 5.2, 0.0), Vector3(3.2, 1.0, 17.0), dark_stone, "GateArch")
	for side in [-1.0, 1.0]:
		_city_wall(city, Vector3(-36.0, 2.5, side * 7.0), Vector3(3.2, 5.0, 2.0), dark_stone, "GatePier")
	for i in range(9):
		var bar := CylinderMesh.new()
		bar.top_radius = 0.075
		bar.bottom_radius = 0.075
		bar.height = 4.2
		_city_mesh(city, bar, Vector3(-36.0, 2.2, -3.2 + float(i) * 0.8), gold, "PortcullisBar")
	var sigil := SphereMesh.new()
	sigil.radius = 0.78
	sigil.height = 1.56
	_city_mesh(city, sigil, Vector3(-33.9, 5.4, 0), ember, "CitySigil")

	# Citizens, faction roles and local stories make the market feel inhabited.
	var resident_data := [
		["ميرا — تاجرة الرماد", "التاجر", Vector3(-8.0, 0.0, -5.5), Color(0.30, 0.16, 0.10), "أبيع الجرعات والخرائط. لا تثق بالضباب خارج الأسوار."],
		["دارِن — حدّاد السور", "الحداد", Vector3(8.0, 0.0, -5.0), Color(0.22, 0.25, 0.29), "السيف الجيد لا ينقذك إن لم تتعلم توقيت الصد."],
		["إيلين — حافظة الذكريات", "حافظة الذكريات", Vector3(-8.0, 0.0, 6.0), Color(0.20, 0.16, 0.29), "ثلاث ذكريات تربط هذه المدينة بالمقبرة. اجمعها قبل مواجهة الحارس."],
		["رود — حارس البوابة", "الحارس", Vector3(8.0, 0.0, 6.0), Color(0.17, 0.22, 0.25), "البوابة الغربية لا تفتح إلا بعد سقوط حارس القبور."],
		["سافا — الناجية", "الناجية", Vector3(0.0, 0.0, 11.0), Color(0.29, 0.20, 0.12), "كانت الشوارع مليئة بالناس. الآن لا نسمع إلا الأجراس."]
	]
	for data in resident_data:
		_create_city_resident(city, data[0], data[1], data[2], data[3], data[4], gold, window_glow)
	# Market stalls, awnings, crates and lanterns create lived-in detail.
	for i in range(6):
		var stall := Node3D.new()
		stall.name = "MarketStall_%02d" % i
		stall.position = Vector3(-11.0 + float(i % 3) * 11.0, 0.0, -10.0 + float(i / 3) * 20.0)
		var counter := BoxMesh.new()
		counter.size = Vector3(4.0, 1.0, 2.0)
		_city_mesh(stall, counter, Vector3(0, 0.55, 0), timber, "MarketCounter")
		var canopy := BoxMesh.new()
		canopy.size = Vector3(4.5, 0.18, 2.8)
		var canopy_mat := _city_material(Color(0.22, 0.055 + float(i % 2) * 0.035, 0.035), 0.0, 0.95)
		_city_mesh(stall, canopy, Vector3(0, 2.55, 0), canopy_mat, "CanvasAwning")
		for side in [-1.0, 1.0]:
			var post := CylinderMesh.new()
			post.top_radius = 0.09
			post.bottom_radius = 0.09
			post.height = 2.6
			_city_mesh(stall, post, Vector3(side * 1.9, 1.35, 0.95), timber, "AwningPost")
		var crate := BoxMesh.new()
		crate.size = Vector3(0.72, 0.72, 0.72)
		_city_mesh(stall, crate, Vector3(1.0, 1.4, -0.35), gold, "TradeCrate")
		city.add_child(stall)

	# Street lamps, banners, braziers and benches.
	for i in range(16):
		var angle := TAU * float(i) / 16.0
		var pos := Vector3(cos(angle) * 21.0, 0.0, sin(angle) * 21.0)
		var lamp := Node3D.new()
		lamp.position = pos
		var post := CylinderMesh.new()
		post.top_radius = 0.11
		post.bottom_radius = 0.17
		post.height = 4.0
		_city_mesh(lamp, post, Vector3(0, 2.0, 0), gold, "LampPost")
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = 0.24
		flame_mesh.height = 0.48
		_city_mesh(lamp, flame_mesh, Vector3(0, 4.15, 0), ember, "LanternFlame")
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.32, 0.11)
		light.light_energy = 0.72
		light.omni_range = 7.0
		light.position.y = 4.0
		lamp.add_child(light)
		city.add_child(lamp)
	for i in range(8):
		var banner := BoxMesh.new()
		banner.size = Vector3(0.12, 3.4, 1.45)
		var banner_mat := _city_material(Color(0.16, 0.025, 0.035), 0.0, 0.98)
		_city_mesh(city, banner, Vector3(-16.0 + float(i) * 4.5, 5.3, -35.0), banner_mat, "BloodRedBanner")
	for i in range(5):
		var brazier := Node3D.new()
		brazier.position = Vector3(-18.0 + float(i) * 9.0, 0.0, 14.0)
		var bowl := CylinderMesh.new()
		bowl.top_radius = 0.55
		bowl.bottom_radius = 0.32
		bowl.height = 0.7
		_city_mesh(brazier, bowl, Vector3(0, 1.0, 0), gold, "BrazierBowl")
		_city_mesh(brazier, SphereMesh.new(), Vector3(0, 1.65, 0), ember, "BrazierFire")
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.19, 0.055)
		glow.light_energy = 1.1
		glow.omni_range = 8.0
		glow.position.y = 1.8
		brazier.add_child(glow)
		city.add_child(brazier)

func _create_ashen_house(parent: Node3D, location: Vector3, facing: float, index: int, plaster: Material, roof_mat: Material, timber: Material, gold: Material, window_glow: Material, dark_stone: Material) -> void:
	var house := Node3D.new()
	house.name = "GothicStoneHouse_%02d" % index
	house.position = location
	house.rotation.y = facing
	var width := 8.0 + float(index % 3) * 1.4
	var depth := 8.0 + float(index % 2) * 1.6
	var floors := 2 + (index % 3)
	var height := 4.2 * float(floors)
	var stone := dark_stone if index % 3 != 0 else plaster
	# Heavy ashlar lower storey and projecting upper storeys.
	_city_wall(house, Vector3(0, height * 0.5, 0), Vector3(width, height, depth), stone, "AshlarBuildingMass")
	for floor_index in range(1, floors):
		var cornice := BoxMesh.new()
		cornice.size = Vector3(width + 0.8, 0.28, depth + 0.8)
		_city_mesh(house, cornice, Vector3(0, float(floor_index) * 4.2, 0), gold if floor_index == floors - 1 else dark_stone, "ProjectingStoneCornice")
	# Four massive corner piers, stepped buttresses and carved caps.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pier := BoxMesh.new()
			pier.size = Vector3(0.72, height + 0.9, 0.82)
			_city_mesh(house, pier, Vector3(sx * (width * 0.5 - 0.2), height * 0.5, sz * (depth * 0.5 - 0.2)), dark_stone, "CornerStonePier")
			for level in range(floors):
				var rib := BoxMesh.new()
				rib.size = Vector3(1.05, 0.38, 1.05)
				_city_mesh(house, rib, Vector3(sx * (width * 0.5 - 0.2), float(level) * 4.2 + 0.65, sz * (depth * 0.5 - 0.2)), gold, "ButtressBand")
	# Tall narrow lancet windows on every visible floor.
	for floor_index in range(floors):
		for side in [-1.0, 1.0]:
			var window := BoxMesh.new()
			window.size = Vector3(0.92, 2.15, 0.13)
			_city_mesh(house, window, Vector3(side * width * 0.24, float(floor_index) * 4.2 + 2.55, -depth * 0.5 - 0.09), window_glow, "LancetWindow")
			var jamb := BoxMesh.new()
			jamb.size = Vector3(1.2, 2.42, 0.22)
			var frame := _city_mesh(house, jamb, Vector3(side * width * 0.24, float(floor_index) * 4.2 + 2.55, -depth * 0.5 - 0.16), gold, "LancetStoneFrame")
			frame.scale.z = 0.35
			var mullion := BoxMesh.new()
			mullion.size = Vector3(0.07, 2.0, 0.12)
			_city_mesh(house, mullion, Vector3(side * width * 0.24, float(floor_index) * 4.2 + 2.55, -depth * 0.5 - 0.25), dark_stone, "WindowMullion")
	# Steep slate roof, raised ridge, dormers and a narrow spire.
	var roof_left := BoxMesh.new()
	roof_left.size = Vector3(width * 0.72, 0.55, depth + 1.5)
	var left := _city_mesh(house, roof_left, Vector3(-width * 0.22, height + 1.1, 0), roof_mat, "SteepSlateRoofLeft")
	left.rotation.z = -0.62
	var roof_right := BoxMesh.new()
	roof_right.size = Vector3(width * 0.72, 0.55, depth + 1.5)
	var right := _city_mesh(house, roof_right, Vector3(width * 0.22, height + 1.1, 0), roof_mat, "SteepSlateRoofRight")
	right.rotation.z = 0.62
	var ridge := CylinderMesh.new()
	ridge.top_radius = 0.22
	ridge.bottom_radius = 0.22
	ridge.height = depth + 1.8
	var ridge_mesh := _city_mesh(house, ridge, Vector3(0, height + 2.0, 0), gold, "RoofRidge")
	ridge_mesh.rotation.x = PI * 0.5
	var spire := CylinderMesh.new()
	spire.top_radius = 0.0
	spire.bottom_radius = 0.58
	spire.height = 3.8
	_city_mesh(house, spire, Vector3(width * 0.28, height + 3.2, depth * 0.18), roof_mat, "RoofSpire")
	# Timber door and a deep stone entrance surround.
	var door := BoxMesh.new()
	door.size = Vector3(1.55, 2.75, 0.2)
	_city_mesh(house, door, Vector3(0, 1.38, -depth * 0.5 - 0.13), timber, "OakEntryDoor")
	for side in [-1.0, 1.0]:
		var portal_pier := BoxMesh.new()
		portal_pier.size = Vector3(0.32, 3.25, 0.48)
		_city_mesh(house, portal_pier, Vector3(side * 0.95, 1.62, -depth * 0.5 - 0.18), gold, "PortalJamb")
	var portal_lintel := BoxMesh.new()
	portal_lintel.size = Vector3(2.2, 0.36, 0.52)
	_city_mesh(house, portal_lintel, Vector3(0, 3.18, -depth * 0.5 - 0.18), gold, "PortalCrown")
	# Exterior hanging sign, iron lantern and a warm light well.
	var sign := BoxMesh.new()
	sign.size = Vector3(1.65, 0.8, 0.14)
	_city_mesh(house, sign, Vector3(2.0, 3.1, -depth * 0.5 - 0.3), timber, "GuildSign")
	var lantern := OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.36, 0.14)
	lantern.light_energy = 0.42
	lantern.omni_range = 6.0
	lantern.position = Vector3(0, 3.0, -depth * 0.5 - 1.0)
	house.add_child(lantern)
	parent.add_child(house)


func _build_ashen_cathedral(parent: Node3D, stone: Material, trim: Material, roof: Material, metal: Material, glass: Material, fire: Material) -> void:
	var cathedral := Node3D.new()
	cathedral.name = "TheAshenCathedral"
	cathedral.position = Vector3(0, 0, -19.0)
	# Broad raised plinth and cruciform nave.
	var plinth := BoxMesh.new()
	plinth.size = Vector3(24.0, 0.9, 30.0)
	_city_mesh(cathedral, plinth, Vector3(0, 0.45, 0), stone, "CathedralFoundation")
	_city_wall(cathedral, Vector3(0, 7.2, 0), Vector3(15.0, 13.0, 25.0), stone, "CathedralNave")
	_city_wall(cathedral, Vector3(0, 7.0, -1.0), Vector3(23.0, 11.0, 8.0), stone, "CathedralTransept")
	# Tall side aisles and flying buttresses make the silhouette unmistakably gothic.
	for side in [-1.0, 1.0]:
		for bay in range(5):
			var z := -10.0 + float(bay) * 5.0
			var buttress := BoxMesh.new()
			buttress.size = Vector3(1.5, 10.0, 1.8)
			_city_mesh(cathedral, buttress, Vector3(side * 8.0, 5.0, z), trim, "CathedralButtress")
			var cap := BoxMesh.new()
			cap.size = Vector3(2.0, 0.7, 2.2)
			_city_mesh(cathedral, cap, Vector3(side * 8.0, 10.1, z), metal, "ButtressCrown")
			var lancet := BoxMesh.new()
			lancet.size = Vector3(0.16, 4.2, 0.75)
			_city_mesh(cathedral, lancet, Vector3(side * 7.58, 8.0, z), glass, "StainedGlassLancet")
	# Steep roof planes and ribbed ridge.
	var roof_a := BoxMesh.new()
	roof_a.size = Vector3(9.0, 0.75, 27.0)
	var roof_a_mesh := _city_mesh(cathedral, roof_a, Vector3(-3.7, 14.1, 0), roof, "NaveSlateRoofLeft")
	roof_a_mesh.rotation.z = -0.55
	var roof_b := BoxMesh.new()
	roof_b.size = Vector3(9.0, 0.75, 27.0)
	var roof_b_mesh := _city_mesh(cathedral, roof_b, Vector3(3.7, 14.1, 0), roof, "NaveSlateRoofRight")
	roof_b_mesh.rotation.z = 0.55
	var ridge := BoxMesh.new()
	ridge.size = Vector3(0.55, 0.55, 27.0)
	_city_mesh(cathedral, ridge, Vector3(0, 16.4, 0), metal, "NaveRidge")
	# West facade, rose window, portal and twin bell towers.
	var facade := BoxMesh.new()
	facade.size = Vector3(17.0, 15.0, 1.8)
	_city_mesh(cathedral, facade, Vector3(0, 7.5, 13.0), stone, "WestFacade")
	var rose := TorusMesh.new()
	rose.inner_radius = 1.45
	rose.outer_radius = 1.85
	rose.rings = 12
	rose.ring_segments = 24
	var rose_mesh := _city_mesh(cathedral, rose, Vector3(0, 11.0, 13.98), metal, "RoseWindowFrame")
	rose_mesh.rotation.x = PI * 0.5
	var rose_glass := CylinderMesh.new()
	rose_glass.top_radius = 1.45
	rose_glass.bottom_radius = 1.45
	rose_glass.height = 0.12
	var glass_mesh := _city_mesh(cathedral, rose_glass, Vector3(0, 11.0, 13.8), glass, "RoseStainedGlass")
	glass_mesh.rotation.x = PI * 0.5
	for side in [-1.0, 1.0]:
		var tower := Node3D.new()
		tower.position = Vector3(side * 9.0, 0, 13.0)
		var shaft := CylinderMesh.new()
		shaft.top_radius = 2.1
		shaft.bottom_radius = 2.8
		shaft.height = 17.0
		_city_mesh(tower, shaft, Vector3(0, 8.5, 0), stone, "BellTowerShaft")
		var belfry := CylinderMesh.new()
		belfry.top_radius = 2.5
		belfry.bottom_radius = 2.5
		belfry.height = 2.4
		_city_mesh(tower, belfry, Vector3(0, 18.2, 0), trim, "BelfryCrown")
		var spire := CylinderMesh.new()
		spire.top_radius = 0.0
		spire.bottom_radius = 2.7
		spire.height = 9.5
		_city_mesh(tower, spire, Vector3(0, 24.0, 0), roof, "BellTowerSpire")
		var finial := SphereMesh.new()
		finial.radius = 0.42
		finial.height = 0.84
		_city_mesh(tower, finial, Vector3(0, 29.0, 0), fire, "SpireFinial")
		cathedral.add_child(tower)
	# Entry stairs, flanking statues and brazier light.
	for step in range(7):
		var stair := BoxMesh.new()
		stair.size = Vector3(8.0 + float(step) * 1.3, 0.28, 0.8)
		_city_mesh(cathedral, stair, Vector3(0, 0.18 + float(step) * 0.28, 15.0 + float(step) * 0.75), trim, "CathedralEntryStep")
	for side in [-1.0, 1.0]:
		var statue := CapsuleMesh.new()
		statue.radius = 0.55
		statue.height = 3.4
		_city_mesh(cathedral, statue, Vector3(side * 5.8, 2.2, 15.0), metal, "CathedralSentinel")
	var altar_glow := OmniLight3D.new()
	altar_glow.light_color = Color(0.35, 0.46, 0.78)
	altar_glow.light_energy = 1.1
	altar_glow.omni_range = 22.0
	altar_glow.position = Vector3(0, 10.0, 10.0)
	cathedral.add_child(altar_glow)
	parent.add_child(cathedral)


func _build_ashen_keep(parent: Node3D, stone: Material, roof: Material, trim: Material, glass: Material) -> void:
	var keep := Node3D.new()
	keep.name = "TheAshenKeep"
	keep.position = Vector3(20.0, 0, 9.0)
	var base := BoxMesh.new()
	base.size = Vector3(18.0, 2.0, 16.0)
	_city_mesh(keep, base, Vector3(0, 1.0, 0), trim, "KeepTerrace")
	_city_wall(keep, Vector3(0, 8.0, 0), Vector3(14.0, 12.0, 12.0), stone, "KeepGreatHall")
	for side in [-1.0, 1.0]:
		for depth in [-1.0, 1.0]:
			var tower := CylinderMesh.new()
			tower.top_radius = 2.0
			tower.bottom_radius = 2.6
			tower.height = 19.0
			_city_mesh(keep, tower, Vector3(side * 6.0, 9.5, depth * 5.0), stone, "KeepCornerTower")
			var crown := CylinderMesh.new()
			crown.top_radius = 0.0
			crown.bottom_radius = 2.8
			crown.height = 6.5
			_city_mesh(keep, crown, Vector3(side * 6.0, 22.0, depth * 5.0), roof, "KeepTowerRoof")
			var finial := SphereMesh.new()
			finial.radius = 0.3
			finial.height = 0.6
			_city_mesh(keep, finial, Vector3(side * 6.0, 25.3, depth * 5.0), trim, "KeepFinial")
	# Crown wall and a single monumental gate.
	for x in range(-6, 7, 2):
		var merlon := BoxMesh.new()
		merlon.size = Vector3(0.8, 1.2, 0.9)
		_city_mesh(keep, merlon, Vector3(float(x), 14.6, -6.0), trim, "KeepCrenellation")
	var gate := BoxMesh.new()
	gate.size = Vector3(3.0, 5.2, 0.35)
	_city_mesh(keep, gate, Vector3(0, 3.0, -6.2), roof, "KeepIronboundGate")
	for side in [-1.0, 1.0]:
		var slit := BoxMesh.new()
		slit.size = Vector3(0.18, 3.0, 0.08)
		_city_mesh(keep, slit, Vector3(side * 4.5, 9.0, -6.12), glass, "KeepArrowSlit")
	parent.add_child(keep)


func _create_city_resident(parent: Node3D, resident_name: String, role: String, at: Vector3, cloth_color: Color, dialogue: String, metal_material: Material, glow_material: Material) -> void:
	var resident := Node3D.new()
	resident.name = "Resident_" + role.replace(" ", "_")
	resident.position = at
	var cloth := _city_material(cloth_color, 0.0, 0.96)
	var skin := _city_material(Color(0.42, 0.29, 0.22), 0.0, 0.9)
	var torso := CapsuleMesh.new()
	torso.radius = 0.34
	torso.height = 1.15
	_city_mesh(resident, torso, Vector3(0, 1.05, 0), cloth, "Clothing")
	var head := SphereMesh.new()
	head.radius = 0.22
	head.height = 0.44
	_city_mesh(resident, head, Vector3(0, 1.82, 0), skin, "Face")
	var hood := SphereMesh.new()
	hood.radius = 0.255
	hood.height = 0.34
	var hood_instance := _city_mesh(resident, hood, Vector3(0, 1.97, 0.015), cloth, "Hood")
	hood_instance.scale = Vector3(1.0, 0.78, 1.0)
	for side in [-1.0, 1.0]:
		var arm := CapsuleMesh.new()
		arm.radius = 0.095
		arm.height = 0.62
		var arm_instance := _city_mesh(resident, arm, Vector3(side * 0.36, 1.05, 0.0), cloth, "Sleeve")
		arm_instance.rotation.z = side * -0.18
		var leg := CapsuleMesh.new()
		leg.radius = 0.12
		leg.height = 0.68
		_city_mesh(resident, leg, Vector3(side * 0.15, 0.37, 0.0), skin, "Boot")
	var belt := BoxMesh.new()
	belt.size = Vector3(0.68, 0.12, 0.4)
	_city_mesh(resident, belt, Vector3(0, 0.78, -0.02), metal_material, "Belt")
	var eyes := StandardMaterial3D.new()
	eyes.albedo_color = Color(0.9, 0.19, 0.045)
	eyes.emission_enabled = true
	eyes.emission = Color(0.45, 0.035, 0.006)
	for side in [-1.0, 1.0]:
		var eye := SphereMesh.new()
		eye.radius = 0.025
		eye.height = 0.05
		_city_mesh(resident, eye, Vector3(side * 0.085, 1.84, -0.205), eyes, "Eye")
	var name_tag := Label3D.new()
	name_tag.text = resident_name
	name_tag.position = Vector3(0, 2.42, 0)
	name_tag.font_size = 30
	name_tag.pixel_size = 0.004
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.modulate = Color(0.91, 0.78, 0.56)
	resident.add_child(name_tag)
	if role == "التاجر":
		var pack := BoxMesh.new()
		pack.size = Vector3(0.42, 0.48, 0.28)
		_city_mesh(resident, pack, Vector3(0, 1.1, 0.27), metal_material, "MerchantPack")
	elif role == "الحداد":
		var hammer := BoxMesh.new()
		hammer.size = Vector3(0.12, 0.72, 0.12)
		_city_mesh(resident, hammer, Vector3(0.48, 1.0, -0.05), metal_material, "SmithHammer")
	elif role == "الحارس":
		var spear := CylinderMesh.new()
		spear.top_radius = 0.025
		spear.bottom_radius = 0.055
		spear.height = 2.15
		var spear_instance := _city_mesh(resident, spear, Vector3(0.48, 1.15, 0), metal_material, "GuardSpear")
		spear_instance.rotation.z = -0.16
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.3, 0.1)
	lamp.light_energy = 0.12
	lamp.omni_range = 2.4
	lamp.position.y = 2.0
	resident.add_child(lamp)
	parent.add_child(resident)
	city_npcs.append({"node": resident, "name": resident_name, "role": role, "dialogue": dialogue})

func _find_nearest_city_npc() -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var nearest: Dictionary = {}
	var nearest_distance := 3.2
	for npc in city_npcs:
		var resident: Node3D = npc["node"]
		if not is_instance_valid(resident):
			continue
		var distance := player.global_position.distance_to(resident.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = npc
	return nearest

func _interact_with_city_npc(npc: Dictionary) -> void:
	if not is_instance_valid(message_label):
		return
	var role: String = npc["role"]
	var dialogue: String = npc["dialogue"]
	if role == "التاجر":
		if player.potions < 5 and player.souls >= 35:
			player.souls -= 35
			player.potions += 1
			dialogue = "صفقة موفقة. حصلت على جرعة علاج مقابل 35 روحاً."
		else:
			dialogue = "جرعة العلاج تكلف 35 روحاً. احتفظ بمكان فارغ في حقيبتك."
	elif role == "الحداد":
		if player.souls >= 180 and player.weapon_level < 3:
			if player.upgrade_weapon():
				dialogue = "سمعت معدن سيفك يغني من جديد. تمت ترقيته."
		else:
			dialogue = "تقوية السيف تبدأ من 180 روحاً، وتزداد الكلفة مع كل مستوى. الحد الأقصى +3."
	elif role == "حافظة الذكريات":
		dialogue = "الذكريات التي عثرت عليها: %d من 3. %s" % [player.collected_relics.size(), dialogue]
	message_label.text = "%s\n%s" % [npc["name"], dialogue]

func _build_world_boundaries() -> void:
	var half_extent := 87.0
	var wall_height := 8.0
	var wall_thickness := 3.0
	var walls := [
		[Vector3(-half_extent, 0, 0), Vector3(wall_thickness, wall_height, 180.0)],
		[Vector3(half_extent, 0, 0), Vector3(wall_thickness, wall_height, 180.0)],
		[Vector3(0, 0, -half_extent), Vector3(180.0, wall_height, wall_thickness)],
		[Vector3(0, 0, half_extent), Vector3(180.0, wall_height, wall_thickness)]
	]
	for wall_data in walls:
		var wall := StaticBody3D.new()
		wall.name = "InvisibleWorldBoundary"
		wall.position = wall_data[0]
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = wall_data[1]
		collision.shape = shape
		collision.position.y = wall_height * 0.5
		wall.add_child(collision)
		add_child(wall)

func _build_graveyard_details() -> void:
	# MultiMesh keeps the extra cemetery dressing inexpensive on mobile GPUs.
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.58
	rock_mesh.height = 0.92
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 4
	var rock_material := StandardMaterial3D.new()
	rock_material.albedo_color = Color(0.16, 0.15, 0.14)
	rock_material.roughness = 0.98
	rock_mesh.material = rock_material
	var rocks := MultiMesh.new()
	rocks.transform_format = MultiMesh.TRANSFORM_3D
	rocks.mesh = rock_mesh
	rocks.instance_count = 68
	for i in range(68):
		var angle := float(i) * 2.399963
		var radius := 12.0 + float((i * 17) % 49)
		var scale := Vector3(0.45 + float(i % 4) * 0.16, 0.32 + float(i % 3) * 0.13, 0.42 + float(i % 5) * 0.11)
		var position := Vector3(cos(angle) * radius, scale.y * 0.55, sin(angle) * radius - 8.0)
		var rotation := Vector3(float(i % 5) * 0.12, angle, float(i % 7) * 0.08)
		rocks.set_instance_transform(i, Transform3D(Basis.from_euler(rotation).scaled(scale), position))
	var rock_instances := MultiMeshInstance3D.new()
	rock_instances.name = "AshRockScatter"
	rock_instances.multimesh = rocks
	add_child(rock_instances)

	var grave_mesh := BoxMesh.new()
	grave_mesh.size = Vector3(0.68, 1.25, 0.24)
	var grave_material := StandardMaterial3D.new()
	grave_material.albedo_color = Color(0.105, 0.10, 0.095)
	grave_material.roughness = 0.96
	grave_mesh.material = grave_material
	var graves := MultiMesh.new()
	graves.transform_format = MultiMesh.TRANSFORM_3D
	graves.mesh = grave_mesh
	graves.instance_count = 24
	for i in range(24):
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * (7.0 + float((i * 5) % 12))
		var z := -24.0 - float((i * 11) % 43)
		var scale := Vector3(0.85 + float(i % 3) * 0.12, 0.78 + float(i % 4) * 0.12, 0.8)
		var rotation := Vector3(0, float(i % 5) * 0.12, float(i % 4 - 2) * 0.035)
		graves.set_instance_transform(i, Transform3D(Basis.from_euler(rotation).scaled(scale), Vector3(x, 0.66 * scale.y, z)))
	var grave_instances := MultiMeshInstance3D.new()
	grave_instances.name = "BrokenGraveMarkers"
	grave_instances.multimesh = graves
	add_child(grave_instances)

	var ash_mesh := SphereMesh.new()
	ash_mesh.radius = 1.0
	ash_mesh.height = 0.22
	ash_mesh.radial_segments = 10
	ash_mesh.rings = 3
	var ash_material := StandardMaterial3D.new()
	ash_material.albedo_color = Color(0.105, 0.095, 0.09, 0.78)
	ash_material.roughness = 1.0
	ash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ash_mesh.material = ash_material
	var ash_fields := MultiMesh.new()
	ash_fields.transform_format = MultiMesh.TRANSFORM_3D
	ash_fields.mesh = ash_mesh
	ash_fields.instance_count = 26
	for i in range(26):
		var angle := float(i) * 2.399963 + 0.4
		var radius := 9.0 + float((i * 19) % 55)
		var scale := Vector3(1.4 + float(i % 4) * 0.45, 1.0, 0.9 + float(i % 3) * 0.4)
		var position := Vector3(cos(angle) * radius, 0.025, sin(angle) * radius - 10.0)
		ash_fields.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, angle, 0)).scaled(scale), position))
	var ash_instances := MultiMeshInstance3D.new()
	ash_instances.name = "WindblownAshPatches"
	ash_instances.multimesh = ash_fields
	add_child(ash_instances)

func _build_ash_particles() -> void:
	var ash := CPUParticles3D.new()
	ash.name = "DriftingAsh"
	ash.amount = 34
	ash.lifetime = 7.0
	ash.preprocess = 3.0
	ash.speed_scale = 0.42
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(72.0, 5.0, 72.0)
	ash.direction = Vector3(-0.7, 0.12, -0.25)
	ash.spread = 38.0
	ash.gravity = Vector3(0.0, 0.04, 0.0)
	ash.initial_velocity_min = 0.12
	ash.initial_velocity_max = 0.48
	ash.scale_amount_min = 0.025
	ash.scale_amount_max = 0.065
	ash.color = Color(0.46, 0.43, 0.38, 0.34)
	var fleck := SphereMesh.new()
	fleck.radius = 0.08
	fleck.height = 0.12
	fleck.radial_segments = 5
	fleck.rings = 3
	var fleck_material := StandardMaterial3D.new()
	fleck_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fleck_material.albedo_color = Color(0.48, 0.45, 0.40, 0.32)
	fleck_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fleck.material = fleck_material
	ash.mesh = fleck
	ash.position = Vector3(0, 2.0, -22.0)
	add_child(ash)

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
	camera.position = Vector3(0, 3.25, 6.9)
	camera.rotation_degrees.x = -21
	camera.fov = 68.0
	camera.near = 0.08
	camera.far = 180.0
	camera.current = true
	camera_rig.add_child(camera)
	player.set("camera_rig", camera_rig)

func _build_enemies() -> void:
	var archetypes := ["ash_soldier", "grave_hunter", "corpse_eater", "cursed_knight", "grave_hunter"]
	for i in range(5):
		var enemy := CharacterBody3D.new()
		enemy.name = "AshEnemy_%02d" % i
		enemy.set_script(EnemyScript)
		enemy.set("archetype", archetypes[i])
		enemy.position = Vector3(-10 + i * 4.5, 0.9, -8 - (i % 2) * 5)
		add_child(enemy)
		enemies.append(enemy)
	boss = CharacterBody3D.new()
	boss.name = "Gravewarden"
	boss.set_script(EnemyScript)
	boss.set("is_boss", true)
	boss.position = Vector3(0, 1, -22)
	add_child(boss)
	boss.connect("defeated_event", Callable(self, "_on_enemy_defeated"))
	enemies.append(boss)

func _build_ui() -> void:
	hud = CanvasLayer.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 16)
	panel.custom_minimum_size = Vector2(245, 116)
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
	mana_bar = ProgressBar.new()
	mana_bar.max_value = 100
	mana_bar.value = 100
	mana_bar.show_percentage = false
	mana_bar.name = "Mana"
	stack.add_child(mana_bar)
	souls_label = Label.new()
	souls_label.text = "الأرواح: 0"
	stack.add_child(souls_label)
	relics_label = Label.new()
	relics_label.text = "الذكريات: 0 / 3"
	stack.add_child(relics_label)
	var message_panel := PanelContainer.new()
	message_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	message_panel.position = Vector2(-310, -104)
	message_panel.size = Vector2(620, 62)
	var message_style := StyleBoxFlat.new()
	message_style.bg_color = Color(0.025, 0.025, 0.03, 0.84)
	message_style.border_color = Color(0.66, 0.53, 0.31, 0.9)
	message_style.set_border_width_all(2)
	message_style.set_corner_radius_all(12)
	message_style.content_margin_left = 16.0
	message_style.content_margin_right = 16.0
	message_style.content_margin_top = 8.0
	message_style.content_margin_bottom = 8.0
	message_panel.add_theme_stylebox_override("panel", message_style)
	hud.add_child(message_panel)
	message_label = Label.new()
	message_label.text = "غابة الرماد — اعثر على حارس المقبرة"
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 19)
	message_label.add_theme_color_override("font_color", Color(0.94, 0.88, 0.73))
	message_panel.add_child(message_label)
	interaction_hint_label = Label.new()
	interaction_hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interaction_hint_label.position = Vector2(-210, -158)
	interaction_hint_label.size = Vector2(420, 34)
	interaction_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interaction_hint_label.add_theme_font_size_override("font_size", 17)
	interaction_hint_label.add_theme_color_override("font_color", Color(1.0, 0.79, 0.42))
	interaction_hint_label.visible = false
	hud.add_child(interaction_hint_label)
	var boss_title := Label.new()
	boss_title.name = "BossTitle"
	boss_title.text = "حارس المقبرة"
	boss_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_title.position = Vector2(-150, 12)
	boss_title.size = Vector2(300, 26)
	boss_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_title.visible = false
	hud.add_child(boss_title)
	boss_bar = ProgressBar.new()
	boss_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bar.position = Vector2(-210, 42)
	boss_bar.size = Vector2(420, 14)
	boss_bar.max_value = 500
	boss_bar.value = 500
	boss_bar.visible = false
	hud.add_child(boss_bar)
	stage_complete_label = Label.new()
	stage_complete_label.text = "اكتملت المرحلة الأولى\nغابة الرماد ومقبرة الحارس"
	stage_complete_label.set_anchors_preset(Control.PRESET_CENTER)
	stage_complete_label.position = Vector2(-290, -75)
	stage_complete_label.size = Vector2(580, 150)
	stage_complete_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_complete_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage_complete_label.add_theme_font_size_override("font_size", 30)
	stage_complete_label.add_theme_color_override("font_color", Color(0.92, 0.78, 0.48))
	stage_complete_label.visible = false
	hud.add_child(stage_complete_label)
	inventory_panel = PanelContainer.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.set_anchors_preset(Control.PRESET_CENTER)
	inventory_panel.position = Vector2(-220, -175)
	inventory_panel.size = Vector2(440, 350)
	inventory_panel.visible = false
	inventory_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	var inventory_stack := VBoxContainer.new()
	inventory_panel.add_child(inventory_stack)
	var inventory_title := Label.new()
	inventory_title.text = "حقيبة SOFIAN"
	inventory_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_title.add_theme_font_size_override("font_size", 24)
	inventory_stack.add_child(inventory_title)
	inventory_content = Label.new()
	inventory_content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inventory_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inventory_stack.add_child(inventory_content)
	var inventory_hint := Label.new()
	inventory_hint.text = "اضغط I أو زر الحقيبة للإغلاق"
	inventory_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_stack.add_child(inventory_hint)
	hud.add_child(inventory_panel)
	var hint := Label.new()
	hint.text = "الحركة يسار الشاشة  •  الهجوم والمهارات يميناً"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(18, -34)
	hint.size = Vector2(350, 24)
	hint.add_theme_font_size_override("font_size", 14)
	hud.add_child(hint)
	_build_mobile_controls()

var move_pad: Control
var move_knob: Control
var joystick_touch_id := -1
var joystick_mouse_down := false

func _build_mobile_controls() -> void:
	# Left: dedicated floating-style movement pad.
	move_pad = Control.new()
	move_pad.name = "MovementJoystick"
	move_pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	move_pad.position = Vector2(34, -194)
	move_pad.size = Vector2(164, 164)
	move_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	move_pad.gui_input.connect(_on_move_pad_input)
	hud.add_child(move_pad)
	var pad_base := Panel.new()
	pad_base.position = Vector2(4, 4)
	pad_base.size = Vector2(156, 156)
	pad_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(0.035, 0.045, 0.06, 0.62)
	base_style.border_color = Color(0.72, 0.64, 0.48, 0.72)
	base_style.set_border_width_all(2)
	base_style.set_corner_radius_all(78)
	base_style.shadow_color = Color(0, 0, 0, 0.35)
	base_style.shadow_size = 9
	pad_base.add_theme_stylebox_override("panel", base_style)
	move_pad.add_child(pad_base)
	var pad_ring := Panel.new()
	pad_ring.position = Vector2(29, 29)
	pad_ring.size = Vector2(106, 106)
	pad_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0.16, 0.17, 0.18, 0.30)
	ring_style.border_color = Color(0.82, 0.72, 0.52, 0.22)
	ring_style.set_border_width_all(1)
	ring_style.set_corner_radius_all(53)
	pad_ring.add_theme_stylebox_override("panel", ring_style)
	move_pad.add_child(pad_ring)
	move_knob = Panel.new()
	move_knob.position = Vector2(53, 53)
	move_knob.size = Vector2(58, 58)
	move_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.64, 0.49, 0.29, 0.92)
	knob_style.border_color = Color(0.96, 0.84, 0.61, 0.95)
	knob_style.set_border_width_all(2)
	knob_style.set_corner_radius_all(29)
	knob_style.shadow_color = Color(0, 0, 0, 0.5)
	knob_style.shadow_size = 7
	move_knob.add_theme_stylebox_override("panel", knob_style)
	move_pad.add_child(move_knob)
	var move_label := Label.new()
	move_label.text = "MOVE"
	move_label.position = Vector2(53, 126)
	move_label.size = Vector2(58, 22)
	move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_label.add_theme_font_size_override("font_size", 10)
	move_label.add_theme_color_override("font_color", Color(0.9, 0.84, 0.72, 0.7))
	move_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	move_pad.add_child(move_label)

	# Right: combat cluster. Attack is the largest and easiest to reach.
	_add_action_button("⚔\nهجوم", "attack", Vector2(-112, -142), Vector2(88, 88), "primary")
	_add_action_button("تفادي", "dodge", Vector2(-216, -98), Vector2(66, 66), "combat")
	_add_action_button("ثقيل", "heavy_attack", Vector2(-116, -244), Vector2(70, 70), "combat")
	_add_action_button("صد", "parry", Vector2(-24, -98), Vector2(62, 62), "combat")
	_add_action_button("قفز", "jump", Vector2(-24, -174), Vector2(62, 62), "combat")
	_add_action_button("هدف", "lock_target", Vector2(-216, -174), Vector2(58, 58), "utility")
	_add_action_button("جرعة", "use_potion", Vector2(-216, -244), Vector2(58, 58), "utility")
	_add_action_button("سحر", "cast_spell", Vector2(-28, -248), Vector2(64, 64), "magic")

	# Context / inventory controls are kept high on the right, away from combat.
	_add_action_button("حقيبة", "toggle_inventory", Vector2(-76, 18), Vector2(62, 48), "utility", true)
	_add_action_button("تفاعل", "interact", Vector2(-144, 18), Vector2(62, 48), "utility", true)
	_add_action_button("سيف", "upgrade_weapon", Vector2(-212, 18), Vector2(62, 48), "utility", true)
	_add_action_button("درع", "upgrade_armor", Vector2(-280, 18), Vector2(62, 48), "utility", true)

	var camera_hint := Label.new()
	camera_hint.text = "اسحب هنا لتحريك الكاميرا"
	camera_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	camera_hint.position = Vector2(-130, -28)
	camera_hint.size = Vector2(260, 22)
	camera_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	camera_hint.add_theme_font_size_override("font_size", 12)
	camera_hint.add_theme_color_override("font_color", Color(0.88, 0.82, 0.70, 0.58))
	camera_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(camera_hint)

func _on_move_pad_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and joystick_touch_id == -1:
			joystick_touch_id = event.index
			_update_joystick(event.position)
		elif not event.pressed and event.index == joystick_touch_id:
			joystick_touch_id = -1
			_reset_joystick()
	elif event is InputEventScreenDrag and event.index == joystick_touch_id:
		_update_joystick(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		joystick_mouse_down = event.pressed
		if joystick_mouse_down:
			_update_joystick(event.position)
		else:
			_reset_joystick()
	elif event is InputEventMouseMotion and joystick_mouse_down:
		_update_joystick(event.position)

func _update_joystick(local_position: Vector2) -> void:
	if not is_instance_valid(move_pad) or not is_instance_valid(player):
		return
	var center := move_pad.size * 0.5
	var displacement := (local_position - center).limit_length(48.0)
	player.touch_move = (displacement / 48.0).limit_length(1.0)
	if is_instance_valid(move_knob):
		move_knob.position = center + displacement - move_knob.size * 0.5

func _reset_joystick() -> void:
	if is_instance_valid(player):
		player.touch_move = Vector2.ZERO
	if is_instance_valid(move_knob):
		move_knob.position = (move_pad.size - move_knob.size) * 0.5

func _add_action_button(caption: String, action: String, offset: Vector2, button_size: Vector2, style_kind: String = "combat", compact: bool = false) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = button_size
	button.size = button_size
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if not compact else Control.PRESET_TOP_RIGHT)
	button.position = offset
	button.add_theme_font_size_override("font_size", 15 if not compact else 12)
	button.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.86))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.82, 0.56))
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	var fill := Color(0.11, 0.13, 0.16, 0.91)
	var edge := Color(0.62, 0.56, 0.43, 0.88)
	if style_kind == "primary":
		fill = Color(0.34, 0.12, 0.075, 0.96)
		edge = Color(0.98, 0.61, 0.30, 0.98)
	elif style_kind == "magic":
		fill = Color(0.12, 0.16, 0.27, 0.94)
		edge = Color(0.46, 0.65, 0.95, 0.94)
	elif style_kind == "utility":
		fill = Color(0.075, 0.085, 0.10, 0.86)
		edge = Color(0.48, 0.46, 0.40, 0.72)
	var normal := _make_button_style(fill, edge, 2 if style_kind == "primary" else 1, 22 if style_kind == "primary" else 17)
	var hover := _make_button_style(fill.lightened(0.18), edge.lightened(0.16), 2, 20)
	var pressed := _make_button_style(fill.darkened(0.28), edge, 3, 18)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	button.button_down.connect(_press_action.bind(action))
	button.button_up.connect(_release_action.bind(action))
	hud.add_child(button)

func _make_button_style(fill: Color, edge: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0, 0, 0, 0.38)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style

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
	var shrine_light := OmniLight3D.new()
	shrine_light.light_color = Color(1.0, 0.24, 0.06)
	shrine_light.light_energy = 1.45
	shrine_light.omni_range = 8.0
	shrine_light.position.y = 0.9
	shrine.add_child(shrine_light)
	add_child(shrine)
	var trigger := Area3D.new()
	trigger.position = Vector3(0, 0.8, 5.0)
	var shape_node := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.2
	shape_node.shape = sphere
	trigger.add_child(shape_node)
	trigger.body_entered.connect(_on_checkpoint_entered)
	trigger.body_exited.connect(_on_checkpoint_exited)
	add_child(trigger)

func _on_checkpoint_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		checkpoint_near = true
		if message_label:
			message_label.text = "اضغط E أو زر راحة لتجديد الصحة والتحمل وحفظ التقدم"

func _on_checkpoint_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		checkpoint_near = false
		if message_label:
			message_label.text = "غابة الرماد — اعثر على حارس المقبرة"

func _rest_at_checkpoint() -> void:
	if not checkpoint_near or not is_instance_valid(player):
		return
	player.activate_checkpoint(Vector3(0, 0, 5.0))
	for enemy in enemies:
		if not is_instance_valid(enemy) or not enemy.has_method("reset_encounter"):
			continue
		if enemy == boss and boss_defeated:
			continue
		enemy.reset_encounter()
	if message_label:
		message_label.text = "استعدت قواك — الأعداء عادوا إلى مواقعهم"

func _build_loot_pickups() -> void:
	_create_loot_pickup("ashen_herb", "عشبة الرماد", Vector3(3.2, 0.55, -7.5), "healing_herb", 1, Color(0.28, 0.72, 0.24))
	_create_loot_pickup("ember_fragment", "شظية الجمر", Vector3(8.5, 0.55, -17.0), "ember_shard", 45, Color(0.95, 0.32, 0.06))
	_create_loot_pickup("grave_soul_cache", "وديعة الأرواح", Vector3(-24.0, 0.55, -36.0), "soul_cache", 120, Color(0.08, 0.58, 0.82))

func _create_loot_pickup(pickup_id: String, title: String, at: Vector3, kind: String, amount: int, glow_color: Color) -> void:
	if is_instance_valid(player) and player.has_method("has_collected_pickup") and player.has_collected_pickup(pickup_id):
		return
	var pickup := Area3D.new()
	pickup.name = pickup_id
	pickup.position = at
	var mesh := MeshInstance3D.new()
	var crystal := SphereMesh.new()
	crystal.radius = 0.28
	crystal.height = 0.56
	mesh.mesh = crystal
	var material := StandardMaterial3D.new()
	material.albedo_color = glow_color
	material.emission_enabled = true
	material.emission = glow_color * 0.72
	material.metallic = 0.32
	material.roughness = 0.24
	mesh.material_override = material
	pickup.add_child(mesh)
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.15
	collision.shape = sphere
	pickup.add_child(collision)
	pickup.body_entered.connect(_on_loot_pickup_entered.bind(pickup, pickup_id, title, kind, amount))
	add_child(pickup)

func _on_loot_pickup_entered(body: Node3D, pickup: Area3D, pickup_id: String, title: String, kind: String, amount: int) -> void:
	if body != player or not is_instance_valid(pickup):
		return
	if player.has_method("collect_pickup") and player.collect_pickup(pickup_id, kind, amount):
		loot_collected_count += 1
		if message_label:
			message_label.text = "حصلت على %s" % title
		pickup.queue_free()

func _build_stage_exit() -> void:
	stage_exit_gate = Node3D.new()
	stage_exit_gate.name = "SealedAshenGate"
	stage_exit_gate.position = Vector3(0, 0, -34.0)
	add_child(stage_exit_gate)
	var dark_stone := StandardMaterial3D.new()
	dark_stone.albedo_color = Color(0.075, 0.07, 0.065)
	dark_stone.roughness = 0.9
	var seal := StandardMaterial3D.new()
	seal.albedo_color = Color(0.035, 0.12, 0.16)
	seal.emission_enabled = true
	seal.emission = Color(0.015, 0.12, 0.18)
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var pillar_mesh := BoxMesh.new()
		pillar_mesh.size = Vector3(0.75, 4.2, 0.9)
		pillar.mesh = pillar_mesh
		pillar.position = Vector3(side * 2.2, 2.1, 0)
		pillar.material_override = dark_stone
		stage_exit_gate.add_child(pillar)
	var lintel := MeshInstance3D.new()
	var lintel_mesh := BoxMesh.new()
	lintel_mesh.size = Vector3(5.1, 0.7, 1.0)
	lintel.mesh = lintel_mesh
	lintel.position.y = 4.15
	lintel.material_override = dark_stone
	stage_exit_gate.add_child(lintel)
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "GateHingeLeft" if side < 0.0 else "GateHingeRight"
		hinge.position = Vector3(side * 1.08, 1.55, 0.12)
		var door := MeshInstance3D.new()
		var door_mesh := BoxMesh.new()
		door_mesh.size = Vector3(1.08, 3.05, 0.22)
		door.mesh = door_mesh
		door.position.x = -side * 0.54
		var door_material := StandardMaterial3D.new()
		door_material.albedo_color = Color(0.095, 0.075, 0.06)
		door_material.metallic = 0.48
		door_material.roughness = 0.62
		door.material_override = door_material
		hinge.add_child(door)
		stage_exit_gate.add_child(hinge)
		if side < 0.0:
			gate_left = hinge
		else:
			gate_right = hinge
	var seal_mesh := MeshInstance3D.new()
	var seal_sphere := SphereMesh.new()
	seal_sphere.radius = 1.05
	seal_sphere.height = 2.1
	seal_mesh.mesh = seal_sphere
	seal_mesh.position = Vector3(0, 1.55, 0.15)
	seal_mesh.material_override = seal
	seal_mesh.name = "GateSeal"
	stage_exit_gate.add_child(seal_mesh)
	var trigger := Area3D.new()
	trigger.name = "StageExitTrigger"
	var trigger_shape := CollisionShape3D.new()
	var trigger_box := BoxShape3D.new()
	trigger_box.size = Vector3(5.5, 3.0, 2.5)
	trigger_shape.shape = trigger_box
	trigger.position.y = 1.5
	trigger.add_child(trigger_shape)
	trigger.body_entered.connect(_on_stage_exit_entered)
	trigger.body_exited.connect(_on_stage_exit_exited)
	stage_exit_gate.add_child(trigger)

func _open_stage_gate() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	if is_instance_valid(gate_left):
		tween.tween_property(gate_left, "rotation:y", -1.12, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if is_instance_valid(gate_right):
		tween.tween_property(gate_right, "rotation:y", 1.12, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var seal := stage_exit_gate.get_node_or_null("GateSeal") as MeshInstance3D
	if is_instance_valid(seal):
		tween.tween_property(seal, "scale", Vector3(0.01, 0.01, 0.01), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

func _on_enemy_defeated(is_boss: bool) -> void:
	if not is_boss:
		return
	boss_defeated = true
	var progress := ConfigFile.new()
	progress.load("user://infinity_save.cfg")
	progress.set_value("progress", "boss_defeated", true)
	var save_error := progress.save("user://infinity_save.cfg")
	if save_error != OK:
		push_warning("Could not save Gravewarden defeat: %s" % save_error)
	if is_instance_valid(stage_exit_gate):
		_open_stage_gate()
		var seal := stage_exit_gate.get_node_or_null("GateSeal") as MeshInstance3D
		if seal and seal.material_override is StandardMaterial3D:
			var open_mat := StandardMaterial3D.new()
			open_mat.albedo_color = Color(0.12, 0.42, 0.48)
			open_mat.emission_enabled = true
			open_mat.emission = Color(0.04, 0.55, 0.72)
			open_mat.metallic = 0.55
			seal.material_override = open_mat
	if message_label:
		message_label.text = "سقط حارس المقبرة! عُد إلى البوابة واضغط زر راحة للعبور"

func _on_stage_exit_entered(body: Node3D) -> void:
	if body == player:
		stage_exit_near = true
		if message_label:
			message_label.text = "اضغط E أو زر راحة لعبور بوابة المرحلة" if boss_defeated else "البوابة مختومة — اهزم حارس المقبرة أولاً"

func _on_stage_exit_exited(body: Node3D) -> void:
	if body == player:
		stage_exit_near = false
		if message_label and not stage_completed:
			message_label.text = "غابة الرماد — طريق المقبرة أمامك"

func _complete_first_stage() -> void:
	if stage_completed:
		return
	stage_completed = true
	var config := ConfigFile.new()
	config.load("user://infinity_save.cfg")
	config.set_value("progress", "boss_defeated", true)
	config.set_value("progress", "first_stage_complete", true)
	var error := config.save("user://infinity_save.cfg")
	if error != OK:
		push_warning("Could not save first-stage completion: %s" % error)
	if stage_complete_label:
		stage_complete_label.visible = true
	if message_label:
		message_label.text = "انتهت غابة الرماد ومقبرة الحارس — هذه نهاية المرحلة الأولى"

func _build_stage_landmarks() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.105, 0.10, 0.095)
	stone.roughness = 0.96
	var crypt := Node3D.new()
	crypt.name = "ForgottenCryptEntrance"
	crypt.position = Vector3(-24, 0, -36)
	add_child(crypt)
	for side in [-1.0, 1.0]:
		var pillar_body := StaticBody3D.new()
		pillar_body.position = Vector3(side * 2.7, 2.3, 0)
		var pillar_mesh := MeshInstance3D.new()
		var pillar_box := BoxMesh.new()
		pillar_box.size = Vector3(0.9, 4.6, 1.0)
		pillar_mesh.mesh = pillar_box
		pillar_mesh.material_override = stone
		pillar_body.add_child(pillar_mesh)
		var pillar_collision := CollisionShape3D.new()
		var pillar_shape := BoxShape3D.new()
		pillar_shape.size = pillar_box.size
		pillar_collision.shape = pillar_shape
		pillar_body.add_child(pillar_collision)
		crypt.add_child(pillar_body)
	var crypt_light := OmniLight3D.new()
	crypt_light.light_color = Color(0.08, 0.42, 0.62)
	crypt_light.light_energy = 1.0
	crypt_light.omni_range = 9.0
	crypt_light.position = Vector3(0, 2.0, -1.0)
	crypt.add_child(crypt_light)
	var lintel := MeshInstance3D.new()
	var lintel_box := BoxMesh.new()
	lintel_box.size = Vector3(6.3, 0.8, 1.25)
	lintel.mesh = lintel_box
	lintel.position = Vector3(0, 4.65, 0)
	lintel.material_override = stone
	crypt.add_child(lintel)
	var tower := StaticBody3D.new()
	tower.name = "AshWatchtower"
	tower.position = Vector3(29, 0, -48)
	var tower_mesh := MeshInstance3D.new()
	var tower_cylinder := CylinderMesh.new()
	tower_cylinder.top_radius = 1.65
	tower_cylinder.bottom_radius = 2.1
	tower_cylinder.height = 8.5
	tower_mesh.mesh = tower_cylinder
	tower_mesh.position.y = 4.25
	tower_mesh.material_override = stone
	tower.add_child(tower_mesh)
	var tower_collision := CollisionShape3D.new()
	var tower_shape := CylinderShape3D.new()
	tower_shape.radius = 2.1
	tower_shape.height = 8.5
	tower_collision.shape = tower_shape
	tower_collision.position.y = 4.25
	tower.add_child(tower_collision)
	add_child(tower)
	for i in range(7):
		var monolith := MeshInstance3D.new()
		var monolith_mesh := BoxMesh.new()
		monolith_mesh.size = Vector3(0.65, 2.0 + float(i % 3) * 0.45, 0.6)
		monolith.mesh = monolith_mesh
		var angle := float(i) * TAU / 7.0
		monolith.position = Vector3(cos(angle) * 5.0, monolith_mesh.size.y * 0.5, -68.0 + sin(angle) * 5.0)
		monolith.rotation.y = angle
		monolith.material_override = stone
		add_child(monolith)

func _build_lore_relics() -> void:
	var relic_positions := [Vector3(-24, 1.0, -36), Vector3(29, 1.0, -48), Vector3(0, 1.0, -68)]
	var relic_titles := ["ذكرى البوابة", "سجل برج الرماد", "قسم الحراس"]
	var relic_lore := [
		"هنا سقط أول حراس إيلدورا أمام اللعنة.",
		"كان البرج يراقب الطريق قبل أن يبتلع الضباب المملكة.",
		"أقسم الحراس حماية العرش، ثم نسيهم العرش."
	]
	for i in range(relic_positions.size()):
		var relic_id := "memory_%02d" % i
		if player.has_collected_relic(relic_id):
			continue
		var relic := Area3D.new()
		relic.name = "ForgottenMemory_%02d" % i
		relic.position = relic_positions[i]
		var crystal := MeshInstance3D.new()
		var crystal_mesh := CylinderMesh.new()
		crystal_mesh.top_radius = 0.12
		crystal_mesh.bottom_radius = 0.32
		crystal_mesh.height = 0.85
		crystal.mesh = crystal_mesh
		crystal.rotation_degrees.z = 8.0
		var crystal_mat := StandardMaterial3D.new()
		crystal_mat.albedo_color = Color(0.06, 0.35, 0.48)
		crystal_mat.emission_enabled = true
		crystal_mat.emission = Color(0.025, 0.32, 0.55)
		crystal_mat.metallic = 0.55
		crystal.material_override = crystal_mat
		relic.add_child(crystal)
		var relic_collision := CollisionShape3D.new()
		var relic_sphere := SphereShape3D.new()
		relic_sphere.radius = 1.35
		relic_collision.shape = relic_sphere
		relic.add_child(relic_collision)
		relic.body_entered.connect(_on_lore_relic_entered.bind(relic, relic_id, relic_titles[i], relic_lore[i]))
		add_child(relic)

func _on_lore_relic_entered(body: Node3D, relic: Area3D, relic_id: String, title: String, lore: String) -> void:
	if body != player or not is_instance_valid(relic):
		return
	if not player.collect_lore_relic(relic_id, 45):
		return
	if message_label:
		message_label.text = title + " — " + lore
	relic.queue_free()
