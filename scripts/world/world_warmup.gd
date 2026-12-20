class_name WorldWarmup
extends RefCounted
## Draws every kind of thing in the world once, behind the loading screen, so the browser
## compiles its shaders during the loading screen and not as freezes while playing.
## WebGL compiles a shader the first time something is drawn, and only things inside the
## camera view are drawn. So the world is hidden first, then shown unit by unit (a unit is a
## prop, a building, a pedestrian...), and a warm-up camera looks at the first unit of each
## kind for one frame. Units that look the same as one already drawn are just shown again.
## Everything (visibility, current camera) is put back at the end. Progress is reported after
## every frame, so the loading bar moves between the freezes.

signal progress(fraction: float)

## Top-level nodes of the level that are never part of the warm-up.
const SKIP_ROOT_NODES: Array[StringName] = [&"Player", &"Lighting", &"PackingSpots"]
## Instanced scenes that only hold other things: they are opened, not drawn as one unit.
const CONTAINER_SCENES: Array[String] = ["res://scenes/world/neighborhood.tscn"]
const FOV: float = 70.0
const MAX_DISTANCE: float = 120.0
## Frames the real view is drawn at the end.
const FINAL_FRAMES: int = 2

var _tree: SceneTree = null


## Runs the warm-up. world is the level root (the Apartment1K node). The player's own camera
## is current again when it returns.
func run(tree: SceneTree, world: Node3D) -> void:
	_tree = tree
	var started: int = Time.get_ticks_msec()
	var real_camera: Camera3D = world.get_viewport().get_camera_3d()
	var units: Array[Node3D] = []
	for child: Node in world.get_children():
		if child is Node3D and not SKIP_ROOT_NODES.has(child.name):
			_collect_units(child as Node3D, units)
	# Hide everything, then draw it back unit by unit.
	var was_visible: Dictionary = {}
	for unit: Node3D in units:
		was_visible[unit] = unit.visible
		unit.visible = false
	var camera: Camera3D = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.05
	camera.far = 150.0
	if real_camera != null:
		camera.cull_mask = real_camera.cull_mask
	world.add_child(camera)
	camera.make_current()
	await _next_frame()
	var seen: Dictionary = {}
	var plan: Array = []
	for unit: Node3D in units:
		var box: AABB = _bounds(unit)
		if box.size == Vector3.ZERO:
			plan.append([unit, false, box])
			continue
		var key: String = _kind_key(unit)
		var is_new: bool = not seen.has(key)
		seen[key] = true
		plan.append([unit, is_new, box])
	var total: int = 0
	for entry: Array in plan:
		if entry[1]:
			total += 1
	var done: int = 0
	for entry: Array in plan:
		var unit: Node3D = entry[0] as Node3D
		unit.visible = true
		if entry[1]:
			_aim(camera, entry[2] as AABB)
			await _next_frame()
			done += 1
			progress.emit(float(done) / float(total + 1))
	# The real view last: the first frame the player sees is already drawn.
	for unit: Node3D in units:
		unit.visible = bool(was_visible[unit])
	camera.queue_free()
	if real_camera != null:
		real_camera.make_current()
	for i: int in FINAL_FRAMES:
		await _next_frame()
	progress.emit(1.0)
	print("[loading] warm-up: %d units, %d looks, %d ms" % [units.size(), total, Time.get_ticks_msec() - started])


func _next_frame() -> void:
	await RenderingServer.frame_post_draw


## Units: nodes drawn as one thing. Plain Node3D groups (Props, Buildings, StreetProps...)
## are opened; instanced scenes, meshes and CSG shapes are units.
func _collect_units(node: Node3D, units: Array[Node3D]) -> void:
	var group: bool = node.get_class() == &"Node3D" \
			and (node.scene_file_path.is_empty() or CONTAINER_SCENES.has(node.scene_file_path))
	if group and node.get_child_count() > 0:
		for child: Node in node.get_children():
			if child is Node3D:
				_collect_units(child as Node3D, units)
		return
	if _has_geometry(node):
		units.append(node)


func _has_geometry(node: Node) -> bool:
	if node is GeometryInstance3D or node is GPUParticles3D:
		return true
	for child: Node in node.get_children():
		if _has_geometry(child):
			return true
	return false


## The world-space box round every mesh under node.
func _bounds(node: Node) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			var g: GeometryInstance3D = n as GeometryInstance3D
			var local: AABB = g.get_aabb()
			if local.size != Vector3.ZERO:
				var world_box: AABB = g.global_transform * local
				box = world_box if first else box.merge(world_box)
				first = false
		stack.append_array(n.get_children())
	return box


## What a unit looks like: its scene and the meshes in it (pedestrians share a scene but wear
## different models), so one look per kind is enough.
func _kind_key(node: Node3D) -> String:
	var parts: PackedStringArray = PackedStringArray([node.scene_file_path, node.get_class()])
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mesh: Mesh = (n as MeshInstance3D).mesh
			if mesh != null:
				parts.append(mesh.resource_path if not mesh.resource_path.is_empty() else str(mesh.get_rid().get_id()))
		stack.append_array(n.get_children())
	parts.sort()
	return "|".join(parts)


func _aim(camera: Camera3D, box: AABB) -> void:
	var center: Vector3 = box.get_center()
	var radius: float = maxf(box.size.length() * 0.5, 0.2)
	var distance: float = clampf(radius * 1.3 + 0.5, 0.5, MAX_DISTANCE)
	var dir: Vector3 = Vector3(0.6, 0.35, 0.7).normalized()
	camera.global_position = center + dir * distance
	camera.look_at(center, Vector3.UP)
