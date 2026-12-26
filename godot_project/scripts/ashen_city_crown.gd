extends Node3D
# Monumental architectural pass for the first playable city district.
# Built from lightweight modular meshes for Godot 4.3 / mobile GL Compatibility.

var stone: StandardMaterial3D
var pale_stone: StandardMaterial3D
var dark_stone: StandardMaterial3D
var bronze: StandardMaterial3D
var crimson: StandardMaterial3D
var glass: StandardMaterial3D
var flame: StandardMaterial3D

func _ready() -> void:
	_build_materials()
	_build_processional_gate()
	_build_royal_avenue()
	_build_guardian_monuments()
	_build_skyline_spires()
	_build_detail_pass()

func _mat(color: Color, metallic: float = 0.0, roughness: float = 0.85, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
	return m

func _build_materials() -> void:
	stone = _mat(Color(0.16, 0.16, 0.18), 0.08, 0.92)
	pale_stone = _mat(Color(0.31, 0.29, 0.26), 0.04, 0.94)
	dark_stone = _mat(Color(0.065, 0.07, 0.085), 0.18, 0.88)
	bronze = _mat(Color(0.38, 0.24, 0.105), 0.78, 0.34)
	crimson = _mat(Color(0.19, 0.018, 0.035), 0.0, 0.98)
	glass = _mat(Color(0.62, 0.19, 0.055), 0.12, 0.25, Color(0.48, 0.075, 0.018))
	flame = _mat(Color(0.95, 0.19, 0.035), 0.0, 0.3, Color(0.9, 0.12, 0.018))

func _box(parent: Node3D, name: String, at: Vector3, size: Vector3, material: Material, solid: bool = false) -> Node3D:
	var holder: Node3D
	if solid:
		holder = StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		holder.add_child(collision)
	else:
		holder = Node3D.new()
	holder.name = name
	holder.position = at
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = "StoneMesh"
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.material_override = material
	holder.add_child(mesh_node)
	parent.add_child(holder)
	return holder

func _cylinder(parent: Node3D, name: String, at: Vector3, radius: float, height: float, material: Material, sides: int = 16) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.08
	mesh.height = height
	mesh.radial_segments = sides
	node.mesh = mesh
	node.position = at
	node.material_override = material
	parent.add_child(node)
	return node

func _build_processional_gate() -> void:
	# A monumental southern entrance frames the market and cathedral skyline.
	var gate := Node3D.new()
	gate.name = "CrownwardProcessionalGate"
	gate.position = Vector3(0, 0, 37)
	add_child(gate)
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 10.0
		_box(gate, "GatePier", Vector3(x, 6.0, 0), Vector3(4.2, 12.0, 4.8), dark_stone, true)
		_box(gate, "PierFoot", Vector3(x, 0.65, 0), Vector3(5.2, 1.3, 5.8), pale_stone)
		_box(gate, "PierCapital", Vector3(x, 12.1, 0), Vector3(5.4, 1.0, 5.9), bronze)
		var shaft := _cylinder(gate, "GothicSpire", Vector3(x, 16.1, 0), 2.0, 7.0, stone, 8)
		shaft.rotation.y = PI / 8.0
		var tip := CylinderMesh.new()
		tip.top_radius = 0.0
		tip.bottom_radius = 2.25
		tip.height = 6.5
		var tip_node := MeshInstance3D.new()
		tip_node.mesh = tip
		tip_node.position = Vector3(x, 22.8, 0)
		tip_node.material_override = dark_stone
		gate.add_child(tip_node)
		_box(gate, "GateTorchBracket", Vector3(x - side * 2.5, 8.2, -2.5), Vector3(0.35, 0.35, 1.2), bronze)
		var brazier := _cylinder(gate, "GateBrazier", Vector3(x - side * 2.5, 9.0, -2.5), 0.55, 0.8, bronze)
		var fireball := MeshInstance3D.new()
		var fire_mesh := SphereMesh.new()
		fire_mesh.radius = 0.32
		fire_mesh.height = 0.64
		fireball.mesh = fire_mesh
		fireball.position = Vector3(x - side * 2.5, 9.65, -2.5)
		fireball.material_override = flame
		gate.add_child(fireball)
		var light := OmniLight3D.new()
		light.position = fireball.position
		light.light_color = Color(1.0, 0.23, 0.07)
		light.light_energy = 1.35
		light.omni_range = 12.0
		gate.add_child(light)
	_box(gate, "GateCrown", Vector3(0, 12.3, 0), Vector3(16.0, 2.0, 4.8), stone, true)
	_box(gate, "CrownMolding", Vector3(0, 13.5, -0.1), Vector3(17.0, 0.45, 5.4), bronze)
	_box(gate, "RoyalCrest", Vector3(0, 10.2, -2.65), Vector3(3.2, 3.0, 0.35), crimson)
	for i in range(5):
		var rib := _box(gate, "GateRib", Vector3(-6.0 + float(i) * 3.0, 7.0, -2.55), Vector3(0.18, 8.5, 0.25), bronze)
		rib.rotation.z = 0.0
	# Broad approach stair; the central lane remains open for the player.
	for i in range(8):
		_box(gate, "ProcessionalStep", Vector3(0, 0.16 + float(i) * 0.23, 5.0 + float(i) * 1.0), Vector3(18.0, 0.32, 1.15), pale_stone)

func _build_royal_avenue() -> void:
	# Raised stone kerbs and repeated monumental lantern columns.
	for side in [-1.0, 1.0]:
		_box(self, "AvenueKerb", Vector3(side * 7.8, 0.22, 19.0), Vector3(0.55, 0.44, 34.0), dark_stone)
		for i in range(4):
			var z := 5.0 + float(i) * 9.0
			var column := Node3D.new()
			column.name = "RoyalLanternColumn"
			column.position = Vector3(side * 9.2, 0.0, z)
			add_child(column)
			_cylinder(column, "ColumnBase", Vector3(0, 0.65, 0), 0.95, 1.3, pale_stone)
			_cylinder(column, "FlutedShaft", Vector3(0, 3.0, 0), 0.48, 3.6, stone, 12)
			_cylinder(column, "Capital", Vector3(0, 4.95, 0), 0.78, 0.65, bronze)
			_box(column, "LanternFrame", Vector3(0, 5.9, 0), Vector3(1.0, 1.15, 1.0), dark_stone)
			var pane := MeshInstance3D.new()
			var pane_mesh := SphereMesh.new()
			pane_mesh.radius = 0.38
			pane_mesh.height = 0.76
			pane.mesh = pane_mesh
			pane.position.y = 5.9
			pane.material_override = glass
			column.add_child(pane)
			var glow := OmniLight3D.new()
			glow.position.y = 5.9
			glow.light_color = Color(1.0, 0.24, 0.08)
			glow.light_energy = 0.65
			glow.omni_range = 7.5
			column.add_child(glow)
	# Inlaid central line of bronze floor markers.
	for i in range(13):
		var marker := _box(self, "AvenueInlay", Vector3(0, 0.16, 4.0 + float(i) * 2.5), Vector3(0.18, 0.035, 1.2), bronze)
		marker.rotation.y = 0.0
	# Side alcoves and memorial slabs give the avenue scale and story.
	for side in [-1.0, 1.0]:
		for i in range(3):
			var z := 8.0 + float(i) * 12.0
			_box(self, "MemorialPlinth", Vector3(side * 13.0, 0.7, z), Vector3(3.0, 1.4, 2.6), dark_stone)
			_box(self, "MemorialStele", Vector3(side * 13.0, 2.6, z), Vector3(1.6, 2.5, 0.65), pale_stone)
			var sigil := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.28
			torus.outer_radius = 0.42
			sigil.mesh = torus
			sigil.position = Vector3(side * 13.0, 2.7, z - 0.36)
			sigil.material_override = bronze
			add_child(sigil)

func _build_guardian_monuments() -> void:
	for side in [-1.0, 1.0]:
		var statue := Node3D.new()
		statue.name = "OathboundGuardianStatue"
		statue.position = Vector3(side * 16.0, 0.0, 3.0)
		statue.rotation.y = -side * 0.22
		add_child(statue)
		_box(statue, "StatuePedestal", Vector3(0, 1.0, 0), Vector3(3.8, 2.0, 3.8), dark_stone)
		_box(statue, "PedestalCrown", Vector3(0, 2.15, 0), Vector3(4.2, 0.35, 4.2), bronze)
		# Abstracted armored silhouette with layered stone plates, not a capsule dummy.
		_cylinder(statue, "ArmoredTorso", Vector3(0, 4.0, 0), 0.92, 2.4, pale_stone, 8)
		_cylinder(statue, "Helm", Vector3(0, 5.65, 0), 0.62, 1.0, dark_stone, 8)
		_box(statue, "ShoulderLeft", Vector3(-1.0, 4.85, 0), Vector3(1.0, 0.75, 1.1), stone)
		_box(statue, "ShoulderRight", Vector3(1.0, 4.85, 0), Vector3(1.0, 0.75, 1.1), stone)
		_box(statue, "CloakSlab", Vector3(0, 3.9, 0.8), Vector3(1.8, 2.8, 0.35), dark_stone)
		var sword := _box(statue, "MonumentSword", Vector3(side * 0.2, 3.1, -0.95), Vector3(0.18, 4.2, 0.22), bronze)
		sword.rotation.z = -0.16
		_box(statue, "SwordCrossguard", Vector3(side * 0.2, 1.05, -0.95), Vector3(1.25, 0.18, 0.3), bronze)

func _build_skyline_spires() -> void:
	# Distant vertical silhouettes make the capital read as a vast royal city.
	for i in range(10):
		var angle := TAU * float(i) / 10.0
		var radius := 43.0 + float(i % 3) * 3.0
		var p := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var tower := Node3D.new()
		tower.name = "DistantCrownSpire"
		tower.position = p
		add_child(tower)
		_cylinder(tower, "SpireKeep", Vector3(0, 7.0, 0), 2.0, 14.0, dark_stone, 10)
		_cylinder(tower, "SpireBand", Vector3(0, 13.8, 0), 2.35, 0.7, bronze, 10)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 2.4
		cone.height = 8.0
		var cap := MeshInstance3D.new()
		cap.mesh = cone
		cap.position.y = 24.5
		cap.material_override = stone
		tower.add_child(cap)
		for window_y in [5.0, 9.0, 12.0]:
			var slit := _box(tower, "EmberWindow", Vector3(0, window_y, -2.0), Vector3(0.22, 1.25, 0.12), glass)
			var light := OmniLight3D.new()
			light.position = slit.position
			light.light_color = Color(1.0, 0.2, 0.06)
			light.light_energy = 0.28
			light.omni_range = 4.0
			tower.add_child(light)

func _build_detail_pass() -> void:
	# Banners, chain-like standards and braziers on the city-facing edge.
	for i in range(7):
		var x := -15.0 + float(i) * 5.0
		_box(self, "BannerCrossbar", Vector3(x, 8.8, 31.0), Vector3(2.4, 0.12, 0.12), bronze)
		_box(self, "RoyalBanner", Vector3(x, 7.0, 31.0), Vector3(1.55, 3.3, 0.12), crimson)
		_box(self, "BannerSigil", Vector3(x, 7.0, 30.9), Vector3(0.38, 0.8, 0.08), bronze)
	for side in [-1.0, 1.0]:
		var brazier := Node3D.new()
		brazier.name = "OathfireBrazier"
		brazier.position = Vector3(side * 12.0, 0.0, 25.0)
		add_child(brazier)
		_cylinder(brazier, "BrazierFoot", Vector3(0, 0.6, 0), 0.7, 1.2, dark_stone)
		_cylinder(brazier, "BrazierCup", Vector3(0, 1.45, 0), 0.95, 0.55, bronze)
		var fire_node := MeshInstance3D.new()
		var fire_mesh := SphereMesh.new()
		fire_mesh.radius = 0.52
		fire_mesh.height = 1.05
		fire_node.mesh = fire_mesh
		fire_node.position.y = 2.15
		fire_node.material_override = flame
		brazier.add_child(fire_node)
		var light := OmniLight3D.new()
		light.position.y = 2.1
		light.light_color = Color(1.0, 0.18, 0.045)
		light.light_energy = 1.4
		light.omni_range = 11.0
		brazier.add_child(light)
